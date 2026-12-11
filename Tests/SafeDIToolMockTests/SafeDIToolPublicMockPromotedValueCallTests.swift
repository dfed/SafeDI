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

/// A public mock's root reads the value `mock()` takes for a child it promotes before building its own, while another
/// parent of the same type builds its own. When both parents call one shared function for the child, each call reads
/// first only what its own parent reads, whichever call the layout reaches first.
struct SafeDIToolPublicMockPromotedValueCallTests: ~Copyable {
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
	mutating func mock_rootReadsPromotedValueFirst_whenChildBuildsOwnValueThroughSharedFunctionFirst() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Value: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Holder: Instantiable {
				    public init(value: LazilyInstantiated<Value>) {
				        self.value = value
				    }

				    @Instantiated let value: LazilyInstantiated<Value>
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    public init(value: LazilyInstantiated<Value>, holder: Holder) {
				        self.value = value
				        self.holder = holder
				    }

				    @Received let value: LazilyInstantiated<Value>
				    @Instantiated let holder: Holder
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Holder` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Holder_MockConfiguration {
			    public init(
			        value: (() -> Value)? = nil,
			        _ safeDIBuilder: ((LazilyInstantiated<Value>) -> Holder)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            value: value,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var value: (() -> Value)? { __safeDI_storage.value }
			    /// Overrides how `Holder` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((LazilyInstantiated<Value>) -> Holder)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            value: (() -> Value)?,
			            safeDIBuilder: ((LazilyInstantiated<Value>) -> Holder)?
			        ) {
			            self.value = value
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let value: (() -> Value)?
			        let safeDIBuilder: ((LazilyInstantiated<Value>) -> Holder)?
			    }
			}

			extension Holder {
			    static func __safeDI_init(value: LazilyInstantiated<Value>, safeDIBuilder: ((LazilyInstantiated<Value>) -> Holder)?) -> Holder {
			        if let safeDIBuilder { safeDIBuilder(value) } else { Holder(value: value) }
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
			            holder: __safeDI_Holder_MockConfiguration = .init(),
			            value: (() -> Value)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                holder: holder,
			                value: value
			            )
			        }

			        public var holder: __safeDI_Holder_MockConfiguration { __safeDI_storage.holder }
			        public var value: (() -> Value)? { __safeDI_storage.value }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                holder: __safeDI_Holder_MockConfiguration,
			                value: (() -> Value)?
			            ) {
			                self.holder = holder
			                self.value = value
			            }

			            let holder: __safeDI_Holder_MockConfiguration
			            let value: (() -> Value)?
			        }
			    }

			    public static func mock(
			        value: LazilyInstantiated<Value>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        Screen.__safeDI_mock(value: value, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        value: LazilyInstantiated<Value>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_value(safeDIOverrides: (() -> Value)?) -> Value {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Value() }
			        }
			        func __safeDI_holder(safeDIOverrides: __safeDI_Holder_MockConfiguration) -> Holder {
			            let value = LazilyInstantiated<Value> {
			                __safeDI_value(safeDIOverrides: safeDIOverrides.value)
			            }
			            return Holder.__safeDI_init(value: value, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
			        let value = if let value { value } else { LazilyInstantiated<Value> {
			            __safeDI_value(safeDIOverrides: safeDIOverrides.value)
			        } }
			        return Screen(value: value, holder: holder)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_mock_01146E1FCA0D22E4 {}
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_childBuildsOwnValueWithoutReadingPromotedValue_whenRootReadsPromotedValueThroughSharedFunctionFirst() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Value: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Owner: Instantiable {
				    public init(value: LazilyInstantiated<Value>) {
				        self.value = value
				    }

				    @Instantiated let value: LazilyInstantiated<Value>
				}
				""",
				"""
				@Instantiable
				public final class Reader: Instantiable {
				    public init(value: LazilyInstantiated<Value>) {
				        self.value = value
				    }

				    @Received let value: LazilyInstantiated<Value>
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    public init(reader: Reader, owner: Owner) {
				        self.reader = reader
				        self.owner = owner
				    }

				    @Instantiated let reader: Reader
				    @Instantiated let owner: Owner
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Owner` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Owner_MockConfiguration {
			    public init(
			        value: (() -> Value)? = nil,
			        _ safeDIBuilder: ((LazilyInstantiated<Value>) -> Owner)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            value: value,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var value: (() -> Value)? { __safeDI_storage.value }
			    /// Overrides how `Owner` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((LazilyInstantiated<Value>) -> Owner)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            value: (() -> Value)?,
			            safeDIBuilder: ((LazilyInstantiated<Value>) -> Owner)?
			        ) {
			            self.value = value
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let value: (() -> Value)?
			        let safeDIBuilder: ((LazilyInstantiated<Value>) -> Owner)?
			    }
			}

			extension Owner {
			    static func __safeDI_init(value: LazilyInstantiated<Value>, safeDIBuilder: ((LazilyInstantiated<Value>) -> Owner)?) -> Owner {
			        if let safeDIBuilder { safeDIBuilder(value) } else { Owner(value: value) }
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
			            value: (() -> Value)? = nil,
			            reader: ((LazilyInstantiated<Value>) -> Reader)? = nil,
			            owner: __safeDI_Owner_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                value: value,
			                reader: reader,
			                owner: owner
			            )
			        }

			        public var value: (() -> Value)? { __safeDI_storage.value }
			        public var reader: ((LazilyInstantiated<Value>) -> Reader)? { __safeDI_storage.reader }
			        public var owner: __safeDI_Owner_MockConfiguration { __safeDI_storage.owner }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                value: (() -> Value)?,
			                reader: ((LazilyInstantiated<Value>) -> Reader)?,
			                owner: __safeDI_Owner_MockConfiguration
			            ) {
			                self.value = value
			                self.reader = reader
			                self.owner = owner
			            }

			            let value: (() -> Value)?
			            let reader: ((LazilyInstantiated<Value>) -> Reader)?
			            let owner: __safeDI_Owner_MockConfiguration
			        }
			    }

			    public static func mock(
			        value: LazilyInstantiated<Value>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        Screen.__safeDI_mock(value: value, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        value: LazilyInstantiated<Value>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_value(safeDIOverrides: (() -> Value)?) -> Value {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Value() }
			        }
			        let value = if let value { value } else { LazilyInstantiated<Value> {
			            __safeDI_value(safeDIOverrides: safeDIOverrides.value)
			        } }
			        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(value) } else { Reader(value: value) }
			        func __safeDI_owner(safeDIOverrides: __safeDI_Owner_MockConfiguration) -> Owner {
			            let value = LazilyInstantiated<Value> {
			                __safeDI_value(safeDIOverrides: safeDIOverrides.value)
			            }
			            return Owner.__safeDI_init(value: value, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let owner: Owner = __safeDI_owner(safeDIOverrides: safeDIOverrides.owner)
			        return Screen(reader: reader, owner: owner)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_mock_01146E1FCA0D22E4 {}
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rootReadsPromotedSendableValueFirst_whenChildBuildsOwnSendableValueThroughSharedFunctionFirst() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Value: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Holder: Instantiable {
				    public init(value: SendableLazilyInstantiated<Value>) {
				        self.value = value
				    }

				    @Instantiated let value: SendableLazilyInstantiated<Value>
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    public init(value: SendableLazilyInstantiated<Value>, holder: Holder) {
				        self.value = value
				        self.holder = holder
				    }

				    @Received let value: SendableLazilyInstantiated<Value>
				    @Instantiated let holder: Holder
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Holder` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Holder_MockConfiguration {
			    public init(
			        value: (@Sendable () -> Value)? = nil,
			        _ safeDIBuilder: ((SendableLazilyInstantiated<Value>) -> Holder)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            value: value,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var value: (@Sendable () -> Value)? { __safeDI_storage.value }
			    /// Overrides how `Holder` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((SendableLazilyInstantiated<Value>) -> Holder)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            value: (@Sendable () -> Value)?,
			            safeDIBuilder: ((SendableLazilyInstantiated<Value>) -> Holder)?
			        ) {
			            self.value = value
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let value: (@Sendable () -> Value)?
			        let safeDIBuilder: ((SendableLazilyInstantiated<Value>) -> Holder)?
			    }
			}

			extension Holder {
			    static func __safeDI_init(value: SendableLazilyInstantiated<Value>, safeDIBuilder: ((SendableLazilyInstantiated<Value>) -> Holder)?) -> Holder {
			        if let safeDIBuilder { safeDIBuilder(value) } else { Holder(value: value) }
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
			            holder: __safeDI_Holder_MockConfiguration = .init(),
			            value: (@Sendable () -> Value)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                holder: holder,
			                value: value
			            )
			        }

			        public var holder: __safeDI_Holder_MockConfiguration { __safeDI_storage.holder }
			        public var value: (@Sendable () -> Value)? { __safeDI_storage.value }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                holder: __safeDI_Holder_MockConfiguration,
			                value: (@Sendable () -> Value)?
			            ) {
			                self.holder = holder
			                self.value = value
			            }

			            let holder: __safeDI_Holder_MockConfiguration
			            let value: (@Sendable () -> Value)?
			        }
			    }

			    public static func mock(
			        value: SendableLazilyInstantiated<Value>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        Screen.__safeDI_mock(value: value, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        value: SendableLazilyInstantiated<Value>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        @Sendable nonisolated func __safeDI_value(safeDIOverrides: (@Sendable () -> Value)?) -> Value {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Value() }
			        }
			        func __safeDI_holder(safeDIOverrides: __safeDI_Holder_MockConfiguration) -> Holder {
			            let __safeDI_value__safeDIBuilder = safeDIOverrides.value
			            let value = SendableLazilyInstantiated<Value> {
			                __safeDI_value(safeDIOverrides: __safeDI_value__safeDIBuilder)
			            }
			            return Holder.__safeDI_init(value: value, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
			        let __safeDI_value__safeDIBuilder = safeDIOverrides.value
			        let value = if let value { value } else { SendableLazilyInstantiated<Value> {
			            __safeDI_value(safeDIOverrides: __safeDI_value__safeDIBuilder)
			        } }
			        return Screen(value: value, holder: holder)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_mock_5EF076478FDB0CB6 {}
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_childBuildsOwnSendableValueWithoutReadingPromotedValue_whenRootReadsPromotedSendableValueThroughSharedFunctionFirst() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Value: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Owner: Instantiable {
				    public init(value: SendableLazilyInstantiated<Value>) {
				        self.value = value
				    }

				    @Instantiated let value: SendableLazilyInstantiated<Value>
				}
				""",
				"""
				@Instantiable
				public final class Reader: Instantiable {
				    public init(value: SendableLazilyInstantiated<Value>) {
				        self.value = value
				    }

				    @Received let value: SendableLazilyInstantiated<Value>
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    public init(reader: Reader, owner: Owner) {
				        self.reader = reader
				        self.owner = owner
				    }

				    @Instantiated let reader: Reader
				    @Instantiated let owner: Owner
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Owner` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Owner_MockConfiguration {
			    public init(
			        value: (@Sendable () -> Value)? = nil,
			        _ safeDIBuilder: ((SendableLazilyInstantiated<Value>) -> Owner)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            value: value,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var value: (@Sendable () -> Value)? { __safeDI_storage.value }
			    /// Overrides how `Owner` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((SendableLazilyInstantiated<Value>) -> Owner)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            value: (@Sendable () -> Value)?,
			            safeDIBuilder: ((SendableLazilyInstantiated<Value>) -> Owner)?
			        ) {
			            self.value = value
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let value: (@Sendable () -> Value)?
			        let safeDIBuilder: ((SendableLazilyInstantiated<Value>) -> Owner)?
			    }
			}

			extension Owner {
			    static func __safeDI_init(value: SendableLazilyInstantiated<Value>, safeDIBuilder: ((SendableLazilyInstantiated<Value>) -> Owner)?) -> Owner {
			        if let safeDIBuilder { safeDIBuilder(value) } else { Owner(value: value) }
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
			            value: (@Sendable () -> Value)? = nil,
			            reader: ((SendableLazilyInstantiated<Value>) -> Reader)? = nil,
			            owner: __safeDI_Owner_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                value: value,
			                reader: reader,
			                owner: owner
			            )
			        }

			        public var value: (@Sendable () -> Value)? { __safeDI_storage.value }
			        public var reader: ((SendableLazilyInstantiated<Value>) -> Reader)? { __safeDI_storage.reader }
			        public var owner: __safeDI_Owner_MockConfiguration { __safeDI_storage.owner }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                value: (@Sendable () -> Value)?,
			                reader: ((SendableLazilyInstantiated<Value>) -> Reader)?,
			                owner: __safeDI_Owner_MockConfiguration
			            ) {
			                self.value = value
			                self.reader = reader
			                self.owner = owner
			            }

			            let value: (@Sendable () -> Value)?
			            let reader: ((SendableLazilyInstantiated<Value>) -> Reader)?
			            let owner: __safeDI_Owner_MockConfiguration
			        }
			    }

			    public static func mock(
			        value: SendableLazilyInstantiated<Value>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        Screen.__safeDI_mock(value: value, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        value: SendableLazilyInstantiated<Value>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        let __safeDI_value__safeDIBuilder = safeDIOverrides.value
			        @Sendable nonisolated func __safeDI_value(safeDIOverrides: (@Sendable () -> Value)?) -> Value {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Value() }
			        }
			        let value = if let value { value } else { SendableLazilyInstantiated<Value> {
			            __safeDI_value(safeDIOverrides: __safeDI_value__safeDIBuilder)
			        } }
			        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(value) } else { Reader(value: value) }
			        func __safeDI_owner(safeDIOverrides: __safeDI_Owner_MockConfiguration) -> Owner {
			            let __safeDI_value__safeDIBuilder = safeDIOverrides.value
			            let value = SendableLazilyInstantiated<Value> {
			                __safeDI_value(safeDIOverrides: __safeDI_value__safeDIBuilder)
			            }
			            return Owner.__safeDI_init(value: value, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let owner: Owner = __safeDI_owner(safeDIOverrides: safeDIOverrides.owner)
			        return Screen(reader: reader, owner: owner)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_mock_5EF076478FDB0CB6 {}
			}
			#endif
			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
