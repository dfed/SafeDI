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

/// A mock's `SafeDIOverrides`, each `SafeDIMockConfiguration`, and a public mock's module-level configuration keep their
/// fields behind one reference, so that a configuration nested in another, which every builder function of a mock
/// captures, is copied as one reference rather than as every field beneath it.
struct SafeDIToolMockConfigurationStorageTests: ~Copyable {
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

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsFieldsBehindOneReference_whenConfigurationHoldsAnotherConfiguration() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(child: Child, service: Service) {
				        self.child = child
				        self.service = service
				    }

				    @Instantiated let child: Child
				    @Instantiated let service: Service
				}
				""",
				"""
				@Instantiable
				public struct Child: Instantiable {
				    public init(grand: Grand, capacity: Int = 10) {
				        self.grand = grand
				    }

				    @Instantiated let grand: Grand
				}
				""",
				"@Instantiable\npublic struct Grand: Instantiable {\n    public init() {}\n}",
				"@Instantiable\npublic struct Service: Instantiable {\n    public init() {}\n}",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            child: Child.SafeDIMockConfiguration = .init(),
			            service: (() -> Service)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                child: child,
			                service: service
			            )
			        }

			        var child: Child.SafeDIMockConfiguration { __safeDI_storage.child }
			        var service: (() -> Service)? { __safeDI_storage.service }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                child: Child.SafeDIMockConfiguration,
			                service: (() -> Service)?
			            ) {
			                self.child = child
			                self.service = service
			            }

			            let child: Child.SafeDIMockConfiguration
			            let service: (() -> Service)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_child(safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
			            let grand = if let safeDIBuilder = safeDIOverrides.grand { safeDIBuilder() } else { Grand() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(grand, safeDIOverrides.capacity) } else { Child(grand: grand, capacity: safeDIOverrides.capacity) }
			        }
			        let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
			        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { Service() }
			        return Root(child: child, service: service)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			extension Child {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            grand: (() -> Grand)? = nil,
			            capacity: Int = 10,
			            _ safeDIBuilder: ((Grand, Int) -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                grand: grand,
			                capacity: capacity,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var grand: (() -> Grand)? { __safeDI_storage.grand }
			        var capacity: Int { __safeDI_storage.capacity }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Grand, Int) -> Child)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                grand: (() -> Grand)?,
			                capacity: Int,
			                safeDIBuilder: ((Grand, Int) -> Child)?
			            ) {
			                self.grand = grand
			                self.capacity = capacity
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let grand: (() -> Grand)?
			            let capacity: Int
			            let safeDIBuilder: ((Grand, Int) -> Child)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresStorageSendable_whenEveryFieldIsSendable() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(childBuilder: SendableInstantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: SendableInstantiator<Child>
				}
				""",
				"""
				@Instantiable
				public struct Child: Instantiable, Sendable {
				    public init(grand: Grand, capacity: Int = 10) {
				        self.grand = grand
				    }

				    @Instantiated let grand: Grand
				}
				""",
				"@Instantiable\npublic struct Grand: Instantiable, Sendable {\n    public init() {}\n}",
			],
			swiftFileContentByFilePath: [
				// The compile fails unless both configurations are `Sendable`, as they were when their fields were stored.
				"SendableChecks.swift": """
				#if DEBUG
				func requireSendable<T: Sendable>(_: T.Type) {}

				func checkConfigurationsAreSendable() {
				    requireSendable(Root.SafeDIOverrides.self)
				    requireSendable(Child.SafeDIMockConfiguration.self)
				}
				#endif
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
			    struct SafeDIOverrides {
			        init(
			            childBuilder: Child.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                childBuilder: childBuilder
			            )
			        }

			        var childBuilder: Child.SafeDIMockConfiguration { __safeDI_storage.childBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                childBuilder: Child.SafeDIMockConfiguration
			            ) {
			                self.childBuilder = childBuilder
			            }

			            let childBuilder: Child.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let __safeDI_childBuilder__overrides = safeDIOverrides.childBuilder
			        @Sendable nonisolated func __safeDI_childBuilder() -> Child {
			            let grand = if let safeDIBuilder = __safeDI_childBuilder__overrides.grand { safeDIBuilder() } else { Grand() }
			            return if let safeDIBuilder = __safeDI_childBuilder__overrides.safeDIBuilder { safeDIBuilder(grand, __safeDI_childBuilder__overrides.capacity()) } else { Child(grand: grand, capacity: __safeDI_childBuilder__overrides.capacity()) }
			        }
			        let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
			        return Root(childBuilder: childBuilder)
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
			            grand: (@Sendable () -> Grand)? = nil,
			            capacity: @autoclosure @escaping @Sendable () -> Int = 10,
			            _ safeDIBuilder: (@Sendable (Grand, Int) -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                grand: grand,
			                capacity: capacity,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var grand: (@Sendable () -> Grand)? { __safeDI_storage.grand }
			        var capacity: @Sendable () -> Int { __safeDI_storage.capacity }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Grand, Int) -> Child)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                grand: (@Sendable () -> Grand)?,
			                capacity: @escaping @Sendable () -> Int,
			                safeDIBuilder: (@Sendable (Grand, Int) -> Child)?
			            ) {
			                self.grand = grand
			                self.capacity = capacity
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let grand: (@Sendable () -> Grand)?
			            let capacity: @Sendable () -> Int
			            let safeDIBuilder: (@Sendable (Grand, Int) -> Child)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresStorageSendableOnlyForConfigurationsWhoseFieldsAreAllSendable_whenOneFieldOfOverridesIsNotSendable() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(childBuilder: SendableInstantiator<Child>, service: Service) {
				        self.childBuilder = childBuilder
				        self.service = service
				    }

				    @Instantiated let childBuilder: SendableInstantiator<Child>
				    @Instantiated let service: Service
				}
				""",
				"""
				@Instantiable
				public struct Child: Instantiable, Sendable {
				    public init(capacity: Int = 10) {}
				}
				""",
				"@Instantiable\npublic struct Service: Instantiable {\n    public init() {}\n}",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            childBuilder: Child.SafeDIMockConfiguration = .init(),
			            service: (() -> Service)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                childBuilder: childBuilder,
			                service: service
			            )
			        }

			        var childBuilder: Child.SafeDIMockConfiguration { __safeDI_storage.childBuilder }
			        var service: (() -> Service)? { __safeDI_storage.service }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                childBuilder: Child.SafeDIMockConfiguration,
			                service: (() -> Service)?
			            ) {
			                self.childBuilder = childBuilder
			                self.service = service
			            }

			            let childBuilder: Child.SafeDIMockConfiguration
			            let service: (() -> Service)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let __safeDI_childBuilder__overrides = safeDIOverrides.childBuilder
			        @Sendable nonisolated func __safeDI_childBuilder() -> Child {
			            if let safeDIBuilder = __safeDI_childBuilder__overrides.safeDIBuilder { safeDIBuilder(__safeDI_childBuilder__overrides.capacity()) } else { Child(capacity: __safeDI_childBuilder__overrides.capacity()) }
			        }
			        let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
			        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { Service() }
			        return Root(childBuilder: childBuilder, service: service)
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
			            capacity: @autoclosure @escaping @Sendable () -> Int = 10,
			            _ safeDIBuilder: (@Sendable (Int) -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                capacity: capacity,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var capacity: @Sendable () -> Int { __safeDI_storage.capacity }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Int) -> Child)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                capacity: @escaping @Sendable () -> Int,
			                safeDIBuilder: (@Sendable (Int) -> Child)?
			            ) {
			                self.capacity = capacity
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let capacity: @Sendable () -> Int
			            let safeDIBuilder: (@Sendable (Int) -> Child)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_storesOverrideOfReceiveOnlyIfAvailableBesideStorage_whenOverridesHoldsBoth() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(childBuilder: SendableInstantiator<Child>, user: User?) {
				        self.childBuilder = childBuilder
				        self.user = user
				    }

				    @Instantiated let childBuilder: SendableInstantiator<Child>
				    @Received(onlyIfAvailable: true) let user: User?
				}
				""",
				"""
				@Instantiable
				public struct Child: Instantiable, Sendable {
				    public init() {}
				}
				""",
			],
			swiftFileContentByFilePath: [
				// The overrides stay `Sendable` where the type of what the mock receives only if available is, as they were
				// when every field was stored, since SafeDI cannot tell whether that type is.
				"User.swift": """
				public struct User: Sendable {}

				#if DEBUG
				func requireSendable<T: Sendable>(_: T.Type) {}

				func checkOverridesAreSendable() {
				    requireSendable(Root.SafeDIOverrides.self)
				}
				#endif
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
			    struct SafeDIOverrides {
			        init(
			            childBuilder: (@Sendable () -> Child)? = nil,
			            user: User? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                childBuilder: childBuilder
			            )
			            self.user = user
			        }

			        var childBuilder: (@Sendable () -> Child)? { __safeDI_storage.childBuilder }
			        let user: User?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                childBuilder: (@Sendable () -> Child)?
			            ) {
			                self.childBuilder = childBuilder
			            }

			            let childBuilder: (@Sendable () -> Child)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let user: User? = safeDIOverrides.user
			        let __safeDI_childBuilder__safeDIBuilder = safeDIOverrides.childBuilder
			        @Sendable nonisolated func __safeDI_childBuilder() -> Child {
			            if let safeDIBuilder = __safeDI_childBuilder__safeDIBuilder { safeDIBuilder() } else { Child() }
			        }
			        let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
			        return Root(childBuilder: childBuilder, user: user)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresNoStorage_whenOverridesHoldOnlyOverridesOfReceivesOnlyIfAvailable() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(user: User?) {
				        self.user = user
				    }

				    @Received(onlyIfAvailable: true) let user: User?
				}
				""",
			],
			swiftFileContentByFilePath: [
				"User.swift": "public struct User {}",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            user: User? = nil
			        ) {
			            self.user = user
			        }

			        let user: User?
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let user: User? = safeDIOverrides.user
			        return Root(user: user)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader,
		])
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsFieldsBehindOneReferenceWithMainActorIsolation_whenModuleDefaultsToMainActorAndConfiguredTypesAreOnIt() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@MainActor
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(child: Child) {
				        self.child = child
				    }

				    @Instantiated let child: Child
				}
				""",
				"""
				@MainActor
				@Instantiable
				public final class Child: Instantiable {
				    public init(grand: Grand, capacity: Int = 10) {
				        self.grand = grand
				    }

				    @Instantiated let grand: Grand
				}
				""",
				"@Instantiable\npublic final class Grand: Instantiable {\n    public init() {}\n}",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: VerificationCompilerSettings(defaultIsolation: "MainActor"),
		)

		#expect(output.generatedFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            child: Child.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                child: child
			            )
			        }

			        var child: Child.SafeDIMockConfiguration { __safeDI_storage.child }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                child: Child.SafeDIMockConfiguration
			            ) {
			                self.child = child
			            }

			            let child: Child.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_child(safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
			            let grand = if let safeDIBuilder = safeDIOverrides.grand { safeDIBuilder() } else { Grand() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(grand, safeDIOverrides.capacity) } else { Child(grand: grand, capacity: safeDIOverrides.capacity) }
			        }
			        let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
			        return Root(child: child)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			extension Child {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            grand: (() -> Grand)? = nil,
			            capacity: Int = 10,
			            _ safeDIBuilder: ((Grand, Int) -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                grand: grand,
			                capacity: capacity,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var grand: (() -> Grand)? { __safeDI_storage.grand }
			        var capacity: Int { __safeDI_storage.capacity }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Grand, Int) -> Child)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                grand: (() -> Grand)?,
			                capacity: Int,
			                safeDIBuilder: ((Grand, Int) -> Child)?
			            ) {
			                self.grand = grand
			                self.capacity = capacity
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let grand: (() -> Grand)?
			            let capacity: Int
			            let safeDIBuilder: ((Grand, Int) -> Child)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsPublicConfigurationFieldsBehindOneReference_whenEachInitializerAssignsTheMembersItOmits() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public struct Service: Instantiable {
				    init(child: Child) {
				        self.child = child
				    }

				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				struct Child: Instantiable {
				    init(grand: Grand, capacity: Int = 10) {
				        self.grand = grand
				    }

				    @Instantiated let grand: Grand
				}
				""",
				"@Instantiable\nstruct Grand: Instantiable {\n    init() {}\n}",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Child` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Child_MockConfiguration {
			    public init(
			        capacity: Int? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            grand: nil,
			            capacity: capacity,
			            safeDIBuilder: nil
			        )
			    }

			    init(
			        grand: (() -> Grand)? = nil,
			        capacity: Int? = nil,
			        _ safeDIBuilder: ((Grand, Int) -> Child)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            grand: grand,
			            capacity: capacity,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    var grand: (() -> Grand)? { __safeDI_storage.grand }
			    /// `nil` keeps the default of `Child`’s `capacity`.
			    public var capacity: Int? { __safeDI_storage.capacity }
			    /// Overrides how `Child` is constructed. Parameters match the type’s initializer or custom mock method.
			    var safeDIBuilder: ((Grand, Int) -> Child)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            grand: (() -> Grand)?,
			            capacity: Int?,
			            safeDIBuilder: ((Grand, Int) -> Child)?
			        ) {
			            self.grand = grand
			            self.capacity = capacity
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let grand: (() -> Grand)?
			        let capacity: Int?
			        let safeDIBuilder: ((Grand, Int) -> Child)?
			    }
			}

			extension Child {
			    static func __safeDI_init(grand: Grand, capacity: Int?, safeDIBuilder: ((Grand, Int) -> Child)?) -> Child {
			        let capacity = capacity ?? (10)
			        return if let safeDIBuilder { safeDIBuilder(grand, capacity) } else { Child(grand: grand, capacity: capacity) }
			    }
			}
			#endif

			""",
			"Service+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Service {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            child: __safeDI_Child_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                child: child
			            )
			        }

			        public var child: __safeDI_Child_MockConfiguration { __safeDI_storage.child }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                child: __safeDI_Child_MockConfiguration
			            ) {
			                self.child = child
			            }

			            let child: __safeDI_Child_MockConfiguration
			        }
			    }

			    public static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Service {
			        Service.__safeDI_mock(safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Service {
			        func __safeDI_child() -> Child {
			            let grand = if let safeDIBuilder = safeDIOverrides.child.grand { safeDIBuilder() } else { Grand() }
			            return Child.__safeDI_init(grand: grand, capacity: safeDIOverrides.child.capacity, safeDIBuilder: safeDIOverrides.child.safeDIBuilder)
			        }
			        let child: Child = __safeDI_child()
			        return Service(child: child)
			    }
			}

			extension Service {
			    public enum __safeDI_Service_mock_51799E6AA5E7B634 {}
			}
			#endif
			""",
		])
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesWithinMemoryLimit_whenTwentyFourChainedSeamsEachBuildThreeOfTheNextLayer() async throws {
		// Six layers of four seams, each seam building three of the next layer's: the mock builds one builder function
		// per seam, each of which captures the overrides. A configuration copied by value into each made the compiler's
		// memory grow with the square of the paths, past 12 GB at this depth, when the mock built one per path.
		let layerCount = 6
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.chainedSeams(layerCount: layerCount),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: VerificationCompilerSettings(memoryLimitInMegabytes: Self.chainedSeamsMemoryLimitInMegabytes),
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            service: (() -> Service)? = nil,
		            screen0Builder: Screen0.SafeDIMockConfiguration = .init(),
		            screen1Builder: Screen1.SafeDIMockConfiguration = .init(),
		            screen2Builder: Screen2.SafeDIMockConfiguration = .init(),
		            screen3Builder: Screen3.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service,
		                screen0Builder: screen0Builder,
		                screen1Builder: screen1Builder,
		                screen2Builder: screen2Builder,
		                screen3Builder: screen3Builder
		            )
		        }

		        var service: (() -> Service)? { __safeDI_storage.service }
		        var screen0Builder: Screen0.SafeDIMockConfiguration { __safeDI_storage.screen0Builder }
		        var screen1Builder: Screen1.SafeDIMockConfiguration { __safeDI_storage.screen1Builder }
		        var screen2Builder: Screen2.SafeDIMockConfiguration { __safeDI_storage.screen2Builder }
		        var screen3Builder: Screen3.SafeDIMockConfiguration { __safeDI_storage.screen3Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: (() -> Service)?,
		                screen0Builder: Screen0.SafeDIMockConfiguration,
		                screen1Builder: Screen1.SafeDIMockConfiguration,
		                screen2Builder: Screen2.SafeDIMockConfiguration,
		                screen3Builder: Screen3.SafeDIMockConfiguration
		            ) {
		                self.service = service
		                self.screen0Builder = screen0Builder
		                self.screen1Builder = screen1Builder
		                self.screen2Builder = screen2Builder
		                self.screen3Builder = screen3Builder
		            }

		            let service: (() -> Service)?
		            let screen0Builder: Screen0.SafeDIMockConfiguration
		            let screen1Builder: Screen1.SafeDIMockConfiguration
		            let screen2Builder: Screen2.SafeDIMockConfiguration
		            let screen3Builder: Screen3.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { Service() }
		        func __safeDI_screen5Builder(id: Int, safeDIOverrides: Screen5.SafeDIMockConfiguration) -> Screen5 {
		            let model5 = if let safeDIBuilder = safeDIOverrides.model5 { safeDIBuilder(id, service) } else { Model5(id: id, service: service) }
		            let screen8Builder = Instantiator<Screen8> {
		                __safeDI_screen8Builder(id: $0, safeDIOverrides: safeDIOverrides.screen8Builder)
		            }
		            let screen10Builder = Instantiator<Screen10> {
		                __safeDI_screen10Builder(id: $0, safeDIOverrides: safeDIOverrides.screen10Builder)
		            }
		            let screen11Builder = Instantiator<Screen11> {
		                __safeDI_screen11Builder(id: $0, safeDIOverrides: safeDIOverrides.screen11Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model5, screen8Builder, screen10Builder, screen11Builder) } else { Screen5(id: id, service: service, model5: model5, screen8Builder: screen8Builder, screen10Builder: screen10Builder, screen11Builder: screen11Builder) }
		        }
		        func __safeDI_screen8Builder(id: Int, safeDIOverrides: Screen8.SafeDIMockConfiguration) -> Screen8 {
		            let model8 = if let safeDIBuilder = safeDIOverrides.model8 { safeDIBuilder(id, service) } else { Model8(id: id, service: service) }
		            let screen13Builder = Instantiator<Screen13> {
		                __safeDI_screen13Builder(id: $0, safeDIOverrides: safeDIOverrides.screen13Builder)
		            }
		            let screen14Builder = Instantiator<Screen14> {
		                __safeDI_screen14Builder(id: $0, safeDIOverrides: safeDIOverrides.screen14Builder)
		            }
		            let screen15Builder = Instantiator<Screen15> {
		                __safeDI_screen15Builder(id: $0, safeDIOverrides: safeDIOverrides.screen15Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model8, screen13Builder, screen14Builder, screen15Builder) } else { Screen8(id: id, service: service, model8: model8, screen13Builder: screen13Builder, screen14Builder: screen14Builder, screen15Builder: screen15Builder) }
		        }
		        func __safeDI_screen13Builder(id: Int, safeDIOverrides: Screen13.SafeDIMockConfiguration) -> Screen13 {
		            let model13 = if let safeDIBuilder = safeDIOverrides.model13 { safeDIBuilder(id, service) } else { Model13(id: id, service: service) }
		            let screen16Builder = Instantiator<Screen16> {
		                __safeDI_screen16Builder(id: $0, safeDIOverrides: safeDIOverrides.screen16Builder)
		            }
		            let screen18Builder = Instantiator<Screen18> {
		                __safeDI_screen18Builder(id: $0, safeDIOverrides: safeDIOverrides.screen18Builder)
		            }
		            let screen19Builder = Instantiator<Screen19> {
		                __safeDI_screen19Builder(id: $0, safeDIOverrides: safeDIOverrides.screen19Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model13, screen16Builder, screen18Builder, screen19Builder) } else { Screen13(id: id, service: service, model13: model13, screen16Builder: screen16Builder, screen18Builder: screen18Builder, screen19Builder: screen19Builder) }
		        }
		        func __safeDI_screen16Builder(id: Int, safeDIOverrides: Screen16.SafeDIMockConfiguration) -> Screen16 {
		            let model16 = if let safeDIBuilder = safeDIOverrides.model16 { safeDIBuilder(id, service) } else { Model16(id: id, service: service) }
		            let screen21Builder = Instantiator<Screen21> {
		                __safeDI_screen21Builder(id: $0, safeDIOverrides: safeDIOverrides.screen21Builder)
		            }
		            let screen22Builder = Instantiator<Screen22> {
		                __safeDI_screen22Builder(id: $0, safeDIOverrides: safeDIOverrides.screen22Builder)
		            }
		            let screen23Builder = Instantiator<Screen23> {
		                __safeDI_screen23Builder(id: $0, safeDIOverrides: safeDIOverrides.screen23Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model16, screen21Builder, screen22Builder, screen23Builder) } else { Screen16(id: id, service: service, model16: model16, screen21Builder: screen21Builder, screen22Builder: screen22Builder, screen23Builder: screen23Builder) }
		        }
		        func __safeDI_screen21Builder(id: Int, safeDIOverrides: Screen21.SafeDIMockConfiguration) -> Screen21 {
		            let model21 = if let safeDIBuilder = safeDIOverrides.model21 { safeDIBuilder(id, service) } else { Model21(id: id, service: service) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model21) } else { Screen21(id: id, service: service, model21: model21) }
		        }
		        func __safeDI_screen22Builder(id: Int, safeDIOverrides: Screen22.SafeDIMockConfiguration) -> Screen22 {
		            let model22 = if let safeDIBuilder = safeDIOverrides.model22 { safeDIBuilder(id, service) } else { Model22(id: id, service: service) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model22) } else { Screen22(id: id, service: service, model22: model22) }
		        }
		        func __safeDI_screen23Builder(id: Int, safeDIOverrides: Screen23.SafeDIMockConfiguration) -> Screen23 {
		            let model23 = if let safeDIBuilder = safeDIOverrides.model23 { safeDIBuilder(id, service) } else { Model23(id: id, service: service) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model23) } else { Screen23(id: id, service: service, model23: model23) }
		        }
		        func __safeDI_screen18Builder(id: Int, safeDIOverrides: Screen18.SafeDIMockConfiguration) -> Screen18 {
		            let model18 = if let safeDIBuilder = safeDIOverrides.model18 { safeDIBuilder(id, service) } else { Model18(id: id, service: service) }
		            let screen20Builder = Instantiator<Screen20> {
		                __safeDI_screen20Builder(id: $0, safeDIOverrides: safeDIOverrides.screen20Builder)
		            }
		            let screen21Builder = Instantiator<Screen21> {
		                __safeDI_screen21Builder(id: $0, safeDIOverrides: safeDIOverrides.screen21Builder)
		            }
		            let screen23Builder = Instantiator<Screen23> {
		                __safeDI_screen23Builder(id: $0, safeDIOverrides: safeDIOverrides.screen23Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model18, screen20Builder, screen21Builder, screen23Builder) } else { Screen18(id: id, service: service, model18: model18, screen20Builder: screen20Builder, screen21Builder: screen21Builder, screen23Builder: screen23Builder) }
		        }
		        func __safeDI_screen20Builder(id: Int, safeDIOverrides: Screen20.SafeDIMockConfiguration) -> Screen20 {
		            let model20 = if let safeDIBuilder = safeDIOverrides.model20 { safeDIBuilder(id, service) } else { Model20(id: id, service: service) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model20) } else { Screen20(id: id, service: service, model20: model20) }
		        }
		        func __safeDI_screen19Builder(id: Int, safeDIOverrides: Screen19.SafeDIMockConfiguration) -> Screen19 {
		            let model19 = if let safeDIBuilder = safeDIOverrides.model19 { safeDIBuilder(id, service) } else { Model19(id: id, service: service) }
		            let screen20Builder = Instantiator<Screen20> {
		                __safeDI_screen20Builder(id: $0, safeDIOverrides: safeDIOverrides.screen20Builder)
		            }
		            let screen21Builder = Instantiator<Screen21> {
		                __safeDI_screen21Builder(id: $0, safeDIOverrides: safeDIOverrides.screen21Builder)
		            }
		            let screen22Builder = Instantiator<Screen22> {
		                __safeDI_screen22Builder(id: $0, safeDIOverrides: safeDIOverrides.screen22Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model19, screen20Builder, screen21Builder, screen22Builder) } else { Screen19(id: id, service: service, model19: model19, screen20Builder: screen20Builder, screen21Builder: screen21Builder, screen22Builder: screen22Builder) }
		        }
		        func __safeDI_screen14Builder(id: Int, safeDIOverrides: Screen14.SafeDIMockConfiguration) -> Screen14 {
		            let model14 = if let safeDIBuilder = safeDIOverrides.model14 { safeDIBuilder(id, service) } else { Model14(id: id, service: service) }
		            let screen16Builder = Instantiator<Screen16> {
		                __safeDI_screen16Builder(id: $0, safeDIOverrides: safeDIOverrides.screen16Builder)
		            }
		            let screen17Builder = Instantiator<Screen17> {
		                __safeDI_screen17Builder(id: $0, safeDIOverrides: safeDIOverrides.screen17Builder)
		            }
		            let screen19Builder = Instantiator<Screen19> {
		                __safeDI_screen19Builder(id: $0, safeDIOverrides: safeDIOverrides.screen19Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model14, screen16Builder, screen17Builder, screen19Builder) } else { Screen14(id: id, service: service, model14: model14, screen16Builder: screen16Builder, screen17Builder: screen17Builder, screen19Builder: screen19Builder) }
		        }
		        func __safeDI_screen17Builder(id: Int, safeDIOverrides: Screen17.SafeDIMockConfiguration) -> Screen17 {
		            let model17 = if let safeDIBuilder = safeDIOverrides.model17 { safeDIBuilder(id, service) } else { Model17(id: id, service: service) }
		            let screen20Builder = Instantiator<Screen20> {
		                __safeDI_screen20Builder(id: $0, safeDIOverrides: safeDIOverrides.screen20Builder)
		            }
		            let screen22Builder = Instantiator<Screen22> {
		                __safeDI_screen22Builder(id: $0, safeDIOverrides: safeDIOverrides.screen22Builder)
		            }
		            let screen23Builder = Instantiator<Screen23> {
		                __safeDI_screen23Builder(id: $0, safeDIOverrides: safeDIOverrides.screen23Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model17, screen20Builder, screen22Builder, screen23Builder) } else { Screen17(id: id, service: service, model17: model17, screen20Builder: screen20Builder, screen22Builder: screen22Builder, screen23Builder: screen23Builder) }
		        }
		        func __safeDI_screen15Builder(id: Int, safeDIOverrides: Screen15.SafeDIMockConfiguration) -> Screen15 {
		            let model15 = if let safeDIBuilder = safeDIOverrides.model15 { safeDIBuilder(id, service) } else { Model15(id: id, service: service) }
		            let screen16Builder = Instantiator<Screen16> {
		                __safeDI_screen16Builder(id: $0, safeDIOverrides: safeDIOverrides.screen16Builder)
		            }
		            let screen17Builder = Instantiator<Screen17> {
		                __safeDI_screen17Builder(id: $0, safeDIOverrides: safeDIOverrides.screen17Builder)
		            }
		            let screen18Builder = Instantiator<Screen18> {
		                __safeDI_screen18Builder(id: $0, safeDIOverrides: safeDIOverrides.screen18Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model15, screen16Builder, screen17Builder, screen18Builder) } else { Screen15(id: id, service: service, model15: model15, screen16Builder: screen16Builder, screen17Builder: screen17Builder, screen18Builder: screen18Builder) }
		        }
		        func __safeDI_screen10Builder(id: Int, safeDIOverrides: Screen10.SafeDIMockConfiguration) -> Screen10 {
		            let model10 = if let safeDIBuilder = safeDIOverrides.model10 { safeDIBuilder(id, service) } else { Model10(id: id, service: service) }
		            let screen12Builder = Instantiator<Screen12> {
		                __safeDI_screen12Builder(id: $0, safeDIOverrides: safeDIOverrides.screen12Builder)
		            }
		            let screen13Builder = Instantiator<Screen13> {
		                __safeDI_screen13Builder(id: $0, safeDIOverrides: safeDIOverrides.screen13Builder)
		            }
		            let screen15Builder = Instantiator<Screen15> {
		                __safeDI_screen15Builder(id: $0, safeDIOverrides: safeDIOverrides.screen15Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model10, screen12Builder, screen13Builder, screen15Builder) } else { Screen10(id: id, service: service, model10: model10, screen12Builder: screen12Builder, screen13Builder: screen13Builder, screen15Builder: screen15Builder) }
		        }
		        func __safeDI_screen12Builder(id: Int, safeDIOverrides: Screen12.SafeDIMockConfiguration) -> Screen12 {
		            let model12 = if let safeDIBuilder = safeDIOverrides.model12 { safeDIBuilder(id, service) } else { Model12(id: id, service: service) }
		            let screen17Builder = Instantiator<Screen17> {
		                __safeDI_screen17Builder(id: $0, safeDIOverrides: safeDIOverrides.screen17Builder)
		            }
		            let screen18Builder = Instantiator<Screen18> {
		                __safeDI_screen18Builder(id: $0, safeDIOverrides: safeDIOverrides.screen18Builder)
		            }
		            let screen19Builder = Instantiator<Screen19> {
		                __safeDI_screen19Builder(id: $0, safeDIOverrides: safeDIOverrides.screen19Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model12, screen17Builder, screen18Builder, screen19Builder) } else { Screen12(id: id, service: service, model12: model12, screen17Builder: screen17Builder, screen18Builder: screen18Builder, screen19Builder: screen19Builder) }
		        }
		        func __safeDI_screen11Builder(id: Int, safeDIOverrides: Screen11.SafeDIMockConfiguration) -> Screen11 {
		            let model11 = if let safeDIBuilder = safeDIOverrides.model11 { safeDIBuilder(id, service) } else { Model11(id: id, service: service) }
		            let screen12Builder = Instantiator<Screen12> {
		                __safeDI_screen12Builder(id: $0, safeDIOverrides: safeDIOverrides.screen12Builder)
		            }
		            let screen13Builder = Instantiator<Screen13> {
		                __safeDI_screen13Builder(id: $0, safeDIOverrides: safeDIOverrides.screen13Builder)
		            }
		            let screen14Builder = Instantiator<Screen14> {
		                __safeDI_screen14Builder(id: $0, safeDIOverrides: safeDIOverrides.screen14Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model11, screen12Builder, screen13Builder, screen14Builder) } else { Screen11(id: id, service: service, model11: model11, screen12Builder: screen12Builder, screen13Builder: screen13Builder, screen14Builder: screen14Builder) }
		        }
		        func __safeDI_screen6Builder(id: Int, safeDIOverrides: Screen6.SafeDIMockConfiguration) -> Screen6 {
		            let model6 = if let safeDIBuilder = safeDIOverrides.model6 { safeDIBuilder(id, service) } else { Model6(id: id, service: service) }
		            let screen8Builder = Instantiator<Screen8> {
		                __safeDI_screen8Builder(id: $0, safeDIOverrides: safeDIOverrides.screen8Builder)
		            }
		            let screen9Builder = Instantiator<Screen9> {
		                __safeDI_screen9Builder(id: $0, safeDIOverrides: safeDIOverrides.screen9Builder)
		            }
		            let screen11Builder = Instantiator<Screen11> {
		                __safeDI_screen11Builder(id: $0, safeDIOverrides: safeDIOverrides.screen11Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model6, screen8Builder, screen9Builder, screen11Builder) } else { Screen6(id: id, service: service, model6: model6, screen8Builder: screen8Builder, screen9Builder: screen9Builder, screen11Builder: screen11Builder) }
		        }
		        func __safeDI_screen9Builder(id: Int, safeDIOverrides: Screen9.SafeDIMockConfiguration) -> Screen9 {
		            let model9 = if let safeDIBuilder = safeDIOverrides.model9 { safeDIBuilder(id, service) } else { Model9(id: id, service: service) }
		            let screen12Builder = Instantiator<Screen12> {
		                __safeDI_screen12Builder(id: $0, safeDIOverrides: safeDIOverrides.screen12Builder)
		            }
		            let screen14Builder = Instantiator<Screen14> {
		                __safeDI_screen14Builder(id: $0, safeDIOverrides: safeDIOverrides.screen14Builder)
		            }
		            let screen15Builder = Instantiator<Screen15> {
		                __safeDI_screen15Builder(id: $0, safeDIOverrides: safeDIOverrides.screen15Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model9, screen12Builder, screen14Builder, screen15Builder) } else { Screen9(id: id, service: service, model9: model9, screen12Builder: screen12Builder, screen14Builder: screen14Builder, screen15Builder: screen15Builder) }
		        }
		        func __safeDI_screen7Builder(id: Int, safeDIOverrides: Screen7.SafeDIMockConfiguration) -> Screen7 {
		            let model7 = if let safeDIBuilder = safeDIOverrides.model7 { safeDIBuilder(id, service) } else { Model7(id: id, service: service) }
		            let screen8Builder = Instantiator<Screen8> {
		                __safeDI_screen8Builder(id: $0, safeDIOverrides: safeDIOverrides.screen8Builder)
		            }
		            let screen9Builder = Instantiator<Screen9> {
		                __safeDI_screen9Builder(id: $0, safeDIOverrides: safeDIOverrides.screen9Builder)
		            }
		            let screen10Builder = Instantiator<Screen10> {
		                __safeDI_screen10Builder(id: $0, safeDIOverrides: safeDIOverrides.screen10Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model7, screen8Builder, screen9Builder, screen10Builder) } else { Screen7(id: id, service: service, model7: model7, screen8Builder: screen8Builder, screen9Builder: screen9Builder, screen10Builder: screen10Builder) }
		        }
		        func __safeDI_screen0Builder(id: Int, safeDIOverrides: Screen0.SafeDIMockConfiguration) -> Screen0 {
		            let model0 = if let safeDIBuilder = safeDIOverrides.model0 { safeDIBuilder(id, service) } else { Model0(id: id, service: service) }
		            let screen5Builder = Instantiator<Screen5> {
		                __safeDI_screen5Builder(id: $0, safeDIOverrides: safeDIOverrides.screen5Builder)
		            }
		            let screen6Builder = Instantiator<Screen6> {
		                __safeDI_screen6Builder(id: $0, safeDIOverrides: safeDIOverrides.screen6Builder)
		            }
		            let screen7Builder = Instantiator<Screen7> {
		                __safeDI_screen7Builder(id: $0, safeDIOverrides: safeDIOverrides.screen7Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model0, screen5Builder, screen6Builder, screen7Builder) } else { Screen0(id: id, service: service, model0: model0, screen5Builder: screen5Builder, screen6Builder: screen6Builder, screen7Builder: screen7Builder) }
		        }
		        let screen0Builder = Instantiator<Screen0> {
		            __safeDI_screen0Builder(id: $0, safeDIOverrides: safeDIOverrides.screen0Builder)
		        }
		        func __safeDI_screen4Builder(id: Int, safeDIOverrides: Screen4.SafeDIMockConfiguration) -> Screen4 {
		            let model4 = if let safeDIBuilder = safeDIOverrides.model4 { safeDIBuilder(id, service) } else { Model4(id: id, service: service) }
		            let screen9Builder = Instantiator<Screen9> {
		                __safeDI_screen9Builder(id: $0, safeDIOverrides: safeDIOverrides.screen9Builder)
		            }
		            let screen10Builder = Instantiator<Screen10> {
		                __safeDI_screen10Builder(id: $0, safeDIOverrides: safeDIOverrides.screen10Builder)
		            }
		            let screen11Builder = Instantiator<Screen11> {
		                __safeDI_screen11Builder(id: $0, safeDIOverrides: safeDIOverrides.screen11Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model4, screen9Builder, screen10Builder, screen11Builder) } else { Screen4(id: id, service: service, model4: model4, screen9Builder: screen9Builder, screen10Builder: screen10Builder, screen11Builder: screen11Builder) }
		        }
		        func __safeDI_screen1Builder(id: Int, safeDIOverrides: Screen1.SafeDIMockConfiguration) -> Screen1 {
		            let model1 = if let safeDIBuilder = safeDIOverrides.model1 { safeDIBuilder(id, service) } else { Model1(id: id, service: service) }
		            let screen4Builder = Instantiator<Screen4> {
		                __safeDI_screen4Builder(id: $0, safeDIOverrides: safeDIOverrides.screen4Builder)
		            }
		            let screen6Builder = Instantiator<Screen6> {
		                __safeDI_screen6Builder(id: $0, safeDIOverrides: safeDIOverrides.screen6Builder)
		            }
		            let screen7Builder = Instantiator<Screen7> {
		                __safeDI_screen7Builder(id: $0, safeDIOverrides: safeDIOverrides.screen7Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model1, screen4Builder, screen6Builder, screen7Builder) } else { Screen1(id: id, service: service, model1: model1, screen4Builder: screen4Builder, screen6Builder: screen6Builder, screen7Builder: screen7Builder) }
		        }
		        let screen1Builder = Instantiator<Screen1> {
		            __safeDI_screen1Builder(id: $0, safeDIOverrides: safeDIOverrides.screen1Builder)
		        }
		        func __safeDI_screen2Builder(id: Int, safeDIOverrides: Screen2.SafeDIMockConfiguration) -> Screen2 {
		            let model2 = if let safeDIBuilder = safeDIOverrides.model2 { safeDIBuilder(id, service) } else { Model2(id: id, service: service) }
		            let screen4Builder = Instantiator<Screen4> {
		                __safeDI_screen4Builder(id: $0, safeDIOverrides: safeDIOverrides.screen4Builder)
		            }
		            let screen5Builder = Instantiator<Screen5> {
		                __safeDI_screen5Builder(id: $0, safeDIOverrides: safeDIOverrides.screen5Builder)
		            }
		            let screen7Builder = Instantiator<Screen7> {
		                __safeDI_screen7Builder(id: $0, safeDIOverrides: safeDIOverrides.screen7Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model2, screen4Builder, screen5Builder, screen7Builder) } else { Screen2(id: id, service: service, model2: model2, screen4Builder: screen4Builder, screen5Builder: screen5Builder, screen7Builder: screen7Builder) }
		        }
		        let screen2Builder = Instantiator<Screen2> {
		            __safeDI_screen2Builder(id: $0, safeDIOverrides: safeDIOverrides.screen2Builder)
		        }
		        func __safeDI_screen3Builder(id: Int, safeDIOverrides: Screen3.SafeDIMockConfiguration) -> Screen3 {
		            let model3 = if let safeDIBuilder = safeDIOverrides.model3 { safeDIBuilder(id, service) } else { Model3(id: id, service: service) }
		            let screen4Builder = Instantiator<Screen4> {
		                __safeDI_screen4Builder(id: $0, safeDIOverrides: safeDIOverrides.screen4Builder)
		            }
		            let screen5Builder = Instantiator<Screen5> {
		                __safeDI_screen5Builder(id: $0, safeDIOverrides: safeDIOverrides.screen5Builder)
		            }
		            let screen6Builder = Instantiator<Screen6> {
		                __safeDI_screen6Builder(id: $0, safeDIOverrides: safeDIOverrides.screen6Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, service, model3, screen4Builder, screen5Builder, screen6Builder) } else { Screen3(id: id, service: service, model3: model3, screen4Builder: screen4Builder, screen5Builder: screen5Builder, screen6Builder: screen6Builder) }
		        }
		        let screen3Builder = Instantiator<Screen3> {
		            __safeDI_screen3Builder(id: $0, safeDIOverrides: safeDIOverrides.screen3Builder)
		        }
		        return Root(service: service, screen0Builder: screen0Builder, screen1Builder: screen1Builder, screen2Builder: screen2Builder, screen3Builder: screen3Builder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The virtual memory the compile of `chainedSeams(layerCount: 6)` may use on Linux. A compile that copies each
	/// configuration by value into every builder function exceeds it many times over. Only Linux enforces the limit
	/// (`VerificationCompilerSettings.memoryLimitInMegabytes`): on macOS the test compiles without one, so there it shows
	/// only that the mock compiles.
	private static let chainedSeamsMemoryLimitInMegabytes = 2_048

	/// A root that builds the four seams of the first of `layerCount` layers through instantiators, each seam building a
	/// model and, through instantiators, the three seams of the next layer whose index in their layer differs from its own.
	/// Every seam forwards an `id` and receives the root's `service`.
	private static func chainedSeams(layerCount: Int) -> [String] {
		func screenName(layer: Int, index: Int) -> String {
			"Screen\(layer * 4 + index)"
		}
		func builders(ofLayer layer: Int, besides excludedIndex: Int?) -> [(label: String, type: String)] {
			(0..<4).filter { $0 != excludedIndex }.map { index in
				let name = screenName(layer: layer, index: index)
				return (label: "\(name.prefix(1).lowercased())\(name.dropFirst())Builder", type: "Instantiator<\(name)>")
			}
		}
		func declaration(of name: String, attributes: String, properties: [(attribute: String, label: String, type: String)]) -> String {
			var lines = ["@Instantiable\(attributes)", "public final class \(name): Instantiable {"]
			lines.append("    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {")
			lines.append(contentsOf: properties.map { "        self.\($0.label) = \($0.label)" })
			lines.append("    }")
			lines.append("")
			lines.append(contentsOf: properties.map { "    @\($0.attribute) let \($0.label): \($0.type)" })
			lines.append("}")
			return lines.joined(separator: "\n")
		}

		var files = [String]()
		var rootProperties = [(attribute: "Instantiated", label: "service", type: "Service")]
		rootProperties.append(contentsOf: builders(ofLayer: 0, besides: nil).map { (attribute: "Instantiated", label: $0.label, type: $0.type) })
		files.append(declaration(of: "Root", attributes: "(generateMock: true)", properties: rootProperties))
		files.append(declaration(of: "Service", attributes: "", properties: []))
		for layer in 0..<layerCount {
			for index in 0..<4 {
				let name = screenName(layer: layer, index: index)
				let modelName = "Model\(layer * 4 + index)"
				var properties = [
					(attribute: "Forwarded", label: "id", type: "Int"),
					(attribute: "Received", label: "service", type: "Service"),
					(attribute: "Instantiated", label: "model\(layer * 4 + index)", type: modelName),
				]
				if layer + 1 < layerCount {
					properties.append(contentsOf: builders(ofLayer: layer + 1, besides: index).map { (attribute: "Instantiated", label: $0.label, type: $0.type) })
				}
				files.append(
					declaration(of: name, attributes: "(generateDependencyTree: true)", properties: properties)
						+ "\n\n"
						+ declaration(of: modelName, attributes: "", properties: [
							(attribute: "Received", label: "id", type: "Int"),
							(attribute: "Received", label: "service", type: "Service"),
						]),
				)
			}
		}
		return files
	}
}
