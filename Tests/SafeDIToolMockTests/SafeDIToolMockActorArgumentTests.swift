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
			        func __safeDI_childBuilder(safeDIBuilder: (() -> Child)?) -> Child {
			            if let safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
			            let childBuilder = Instantiator<Child> {
			                __safeDI_childBuilder(safeDIBuilder: safeDIOverrides.childBuilder)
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
			        func __safeDI_childBuilder(safeDIBuilder: (() -> Child)?) -> Child {
			            if let safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = Instantiator<Child> {
			            __safeDI_childBuilder(safeDIBuilder: safeDIOverrides.childBuilder)
			        }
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
			        let worker: Worker = Worker.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.worker)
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
			        func __safeDI_childBuilder(safeDIBuilder: (() -> Child)?) -> Child {
			            if let safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = Instantiator<Child> {
			            __safeDI_childBuilder(safeDIBuilder: safeDIOverrides.childBuilder)
			        }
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
			        func __safeDI_childBuilder(safeDIBuilder: (() -> Child)?) -> Child {
			            if let safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = Instantiator<Child> {
			            __safeDI_childBuilder(safeDIBuilder: safeDIOverrides.childBuilder)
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
			        let worker: Worker = Worker.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.worker)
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
			        func __safeDI_childBuilder(safeDIBuilder: (() -> Child)?) -> Child {
			            if let safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = Instantiator<Child> {
			            __safeDI_childBuilder(safeDIBuilder: safeDIOverrides.childBuilder)
			        }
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
			        func __safeDI_childBuilder(safeDIBuilder: (() -> Child)?) -> Child {
			            if let safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = Instantiator<Child> {
			            __safeDI_childBuilder(safeDIBuilder: safeDIOverrides.childBuilder)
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
			        func __safeDI_childBuilder(safeDIBuilder: (() -> Child)?) -> Child {
			            if let safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        func __safeDI_worker(safeDIOverrides: __safeDI_Worker_MockConfiguration) -> Worker {
			            let childBuilder = Instantiator<Child> {
			                __safeDI_childBuilder(safeDIBuilder: safeDIOverrides.childBuilder)
			            }
			            return Worker.__safeDI_init(childBuilder: childBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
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
			        func __safeDI_worker(safeDIOverrides: __safeDI_Worker_MockConfiguration) -> Worker {
			            let childBuilder = Instantiator<Child> {
			                __safeDI_childBuilder(safeDIBuilder: safeDIOverrides.childBuilder)
			            }
			            return Worker.__safeDI_init(childBuilder: childBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        func __safeDI_childBuilder(safeDIBuilder: (() -> Child)?) -> Child {
			            if let safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        func __safeDI_store(safeDIOverrides: __safeDI_Store_MockConfiguration) -> Store {
			            let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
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
			        func __safeDI_client(safeDIOverrides: __safeDI_Client_MockConfiguration) -> Client {
			            Client.__safeDI_init(timeout: safeDIOverrides.timeout(), safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        func __safeDI_store(safeDIOverrides: __safeDI_Store_MockConfiguration) -> Store {
			            let client: Client = __safeDI_client(safeDIOverrides: safeDIOverrides.client)
			            return Store.__safeDI_init(client: client, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        let client: Client = __safeDI_client(safeDIOverrides: safeDIOverrides.client)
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
			        func __safeDI_client(safeDIOverrides: __safeDI_Client_MockConfiguration) -> Client {
			            Client.__safeDI_init(timeout: safeDIOverrides.timeout(), safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let client: Client = __safeDI_client(safeDIOverrides: safeDIOverrides.client)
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesOverrideThatCapturesNonSendableValue_whenActorsHandWrittenMockIsAlsoCalledBeneathOtherMocks() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true, customMockName: "preview")
				public actor Session: Instantiable {
				    public init(client: Client) {
				        self.client = client
				    }

				    public static func preview(client: Client) -> Session {
				        Session(client: client)
				    }

				    @Instantiated let client: Client
				}
				""",
				"""
				@Instantiable
				public final class Client: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Store: Instantiable {
				    public init(session: Session) {
				        self.session = session
				    }

				    @Instantiated let session: Session
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(store: Store) {
				        self.store = store
				    }

				    @Instantiated let store: Store
				}
				""",
				"""
				final class ClientRecorder {
				    var clients = [Client]()
				}

				#if DEBUG
				func sessionBuiltByOverride(recorder: ClientRecorder) -> Session {
				    Session.mock(safeDIOverrides: .init(client: {
				        let client = Client()
				        recorder.clients.append(client)
				        return client
				    }))
				}
				#endif
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": generatedFileHeader,
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            store: Store.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                store: store
			            )
			        }

			        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                store: Store.SafeDIMockConfiguration
			            ) {
			                self.store = store
			            }

			            let store: Store.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
			            let session: Session = Session.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.session)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session) } else { Store(session: session) }
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        return Screen(store: store)
			    }
			}
			#endif
			""",
			"Session+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Session {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            client: (() -> Client)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                client: client
			            )
			        }

			        var client: (() -> Client)? { __safeDI_storage.client }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                client: (() -> Client)?
			            ) {
			                self.client = client
			            }

			            let client: (() -> Client)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Session {
			        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
			        return Session.preview(client: client)
			    }
			}
			#endif

			#if DEBUG
			extension Session {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            client: (() -> Client)? = nil,
			            _ safeDIBuilder: ((Client) -> Session)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                client: client,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var client: (() -> Client)? { __safeDI_storage.client }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Client) -> Session)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                client: (() -> Client)?,
			                safeDIBuilder: ((Client) -> Session)?
			            ) {
			                self.client = client
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let client: (() -> Client)?
			            let safeDIBuilder: ((Client) -> Session)?
			        }
			    }
			}
			#endif

			#if DEBUG
			extension Session {
			    static func __safeDI_mockBuilder(safeDIOverrides: Session.SafeDIMockConfiguration) -> Session {
			        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(client) } else { Session.preview(client: client) }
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
			            session: Session.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                session: session
			            )
			        }

			        var session: Session.SafeDIMockConfiguration { __safeDI_storage.session }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                session: Session.SafeDIMockConfiguration
			            ) {
			                self.session = session
			            }

			            let session: Session.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Store {
			        let session: Session = Session.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.session)
			        return Store(session: session)
			    }
			}
			#endif

			#if DEBUG
			extension Store {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            session: Session.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Session) -> Store)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                session: session,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var session: Session.SafeDIMockConfiguration { __safeDI_storage.session }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Session) -> Store)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                session: Session.SafeDIMockConfiguration,
			                safeDIBuilder: ((Session) -> Store)?
			            ) {
			                self.session = session
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let session: Session.SafeDIMockConfiguration
			            let safeDIBuilder: ((Session) -> Store)?
			        }
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesOverrideThatCapturesNonSendableValue_whenActorsMockIsCalledByAMocksChildThatIsAlsoBuiltFurtherBeneath() async throws {
		// `Home` builds `Session` itself and in its child `Store`, which `Screen` builds one level further down. The mocks don’t
		// share `Store`’s function, since `Badge` reads a `Theme` that only `Page` has, but they share `Session`’s.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: [
				"Badge.swift": """
				@Instantiable
				public final class Badge: Instantiable {
				    public init(theme: Theme?) { self.theme = theme }
				    @Received(onlyIfAvailable: true) let theme: Theme?
				}
				""",
				"Client.swift": """
				@Instantiable
				public final class Client: Instantiable, Sendable { public init() {} }
				""",
				"Footer.swift": """
				@Instantiable
				public final class Footer: Instantiable {
				    public init(theme: Theme) { self.theme = theme }
				    @Received let theme: Theme
				}
				""",
				"Home.swift": """
				@Instantiable(generateMock: true)
				public final class Home: Instantiable {
				    public init(session: Session, store: Store) { self.session = session; self.store = store }
				    @Instantiated let session: Session
				    @Instantiated let store: Store
				}
				""",
				"Page.swift": """
				@Instantiable(generateMock: true)
				public final class Page: Instantiable {
				    public init(theme: Theme, footer: Footer) { self.theme = theme; self.footer = footer }
				    @Instantiated let theme: Theme
				    @Instantiated let footer: Footer
				}
				""",
				"Panel.swift": """
				@Instantiable
				public final class Panel: Instantiable {
				    public init(store: Store) { self.store = store }
				    @Instantiated let store: Store
				}
				""",
				"Screen.swift": """
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(panel: Panel) { self.panel = panel }
				    @Instantiated let panel: Panel
				}
				""",
				"Session.swift": """
				@Instantiable(generateMock: true, customMockName: "preview")
				public actor Session: Instantiable {
				    public init(client: Client) { self.client = client }
				    public static func preview(client: Client) -> Session { Session(client: client) }
				    @Instantiated let client: Client
				}
				""",
				"Store.swift": """
				@Instantiable
				public final class Store: Instantiable {
				    public init(session: Session, badge: Badge) { self.session = session; self.badge = badge }
				    @Instantiated let session: Session
				    @Instantiated let badge: Badge
				}
				""",
				"Theme.swift": """
				@Instantiable
				public final class Theme: Instantiable, Sendable { public init() {} }
				""",
				"ClientRecorder.swift": """
				final class ClientRecorder { var clients = [Client]() }
				#if DEBUG
				func sessionBuiltByOverride(recorder: ClientRecorder) -> Session {
				    Session.mock(safeDIOverrides: .init(client: {
				        let client = Client()
				        recorder.clients.append(client)
				        return client
				    }))
				}
				#endif
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Session+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Session {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            client: (() -> Client)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                client: client
		            )
		        }

		        var client: (() -> Client)? { __safeDI_storage.client }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                client: (() -> Client)?
		            ) {
		                self.client = client
		            }

		            let client: (() -> Client)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Session {
		        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
		        return Session.preview(client: client)
		    }
		}
		#endif

		#if DEBUG
		extension Session {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            client: (() -> Client)? = nil,
		            _ safeDIBuilder: ((Client) -> Session)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                client: client,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var client: (() -> Client)? { __safeDI_storage.client }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Client) -> Session)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                client: (() -> Client)?,
		                safeDIBuilder: ((Client) -> Session)?
		            ) {
		                self.client = client
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let client: (() -> Client)?
		            let safeDIBuilder: ((Client) -> Session)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Session {
		    static func __safeDI_mockBuilder(safeDIOverrides: Session.SafeDIMockConfiguration) -> Session {
		        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(client) } else { Session.preview(client: client) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Session+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableOverrides_whenOnlyMockThatBuildsActorWithHandWrittenMockInAChildAlsoBuildsItItself() async throws {
		// `Screen` builds `Session` itself, so no other mock’s function calls the hand-written mock, however deep `Store` builds it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: [
				"Badge.swift": """
				@Instantiable
				public final class Badge: Instantiable {
				    public init(theme: Theme?) { self.theme = theme }
				    @Received(onlyIfAvailable: true) let theme: Theme?
				}
				""",
				"Client.swift": """
				@Instantiable
				public final class Client: Instantiable, Sendable { public init() {} }
				""",
				"Footer.swift": """
				@Instantiable
				public final class Footer: Instantiable {
				    public init(theme: Theme) { self.theme = theme }
				    @Received let theme: Theme
				}
				""",
				"Page.swift": """
				@Instantiable(generateMock: true)
				public final class Page: Instantiable {
				    public init(theme: Theme, footer: Footer) { self.theme = theme; self.footer = footer }
				    @Instantiated let theme: Theme
				    @Instantiated let footer: Footer
				}
				""",
				"Panel.swift": """
				@Instantiable
				public final class Panel: Instantiable {
				    public init(store: Store) { self.store = store }
				    @Instantiated let store: Store
				}
				""",
				"Screen.swift": """
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(panel: Panel, store: Store, session: Session) {
				        self.panel = panel
				        self.store = store
				        self.session = session
				    }

				    @Instantiated let panel: Panel
				    @Instantiated let store: Store
				    @Instantiated let session: Session
				}
				""",
				"Session.swift": """
				@Instantiable(generateMock: true, customMockName: "preview")
				public actor Session: Instantiable {
				    public init(client: Client) { self.client = client }
				    public static func preview(client: Client) -> Session { Session(client: client) }
				    @Instantiated let client: Client
				}
				""",
				"Store.swift": """
				@Instantiable
				public final class Store: Instantiable {
				    public init(session: Session, badge: Badge) { self.session = session; self.badge = badge }
				    @Instantiated let session: Session
				    @Instantiated let badge: Badge
				}
				""",
				"Theme.swift": """
				@Instantiable
				public final class Theme: Instantiable, Sendable { public init() {} }
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Session+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Session {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            client: (@Sendable () -> Client)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                client: client
		            )
		        }

		        var client: (@Sendable () -> Client)? { __safeDI_storage.client }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                client: (@Sendable () -> Client)?
		            ) {
		                self.client = client
		            }

		            let client: (@Sendable () -> Client)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Session {
		        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
		        return Session.preview(client: client)
		    }
		}
		#endif

		#if DEBUG
		extension Session {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            client: (() -> Client)? = nil,
		            _ safeDIBuilder: ((Client) -> Session)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                client: client,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var client: (() -> Client)? { __safeDI_storage.client }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Client) -> Session)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                client: (() -> Client)?,
		                safeDIBuilder: ((Client) -> Session)?
		            ) {
		                self.client = client
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let client: (() -> Client)?
		            let safeDIBuilder: ((Client) -> Session)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Session {
		    static func __safeDI_mockBuilder(safeDIOverrides: Session.SafeDIMockConfiguration) -> Session {
		        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(client) } else { Session.preview(client: client) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Session+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableOverrides_whenActorWithHandWrittenMockIsBuiltAsTwoPropertiesBeneathOtherMocks() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true, customMockName: "preview")
				public actor Session: Instantiable {
				    public init(client: Client) {
				        self.client = client
				    }

				    public static func preview(client: Client) -> Session {
				        Session(client: client)
				    }

				    @Instantiated let client: Client
				}
				""",
				"""
				@Instantiable
				public final class Client: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Store: Instantiable {
				    public init(session: Session) {
				        self.session = session
				    }

				    @Instantiated let session: Session
				}
				""",
				"""
				@Instantiable
				public final class Reader: Instantiable {
				    public init(currentSession: Session) {
				        self.currentSession = currentSession
				    }

				    @Instantiated let currentSession: Session
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(store: Store, reader: Reader) {
				        self.store = store
				        self.reader = reader
				    }

				    @Instantiated let store: Store
				    @Instantiated let reader: Reader
				}
				""",
				"""
				#if DEBUG
				func overridesHandedToAnotherTask(_ overrides: Session.SafeDIOverrides) async -> Session {
				    await Task.detached { Session.mock(safeDIOverrides: overrides) }.value
				}
				#endif
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            store: Store.SafeDIMockConfiguration = .init(),
			            reader: Reader.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                store: store,
			                reader: reader
			            )
			        }

			        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }
			        var reader: Reader.SafeDIMockConfiguration { __safeDI_storage.reader }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                store: Store.SafeDIMockConfiguration,
			                reader: Reader.SafeDIMockConfiguration
			            ) {
			                self.store = store
			                self.reader = reader
			            }

			            let store: Store.SafeDIMockConfiguration
			            let reader: Reader.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
			            let session: Session = Session.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.session)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session) } else { Store(session: session) }
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        func __safeDI_reader(safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
			            let currentSession: Session = Session.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.currentSession)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(currentSession) } else { Reader(currentSession: currentSession) }
			        }
			        let reader: Reader = __safeDI_reader(safeDIOverrides: safeDIOverrides.reader)
			        return Screen(store: store, reader: reader)
			    }
			}
			#endif
			""",
			"Session+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Session {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            client: (@Sendable () -> Client)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                client: client
			            )
			        }

			        var client: (@Sendable () -> Client)? { __safeDI_storage.client }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                client: (@Sendable () -> Client)?
			            ) {
			                self.client = client
			            }

			            let client: (@Sendable () -> Client)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Session {
			        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
			        return Session.preview(client: client)
			    }
			}
			#endif

			#if DEBUG
			extension Session {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            client: (() -> Client)? = nil,
			            _ safeDIBuilder: ((Client) -> Session)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                client: client,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var client: (() -> Client)? { __safeDI_storage.client }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Client) -> Session)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                client: (() -> Client)?,
			                safeDIBuilder: ((Client) -> Session)?
			            ) {
			                self.client = client
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let client: (() -> Client)?
			            let safeDIBuilder: ((Client) -> Session)?
			        }
			    }
			}
			#endif

			#if DEBUG
			extension Session {
			    static func __safeDI_mockBuilder(safeDIOverrides: Session.SafeDIMockConfiguration) -> Session {
			        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(client) } else { Session.preview(client: client) }
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			extension Store {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            session: Session.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Session) -> Store)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                session: session,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var session: Session.SafeDIMockConfiguration { __safeDI_storage.session }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Session) -> Store)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                session: Session.SafeDIMockConfiguration,
			                safeDIBuilder: ((Session) -> Store)?
			            ) {
			                self.session = session
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let session: Session.SafeDIMockConfiguration
			            let safeDIBuilder: ((Session) -> Store)?
			        }
			    }
			}

			extension Reader {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            currentSession: Session.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Session) -> Reader)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                currentSession: currentSession,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var currentSession: Session.SafeDIMockConfiguration { __safeDI_storage.currentSession }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Session) -> Reader)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                currentSession: Session.SafeDIMockConfiguration,
			                safeDIBuilder: ((Session) -> Reader)?
			            ) {
			                self.currentSession = currentSession
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let currentSession: Session.SafeDIMockConfiguration
			            let safeDIBuilder: ((Session) -> Reader)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableOverrides_whenActorWithHandWrittenMockIsAlsoBuiltForAnotherActorsInitializer() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true, customMockName: "preview")
				public actor Session: Instantiable {
				    public init(client: Client) {
				        self.client = client
				    }

				    public static func preview(client: Client) -> Session {
				        Session(client: client)
				    }

				    @Instantiated let client: Client
				}
				""",
				"""
				@Instantiable
				public final class Client: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Store: Instantiable {
				    public init(session: Session) {
				        self.session = session
				    }

				    @Instantiated let session: Session
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(store: Store) {
				        self.store = store
				    }

				    @Instantiated let store: Store
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public actor Archive: Instantiable {
				    public init(store: Store) {
				        self.store = store
				    }

				    @Instantiated let store: Store
				}
				""",
				"""
				#if DEBUG
				func overridesHandedToAnotherTask(_ overrides: Session.SafeDIOverrides) async -> Session {
				    await Task.detached { Session.mock(safeDIOverrides: overrides) }.value
				}
				#endif
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Archive+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Archive {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            store: Store.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                store: store
			            )
			        }

			        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                store: Store.SafeDIMockConfiguration
			            ) {
			                self.store = store
			            }

			            let store: Store.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Archive {
			        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
			            let session: Session = Session.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.session)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session) } else { Store(session: session) }
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        return Archive(store: store)
			    }
			}
			#endif
			""",
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            store: Store.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                store: store
			            )
			        }

			        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                store: Store.SafeDIMockConfiguration
			            ) {
			                self.store = store
			            }

			            let store: Store.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
			            let session: Session = Session.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.session)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session) } else { Store(session: session) }
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        return Screen(store: store)
			    }
			}
			#endif
			""",
			"Session+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Session {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            client: (@Sendable () -> Client)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                client: client
			            )
			        }

			        var client: (@Sendable () -> Client)? { __safeDI_storage.client }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                client: (@Sendable () -> Client)?
			            ) {
			                self.client = client
			            }

			            let client: (@Sendable () -> Client)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Session {
			        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
			        return Session.preview(client: client)
			    }
			}
			#endif

			#if DEBUG
			extension Session {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            client: (@Sendable () -> Client)? = nil,
			            _ safeDIBuilder: (@Sendable (Client) -> Session)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                client: client,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var client: (@Sendable () -> Client)? { __safeDI_storage.client }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Client) -> Session)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                client: (@Sendable () -> Client)?,
			                safeDIBuilder: (@Sendable (Client) -> Session)?
			            ) {
			                self.client = client
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let client: (@Sendable () -> Client)?
			            let safeDIBuilder: (@Sendable (Client) -> Session)?
			        }
			    }
			}
			#endif

			#if DEBUG
			extension Session {
			    static func __safeDI_mockBuilder(safeDIOverrides: Session.SafeDIMockConfiguration) -> Session {
			        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(client) } else { Session.preview(client: client) }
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
			            session: Session.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                session: session
			            )
			        }

			        var session: Session.SafeDIMockConfiguration { __safeDI_storage.session }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                session: Session.SafeDIMockConfiguration
			            ) {
			                self.session = session
			            }

			            let session: Session.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Store {
			        let session: Session = Session.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.session)
			        return Store(session: session)
			    }
			}
			#endif

			#if DEBUG
			extension Store {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            session: Session.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: (@Sendable (Session) -> Store)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                session: session,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var session: Session.SafeDIMockConfiguration { __safeDI_storage.session }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Session) -> Store)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                session: Session.SafeDIMockConfiguration,
			                safeDIBuilder: (@Sendable (Session) -> Store)?
			            ) {
			                self.session = session
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let session: Session.SafeDIMockConfiguration
			            let safeDIBuilder: (@Sendable (Session) -> Store)?
			        }
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableOverrides_whenActorsHandWrittenMockHasDefaultValuedParameter() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true, customMockName: "preview")
				public actor Session: Instantiable {
				    public init(client: Client) {
				        self.client = client
				    }

				    public static func preview(client: Client, retries: Int = 1) -> Session {
				        Session(client: client)
				    }

				    @Instantiated let client: Client
				}
				""",
				"""
				@Instantiable
				public final class Client: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Store: Instantiable {
				    public init(session: Session) {
				        self.session = session
				    }

				    @Instantiated let session: Session
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(store: Store) {
				        self.store = store
				    }

				    @Instantiated let store: Store
				}
				""",
				"""
				#if DEBUG
				func overridesHandedToAnotherTask(_ overrides: Session.SafeDIOverrides) async -> Session {
				    await Task.detached { Session.mock(safeDIOverrides: overrides) }.value
				}
				#endif
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            store: Store.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                store: store
			            )
			        }

			        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                store: Store.SafeDIMockConfiguration
			            ) {
			                self.store = store
			            }

			            let store: Store.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
			            let session: Session = Session.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.session)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session) } else { Store(session: session) }
			        }
			        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
			        return Screen(store: store)
			    }
			}
			#endif
			""",
			"Session+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Session {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            client: (@Sendable () -> Client)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                client: client
			            )
			        }

			        var client: (@Sendable () -> Client)? { __safeDI_storage.client }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                client: (@Sendable () -> Client)?
			            ) {
			                self.client = client
			            }

			            let client: (@Sendable () -> Client)?
			        }
			    }

			    static func mock(
			        retries: Int = 1,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Session {
			        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
			        return Session.preview(client: client, retries: retries)
			    }
			}
			#endif

			#if DEBUG
			extension Session {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            client: (() -> Client)? = nil,
			            retries: Int = 1,
			            _ safeDIBuilder: ((Client, Int) -> Session)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                client: client,
			                retries: retries,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var client: (() -> Client)? { __safeDI_storage.client }
			        var retries: Int { __safeDI_storage.retries }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Client, Int) -> Session)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                client: (() -> Client)?,
			                retries: Int,
			                safeDIBuilder: ((Client, Int) -> Session)?
			            ) {
			                self.client = client
			                self.retries = retries
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let client: (() -> Client)?
			            let retries: Int
			            let safeDIBuilder: ((Client, Int) -> Session)?
			        }
			    }
			}
			#endif

			#if DEBUG
			extension Session {
			    static func __safeDI_mockBuilder(safeDIOverrides: Session.SafeDIMockConfiguration) -> Session {
			        let client = if let safeDIBuilder = safeDIOverrides.client { safeDIBuilder() } else { Client() }
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(client, safeDIOverrides.retries) } else { Session.preview(client: client, retries: safeDIOverrides.retries) }
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			extension Store {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            session: Session.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Session) -> Store)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                session: session,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var session: Session.SafeDIMockConfiguration { __safeDI_storage.session }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Session) -> Store)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                session: Session.SafeDIMockConfiguration,
			                safeDIBuilder: ((Session) -> Store)?
			            ) {
			                self.session = session
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let session: Session.SafeDIMockConfiguration
			            let safeDIBuilder: ((Session) -> Store)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	/// A loop of an actor whose initializer takes the loop's own builder: the function that makes the builder again reads the
	/// overrides from a local, so what the actor is handed doesn't share a region with `mock()`'s `safeDIOverrides`. The
	/// values are the ones published SafeDI 2.4.6's mock holds.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenActorIsHandedBuilderOfItsOwnLoop(buildersFirst: Bool) async throws {
		func arranged(_ declarations: String...) -> [String] {
			buildersFirst ? declarations.reversed() : declarations
		}
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "User", attribute: "generateMock: true", conformances: ", Sendable"),
				releasedValueType(named: "Clip", attribute: "generateMock: true", declarations: ["@Received let ledger: User"]),
				releasedValueType(named: "Sheet", attribute: "generateMock: true", declarations: arranged("@Instantiated let clip: Clip", "@Received let sheetBuilder: Instantiator<Sheet>"))
					.replacing("final class", with: "actor"),
				releasedValueType(named: "Page", attribute: "generateMock: true", declarations: arranged("@Instantiated let ledger: User", "@Instantiated let sheetBuilder: Instantiator<Sheet>")),
			],
			showing: """
			let other = walk.passed(User())
			for (title, page) in [
				("nothing passed", Page.mock()),
				("clip passed", Page.mock(safeDIOverrides: .init(sheetBuilder: .init(clip: { [other] _ in Clip(ledger: other) })))),
			] {
				walk.show("\\(title), ledger", page.ledger)
				var sheetBuilder = page.sheetBuilder
				for round in 1...3 {
					let sheet = Mirror(reflecting: sheetBuilder.instantiate())
					walk.show("\\(title), sheet \\(round)’s clip", sheet.descendant("clip") as Any)
					sheetBuilder = sheet.descendant("sheetBuilder") as! Instantiator<Sheet>
				}
			}
			""",
			printed: """
			nothing passed, ledger = User#1
			nothing passed, sheet 1’s clip = Clip#1
			Clip#1: ledger=User#1
			nothing passed, sheet 2’s clip = Clip#2
			Clip#2: ledger=User#1
			nothing passed, sheet 3’s clip = Clip#3
			Clip#3: ledger=User#1
			clip passed, ledger = User#2
			clip passed, sheet 1’s clip = Clip#4
			Clip#4: ledger=User passed
			clip passed, sheet 2’s clip = Clip#5
			Clip#5: ledger=User passed
			clip passed, sheet 3’s clip = Clip#6
			Clip#6: ledger=User passed
			""",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
