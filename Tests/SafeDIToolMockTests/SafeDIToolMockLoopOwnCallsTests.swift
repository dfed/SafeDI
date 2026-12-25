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

/// A mock's loop of builders hands each call of a member's function what that function takes: the mock root binds a
/// member that only a sibling's call reads, a member that makes itself again hands its own call the overrides its function
/// was handed, and a member's `_received` function written below the root hands its own call again the values of that
/// body it takes. Each mock compiles, as 2.4.5's does.
struct SafeDIToolMockLoopOwnCallsTests: ~Copyable {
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
	mutating func mock_bindsLoopMemberAtRoot_whenOnlyLazySiblingsCallReadsIt() async throws {
		// `T3`'s mock promotes `t2Builder`, whose tree receives `t1Builder`, so the root's loop holds both; only the call of
		// `t4`'s function reads `t1Builder`, which the root still binds.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("T1", "@Instantiated let t3Builder: Instantiator<T3>", "@Instantiated let t1Builder: Instantiator<T1>"),
			Self.type("T2", "@Received let t1Builder: Instantiator<T1>"),
			Self.type("T3", attributes: "(generateMock: true)", "@Instantiated let t4: LazilyInstantiated<T4>", "@Received let t2Builder: Instantiator<T2>"),
			Self.type("T4", "@Instantiated let t3Builder: Instantiator<T3>", "@Received let t1Builder: Instantiator<T1>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["T3+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension T3 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t2Builder: ((Instantiator<T1>) -> T2)? = nil,
		            t1Builder: T1.SafeDIMockConfiguration = .init(),
		            t4: T4.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t2Builder: t2Builder,
		                t1Builder: t1Builder,
		                t4: t4
		            )
		        }

		        var t2Builder: ((Instantiator<T1>) -> T2)? { __safeDI_storage.t2Builder }
		        var t1Builder: T1.SafeDIMockConfiguration { __safeDI_storage.t1Builder }
		        var t4: T4.SafeDIMockConfiguration { __safeDI_storage.t4 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t2Builder: ((Instantiator<T1>) -> T2)?,
		                t1Builder: T1.SafeDIMockConfiguration,
		                t4: T4.SafeDIMockConfiguration
		            ) {
		                self.t2Builder = t2Builder
		                self.t1Builder = t1Builder
		                self.t4 = t4
		            }

		            let t2Builder: ((Instantiator<T1>) -> T2)?
		            let t1Builder: T1.SafeDIMockConfiguration
		            let t4: T4.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T3 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t2Builder(__safeDI_T3_loopConfiguration: SafeDIOverrides) -> T2 {
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder_received(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_T3_loopConfiguration.t1Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.t2Builder { safeDIBuilder(t1Builder) } else { T2(t1Builder: t1Builder) }
		        }
		        func __safeDI_t2Builder_received(__safeDI_T3_loopConfiguration: SafeDIOverrides) -> T2 {
		            __safeDI_t2Builder(__safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t1Builder_received(__safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T1 {
		            __safeDI_t1Builder(__safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t1Builder(__safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T1 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		            }
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder_received(__safeDI_entered: __safeDI_entered.entering(2, T1.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(t2Builder: t2Builder, t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t1Builder) } else { T1(t3Builder: t3Builder, t1Builder: t1Builder) }
		        }
		        func __safeDI_t3Builder(t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> T3 {
		            let t4 = LazilyInstantiated<T4> { __safeDI_t4(t1Builder: t1Builder, t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t4)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4, t2Builder) } else { T3(t4: t4, t2Builder: t2Builder) }
		        }
		        func __safeDI_t4(t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>, __safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>) -> T4 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(t2Builder: t2Builder, t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t1Builder) } else { T4(t3Builder: t3Builder, t1Builder: t1Builder) }
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_received(__safeDI_T3_loopConfiguration: safeDIOverrides)
		        }
		        let t1Builder = Instantiator<T1> {
		            __safeDI_t1Builder_received(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t1Builder), __safeDI_T3_loopConfiguration: safeDIOverrides)
		        }
		        let t4 = LazilyInstantiated<T4> { __safeDI_t4(t1Builder: t1Builder, t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t4)) }
		        return T3(t4: t4, t2Builder: t2Builder)
		    }
		}
		#endif

		#if DEBUG
		extension T3 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t4: T4.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<T4>, Instantiator<T2>) -> T3)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t4: t4,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t4: T4.SafeDIMockConfiguration { __safeDI_storage.t4 }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<T4>, Instantiator<T2>) -> T3)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t4: T4.SafeDIMockConfiguration,
		                safeDIBuilder: ((LazilyInstantiated<T4>, Instantiator<T2>) -> T3)?
		            ) {
		                self.t4 = t4
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t4: T4.SafeDIMockConfiguration
		            let safeDIBuilder: ((LazilyInstantiated<T4>, Instantiator<T2>) -> T3)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["T3+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOwnOverridesToMemberMakingItselfAgain_whenItsCopyTakesNoLevel() async throws {
		// `T2`'s copy under `T1` makes only itself again and takes no level of the root's loop: its own call hands it the
		// overrides its function was handed.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("T1", "@Instantiated let t2Builder: Instantiator<T2>"),
			Self.type("T2", attributes: "(generateMock: true)", "@Received let t3Builder: Instantiator<T3>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
			Self.type("T3", "@Instantiated let t1Builder: Instantiator<T1>", "@Received let t2Builder: Instantiator<T2>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["T2+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension T2 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t3Builder: T3.SafeDIMockConfiguration = .init(),
		            t2Builder: ((Instantiator<T3>, Instantiator<T2>?) -> T2)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t3Builder: t3Builder,
		                t2Builder: t2Builder
		            )
		        }

		        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
		        var t2Builder: ((Instantiator<T3>, Instantiator<T2>?) -> T2)? { __safeDI_storage.t2Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t3Builder: T3.SafeDIMockConfiguration,
		                t2Builder: ((Instantiator<T3>, Instantiator<T2>?) -> T2)?
		            ) {
		                self.t3Builder = t3Builder
		                self.t2Builder = t2Builder
		            }

		            let t3Builder: T3.SafeDIMockConfiguration
		            let t2Builder: ((Instantiator<T3>, Instantiator<T2>?) -> T2)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T2 {
		        func __safeDI_t3Builder(safeDIOverrides: T3.SafeDIMockConfiguration, __safeDI_T2_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_(safeDIOverrides: __safeDI_T2_loopConfiguration.t2Builder, __safeDI_T2_loopConfiguration: __safeDI_T2_loopConfiguration)
		            }
		            let t3Builder = Instantiator<T3> {
		                __safeDI_t3Builder(safeDIOverrides: __safeDI_T2_loopConfiguration.t3Builder, __safeDI_T2_loopConfiguration: __safeDI_T2_loopConfiguration)
		            }
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder(t3Builder: t3Builder, safeDIOverrides: safeDIOverrides.t1Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t1Builder, t2Builder) } else { T3(t1Builder: t1Builder, t2Builder: t2Builder) }
		        }
		        func __safeDI_t2Builder_(safeDIOverrides: ((Instantiator<T3>, Instantiator<T2>?) -> T2)?, __safeDI_T2_loopConfiguration: SafeDIOverrides) -> T2 {
		            let t3Builder = Instantiator<T3> {
		                __safeDI_t3Builder(safeDIOverrides: __safeDI_T2_loopConfiguration.t3Builder, __safeDI_T2_loopConfiguration: __safeDI_T2_loopConfiguration)
		            }
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_(safeDIOverrides: __safeDI_T2_loopConfiguration.t2Builder, __safeDI_T2_loopConfiguration: __safeDI_T2_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t3Builder, t2Builder) } else { T2(t3Builder: t3Builder, t2Builder: t2Builder) }
		        }
		        func __safeDI_t1Builder(t3Builder: Instantiator<T3>, safeDIOverrides: T1.SafeDIMockConfiguration) -> T1 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(t3Builder: t3Builder, safeDIOverrides: safeDIOverrides.t2Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t2Builder) } else { T1(t2Builder: t2Builder) }
		        }
		        func __safeDI_t2Builder(t3Builder: Instantiator<T3>, safeDIOverrides: ((Instantiator<T3>, Instantiator<T2>?) -> T2)?) -> T2 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(t3Builder: t3Builder, safeDIOverrides: safeDIOverrides)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t3Builder, t2Builder) } else { T2(t3Builder: t3Builder, t2Builder: t2Builder) }
		        }
		        let t3Builder = Instantiator<T3> {
		            __safeDI_t3Builder(safeDIOverrides: safeDIOverrides.t3Builder, __safeDI_T2_loopConfiguration: safeDIOverrides)
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_(safeDIOverrides: safeDIOverrides.t2Builder, __safeDI_T2_loopConfiguration: safeDIOverrides)
		        }
		        return T2(t3Builder: t3Builder, t2Builder: t2Builder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["T2+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsBodyValuesToReceivedFunctionsOwnCall_whenBodyBelowRootWritesIt() async throws {
		// `T2`'s body writes `t4Builder`'s `_received` function, declared where every function is, which takes `T2`'s
		// `t2Builder`: its own call of itself hands it the value it was handed.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("T1", attributes: "(generateMock: true)", "@Instantiated let t4: T4", "@Received let t4Builder: Instantiator<T4>"),
			Self.type("T2", "@Instantiated let t4Builder: Instantiator<T4>"),
			Self.type("T4", "@Instantiated let t1Builder: Instantiator<T1>", "@Received let t2Builder: Instantiator<T2>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["T1+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension T1 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t2Builder: T2.SafeDIMockConfiguration = .init(),
		            t4Builder: T4.SafeDIMockConfiguration = .init(),
		            t4: T4.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t2Builder: t2Builder,
		                t4Builder: t4Builder,
		                t4: t4
		            )
		        }

		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
		        var t4Builder: T4.SafeDIMockConfiguration { __safeDI_storage.t4Builder }
		        var t4: T4.SafeDIMockConfiguration { __safeDI_storage.t4 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t2Builder: T2.SafeDIMockConfiguration,
		                t4Builder: T4.SafeDIMockConfiguration,
		                t4: T4.SafeDIMockConfiguration
		            ) {
		                self.t2Builder = t2Builder
		                self.t4Builder = t4Builder
		                self.t4 = t4
		            }

		            let t2Builder: T2.SafeDIMockConfiguration
		            let t4Builder: T4.SafeDIMockConfiguration
		            let t4: T4.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T1 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t2Builder(safeDIOverrides: T2.SafeDIMockConfiguration) -> T2 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(safeDIOverrides: safeDIOverrides)
		            }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder_received(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t4Builder), __safeDI_entered_t4Builder: __safeDI_entered.enteringNearest(safeDIOverrides.t4Builder), t2Builder: t2Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t4Builder) } else { T2(t4Builder: t4Builder) }
		        }
		        func __safeDI_t4Builder(t2Builder: Instantiator<T2>, t4Builder: Instantiator<T4>, __safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>) -> T4 {
		            let t1Builder = Instantiator<T1> { __safeDI_t1Builder(t4Builder: t4Builder, t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(1, T1.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t1Builder, t2Builder) } else { T4(t1Builder: t1Builder, t2Builder: t2Builder) }
		        }
		        func __safeDI_t1Builder(t4Builder: Instantiator<T4>, t2Builder: Instantiator<T2>, __safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>) -> T1 {
		            let t4: T4 = __safeDI_t4Builder(t2Builder: t2Builder, t4Builder: t4Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t4, nearestOfType: true))
		            return T1(t4: t4, t4Builder: t4Builder)
		        }
		        func __safeDI_t4Builder_received(__safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>, __safeDI_entered_t4Builder: __safeDI_Entered<T4.SafeDIMockConfiguration>, t2Builder: Instantiator<T2>) -> T4 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder_received(__safeDI_entered: __safeDI_entered_t4Builder, __safeDI_entered_t4Builder: __safeDI_entered_t4Builder, t2Builder: t2Builder)
		            }
		            return __safeDI_t4Builder(t2Builder: t2Builder, t4Builder: t4Builder, __safeDI_entered: __safeDI_entered)
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder(safeDIOverrides: safeDIOverrides.t2Builder)
		        }
		        func __safeDI_t4Builder_received_(__safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>, __safeDI_entered_t4Builder: __safeDI_Entered<T4.SafeDIMockConfiguration>) -> T4 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder_received_(__safeDI_entered: __safeDI_entered_t4Builder, __safeDI_entered_t4Builder: __safeDI_entered_t4Builder)
		            }
		            return __safeDI_t4Builder(t2Builder: t2Builder, t4Builder: t4Builder, __safeDI_entered: __safeDI_entered)
		        }
		        let t4Builder = Instantiator<T4> {
		            __safeDI_t4Builder_received_(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t4Builder), __safeDI_entered_t4Builder: __safeDI_entered.enteringNearest(safeDIOverrides.t4Builder))
		        }
		        let t4: T4 = __safeDI_t4Builder(t2Builder: t2Builder, t4Builder: t4Builder, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t4, nearestOfType: true))
		        return T1(t4: t4, t4Builder: t4Builder)
		    }
		}
		#endif

		#if DEBUG
		extension T1 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t4: T4.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((T4, Instantiator<T4>) -> T1)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t4: t4,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t4: T4.SafeDIMockConfiguration { __safeDI_storage.t4 }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((T4, Instantiator<T4>) -> T1)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t4: T4.SafeDIMockConfiguration,
		                safeDIBuilder: ((T4, Instantiator<T4>) -> T1)?
		            ) {
		                self.t4 = t4
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t4: T4.SafeDIMockConfiguration
		            let safeDIBuilder: ((T4, Instantiator<T4>) -> T1)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["T1+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func type(_ name: String, attributes: String = "", _ declarations: String...) -> String {
		let type = seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
		guard !attributes.isEmpty else { return type }
		return "@Instantiable\(attributes)" + type.dropFirst("@Instantiable".count)
	}
}
