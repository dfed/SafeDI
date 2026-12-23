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

/// A mock reads no value it cannot send inside a `@Sendable` function, as 2.4.5's mocks do: a value `mock()` binds that
/// a promoted `Sendable` builder's tree receives is reported, and a property instantiated only if available that nothing
/// fulfills is bound `nil` there.
struct SafeDIToolMockSendableReceiveTests: ~Copyable {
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
	mutating func mock_throwsSendableCaptureError_whenPromotedSendableBuildersTreeReceivesOtherFormOfItsLabel() async {
		// `Screen`’s mock promotes `widgetBuilder: SendableInstantiator<Widget>`, whose tree receives `widgetBuilder` only if
		// available as an `Instantiator<Widget>`, which `mock()` binds: the `@Sendable` function cannot capture it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Widget.swift"]):7:5: error: @Received property `widgetBuilder: Instantiator<Widget>?` cannot be received inside a `@Sendable` function in chain: Screen -> Widget. SafeDI builds `widgetBuilder: SendableInstantiator<Widget>` on `Screen` in a `@Sendable` function, which cannot capture `widgetBuilder: Instantiator<Widget>?`, which the tree of `Screen` receives from outside it, because `Instantiator<Widget>` is not `Sendable`. Declare `widgetBuilder` as `SendableInstantiator<Widget>` where it is declared and where it is received as `Instantiator<Widget>` to fix. `SendableInstantiator<Widget>` builds `Widget` in a `@Sendable` function, so what the tree of `Widget` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `widgetBuilder` on `Screen` as `Instantiator<Widget>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(widgetBuilder: SendableInstantiator<Widget>) {
					        self.widgetBuilder = widgetBuilder
					    }

					    @Received let widgetBuilder: SendableInstantiator<Widget>
					}
					""",
					"""
					@Instantiable
					public final class Widget: Instantiable, @unchecked Sendable {
					    public init(widgetBuilder: Instantiator<Widget>?) {
					        self.widgetBuilder = widgetBuilder
					    }

					    @Received(onlyIfAvailable: true) let widgetBuilder: Instantiator<Widget>?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsUnavailableDependencyNil_whenSharedTypeIsBuiltInsideSendableFunction() async throws {
		// `T5` is built by every mock, so its records are shared, and `Root`’s mock builds it both outside and inside the
		// `@Sendable` function of `v3`: inside, its `v3: Q?`, which nothing fulfills, is `nil`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"public protocol Q {}",
			Self.type("T4", attributes: "(generateMock: true)", "@Instantiated let v3: Instantiator<T5>"),
			Self.type("T5", attributes: "(generateMock: true)", "@Instantiated(onlyIfAvailable: true) let v3: Q?"),
			Self.type("Root", attributes: "(generateMock: true)", "@Instantiated let v1: T4", "@Instantiated let v3: SendableInstantiator<T3>"),
			Self.type("T3", "@Forwarded let v3: T4?", "@Instantiated let v2: LazilyInstantiated<T5>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            v1: T4.SafeDIMockConfiguration = .init(),
		            v3: T3.SafeDIMockConfiguration = .init(),
		            v3_Q: Q? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                v1: v1,
		                v3: v3
		            )
		            self.v3_Q = v3_Q
		        }

		        var v1: T4.SafeDIMockConfiguration { __safeDI_storage.v1 }
		        var v3: T3.SafeDIMockConfiguration { __safeDI_storage.v3 }
		        let v3_Q: Q?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                v1: T4.SafeDIMockConfiguration,
		                v3: T3.SafeDIMockConfiguration
		            ) {
		                self.v1 = v1
		                self.v3 = v3
		            }

		            let v1: T4.SafeDIMockConfiguration
		            let v3: T3.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let v3_Q: Q? = safeDIOverrides.v3_Q
		        func __safeDI_v3(safeDIBuilder: ((Q?) -> T5)?) -> T5 {
		            let v3: Q? = v3_Q
		            return if let safeDIBuilder { safeDIBuilder(v3) } else { T5(v3: v3) }
		        }
		        func __safeDI_v1(safeDIOverrides: T4.SafeDIMockConfiguration) -> T4 {
		            let v3 = Instantiator<T5> {
		                __safeDI_v3(safeDIBuilder: safeDIOverrides.v3)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v3) } else { T4(v3: v3) }
		        }
		        let v1: T4 = __safeDI_v1(safeDIOverrides: safeDIOverrides.v1)
		        @Sendable nonisolated func __safeDI_v2(safeDIBuilder: (@Sendable (Q?) -> T5)?) -> T5 {
		            let v3: Q? = v3_Q
		            return if let safeDIBuilder { safeDIBuilder(v3) } else { T5(v3: v3) }
		        }
		        @Sendable nonisolated func __safeDI_v3_(v3: T4?, safeDIOverrides: T3.SafeDIMockConfiguration) -> T3 {
		            let v2 = LazilyInstantiated<T5> {
		                __safeDI_v2(safeDIBuilder: safeDIOverrides.v2)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v3, v2) } else { T3(v3: v3, v2: v2) }
		        }
		        let __safeDI_v3__overrides = safeDIOverrides.v3
		        let v3 = SendableInstantiator<T3> {
		            __safeDI_v3_(v3: $0, safeDIOverrides: __safeDI_v3__overrides)
		        }
		        return Root(v1: v1, v3: v3)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	mutating func mock_bindsEachUnavailableDependencyNil_whenSharedTypeBuiltInsideSendableFunctionHasTwo() async throws {
		// As above with a second unavailable dependency, `v4: R?`, beside `v3: Q?` on `T5`: the question about the second
		// reads the answer the first found for `T5`, and both are `nil` inside the `@Sendable` function.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"public protocol Q {}",
			"public protocol R {}",
			Self.type("T4", attributes: "(generateMock: true)", "@Instantiated let v3: Instantiator<T5>"),
			Self.type("T5", attributes: "(generateMock: true)", "@Instantiated(onlyIfAvailable: true) let v3: Q?", "@Instantiated(onlyIfAvailable: true) let v4: R?"),
			Self.type("Root", attributes: "(generateMock: true)", "@Instantiated let v1: T4", "@Instantiated let v3: SendableInstantiator<T3>"),
			Self.type("T3", "@Forwarded let v3: T4?", "@Instantiated let v2: LazilyInstantiated<T5>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            v1: T4.SafeDIMockConfiguration = .init(),
		            v3: T3.SafeDIMockConfiguration = .init(),
		            v3_Q: Q? = nil,
		            v4: R? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                v1: v1,
		                v3: v3
		            )
		            self.v3_Q = v3_Q
		            self.v4 = v4
		        }

		        var v1: T4.SafeDIMockConfiguration { __safeDI_storage.v1 }
		        var v3: T3.SafeDIMockConfiguration { __safeDI_storage.v3 }
		        let v3_Q: Q?
		        let v4: R?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                v1: T4.SafeDIMockConfiguration,
		                v3: T3.SafeDIMockConfiguration
		            ) {
		                self.v1 = v1
		                self.v3 = v3
		            }

		            let v1: T4.SafeDIMockConfiguration
		            let v3: T3.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let v3_Q: Q? = safeDIOverrides.v3_Q
		        let v4: R? = safeDIOverrides.v4
		        func __safeDI_v3(v4_above: R?, safeDIBuilder: ((Q?, R?) -> T5)?) -> T5 {
		            let v3: Q? = v3_Q
		            let v4: R? = v4_above
		            return if let safeDIBuilder { safeDIBuilder(v3, v4) } else { T5(v3: v3, v4: v4) }
		        }
		        func __safeDI_v1(safeDIOverrides: T4.SafeDIMockConfiguration) -> T4 {
		            let v3 = Instantiator<T5> {
		                __safeDI_v3(v4_above: v4, safeDIBuilder: safeDIOverrides.v3)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v3) } else { T4(v3: v3) }
		        }
		        let v1: T4 = __safeDI_v1(safeDIOverrides: safeDIOverrides.v1)
		        @Sendable nonisolated func __safeDI_v2(v4_above: R?, safeDIBuilder: (@Sendable (Q?, R?) -> T5)?) -> T5 {
		            let v3: Q? = v3_Q
		            let v4: R? = v4_above
		            return if let safeDIBuilder { safeDIBuilder(v3, v4) } else { T5(v3: v3, v4: v4) }
		        }
		        @Sendable nonisolated func __safeDI_v3_(v3: T4?, safeDIOverrides: T3.SafeDIMockConfiguration) -> T3 {
		            let v2 = LazilyInstantiated<T5> {
		                __safeDI_v2(v4_above: v4, safeDIBuilder: safeDIOverrides.v2)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v3, v2) } else { T3(v3: v3, v2: v2) }
		        }
		        let __safeDI_v3__overrides = safeDIOverrides.v3
		        let v3 = SendableInstantiator<T3> {
		            __safeDI_v3_(v3: $0, safeDIOverrides: __safeDI_v3__overrides)
		        }
		        return Root(v1: v1, v3: v3)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func type(_ name: String, attributes: String = "", _ declarations: String...) -> String {
		let type = seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", @unchecked Sendable")
		guard !attributes.isEmpty else { return type }
		return "@Instantiable\(attributes)" + type.dropFirst("@Instantiable".count)
	}
}
