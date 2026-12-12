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

/// A mock of an actor reads its arguments' overrides apart from `safeDIOverrides`, so that Swift 6 lets it send them
/// to the actor’s initializer (`SafeDIToolMockActorArgumentTests`). These tests compare what such a mock builds with
/// what production builds: the values the actor is handed, `Sendable` or not, with and without an override, through a
/// public mock, and in a cycle through the actor.
struct SafeDIToolMockActorValueTests: ~Copyable {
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
	mutating func mock_readsOverrideOfActorArgumentsLeaf_whenPublicMocksSendableInstantiatorBuildsActor() async throws {
		// `Hub`, an actor `Shelf`'s `SendableInstantiator` builds, is handed `Tag`, a leaf built in line with no function of
		// its own, and `Label`, whose default gives it one. The `@Sendable` function that builds `Hub` reads the overrides of
		// its tree from the locals its extraction binds before it, both leaves' among them, since a public mock's
		// `SafeDIOverrides` is not `Sendable`.
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: Self.shelfFixture, probes: [
			DifferentialValueProbe(name: "Shelf.mock()", expression: "Shelf.mock().hubBuilder.instantiate()"),
			DifferentialValueProbe(name: "Shelf.mock() with Tag overridden", expression: "Shelf.mock(safeDIOverrides: .init(hubBuilder: .init(tag: { Tag(name: \"overridden\") }))).hubBuilder.instantiate()"),
			DifferentialValueProbe(name: "Shelf.mock() with Label's default overridden", expression: "Shelf.mock(safeDIOverrides: .init(hubBuilder: .init(label: .init(count: { 9 })))).hubBuilder.instantiate()"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsRootActorsWrapperOverrideIntoLocal_whenPublicMockActorRootIsOnCycle() async throws {
		// `Member`, an actor and the public mock's root, is on a cycle through `Middle`'s `SendableInstantiator`, so its
		// world enters places. The `Instantiator<Leaf>` the root sends `Member`'s initializer captures the override of
		// `Leaf` read into a local before it, since a public mock's `SafeDIOverrides` is not `Sendable`.
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: Self.memberOnCycleFixture, probes: [
			DifferentialValueProbe(name: "Member.mock()", expression: "Member.mock()"),
			DifferentialValueProbe(name: "Member.mock() with Leaf's default overridden", expression: "Member.mock(safeDIOverrides: .init(leafBuilder: .init(stamp: Stamp(mark: \"overridden\"))))"),
		], filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsProductionsValues_whenActorReceivesSendableAndNonSendableValues() async throws {
		let (mockFile, path) = try await Self.storeMockAndPath(of: Self.storeFixture(generateMock: "true"), filesToDelete: &filesToDelete)

		#expect(mockFile == generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Store {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            worker: Worker.SafeDIMockConfiguration = .init(),
		            config: (@Sendable () -> Config)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                worker: worker,
		                config: config
		            )
		        }

		        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }
		        var config: (@Sendable () -> Config)? { __safeDI_storage.config }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                worker: Worker.SafeDIMockConfiguration,
		                config: (@Sendable () -> Config)?
		            ) {
		                self.worker = worker
		                self.config = config
		            }

		            let worker: Worker.SafeDIMockConfiguration
		            let config: (@Sendable () -> Config)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
		        func __safeDI_tracker(safeDIOverrides: Tracker.SafeDIMockConfiguration) -> Tracker {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.name()) } else { Tracker(name: safeDIOverrides.name()) }
		        }
		        func __safeDI_childBuilder(tracker: Tracker, safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(tracker, safeDIOverrides.name()) } else { Child(tracker: tracker, name: safeDIOverrides.name()) }
		        }
		        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
		            let tracker: Tracker = __safeDI_tracker(safeDIOverrides: safeDIOverrides.tracker)
		            let childBuilder = Instantiator<Child> {
		                __safeDI_childBuilder(tracker: tracker, safeDIOverrides: safeDIOverrides.childBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(tracker, childBuilder) } else { Worker(tracker: tracker, childBuilder: childBuilder) }
		        }
		        let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
		        let config = if let safeDIBuilder = safeDIOverrides.config { safeDIBuilder() } else { Config() }
		        return Store(config: config, worker: worker)
		    }
		}
		#endif
		""", "Unexpected output \(mockFile ?? "")")
		try await expectDifferentialValuesAgree(
			feature: path,
			knownRight: path,
			probes: [
				DifferentialValueProbe(
					name: "Store.mock() against production",
					expression: "Store.mock()",
					knownRightExpression: "Root().store",
				),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsOverriddenValues_whenOverridesReachActorsArgument() async throws {
		// The known-right build hands the actor a `Worker` the probe's closure built, whose region Swift 6 cannot tell from
		// the closure's, so it passes it through a `nonisolated(unsafe)` local; the generated mock needs none.
		let path = try await Self.path(of: Self.storeFixture(generateMock: "true"), filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: path,
			knownRight: path,
			probes: [
				DifferentialValueProbe(
					name: "Store.mock() with overrides of its argument’s tree",
					expression: "Store.mock(safeDIOverrides: .init(worker: .init(tracker: .init(name: \"overridden\"), childBuilder: .init(name: \"overridden child\"))))",
					knownRightExpression: "{ () -> Store in let tracker = Tracker(name: \"overridden\"); nonisolated(unsafe) let worker = Worker(tracker: tracker, childBuilder: Instantiator<Child> { Child(tracker: tracker, name: \"overridden child\") }); return Store(config: Config(), worker: worker) }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsOverriddenValues_whenPublicMocksOverridesReachActorsArgument() async throws {
		let path = try await Self.path(of: Self.storeFixture(generateMock: ".public"), filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: path,
			knownRight: path,
			probes: [
				DifferentialValueProbe(
					name: "Store.mock() with overrides of its argument’s tree",
					expression: "Store.mock(safeDIOverrides: .init(worker: .init(tracker: .init(name: \"overridden\"), childBuilder: .init(name: \"overridden child\"))))",
					knownRightExpression: "{ () -> Store in let tracker = Tracker(name: \"overridden\"); nonisolated(unsafe) let worker = Worker(tracker: tracker, childBuilder: Instantiator<Child> { Child(tracker: tracker, name: \"overridden child\") }); return Store(config: Config(), worker: worker) }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsProductionsValues_whenPublicMockOfActorReceivesSendableAndNonSendableValues() async throws {
		let (mockFile, path) = try await Self.storeMockAndPath(of: Self.storeFixture(generateMock: ".public"), filesToDelete: &filesToDelete)

		#expect(mockFile == generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Store {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            worker: __safeDI_Worker_MockConfiguration = .init(),
		            config: (@Sendable () -> Config)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                worker: worker,
		                config: config
		            )
		        }

		        public var worker: __safeDI_Worker_MockConfiguration { __safeDI_storage.worker }
		        public var config: (@Sendable () -> Config)? { __safeDI_storage.config }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                worker: __safeDI_Worker_MockConfiguration,
		                config: (@Sendable () -> Config)?
		            ) {
		                self.worker = worker
		                self.config = config
		            }

		            let worker: __safeDI_Worker_MockConfiguration
		            let config: (@Sendable () -> Config)?
		        }
		    }

		    public static func mock(
		        config: Config? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
		        Store.__safeDI_mock(config: config, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        config: Config? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
		        let __safeDI_worker__worker_tracker_safeDIBuilder = safeDIOverrides.worker.tracker.safeDIBuilder
		        let __safeDI_worker__worker_tracker_name = safeDIOverrides.worker.tracker.name
		        let __safeDI_worker__worker_childBuilder_safeDIBuilder = safeDIOverrides.worker.childBuilder.safeDIBuilder
		        let __safeDI_worker__worker_childBuilder_name = safeDIOverrides.worker.childBuilder.name
		        let __safeDI_worker__safeDIBuilder = safeDIOverrides.worker.safeDIBuilder
		        func __safeDI_tracker() -> Tracker {
		            return Tracker.__safeDI_init(name: __safeDI_worker__worker_tracker_name(), safeDIBuilder: __safeDI_worker__worker_tracker_safeDIBuilder)
		        }
		        func __safeDI_childBuilder(tracker: Tracker) -> Child {
		            Child.__safeDI_init(tracker: tracker, name: __safeDI_worker__worker_childBuilder_name(), safeDIBuilder: __safeDI_worker__worker_childBuilder_safeDIBuilder)
		        }
		        func __safeDI_worker() -> Worker {
		            let tracker: Tracker = __safeDI_tracker()
		            let childBuilder = Instantiator<Child> {
		                __safeDI_childBuilder(tracker: tracker)
		            }
		            return Worker.__safeDI_init(tracker: tracker, childBuilder: childBuilder, safeDIBuilder: __safeDI_worker__safeDIBuilder)
		        }
		        let worker: Worker = __safeDI_worker()
		        let config = if let config { config } else if let safeDIBuilder = safeDIOverrides.config { safeDIBuilder() } else { Config() }
		        return Store(config: config, worker: worker)
		    }
		}

		extension Store {
		    public enum __safeDI_Store_mock_C3F04A1DAADA0447 {}
		}
		#endif
		""", "Unexpected output \(mockFile ?? "")")
		try await expectDifferentialValuesAgree(
			feature: path,
			knownRight: path,
			probes: [
				DifferentialValueProbe(
					name: "Store.mock() against production",
					expression: "Store.mock()",
					knownRightExpression: "Root().store",
				),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsLazyBuildersOverridesFromActorsExtraction_whenSendableLazyIsBeneathPublicMockActorsArgument() async throws {
		// `Shop`'s public mock builds the actor `Inventory`, whose argument `Shelf` holds a `SendableLazilyInstantiated<Item>`.
		// The `@Sendable` function building that `Item` is inside the actor's extraction, which `Shelf` starts, so it reads
		// the locals that extraction binds, as `Shop`'s own `SendableInstantiator<Item>` beside it reads those of its own.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Item: Instantiable, Sendable {
				    public init(price: Price, timeout: Int = 30) {
				        self.price = price
				        self.timeout = timeout
				    }

				    @Instantiated let price: Price
				    public let timeout: Int
				}
				""",
				"""
				@Instantiable
				public final class Price: Instantiable, Sendable {
				    public init(timeout: Int = 1) {
				        self.timeout = timeout
				    }

				    public let timeout: Int
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Shop: Instantiable, Sendable {
				    public init(inventory: Inventory, itemBuilder: SendableInstantiator<Item>) {
				        self.inventory = inventory
				        self.itemBuilder = itemBuilder
				    }

				    @Instantiated let inventory: Inventory
				    @Instantiated let itemBuilder: SendableInstantiator<Item>
				}
				""",
				"""
				@Instantiable
				public actor Inventory: Instantiable {
				    public init(shelf: Shelf) {
				        self.shelf = shelf
				    }

				    @Instantiated let shelf: Shelf
				}
				""",
				"""
				@Instantiable
				public final class Shelf: Instantiable, Sendable {
				    public init(item: SendableLazilyInstantiated<Item>) {
				        self.item = item
				    }

				    @Instantiated let item: SendableLazilyInstantiated<Item>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Shop+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Shop {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            inventory: __safeDI_Inventory_MockConfiguration = .init(),
		            itemBuilder: __safeDI_Item_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                inventory: inventory,
		                itemBuilder: itemBuilder
		            )
		        }

		        public var inventory: __safeDI_Inventory_MockConfiguration { __safeDI_storage.inventory }
		        public var itemBuilder: __safeDI_Item_MockConfiguration { __safeDI_storage.itemBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                inventory: __safeDI_Inventory_MockConfiguration,
		                itemBuilder: __safeDI_Item_MockConfiguration
		            ) {
		                self.inventory = inventory
		                self.itemBuilder = itemBuilder
		            }

		            let inventory: __safeDI_Inventory_MockConfiguration
		            let itemBuilder: __safeDI_Item_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Shop {
		        Shop.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Shop {
		        func __safeDI_shelf(__safeDI_shelf__safeDIBuilder: (@Sendable (SendableLazilyInstantiated<Item>) -> Shelf)?, __safeDI_shelf__inventory_shelf_item_timeout: @escaping @Sendable () -> Int?, __safeDI_shelf__inventory_shelf_item_safeDIBuilder: (@Sendable (Price, Int) -> Item)?, __safeDI_shelf__inventory_shelf_item_price_safeDIBuilder: (@Sendable (Int) -> Price)?, __safeDI_shelf__inventory_shelf_item_price_timeout: @escaping @Sendable () -> Int?) -> Shelf {
		            let item = SendableLazilyInstantiated<Item> {
		                __safeDI_item(__safeDI_shelf__inventory_shelf_item_timeout: __safeDI_shelf__inventory_shelf_item_timeout, __safeDI_shelf__inventory_shelf_item_safeDIBuilder: __safeDI_shelf__inventory_shelf_item_safeDIBuilder, __safeDI_shelf__inventory_shelf_item_price_safeDIBuilder: __safeDI_shelf__inventory_shelf_item_price_safeDIBuilder, __safeDI_shelf__inventory_shelf_item_price_timeout: __safeDI_shelf__inventory_shelf_item_price_timeout)
		            }
		            return Shelf.__safeDI_init(item: item, safeDIBuilder: __safeDI_shelf__safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_item(__safeDI_shelf__inventory_shelf_item_timeout: @escaping @Sendable () -> Int?, __safeDI_shelf__inventory_shelf_item_safeDIBuilder: (@Sendable (Price, Int) -> Item)?, __safeDI_shelf__inventory_shelf_item_price_safeDIBuilder: (@Sendable (Int) -> Price)?, __safeDI_shelf__inventory_shelf_item_price_timeout: @escaping @Sendable () -> Int?) -> Item {
		            let price: Price = __safeDI_price(safeDIBuilder: __safeDI_shelf__inventory_shelf_item_price_safeDIBuilder, timeout: __safeDI_shelf__inventory_shelf_item_price_timeout)
		            return Item.__safeDI_init(price: price, timeout: __safeDI_shelf__inventory_shelf_item_timeout(), safeDIBuilder: __safeDI_shelf__inventory_shelf_item_safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_price(safeDIBuilder: (@Sendable (Int) -> Price)?, timeout: @escaping @Sendable () -> Int?) -> Price {
		            return Price.__safeDI_init(timeout: timeout(), safeDIBuilder: safeDIBuilder)
		        }
		        func __safeDI_inventory(safeDIOverrides: __safeDI_Inventory_MockConfiguration) -> Inventory {
		            let __safeDI_shelf__inventory_shelf_item_safeDIBuilder = safeDIOverrides.shelf.item.safeDIBuilder
		            let __safeDI_shelf__inventory_shelf_item_timeout = safeDIOverrides.shelf.item.timeout
		            let __safeDI_shelf__inventory_shelf_item_price_safeDIBuilder = safeDIOverrides.shelf.item.price.safeDIBuilder
		            let __safeDI_shelf__inventory_shelf_item_price_timeout = safeDIOverrides.shelf.item.price.timeout
		            let __safeDI_shelf__safeDIBuilder = safeDIOverrides.shelf.safeDIBuilder
		            let shelf: Shelf = __safeDI_shelf(__safeDI_shelf__safeDIBuilder: __safeDI_shelf__safeDIBuilder, __safeDI_shelf__inventory_shelf_item_timeout: __safeDI_shelf__inventory_shelf_item_timeout, __safeDI_shelf__inventory_shelf_item_safeDIBuilder: __safeDI_shelf__inventory_shelf_item_safeDIBuilder, __safeDI_shelf__inventory_shelf_item_price_safeDIBuilder: __safeDI_shelf__inventory_shelf_item_price_safeDIBuilder, __safeDI_shelf__inventory_shelf_item_price_timeout: __safeDI_shelf__inventory_shelf_item_price_timeout)
		            return Inventory.__safeDI_init(shelf: shelf, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let inventory: Inventory = __safeDI_inventory(safeDIOverrides: safeDIOverrides.inventory)
		        let __safeDI_itemBuilder__itemBuilder_price_safeDIBuilder = safeDIOverrides.itemBuilder.price.safeDIBuilder
		        let __safeDI_itemBuilder__itemBuilder_price_timeout = safeDIOverrides.itemBuilder.price.timeout
		        let __safeDI_itemBuilder__itemBuilder_timeout = safeDIOverrides.itemBuilder.timeout
		        let __safeDI_itemBuilder__safeDIBuilder = safeDIOverrides.itemBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_itemBuilder() -> Item {
		            let price: Price = __safeDI_price(safeDIBuilder: __safeDI_itemBuilder__itemBuilder_price_safeDIBuilder, timeout: __safeDI_itemBuilder__itemBuilder_price_timeout)
		            return Item.__safeDI_init(price: price, timeout: __safeDI_itemBuilder__itemBuilder_timeout(), safeDIBuilder: __safeDI_itemBuilder__safeDIBuilder)
		        }
		        let itemBuilder = SendableInstantiator<Item>(__safeDI_itemBuilder)
		        return Shop(inventory: inventory, itemBuilder: itemBuilder)
		    }
		}

		extension Shop {
		    public enum __safeDI_Shop_mock_51799E6AA5E7B634 {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsProductionsValues_whenActorIsInCycleThroughItsArgument() async throws {
		let fixtureFiles = [
			"Root.swift": """
			import SafeDI

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(store: Store) {
			        self.store = store
			    }

			    @Instantiated let store: Store
			}
			""",
			"Store.swift": """
			import SafeDI

			@Instantiable(generateMock: true)
			public actor Store: Instantiable {
			    public init(worker: Worker) {
			        self.worker = worker
			    }

			    @Instantiated let worker: Worker
			}
			""",
			"Worker.swift": """
			import SafeDI

			@Instantiable
			public final class Worker: Instantiable {
			    public init(storeBuilder: Instantiator<Store>) {
			        self.storeBuilder = storeBuilder
			    }

			    @Instantiated let storeBuilder: Instantiator<Store>
			}
			""",
		]
		let path = try await Self.path(of: fixtureFiles, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: path,
			knownRight: path,
			probes: [
				DifferentialValueProbe(
					name: "Store.mock() against production",
					expression: "Store.mock()",
					knownRightExpression: "Root().store",
				),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Store`, an actor `Root` builds, receives `Config`, which is `Sendable`, and builds `Worker`, which is not and
	/// builds `Tracker`, which is not either, and `Child` through an instantiator, which receives `Tracker`. A value that
	/// is not `Sendable` reaches the actor only from inside its argument's tree: production cannot send one received
	/// from above the actor to its initializer either.
	private static let memberOnCycleFixture = [
		"Member.swift": """
		import SafeDI

		public final class Stamp: Sendable {
		    public init(mark: String = "default") {
		        self.mark = mark
		    }

		    let mark: String
		}

		@Instantiable(generateMock: .public)
		public actor Member: Instantiable {
		    public init(middle: Middle, leafBuilder: Instantiator<Leaf>) {
		        self.middle = middle
		        self.leafBuilder = leafBuilder
		    }

		    @Instantiated let middle: Middle
		    @Instantiated let leafBuilder: Instantiator<Leaf>
		}

		@Instantiable
		public final class Middle: Instantiable, Sendable {
		    public init(memberMaker: SendableInstantiator<Member>) {
		        self.memberMaker = memberMaker
		    }

		    @Instantiated let memberMaker: SendableInstantiator<Member>
		}

		@Instantiable
		public final class Leaf: Instantiable, Sendable {
		    public init(stamp: Stamp = Stamp()) {
		        self.stamp = stamp
		    }

		    let stamp: Stamp
		}
		""",
	]

	private static let shelfFixture = [
		"Shelf.swift": """
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class Shelf: Instantiable {
		    public init(hubBuilder: SendableInstantiator<Hub>) {
		        self.hubBuilder = hubBuilder
		    }

		    @Instantiated public let hubBuilder: SendableInstantiator<Hub>
		}

		@Instantiable
		public actor Hub: Instantiable {
		    public init(tag: Tag, label: Label) {
		        self.tag = tag
		        self.label = label
		    }

		    @Instantiated let tag: Tag
		    @Instantiated let label: Label
		}

		@Instantiable
		public final class Tag: Instantiable, Sendable {
		    public init() {
		        name = "tag"
		    }

		    init(name: String) {
		        self.name = name
		    }

		    let name: String
		}

		@Instantiable
		public final class Label: Instantiable, Sendable {
		    public init(count: @autoclosure @escaping @Sendable () -> Int = 3) {
		        self.count = count()
		    }

		    let count: Int
		}
		""",
	]

	private static func storeFixture(generateMock: String) -> [String: String] {
		[
			"Root.swift": """
			import SafeDI

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(config: Config, store: Store) {
			        self.config = config
			        self.store = store
			    }

			    @Instantiated let config: Config
			    @Instantiated let store: Store
			}
			""",
			"Store.swift": """
			import SafeDI

			@Instantiable(generateMock: \(generateMock))
			public actor Store: Instantiable {
			    public init(config: Config, worker: Worker) {
			        self.config = config
			        self.worker = worker
			    }

			    @Received let config: Config
			    @Instantiated let worker: Worker
			}
			""",
			"Worker.swift": """
			import SafeDI

			@Instantiable
			public final class Worker: Instantiable {
			    public init(tracker: Tracker, childBuilder: Instantiator<Child>) {
			        self.tracker = tracker
			        self.childBuilder = childBuilder
			    }

			    @Instantiated let tracker: Tracker
			    @Instantiated let childBuilder: Instantiator<Child>
			}
			""",
			"Values.swift": """
			import SafeDI

			@Instantiable
			public final class Config: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable
			public final class Tracker: Instantiable {
			    public init(name: String = "tracker") {
			        self.name = name
			    }

			    let name: String
			}

			@Instantiable
			public final class Child: Instantiable {
			    public init(tracker: Tracker, name: String = "child") {
			        self.tracker = tracker
			        self.name = name
			    }

			    @Received let tracker: Tracker
			    let name: String
			}
			""",
		]
	}

	/// The `Store+SafeDIMock.swift` the tool generates for `fixtureFiles`, and the path that compiles them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func storeMockAndPath(of fixtureFiles: [String: String], filesToDelete: inout [URL]) async throws -> (mockFile: String?, path: DifferentialValuePath) {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		return try (output.mockFiles["Store+SafeDIMock.swift"], DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)))
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func path(of fixtureFiles: [String: String], filesToDelete: inout [URL]) async throws -> DifferentialValuePath {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		return try DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles))
	}
}
