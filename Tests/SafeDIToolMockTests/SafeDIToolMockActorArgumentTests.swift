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

/// An actor’s initializer takes each argument across the actor’s isolation boundary, so in Swift 6 an argument must not
/// share a region with `mock()`’s `safeDIOverrides`. Each argument’s overrides are read into a local of the `Sendable` form
/// before its builder function, as inside a `Sendable` wrapper, so no builder function beneath the actor captures them.
struct SafeDIToolMockActorArgumentTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesActorRootMock_whenActorsArgumentHoldsInstantiator() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public actor Root: Instantiable {
				    public init(worker: Worker) {
				        self.worker = worker
				    }

				    @Instantiated let worker: Worker
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Worker: Instantiable {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Child: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Child+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Child {
			    static func mock() -> Child {
			        Child()
			    }
			}
			#endif
			""",
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_childBuilder() -> Child {
			            Child()
			        }
			        func __safeDI_worker() -> Worker {
			            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
			            return Worker(childBuilder: childBuilder)
			        }
			        let worker: Worker = __safeDI_worker()
			        self.init(worker: worker)
			    }
			}
			""",
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            worker: Worker.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                worker: worker
			            )
			        }

			        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                worker: Worker.SafeDIMockConfiguration
			            ) {
			                self.worker = worker
			            }

			            let worker: Worker.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_childBuilder(safeDIOverrides: (() -> Child)?) -> Child {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Child() }
			        }
			        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
			            let childBuilder = Instantiator<Child> {
			                __safeDI_childBuilder(safeDIOverrides: safeDIOverrides.childBuilder)
			            }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(childBuilder) } else { Worker(childBuilder: childBuilder) }
			        }
			        let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
			        return Root(worker: worker)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": emptyMockConfigurationFileOutput,
			"Worker+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Worker {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            childBuilder: (() -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                childBuilder: childBuilder
			            )
			        }

			        var childBuilder: (() -> Child)? { __safeDI_storage.childBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                childBuilder: (() -> Child)?
			            ) {
			                self.childBuilder = childBuilder
			            }

			            let childBuilder: (() -> Child)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Worker {
			        func __safeDI_childBuilder() -> Child {
			            if let safeDIBuilder = safeDIOverrides.childBuilder { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
			        return Worker(childBuilder: childBuilder)
			    }
			}
			#endif

			#if DEBUG
			extension Worker {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            childBuilder: (@Sendable () -> Child)? = nil,
			            _ safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                childBuilder: childBuilder,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var childBuilder: (@Sendable () -> Child)? { __safeDI_storage.childBuilder }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                childBuilder: (@Sendable () -> Child)?,
			                safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?
			            ) {
			                self.childBuilder = childBuilder
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let childBuilder: (@Sendable () -> Child)?
			            let safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?
			        }
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesMock_whenActorBesideLaterSiblingHasArgumentHoldingInstantiator() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public final class Root: Instantiable {
				    public init(store: Store, other: Other) {
				        self.store = store
				        self.other = other
				    }

				    @Instantiated let store: Store
				    @Instantiated let other: Other
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public actor Store: Instantiable {
				    public init(worker: Worker) {
				        self.worker = worker
				    }

				    @Instantiated let worker: Worker
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Worker: Instantiable {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Child: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Other: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Child+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Child {
			    static func mock() -> Child {
			        Child()
			    }
			}
			#endif
			""",
			"Other+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Other {
			    static func mock() -> Other {
			        Other()
			    }
			}
			#endif
			""",
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_worker() -> Worker {
			            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
			            return Worker(childBuilder: childBuilder)
			        }
			        func __safeDI_childBuilder() -> Child {
			            Child()
			        }
			        func __safeDI_store() -> Store {
			            let worker: Worker = __safeDI_worker()
			            return Store(worker: worker)
			        }
			        let store: Store = __safeDI_store()
			        let other = Other()
			        self.init(store: store, other: other)
			    }
			}
			""",
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            store: Store.SafeDIMockConfiguration = .init(),
			            other: (() -> Other)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                store: store,
			                other: other
			            )
			        }

			        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }
			        var other: (() -> Other)? { __safeDI_storage.other }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                store: Store.SafeDIMockConfiguration,
			                other: (() -> Other)?
			            ) {
			                self.store = store
			                self.other = other
			            }

			            let store: Store.SafeDIMockConfiguration
			            let other: (() -> Other)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
			            let worker: Worker = Worker.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.worker)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(worker) } else { Store(worker: worker) }
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        let other = if let safeDIBuilder = safeDIOverrides.other { safeDIBuilder() } else { Other() }
			        return Root(store: store, other: other)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": emptyMockConfigurationFileOutput,
			"Store+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Store {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            worker: Worker.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                worker: worker
			            )
			        }

			        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                worker: Worker.SafeDIMockConfiguration
			            ) {
			                self.worker = worker
			            }

			            let worker: Worker.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Store {
			        func __safeDI_childBuilder(safeDIOverrides: (() -> Child)?) -> Child {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Child() }
			        }
			        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
			            let childBuilder = Instantiator<Child> {
			                __safeDI_childBuilder(safeDIOverrides: safeDIOverrides.childBuilder)
			            }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(childBuilder) } else { Worker(childBuilder: childBuilder) }
			        }
			        let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
			        return Store(worker: worker)
			    }
			}
			#endif

			#if DEBUG
			extension Store {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            worker: Worker.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((sending Worker) -> Store)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                worker: worker,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((sending Worker) -> Store)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                worker: Worker.SafeDIMockConfiguration,
			                safeDIBuilder: ((sending Worker) -> Store)?
			            ) {
			                self.worker = worker
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let worker: Worker.SafeDIMockConfiguration
			            let safeDIBuilder: ((sending Worker) -> Store)?
			        }
			    }
			}
			#endif
			""",
			"Worker+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Worker {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            childBuilder: (() -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                childBuilder: childBuilder
			            )
			        }

			        var childBuilder: (() -> Child)? { __safeDI_storage.childBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                childBuilder: (() -> Child)?
			            ) {
			                self.childBuilder = childBuilder
			            }

			            let childBuilder: (() -> Child)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Worker {
			        func __safeDI_childBuilder() -> Child {
			            if let safeDIBuilder = safeDIOverrides.childBuilder { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
			        return Worker(childBuilder: childBuilder)
			    }
			}
			#endif

			#if DEBUG
			extension Worker {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            childBuilder: (@Sendable () -> Child)? = nil,
			            _ safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                childBuilder: childBuilder,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var childBuilder: (@Sendable () -> Child)? { __safeDI_storage.childBuilder }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                childBuilder: (@Sendable () -> Child)?,
			                safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?
			            ) {
			                self.childBuilder = childBuilder
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let childBuilder: (@Sendable () -> Child)?
			            let safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?
			        }
			    }
			}
			#endif

			#if DEBUG
			extension Worker {
			    static func __safeDI_mockBuilder(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
			        func __safeDI_childBuilder(safeDIOverrides: (() -> Child)?) -> Child {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = Instantiator<Child> {
			            __safeDI_childBuilder(safeDIOverrides: safeDIOverrides.childBuilder)
			        }
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(childBuilder) } else { Worker(childBuilder: childBuilder) }
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesOverrideThatHandsItsArgumentToActorsInitializer_whenActorsArgumentHoldsInstantiator() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public final class Root: Instantiable {
				    public init(store: Store, other: Other) {
				        self.store = store
				        self.other = other
				    }

				    @Instantiated let store: Store
				    @Instantiated let other: Other
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public actor Store: Instantiable {
				    public init(worker: Worker) {
				        self.worker = worker
				    }

				    @Instantiated let worker: Worker
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Worker: Instantiable {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Child: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Other: Instantiable {
				    public init() {}
				}
				""",
				"""
				#if DEBUG
				func storeBuiltByOverride() -> Root {
				    Root.mock(safeDIOverrides: .init(store: .init { worker in Store(worker: worker) }))
				}
				#endif
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Child+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Child {
			    static func mock() -> Child {
			        Child()
			    }
			}
			#endif
			""",
			"Other+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Other {
			    static func mock() -> Other {
			        Other()
			    }
			}
			#endif
			""",
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_worker() -> Worker {
			            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
			            return Worker(childBuilder: childBuilder)
			        }
			        func __safeDI_childBuilder() -> Child {
			            Child()
			        }
			        func __safeDI_store() -> Store {
			            let worker: Worker = __safeDI_worker()
			            return Store(worker: worker)
			        }
			        let store: Store = __safeDI_store()
			        let other = Other()
			        self.init(store: store, other: other)
			    }
			}
			""",
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            store: Store.SafeDIMockConfiguration = .init(),
			            other: (() -> Other)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                store: store,
			                other: other
			            )
			        }

			        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }
			        var other: (() -> Other)? { __safeDI_storage.other }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                store: Store.SafeDIMockConfiguration,
			                other: (() -> Other)?
			            ) {
			                self.store = store
			                self.other = other
			            }

			            let store: Store.SafeDIMockConfiguration
			            let other: (() -> Other)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
			            let worker: Worker = Worker.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.worker)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(worker) } else { Store(worker: worker) }
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        let other = if let safeDIBuilder = safeDIOverrides.other { safeDIBuilder() } else { Other() }
			        return Root(store: store, other: other)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": emptyMockConfigurationFileOutput,
			"Store+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Store {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            worker: Worker.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                worker: worker
			            )
			        }

			        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                worker: Worker.SafeDIMockConfiguration
			            ) {
			                self.worker = worker
			            }

			            let worker: Worker.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Store {
			        func __safeDI_childBuilder(safeDIOverrides: (() -> Child)?) -> Child {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Child() }
			        }
			        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
			            let childBuilder = Instantiator<Child> {
			                __safeDI_childBuilder(safeDIOverrides: safeDIOverrides.childBuilder)
			            }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(childBuilder) } else { Worker(childBuilder: childBuilder) }
			        }
			        let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
			        return Store(worker: worker)
			    }
			}
			#endif

			#if DEBUG
			extension Store {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            worker: Worker.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((sending Worker) -> Store)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                worker: worker,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((sending Worker) -> Store)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                worker: Worker.SafeDIMockConfiguration,
			                safeDIBuilder: ((sending Worker) -> Store)?
			            ) {
			                self.worker = worker
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let worker: Worker.SafeDIMockConfiguration
			            let safeDIBuilder: ((sending Worker) -> Store)?
			        }
			    }
			}
			#endif
			""",
			"Worker+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Worker {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            childBuilder: (() -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                childBuilder: childBuilder
			            )
			        }

			        var childBuilder: (() -> Child)? { __safeDI_storage.childBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                childBuilder: (() -> Child)?
			            ) {
			                self.childBuilder = childBuilder
			            }

			            let childBuilder: (() -> Child)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Worker {
			        func __safeDI_childBuilder() -> Child {
			            if let safeDIBuilder = safeDIOverrides.childBuilder { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
			        return Worker(childBuilder: childBuilder)
			    }
			}
			#endif

			#if DEBUG
			extension Worker {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            childBuilder: (@Sendable () -> Child)? = nil,
			            _ safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                childBuilder: childBuilder,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var childBuilder: (@Sendable () -> Child)? { __safeDI_storage.childBuilder }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                childBuilder: (@Sendable () -> Child)?,
			                safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?
			            ) {
			                self.childBuilder = childBuilder
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let childBuilder: (@Sendable () -> Child)?
			            let safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?
			        }
			    }
			}
			#endif

			#if DEBUG
			extension Worker {
			    static func __safeDI_mockBuilder(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
			        func __safeDI_childBuilder(safeDIOverrides: (() -> Child)?) -> Child {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = Instantiator<Child> {
			            __safeDI_childBuilder(safeDIOverrides: safeDIOverrides.childBuilder)
			        }
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(childBuilder) } else { Worker(childBuilder: childBuilder) }
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesActorRootMock_whenInstantiatorTwoLevelsBeneathActorBuildsConfiguredType() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public actor Root: Instantiable {
				    public init(worker: Worker) {
				        self.worker = worker
				    }

				    @Instantiated let worker: Worker
				}
				""",
				"""
				@Instantiable
				public final class Worker: Instantiable {
				    public init(helper: Helper) {
				        self.helper = helper
				    }

				    @Instantiated let helper: Helper
				}
				""",
				"""
				@Instantiable
				public final class Helper: Instantiable {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(name: String = "child") {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_helper() -> Helper {
			            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
			            return Helper(childBuilder: childBuilder)
			        }
			        func __safeDI_childBuilder() -> Child {
			            Child()
			        }
			        func __safeDI_worker() -> Worker {
			            let helper: Helper = __safeDI_helper()
			            return Worker(helper: helper)
			        }
			        let worker: Worker = __safeDI_worker()
			        self.init(worker: worker)
			    }
			}
			""",
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            worker: Worker.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                worker: worker
			            )
			        }

			        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                worker: Worker.SafeDIMockConfiguration
			            ) {
			                self.worker = worker
			            }

			            let worker: Worker.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_helper(safeDIOverrides: Helper.SafeDIMockConfiguration) -> Helper {
			            let childBuilder = Instantiator<Child> {
			                __safeDI_childBuilder(safeDIOverrides: safeDIOverrides.childBuilder)
			            }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(childBuilder) } else { Helper(childBuilder: childBuilder) }
			        }
			        func __safeDI_childBuilder(safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
			            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.name()) } else { Child(name: safeDIOverrides.name()) }
			        }
			        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
			            let helper: Helper = __safeDI_helper(safeDIOverrides: safeDIOverrides.helper)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(helper) } else { Worker(helper: helper) }
			        }
			        let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
			        return Root(worker: worker)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			extension Child {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            name: @autoclosure @escaping @Sendable () -> String = "child",
			            _ safeDIBuilder: (@Sendable (String) -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                name: name,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var name: @Sendable () -> String { __safeDI_storage.name }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (String) -> Child)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                name: @escaping @Sendable () -> String,
			                safeDIBuilder: (@Sendable (String) -> Child)?
			            ) {
			                self.name = name
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let name: @Sendable () -> String
			            let safeDIBuilder: (@Sendable (String) -> Child)?
			        }
			    }
			}

			extension Helper {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            childBuilder: Child.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: (@Sendable (Instantiator<Child>) -> Helper)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                childBuilder: childBuilder,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var childBuilder: Child.SafeDIMockConfiguration { __safeDI_storage.childBuilder }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Instantiator<Child>) -> Helper)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                childBuilder: Child.SafeDIMockConfiguration,
			                safeDIBuilder: (@Sendable (Instantiator<Child>) -> Helper)?
			            ) {
			                self.childBuilder = childBuilder
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let childBuilder: Child.SafeDIMockConfiguration
			            let safeDIBuilder: (@Sendable (Instantiator<Child>) -> Helper)?
			        }
			    }
			}

			extension Worker {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            helper: Helper.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: (@Sendable (Helper) -> Worker)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                helper: helper,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var helper: Helper.SafeDIMockConfiguration { __safeDI_storage.helper }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Helper) -> Worker)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                helper: Helper.SafeDIMockConfiguration,
			                safeDIBuilder: (@Sendable (Helper) -> Worker)?
			            ) {
			                self.helper = helper
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let helper: Helper.SafeDIMockConfiguration
			            let safeDIBuilder: (@Sendable (Helper) -> Worker)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesActorMock_whenLazyWrapperBeneathActorsArgumentCapturesValueTheArgumentAlsoTakes() async throws {
		// `Child`’s builder function captures `token`, which `Worker` also takes: a builder function beneath the actor that
		// returned `sending` could not send a value that shares `token`’s region, so none reads the overrides itself.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public actor Store: Instantiable {
				    public init(worker: Worker) {
				        self.worker = worker
				    }

				    @Instantiated let worker: Worker
				}
				""",
				"""
				@Instantiable
				public final class Worker: Instantiable {
				    public init(token: Token, helper: Helper) {
				        self.token = token
				        self.helper = helper
				    }

				    @Instantiated let token: Token
				    @Instantiated let helper: Helper
				}
				""",
				"""
				@Instantiable
				public final class Helper: Instantiable {
				    public init(child: LazilyInstantiated<Child>) {
				        self.child = child
				    }

				    @Instantiated let child: LazilyInstantiated<Child>
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(token: Token, name: String = "child") {
				        self.token = token
				    }

				    @Received let token: Token
				}
				""",
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			extension Child {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            name: @autoclosure @escaping @Sendable () -> String = "child",
			            _ safeDIBuilder: (@Sendable (Token, String) -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                name: name,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var name: @Sendable () -> String { __safeDI_storage.name }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Token, String) -> Child)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                name: @escaping @Sendable () -> String,
			                safeDIBuilder: (@Sendable (Token, String) -> Child)?
			            ) {
			                self.name = name
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let name: @Sendable () -> String
			            let safeDIBuilder: (@Sendable (Token, String) -> Child)?
			        }
			    }
			}

			extension Helper {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            child: Child.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: (@Sendable (LazilyInstantiated<Child>) -> Helper)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                child: child,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var child: Child.SafeDIMockConfiguration { __safeDI_storage.child }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (LazilyInstantiated<Child>) -> Helper)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                child: Child.SafeDIMockConfiguration,
			                safeDIBuilder: (@Sendable (LazilyInstantiated<Child>) -> Helper)?
			            ) {
			                self.child = child
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let child: Child.SafeDIMockConfiguration
			            let safeDIBuilder: (@Sendable (LazilyInstantiated<Child>) -> Helper)?
			        }
			    }
			}

			extension Worker {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            token: (@Sendable () -> Token)? = nil,
			            helper: Helper.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: (@Sendable (Token, Helper) -> Worker)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                token: token,
			                helper: helper,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var token: (@Sendable () -> Token)? { __safeDI_storage.token }
			        var helper: Helper.SafeDIMockConfiguration { __safeDI_storage.helper }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Token, Helper) -> Worker)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                token: (@Sendable () -> Token)?,
			                helper: Helper.SafeDIMockConfiguration,
			                safeDIBuilder: (@Sendable (Token, Helper) -> Worker)?
			            ) {
			                self.token = token
			                self.helper = helper
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let token: (@Sendable () -> Token)?
			            let helper: Helper.SafeDIMockConfiguration
			            let safeDIBuilder: (@Sendable (Token, Helper) -> Worker)?
			        }
			    }
			}
			#endif

			""",
			"Store+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Store {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            worker: Worker.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                worker: worker
			            )
			        }

			        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                worker: Worker.SafeDIMockConfiguration
			            ) {
			                self.worker = worker
			            }

			            let worker: Worker.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Store {
			        func __safeDI_helper(token: Token, safeDIOverrides: Helper.SafeDIMockConfiguration) -> Helper {
			            let child = LazilyInstantiated<Child> {
			                __safeDI_child(token: token, safeDIOverrides: safeDIOverrides.child)
			            }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(child) } else { Helper(child: child) }
			        }
			        func __safeDI_child(token: Token, safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
			            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, safeDIOverrides.name()) } else { Child(token: token, name: safeDIOverrides.name()) }
			        }
			        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
			            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
			            let helper: Helper = __safeDI_helper(token: token, safeDIOverrides: safeDIOverrides.helper)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, helper) } else { Worker(token: token, helper: helper) }
			        }
			        let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
			        return Store(worker: worker)
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesPublicActorMock_whenActorsArgumentHoldsInstantiator() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public actor Store: Instantiable {
				    public init(worker: Worker) {
				        self.worker = worker
				    }

				    @Instantiated let worker: Worker
				}
				""",
				"""
				@Instantiable
				public final class Worker: Instantiable {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Worker` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Worker_MockConfiguration: Sendable {
			    public init(
			        childBuilder: (@Sendable () -> Child)? = nil,
			        _ safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            childBuilder: childBuilder,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var childBuilder: (@Sendable () -> Child)? { __safeDI_storage.childBuilder }
			    /// Overrides how `Worker` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage: Sendable {
			        init(
			            childBuilder: (@Sendable () -> Child)?,
			            safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?
			        ) {
			            self.childBuilder = childBuilder
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let childBuilder: (@Sendable () -> Child)?
			        let safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?
			    }
			}

			extension Worker {
			    static func __safeDI_init(childBuilder: Instantiator<Child>, safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?) -> Worker {
			        if let safeDIBuilder { safeDIBuilder(childBuilder) } else { Worker(childBuilder: childBuilder) }
			    }
			}
			#endif

			""",
			"Store+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Store {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            worker: __safeDI_Worker_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                worker: worker
			            )
			        }

			        public var worker: __safeDI_Worker_MockConfiguration { __safeDI_storage.worker }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                worker: __safeDI_Worker_MockConfiguration
			            ) {
			                self.worker = worker
			            }

			            let worker: __safeDI_Worker_MockConfiguration
			        }
			    }

			    public static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Store {
			        Store.__safeDI_mock(safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Store {
			        let __safeDI_worker__worker_childBuilder_safeDIBuilder = safeDIOverrides.worker.childBuilder
			        let __safeDI_worker__safeDIBuilder = safeDIOverrides.worker.safeDIBuilder
			        func __safeDI_childBuilder() -> Child {
			            if let safeDIBuilder = __safeDI_worker__worker_childBuilder_safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        func __safeDI_worker() -> Worker {
			            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
			            return Worker.__safeDI_init(childBuilder: childBuilder, safeDIBuilder: __safeDI_worker__safeDIBuilder)
			        }
			        let worker: Worker = __safeDI_worker()
			        return Store(worker: worker)
			    }
			}

			extension Store {
			    public enum __safeDI_Store_mock_51799E6AA5E7B634 {}
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesPublicMock_whenActorInItsTreeHasArgumentHoldingInstantiator() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public final class Root: Instantiable {
				    public init(store: Store) {
				        self.store = store
				    }

				    @Instantiated let store: Store
				}
				""",
				"""
				@Instantiable
				public actor Store: Instantiable {
				    public init(worker: Worker) {
				        self.worker = worker
				    }

				    @Instantiated let worker: Worker
				}
				""",
				"""
				@Instantiable
				public final class Worker: Instantiable {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            store: __safeDI_Store_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                store: store
			            )
			        }

			        public var store: __safeDI_Store_MockConfiguration { __safeDI_storage.store }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                store: __safeDI_Store_MockConfiguration
			            ) {
			                self.store = store
			            }

			            let store: __safeDI_Store_MockConfiguration
			        }
			    }

			    public static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_worker(__safeDI_worker__safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?, __safeDI_worker__store_worker_childBuilder_safeDIBuilder: (@Sendable () -> Child)?) -> Worker {
			            let childBuilder = Instantiator<Child> {
			                __safeDI_childBuilder(__safeDI_worker__store_worker_childBuilder_safeDIBuilder: __safeDI_worker__store_worker_childBuilder_safeDIBuilder)
			            }
			            return Worker.__safeDI_init(childBuilder: childBuilder, safeDIBuilder: __safeDI_worker__safeDIBuilder)
			        }
			        func __safeDI_childBuilder(__safeDI_worker__store_worker_childBuilder_safeDIBuilder: (@Sendable () -> Child)?) -> Child {
			            if let safeDIBuilder = __safeDI_worker__store_worker_childBuilder_safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        func __safeDI_store(safeDIOverrides: __safeDI_Store_MockConfiguration) -> Store {
			            let __safeDI_worker__store_worker_childBuilder_safeDIBuilder = safeDIOverrides.worker.childBuilder
			            let __safeDI_worker__safeDIBuilder = safeDIOverrides.worker.safeDIBuilder
			            let worker: Worker = __safeDI_worker(__safeDI_worker__safeDIBuilder: __safeDI_worker__safeDIBuilder, __safeDI_worker__store_worker_childBuilder_safeDIBuilder: __safeDI_worker__store_worker_childBuilder_safeDIBuilder)
			            return Store.__safeDI_init(worker: worker, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        return Root(store: store)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Worker` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Worker_MockConfiguration: Sendable {
			    public init(
			        childBuilder: (@Sendable () -> Child)? = nil,
			        _ safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            childBuilder: childBuilder,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var childBuilder: (@Sendable () -> Child)? { __safeDI_storage.childBuilder }
			    /// Overrides how `Worker` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage: Sendable {
			        init(
			            childBuilder: (@Sendable () -> Child)?,
			            safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?
			        ) {
			            self.childBuilder = childBuilder
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let childBuilder: (@Sendable () -> Child)?
			        let safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?
			    }
			}

			extension Worker {
			    static func __safeDI_init(childBuilder: Instantiator<Child>, safeDIBuilder: (@Sendable (Instantiator<Child>) -> Worker)?) -> Worker {
			        if let safeDIBuilder { safeDIBuilder(childBuilder) } else { Worker(childBuilder: childBuilder) }
			    }
			}

			/// Configuration for how `Store` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Store_MockConfiguration {
			    public init(
			        worker: __safeDI_Worker_MockConfiguration = .init(),
			        _ safeDIBuilder: ((sending Worker) -> Store)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            worker: worker,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var worker: __safeDI_Worker_MockConfiguration { __safeDI_storage.worker }
			    /// Overrides how `Store` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((sending Worker) -> Store)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            worker: __safeDI_Worker_MockConfiguration,
			            safeDIBuilder: ((sending Worker) -> Store)?
			        ) {
			            self.worker = worker
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let worker: __safeDI_Worker_MockConfiguration
			        let safeDIBuilder: ((sending Worker) -> Store)?
			    }
			}

			extension Store {
			    static func __safeDI_init(worker: sending Worker, safeDIBuilder: ((sending Worker) -> Store)?) -> Store {
			        if let safeDIBuilder { safeDIBuilder(worker) } else { Store(worker: worker) }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsOverridesOfEnteredPlaces_whenActorsArgumentIsBuiltOnCycle() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    public init(store: Store) {
				        self.store = store
				    }

				    @Instantiated let store: Store
				}
				""",
				"""
				@Instantiable
				public actor Store: Instantiable {
				    public init(layer0: Layer0) {
				        self.layer0 = layer0
				    }

				    @Instantiated let layer0: Layer0
				}
				""",
				"""
				@Instantiable
				public final class Layer0: Instantiable {
				    public init(layer1: Layer1, count: Int = 0) {
				        self.layer1 = layer1
				        self.count = count
				    }

				    @Instantiated let layer1: Layer1
				    let count: Int
				}
				""",
				"""
				@Instantiable
				public final class Layer1: Instantiable {
				    public init(layer0Builder: Instantiator<Layer0>) {
				        self.layer0Builder = layer0Builder
				    }

				    @Instantiated let layer0Builder: Instantiator<Layer0>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Layer1` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Layer1_MockConfiguration: Sendable {
			    public init(
			        _ safeDIBuilder: (@Sendable (Instantiator<Layer0>) -> Layer1)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// Overrides how `Layer1` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: (@Sendable (Instantiator<Layer0>) -> Layer1)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage: Sendable {
			        init(
			            safeDIBuilder: (@Sendable (Instantiator<Layer0>) -> Layer1)?
			        ) {
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let safeDIBuilder: (@Sendable (Instantiator<Layer0>) -> Layer1)?
			    }
			}

			extension Layer1 {
			    static func __safeDI_init(layer0Builder: Instantiator<Layer0>, safeDIBuilder: (@Sendable (Instantiator<Layer0>) -> Layer1)?) -> Layer1 {
			        if let safeDIBuilder { safeDIBuilder(layer0Builder) } else { Layer1(layer0Builder: layer0Builder) }
			    }
			}

			/// Configuration for how `Layer0` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Layer0_MockConfiguration: Sendable {
			    public init(
			        layer1: __safeDI_Layer1_MockConfiguration = .init(),
			        count: @autoclosure @escaping @Sendable () -> Int? = nil,
			        _ safeDIBuilder: (@Sendable (Layer1, Int) -> Layer0)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            layer1: layer1,
			            count: count,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var layer1: __safeDI_Layer1_MockConfiguration { __safeDI_storage.layer1 }
			    /// `nil` keeps the default of `Layer0`’s `count`.
			    public var count: @Sendable () -> Int? { __safeDI_storage.count }
			    /// Overrides how `Layer0` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: (@Sendable (Layer1, Int) -> Layer0)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage: Sendable {
			        init(
			            layer1: __safeDI_Layer1_MockConfiguration,
			            count: @escaping @Sendable () -> Int?,
			            safeDIBuilder: (@Sendable (Layer1, Int) -> Layer0)?
			        ) {
			            self.layer1 = layer1
			            self.count = count
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let layer1: __safeDI_Layer1_MockConfiguration
			        let count: @Sendable () -> Int?
			        let safeDIBuilder: (@Sendable (Layer1, Int) -> Layer0)?
			    }
			}

			extension Layer0 {
			    static func __safeDI_init(layer1: Layer1, count: Int?, safeDIBuilder: (@Sendable (Layer1, Int) -> Layer0)?) -> Layer0 {
			        let count = count ?? (0)
			        return if let safeDIBuilder { safeDIBuilder(layer1, count) } else { Layer0(layer1: layer1, count: count) }
			    }
			}

			/// Configuration for how `Store` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Store_MockConfiguration {
			    public init(
			        layer0: __safeDI_Layer0_MockConfiguration = .init(),
			        _ safeDIBuilder: ((sending Layer0) -> Store)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            layer0: layer0,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var layer0: __safeDI_Layer0_MockConfiguration { __safeDI_storage.layer0 }
			    /// Overrides how `Store` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((sending Layer0) -> Store)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            layer0: __safeDI_Layer0_MockConfiguration,
			            safeDIBuilder: ((sending Layer0) -> Store)?
			        ) {
			            self.layer0 = layer0
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let layer0: __safeDI_Layer0_MockConfiguration
			        let safeDIBuilder: ((sending Layer0) -> Store)?
			    }
			}

			extension Store {
			    static func __safeDI_init(layer0: sending Layer0, safeDIBuilder: ((sending Layer0) -> Store)?) -> Store {
			        if let safeDIBuilder { safeDIBuilder(layer0) } else { Store(layer0: layer0) }
			    }
			}
			#endif

			""",
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            store: __safeDI_Store_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                store: store
			            )
			        }

			        public var store: __safeDI_Store_MockConfiguration { __safeDI_storage.store }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                store: __safeDI_Store_MockConfiguration
			            ) {
			                self.store = store
			            }

			            let store: __safeDI_Store_MockConfiguration
			        }
			    }

			    public static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        Screen.__safeDI_mock(safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
			            let configuration: Configuration
			        }
			        nonisolated final class __safeDI_Place: Sendable {
			            let slot: Int?
			            let isNearestOfType: Bool
			            let configured: any Sendable
			            let above: __safeDI_Place?
			            let jump: __safeDI_Place?
			            let nearestOfTypeAbove: __safeDI_Place?
			            let configuredType: ObjectIdentifier
			            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
			            let depth: Int
			            let isLeftOut: Bool
			            let entered0: UInt64
			            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
			                self.slot = slot
			                self.isNearestOfType = isNearestOfType
			                self.configured = configured
			                self.above = above
			                self.isLeftOut = isLeftOut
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
			        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
			            let configuration: Configuration
			            var top: __safeDI_Place?
			            var isLeftOut = false
			            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
			            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
			                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
			                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
			                if let candidate = place, candidate.configuredType != type {
			                    place = candidate.nearestOfEachTypeAbove[type]
			                }
			                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
			                return found.configuration
			            }
			            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
			                if var place = top, place.has(slot) {
			                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
			                        place = next
			                    }
			                    if let found = place.configured as? __safeDI_Configured<Handed> {
			                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
			                    }
			                }
			                if nearestOfType, let nearest = nearest(Handed.self) {
			                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
			                }
			                let configuration = handed()
			                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
			            }
			            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
			                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
			            }
			        }
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_layer0(__safeDI_entered: __safeDI_Entered<__safeDI_Layer0_MockConfiguration>) -> Layer0 {
			            let layer1: Layer1 = __safeDI_layer1(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.layer1))
			            return Layer0.__safeDI_init(layer1: layer1, count: __safeDI_entered.configuration.count(), safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_layer1(__safeDI_entered: __safeDI_Entered<__safeDI_Layer1_MockConfiguration>) -> Layer1 {
			            let layer0Builder = Instantiator<Layer0> { __safeDI_layer0Builder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, __safeDI_Layer0_MockConfiguration(), nearestOfType: true)) }
			            return Layer1.__safeDI_init(layer0Builder: layer0Builder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_layer0Builder(__safeDI_entered: __safeDI_Entered<__safeDI_Layer0_MockConfiguration>) -> Layer0 {
			            let layer1: Layer1 = __safeDI_layer1(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? __safeDI_Layer1_MockConfiguration() : __safeDI_entered.configuration.layer1))
			            return Layer0.__safeDI_init(layer1: layer1, count: __safeDI_entered.configuration.count(), safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_store(safeDIOverrides: __safeDI_Store_MockConfiguration) -> Store {
			            let layer0: Layer0 = __safeDI_layer0(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.layer0))
			            return Store.__safeDI_init(layer0: layer0, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        return Screen(store: store)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_mock_51799E6AA5E7B634 {}
			}
			#endif
			""",
		])
	}

	@Test
	mutating func mock_compilesPublicMocks_whenActorsArgumentHasDefaultValuedParameterAndPublicMockCallsActor() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol Helping {}

				@Instantiable(generateMock: .public)
				public final class Client: Instantiable, Helping {
				    public init(timeout: Int = 30) {}
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public actor Store: Instantiable {
				    public init(client: Client) {
				        self.client = client
				    }

				    @Instantiated let client: Client
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    public init(store: Store, client: Client) {
				        self.store = store
				        self.client = client
				    }

				    @Instantiated let store: Store
				    @Instantiated let client: Client
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Client+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Client {
			    public static func mock(
			        timeout: Int? = nil
			    ) -> Client {
			        Client.__safeDI_mock(timeout: timeout)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        timeout: Int? = nil
			    ) -> Client {
			        let timeout = timeout ?? (30)
			        return Client(timeout: timeout)
			    }
			}

			extension Client {
			    public enum __safeDI_Client_mock_641EE6583CCA40BE {}
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Client` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Client_MockConfiguration: Sendable {
			    public init(
			        timeout: @autoclosure @escaping @Sendable () -> Int? = nil,
			        _ safeDIBuilder: (@Sendable (Int) -> Client)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            timeout: timeout,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    /// `nil` keeps the default of `Client`’s `timeout`.
			    public var timeout: @Sendable () -> Int? { __safeDI_storage.timeout }
			    /// Overrides how `Client` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: (@Sendable (Int) -> Client)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage: Sendable {
			        init(
			            timeout: @escaping @Sendable () -> Int?,
			            safeDIBuilder: (@Sendable (Int) -> Client)?
			        ) {
			            self.timeout = timeout
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let timeout: @Sendable () -> Int?
			        let safeDIBuilder: (@Sendable (Int) -> Client)?
			    }
			}

			extension Client {
			    static func __safeDI_init(timeout: Int?, safeDIBuilder: (@Sendable (Int) -> Client)?) -> Client {
			        let timeout = timeout ?? (30)
			        return if let safeDIBuilder { safeDIBuilder(timeout) } else { Client(timeout: timeout) }
			    }
			}

			/// Configuration for how `Store` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Store_MockConfiguration {
			    public init(
			        client: __safeDI_Client_MockConfiguration = .init(),
			        _ safeDIBuilder: ((sending Client) -> Store)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            client: client,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var client: __safeDI_Client_MockConfiguration { __safeDI_storage.client }
			    /// Overrides how `Store` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((sending Client) -> Store)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            client: __safeDI_Client_MockConfiguration,
			            safeDIBuilder: ((sending Client) -> Store)?
			        ) {
			            self.client = client
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let client: __safeDI_Client_MockConfiguration
			        let safeDIBuilder: ((sending Client) -> Store)?
			    }
			}

			extension Store {
			    static func __safeDI_init(client: sending Client, safeDIBuilder: ((sending Client) -> Store)?) -> Store {
			        if let safeDIBuilder { safeDIBuilder(client) } else { Store(client: client) }
			    }
			}
			#endif

			""",
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            store: __safeDI_Store_MockConfiguration = .init(),
			            client: __safeDI_Client_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                store: store,
			                client: client
			            )
			        }

			        public var store: __safeDI_Store_MockConfiguration { __safeDI_storage.store }
			        public var client: __safeDI_Client_MockConfiguration { __safeDI_storage.client }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                store: __safeDI_Store_MockConfiguration,
			                client: __safeDI_Client_MockConfiguration
			            ) {
			                self.store = store
			                self.client = client
			            }

			            let store: __safeDI_Store_MockConfiguration
			            let client: __safeDI_Client_MockConfiguration
			        }
			    }

			    public static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        Screen.__safeDI_mock(safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_client(__safeDI_client__client_timeout: @escaping @Sendable () -> Int?, __safeDI_client__safeDIBuilder: (@Sendable (Int) -> Client)?) -> Client {
			            return Client.__safeDI_init(timeout: __safeDI_client__client_timeout(), safeDIBuilder: __safeDI_client__safeDIBuilder)
			        }
			        func __safeDI_store(safeDIOverrides: __safeDI_Store_MockConfiguration) -> Store {
			            let __safeDI_client__safeDIBuilder = safeDIOverrides.client.safeDIBuilder
			            let __safeDI_client__client_timeout = safeDIOverrides.client.timeout
			            let client: Client = __safeDI_client(__safeDI_client__client_timeout: __safeDI_client__client_timeout, __safeDI_client__safeDIBuilder: __safeDI_client__safeDIBuilder)
			            return Store.__safeDI_init(client: client, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        let __safeDI_client__safeDIBuilder = safeDIOverrides.client.safeDIBuilder
			        let __safeDI_client__client_timeout = safeDIOverrides.client.timeout
			        let client: Client = __safeDI_client(__safeDI_client__client_timeout: __safeDI_client__client_timeout, __safeDI_client__safeDIBuilder: __safeDI_client__safeDIBuilder)
			        return Screen(store: store, client: client)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_mock_51799E6AA5E7B634 {}
			}
			#endif
			""",
			"Store+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Store {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            client: __safeDI_Client_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                client: client
			            )
			        }

			        public var client: __safeDI_Client_MockConfiguration { __safeDI_storage.client }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                client: __safeDI_Client_MockConfiguration
			            ) {
			                self.client = client
			            }

			            let client: __safeDI_Client_MockConfiguration
			        }
			    }

			    public static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Store {
			        Store.__safeDI_mock(safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Store {
			        let __safeDI_client__safeDIBuilder = safeDIOverrides.client.safeDIBuilder
			        let __safeDI_client__client_timeout = safeDIOverrides.client.timeout
			        func __safeDI_client() -> Client {
			            return Client.__safeDI_init(timeout: __safeDI_client__client_timeout(), safeDIBuilder: __safeDI_client__safeDIBuilder)
			        }
			        let client: Client = __safeDI_client()
			        return Store(client: client)
			    }
			}

			extension Store {
			    public enum __safeDI_Store_mock_51799E6AA5E7B634 {}
			}
			#endif
			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
