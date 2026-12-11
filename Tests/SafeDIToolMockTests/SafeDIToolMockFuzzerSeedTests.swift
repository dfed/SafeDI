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

/// Graphs the graph fuzzer drew, each generated whole and compiled, so that a change to how a mock configures a cycle
/// shows in their output.
struct SafeDIToolMockFuzzerSeedTests: ~Copyable {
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

	/// Graph fuzzer seed 8048674 as drawn. The compile verifier compiles every file it generates.
	@Test
	mutating func mock_generatesEveryFileAsPinned_whenFuzzerSeed8048674IsAsDrawn() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: [
				"S8048674_Leaf.swift": """
				@Instantiable
				public final class S8048674_Leaf: Instantiable {
					public init() {}
				}

				""",
				"S8048674_Root2.swift": """
				@Instantiable(isRoot: true)
				public final class S8048674_Root2: Instantiable {
					public init(anyT1Builder: ErasedInstantiator<S8048674_T0, S8048674_AnyT1>) {
						self.anyT1Builder = anyT1Builder
					}

					@Instantiated(fulfilledByType: "S8048674_T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<S8048674_T0, S8048674_AnyT1>
				}

				""",
				"S8048674_T0.swift": """
				@Instantiable
				public final class S8048674_T0: Instantiable, S8048674_T0Protocol {
					public init(t5Builder: Instantiator<S8048674_T5>, t2Builder: Instantiator<S8048674_T2>) {
						self.t5Builder = t5Builder
						self.t2Builder = t2Builder
					}

					@Instantiated let t5Builder: Instantiator<S8048674_T5>
					@Instantiated let t2Builder: Instantiator<S8048674_T2>
				}

				public protocol S8048674_T0Protocol: AnyObject {}
				""",
				"S8048674_T1.swift": """
				@Instantiable
				public final class S8048674_T1: Instantiable, S8048674_T1Protocol {
					public init(t0: S8048674_T0) {
						self.t0 = t0
					}
					@Forwarded let t0: S8048674_T0

				}

				public protocol S8048674_T1Protocol: AnyObject {}

				public final class S8048674_AnyT1 {
					public init(_ value: S8048674_T1) {
						self.value = value
					}

					public let value: S8048674_T1
				}

				""",
				"S8048674_T2.swift": """
				@Instantiable
				public final class S8048674_T2: Instantiable, S8048674_T2Protocol {
					public init(t1Builder: Instantiator<S8048674_T1>) {
						self.t1Builder = t1Builder
					}

					@Instantiated let t1Builder: Instantiator<S8048674_T1>
				}

				public protocol S8048674_T2Protocol: AnyObject {}
				""",
				"S8048674_T3.swift": """
				@Instantiable
				public final class S8048674_T3: Instantiable, S8048674_T3Protocol {
					public init(t2Builder: Instantiator<S8048674_T0>, anyT1Builder: ErasedInstantiator<S8048674_T0, S8048674_AnyT1>) {
						self.t2Builder = t2Builder
						self.anyT1Builder = anyT1Builder
					}

					@Instantiated let t2Builder: Instantiator<S8048674_T0>
					@Received let anyT1Builder: ErasedInstantiator<S8048674_T0, S8048674_AnyT1>
				}

				public protocol S8048674_T3Protocol: AnyObject {}
				""",
				"S8048674_T4.swift": """
				@Instantiable
				public final class S8048674_T4: Instantiable, S8048674_T4Protocol {
					public init() {}
				}

				public protocol S8048674_T4Protocol: AnyObject {}

				public final class S8048674_AnyT4 {
					public init(_ value: S8048674_T4) {
						self.value = value
					}

					public let value: S8048674_T4
				}

				""",
				"S8048674_T5.swift": """
				@Instantiable(generateMock: true)
				public final class S8048674_T5: Instantiable, S8048674_T5Protocol {
					public init(t3Builder: Instantiator<S8048674_T3>) {
						self.t3Builder = t3Builder
					}

					@Instantiated let t3Builder: Instantiator<S8048674_T3>
				}

				public protocol S8048674_T5Protocol: AnyObject {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles.map { Set($0.keys) } == ["S8048674_Root2+SafeDI.swift", "S8048674_T5+SafeDIMock.swift", "SafeDIMockConfiguration.swift"])
		#expect(output.dependencyTreeFiles["S8048674_Root2+SafeDI.swift"] == generatedFileHeader + """
		extension S8048674_Root2 {
		    public convenience init() {
		        func __safeDI_anyT1Builder(t0: S8048674_T0) -> S8048674_T1 {
		            S8048674_T1(t0: t0)
		        }
		        let anyT1Builder = ErasedInstantiator<S8048674_T0, S8048674_AnyT1> {
		            S8048674_AnyT1(__safeDI_anyT1Builder(t0: $0))
		        }
		        self.init(anyT1Builder: anyT1Builder)
		    }
		}
		""")
		#expect(output.mockFiles["S8048674_T5+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension S8048674_T5 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            anyT1Builder: ((S8048674_T0) -> S8048674_AnyT1)? = nil,
		            t3Builder: S8048674_T3.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                anyT1Builder: anyT1Builder,
		                t3Builder: t3Builder
		            )
		        }

		        var anyT1Builder: ((S8048674_T0) -> S8048674_AnyT1)? { __safeDI_storage.anyT1Builder }
		        var t3Builder: S8048674_T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                anyT1Builder: ((S8048674_T0) -> S8048674_AnyT1)?,
		                t3Builder: S8048674_T3.SafeDIMockConfiguration
		            ) {
		                self.anyT1Builder = anyT1Builder
		                self.t3Builder = t3Builder
		            }

		            let anyT1Builder: ((S8048674_T0) -> S8048674_AnyT1)?
		            let t3Builder: S8048674_T3.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> S8048674_T5 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_anyT1Builder(t0: S8048674_T0) -> S8048674_AnyT1 {
		            if let safeDIBuilder = safeDIOverrides.anyT1Builder { safeDIBuilder(t0) } else { S8048674_AnyT1(S8048674_T1(t0: t0)) }
		        }
		        let anyT1Builder = ErasedInstantiator<S8048674_T0, S8048674_AnyT1> {
		            __safeDI_anyT1Builder(t0: $0)
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<S8048674_T3.SafeDIMockConfiguration>) -> S8048674_T3 {
		            let t2Builder = Instantiator<S8048674_T0> { __safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(1, S8048674_T0.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder, anyT1Builder) } else { S8048674_T3(t2Builder: t2Builder, anyT1Builder: anyT1Builder) }
		        }
		        func __safeDI_t2Builder(__safeDI_entered: __safeDI_Entered<S8048674_T0.SafeDIMockConfiguration>) -> S8048674_T0 {
		            let t5Builder = Instantiator<S8048674_T5> { __safeDI_t5Builder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t5Builder)) }
		            let t2Builder = Instantiator<S8048674_T2>(__safeDI_t2Builder_)
		            return S8048674_T0(t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        func __safeDI_t5Builder(__safeDI_entered: __safeDI_Entered<S8048674_T5.SafeDIMockConfiguration>) -> S8048674_T5 {
		            let t3Builder = Instantiator<S8048674_T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t3Builder)) }
		            return S8048674_T5(t3Builder: t3Builder)
		        }
		        func __safeDI_t2Builder_() -> S8048674_T2 {
		            let t1Builder = Instantiator<S8048674_T1> {
		                __safeDI_t1Builder(t0: $0)
		            }
		            return S8048674_T2(t1Builder: t1Builder)
		        }
		        func __safeDI_t1Builder(t0: S8048674_T0) -> S8048674_T1 {
		            S8048674_T1(t0: t0)
		        }
		        let t3Builder = Instantiator<S8048674_T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t3Builder)) }
		        return S8048674_T5(t3Builder: t3Builder)
		    }
		}
		#endif

		#if DEBUG
		extension S8048674_T5 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t3Builder: S8048674_T3.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<S8048674_T3>) -> S8048674_T5)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t3Builder: t3Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t3Builder: S8048674_T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<S8048674_T3>) -> S8048674_T5)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t3Builder: S8048674_T3.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<S8048674_T3>) -> S8048674_T5)?
		            ) {
		                self.t3Builder = t3Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t3Builder: S8048674_T3.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<S8048674_T3>) -> S8048674_T5)?
		        }
		    }
		}
		#endif
		""")
		#expect(output.mockConfigurationFile == generatedFileHeader + """
		#if DEBUG
		extension S8048674_T2 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t1Builder: ((S8048674_T0) -> S8048674_T1)? = nil,
		            _ safeDIBuilder: ((Instantiator<S8048674_T1>) -> S8048674_T2)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t1Builder: t1Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t1Builder: ((S8048674_T0) -> S8048674_T1)? { __safeDI_storage.t1Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<S8048674_T1>) -> S8048674_T2)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t1Builder: ((S8048674_T0) -> S8048674_T1)?,
		                safeDIBuilder: ((Instantiator<S8048674_T1>) -> S8048674_T2)?
		            ) {
		                self.t1Builder = t1Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t1Builder: ((S8048674_T0) -> S8048674_T1)?
		            let safeDIBuilder: ((Instantiator<S8048674_T1>) -> S8048674_T2)?
		        }
		    }
		}

		extension S8048674_T0 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t5Builder: S8048674_T5.SafeDIMockConfiguration = .init(),
		            t2Builder: S8048674_T2.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<S8048674_T5>, Instantiator<S8048674_T2>) -> S8048674_T0)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t5Builder: t5Builder,
		                t2Builder: t2Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t5Builder: S8048674_T5.SafeDIMockConfiguration { __safeDI_storage.t5Builder }
		        var t2Builder: S8048674_T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<S8048674_T5>, Instantiator<S8048674_T2>) -> S8048674_T0)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t5Builder: S8048674_T5.SafeDIMockConfiguration,
		                t2Builder: S8048674_T2.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<S8048674_T5>, Instantiator<S8048674_T2>) -> S8048674_T0)?
		            ) {
		                self.t5Builder = t5Builder
		                self.t2Builder = t2Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t5Builder: S8048674_T5.SafeDIMockConfiguration
		            let t2Builder: S8048674_T2.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<S8048674_T5>, Instantiator<S8048674_T2>) -> S8048674_T0)?
		        }
		    }
		}

		extension S8048674_T3 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Instantiator<S8048674_T0>, ErasedInstantiator<S8048674_T0, S8048674_AnyT1>) -> S8048674_T3)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<S8048674_T0>, ErasedInstantiator<S8048674_T0, S8048674_AnyT1>) -> S8048674_T3)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Instantiator<S8048674_T0>, ErasedInstantiator<S8048674_T0, S8048674_AnyT1>) -> S8048674_T3)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Instantiator<S8048674_T0>, ErasedInstantiator<S8048674_T0, S8048674_AnyT1>) -> S8048674_T3)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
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
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif

		""")
	}

	/// Graph fuzzer seed 4120 of the release acceptance corpus's large graphs, as drawn: generated, every file compiled by
	/// the compile verifier.
	@Test
	mutating func mock_generatesEveryFileThatCompiles_whenFuzzerSeed4120IsAsDrawn() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: [
				"S4120_HiddenCallBadge.swift": """
				@Instantiable
				public final class S4120_HiddenCallBadge: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(hiddenCallHolder: S4120_HiddenCallHolder?) {
						self.hiddenCallHolder = hiddenCallHolder
					}

					@Received(onlyIfAvailable: true) let hiddenCallHolder: S4120_HiddenCallHolder?
				}

				""",
				"S4120_HiddenCallFirst.swift": """
				@Instantiable
				public final class S4120_HiddenCallFirst: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(hiddenCallHolderBuilder: Instantiator<S4120_HiddenCallHolder>) {
						self.hiddenCallHolderBuilder = hiddenCallHolderBuilder
					}

					@Instantiated let hiddenCallHolderBuilder: Instantiator<S4120_HiddenCallHolder>
				}

				""",
				"S4120_HiddenCallHolder.swift": """
				@Instantiable
				public final class S4120_HiddenCallHolder: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(hiddenCallBadgeBuilder: Instantiator<S4120_HiddenCallBadge>) {
						self.hiddenCallBadgeBuilder = hiddenCallBadgeBuilder
					}

					@Instantiated let hiddenCallBadgeBuilder: Instantiator<S4120_HiddenCallBadge>
				}

				""",
				"S4120_HiddenCallRoot.swift": """
				@Instantiable(generateMock: true)
				public final class S4120_HiddenCallRoot: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(hiddenCallFirst: S4120_HiddenCallFirst, hiddenCallSecond: S4120_HiddenCallSecond) {
						self.hiddenCallFirst = hiddenCallFirst
						self.hiddenCallSecond = hiddenCallSecond
					}

					@Instantiated let hiddenCallFirst: S4120_HiddenCallFirst
					@Instantiated let hiddenCallSecond: S4120_HiddenCallSecond
				}

				""",
				"S4120_HiddenCallSecond.swift": """
				@Instantiable
				public final class S4120_HiddenCallSecond: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(hiddenCallHolder: S4120_HiddenCallHolder) {
						self.hiddenCallHolder = hiddenCallHolder
					}

					@Instantiated let hiddenCallHolder: S4120_HiddenCallHolder
				}

				""",
				"S4120_NestInner.swift": """
				@Instantiable
				public final class S4120_NestInner: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(nestOuterBuilder: Instantiator<S4120_NestOuter>, nestRedeclarerBuilder: Instantiator<S4120_NestRedeclarer>) {
						self.nestOuterBuilder = nestOuterBuilder
						self.nestRedeclarerBuilder = nestRedeclarerBuilder
					}

					@Instantiated let nestOuterBuilder: Instantiator<S4120_NestOuter>
					@Instantiated let nestRedeclarerBuilder: Instantiator<S4120_NestRedeclarer>
				}

				""",
				"S4120_NestLabel.swift": """
				@Instantiable
				public final class S4120_NestLabel: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init() {}
				}

				""",
				"S4120_NestOuter.swift": """
				@Instantiable
				public final class S4120_NestOuter: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(nestInnerBuilder: Instantiator<S4120_NestInner>, nestReaderBuilder: Instantiator<S4120_NestReader>) {
						self.nestInnerBuilder = nestInnerBuilder
						self.nestReaderBuilder = nestReaderBuilder
					}

					@Instantiated let nestInnerBuilder: Instantiator<S4120_NestInner>
					@Instantiated let nestReaderBuilder: Instantiator<S4120_NestReader>
				}

				""",
				"S4120_NestReader.swift": """
				@Instantiable
				public final class S4120_NestReader: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(nestLabel: S4120_NestLabel) {
						self.nestLabel = nestLabel
					}

					@Received let nestLabel: S4120_NestLabel
				}

				""",
				"S4120_NestRedeclarer.swift": """
				@Instantiable
				public final class S4120_NestRedeclarer: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(nestLabel: S4120_NestLabel, nestInnerBuilder: Instantiator<S4120_NestInner>, nestOuterBuilder: Instantiator<S4120_NestOuter>) {
						self.nestLabel = nestLabel
						self.nestInnerBuilder = nestInnerBuilder
						self.nestOuterBuilder = nestOuterBuilder
					}

					@Instantiated let nestLabel: S4120_NestLabel
					@Instantiated let nestInnerBuilder: Instantiator<S4120_NestInner>
					@Instantiated let nestOuterBuilder: Instantiator<S4120_NestOuter>
				}

				""",
				"S4120_NestRoot.swift": """
				@Instantiable(isRoot: true)
				public final class S4120_NestRoot: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(nestLabel: S4120_NestLabel, nestOuterBuilder: Instantiator<S4120_NestOuter>, nestOuter: S4120_NestOuter) {
						self.nestLabel = nestLabel
						self.nestOuterBuilder = nestOuterBuilder
						self.nestOuter = nestOuter
					}

					@Instantiated let nestLabel: S4120_NestLabel
					@Instantiated let nestOuterBuilder: Instantiator<S4120_NestOuter>
					@Instantiated let nestOuter: S4120_NestOuter
				}

				""",
				"S4120_RenamedLazyOwner.swift": """
				@Instantiable
				public final class S4120_RenamedLazyOwner: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(renamedLazyFirst: LazilyInstantiated<S4120_RenamedLazyValue>, renamedLazySecond: LazilyInstantiated<S4120_RenamedLazyValue>, renamedLazyThird: LazilyInstantiated<S4120_RenamedLazyValue>, renamedLazyFourth: LazilyInstantiated<S4120_RenamedLazyValue>, renamedLazyFifth: LazilyInstantiated<S4120_RenamedLazyValue>, renamedLazySixth: LazilyInstantiated<S4120_RenamedLazyValue>, renamedLazyReader: S4120_RenamedLazyReader) {
						self.renamedLazyFirst = renamedLazyFirst
						self.renamedLazySecond = renamedLazySecond
						self.renamedLazyThird = renamedLazyThird
						self.renamedLazyFourth = renamedLazyFourth
						self.renamedLazyFifth = renamedLazyFifth
						self.renamedLazySixth = renamedLazySixth
						self.renamedLazyReader = renamedLazyReader
					}

					@Received(fulfilledByDependencyNamed: "renamedLazyValue", ofType: LazilyInstantiated<S4120_RenamedLazyValue>.self) let renamedLazyFirst: LazilyInstantiated<S4120_RenamedLazyValue>
					@Received(fulfilledByDependencyNamed: "renamedLazyValue", ofType: LazilyInstantiated<S4120_RenamedLazyValue>.self) let renamedLazySecond: LazilyInstantiated<S4120_RenamedLazyValue>
					@Received(fulfilledByDependencyNamed: "renamedLazyValue", ofType: LazilyInstantiated<S4120_RenamedLazyValue>.self) let renamedLazyThird: LazilyInstantiated<S4120_RenamedLazyValue>
					@Received(fulfilledByDependencyNamed: "renamedLazyValue", ofType: LazilyInstantiated<S4120_RenamedLazyValue>.self) let renamedLazyFourth: LazilyInstantiated<S4120_RenamedLazyValue>
					@Received(fulfilledByDependencyNamed: "renamedLazyValue", ofType: LazilyInstantiated<S4120_RenamedLazyValue>.self) let renamedLazyFifth: LazilyInstantiated<S4120_RenamedLazyValue>
					@Received(fulfilledByDependencyNamed: "renamedLazyValue", ofType: LazilyInstantiated<S4120_RenamedLazyValue>.self) let renamedLazySixth: LazilyInstantiated<S4120_RenamedLazyValue>
					@Instantiated let renamedLazyReader: S4120_RenamedLazyReader
				}

				""",
				"S4120_RenamedLazyReader.swift": """
				@Instantiable
				public final class S4120_RenamedLazyReader: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(renamedLazyFifth: S4120_RenamedLazyValue, renamedLazyFirst: S4120_RenamedLazyValue, renamedLazySecond: S4120_RenamedLazyValue, renamedLazyThird: S4120_RenamedLazyValue, renamedLazySixth: S4120_RenamedLazyValue, renamedLazyFourth: S4120_RenamedLazyValue) {
						self.renamedLazyFifth = renamedLazyFifth
						self.renamedLazyFirst = renamedLazyFirst
						self.renamedLazySecond = renamedLazySecond
						self.renamedLazyThird = renamedLazyThird
						self.renamedLazySixth = renamedLazySixth
						self.renamedLazyFourth = renamedLazyFourth
					}

					@Received let renamedLazyFifth: S4120_RenamedLazyValue
					@Received let renamedLazyFirst: S4120_RenamedLazyValue
					@Received let renamedLazySecond: S4120_RenamedLazyValue
					@Received let renamedLazyThird: S4120_RenamedLazyValue
					@Received let renamedLazySixth: S4120_RenamedLazyValue
					@Received let renamedLazyFourth: S4120_RenamedLazyValue
				}

				""",
				"S4120_RenamedLazyTop.swift": """
				@Instantiable(isRoot: true)
				public final class S4120_RenamedLazyTop: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(renamedLazyValue: LazilyInstantiated<S4120_RenamedLazyValue>, renamedLazyOwner: S4120_RenamedLazyOwner) {
						self.renamedLazyValue = renamedLazyValue
						self.renamedLazyOwner = renamedLazyOwner
					}

					@Instantiated let renamedLazyValue: LazilyInstantiated<S4120_RenamedLazyValue>
					@Instantiated let renamedLazyOwner: S4120_RenamedLazyOwner
				}

				""",
				"S4120_RenamedLazyValue.swift": """
				@Instantiable
				public final class S4120_RenamedLazyValue: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init() {}
				}

				public enum S4120_CreationStamp {
					nonisolated(unsafe) private static var lastStamp = 0

					public static func next() -> Int {
						lastStamp += 1
						return lastStamp
					}
				}

				""",
				"S4120_RepeatBadge.swift": """
				public protocol S4120_RepeatBadgeProtocol {}

				@Instantiable(fulfillingAdditionalTypes: [S4120_RepeatBadgeProtocol.self])
				public final class S4120_RepeatBadge: Instantiable, S4120_RepeatBadgeProtocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(repeatBadgeDetail: S4120_RepeatBadgeDetail, flag: Bool = true) {
						self.repeatBadgeDetail = repeatBadgeDetail
						self.flag = flag
					}

					@Instantiated let repeatBadgeDetail: S4120_RepeatBadgeDetail
					let flag: Bool
				}

				@Instantiable(fulfillingAdditionalTypes: [S4120_RepeatBadgeProtocol.self], mockOnly: true)
				extension S4120_RepeatBadge {
					public static func mock(flag: Bool = true) -> S4120_RepeatBadgeProtocol { S4120_RepeatBadge(repeatBadgeDetail: S4120_RepeatBadgeDetail(repeatBadgePart: S4120_RepeatBadgePart()), flag: flag) }
				}

				""",
				"S4120_RepeatBadgeDetail.swift": """
				@Instantiable
				public final class S4120_RepeatBadgeDetail: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(repeatBadgePart: S4120_RepeatBadgePart) {
						self.repeatBadgePart = repeatBadgePart
					}

					@Instantiated let repeatBadgePart: S4120_RepeatBadgePart
				}

				""",
				"S4120_RepeatBadgePart.swift": """
				@Instantiable
				public final class S4120_RepeatBadgePart: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init() {}
				}

				""",
				"S4120_RepeatFlow.swift": """
				extension S4120_RepeatFlow {
					public static func unused() -> S4120_RepeatFlow {
						S4120_RepeatFlow(repeatScreenBuilder: Instantiator { S4120_RepeatScreen(repeatFlow: Instantiator { unused() }, repeatBadge: S4120_RepeatBadge(repeatBadgeDetail: S4120_RepeatBadgeDetail(repeatBadgePart: S4120_RepeatBadgePart()))) })
					}
				}

				@Instantiable
				public final class S4120_RepeatFlow: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(repeatScreenBuilder: Instantiator<S4120_RepeatScreen>) {
						self.repeatScreenBuilder = repeatScreenBuilder
					}

					@Instantiated let repeatScreenBuilder: Instantiator<S4120_RepeatScreen>
				}

				""",
				"S4120_RepeatRoot.swift": """
				@Instantiable(generateMock: true)
				public final class S4120_RepeatRoot: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(repeatScreen: S4120_RepeatScreenProtocol) {
						self.repeatScreen = repeatScreen
					}

					@Instantiated let repeatScreen: S4120_RepeatScreenProtocol
				}

				""",
				"S4120_RepeatScreen.swift": """
				public protocol S4120_RepeatScreenProtocol {}

				@Instantiable(fulfillingAdditionalTypes: [S4120_RepeatScreenProtocol.self])
				public final class S4120_RepeatScreen: Instantiable, S4120_RepeatScreenProtocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(repeatFlow: Instantiator<S4120_RepeatFlow>, repeatBadge: S4120_RepeatBadge) {
						self.repeatFlow = repeatFlow
						self.repeatBadge = repeatBadge
					}

					@Instantiated let repeatFlow: Instantiator<S4120_RepeatFlow>
					@Instantiated let repeatBadge: S4120_RepeatBadge
				}

				@Instantiable(fulfillingAdditionalTypes: [S4120_RepeatScreenProtocol.self], mockOnly: true)
				extension S4120_RepeatScreen {
					public static func mock(repeatFlow: Instantiator<S4120_RepeatFlow> = Instantiator { .unused() }) -> S4120_RepeatScreenProtocol {
						S4120_RepeatScreen(repeatFlow: repeatFlow, repeatBadge: S4120_RepeatBadge(repeatBadgeDetail: S4120_RepeatBadgeDetail(repeatBadgePart: S4120_RepeatBadgePart())))
					}
				}

				""",
				"S4120_Root0.swift": """
				@Instantiable(isRoot: true)
				public final class S4120_Root0: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t0Builder: Instantiator<S4120_T0>, t3Builder: Instantiator<S4120_T3>, anyT5Builder: ErasedInstantiator<(), S4120_AnyT5>) {
						self.t0Builder = t0Builder
						self.t3Builder = t3Builder
						self.anyT5Builder = anyT5Builder
					}

					@Instantiated let t0Builder: Instantiator<S4120_T0>
					@Instantiated let t3Builder: Instantiator<S4120_T3>
					@Instantiated(fulfilledByType: "S4120_T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), S4120_AnyT5>
				}

				public final class S4120_Value: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()
				}

				public final class S4120_Unbuildable0 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()
				}

				public final class S4120_Unbuildable1 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()
				}

				#SafeDIConfiguration(additionalMocksToGenerate: ["S4120_T2"])

				""",
				"S4120_Root1.swift": """
				@Instantiable(isRoot: true)
				public final class S4120_Root1: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t0Builder: Instantiator<S4120_T0>, t3Builder: Instantiator<S4120_T3>, anyT5Builder: ErasedInstantiator<(), S4120_AnyT5>) {
						self.t0Builder = t0Builder
						self.t3Builder = t3Builder
						self.anyT5Builder = anyT5Builder
					}

					@Instantiated let t0Builder: Instantiator<S4120_T0>
					@Instantiated let t3Builder: Instantiator<S4120_T3>
					@Instantiated(fulfilledByType: "S4120_T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), S4120_AnyT5>
				}

				""",
				"S4120_Root2.swift": """
				@Instantiable(isRoot: true)
				public final class S4120_Root2: Instantiable {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t0Builder: Instantiator<S4120_T0>, t3Builder: Instantiator<S4120_T3>, anyT5Builder: ErasedInstantiator<(), S4120_AnyT5>) {
						self.t0Builder = t0Builder
						self.t3Builder = t3Builder
						self.anyT5Builder = anyT5Builder
					}

					@Instantiated let t0Builder: Instantiator<S4120_T0>
					@Instantiated let t3Builder: Instantiator<S4120_T3>
					@Instantiated(fulfilledByType: "S4120_T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), S4120_AnyT5>
				}

				""",
				"S4120_T0.swift": """
				@Instantiable(generateMock: true)
				public final class S4120_T0: Instantiable, S4120_T0Protocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t6Builder: Instantiator<S4120_T6>, t4Builder: Instantiator<S4120_T4>, t3BuilderAlias: Instantiator<S4120_T3>, t3Builder: Instantiator<S4120_T3>?) {
						self.t6Builder = t6Builder
						self.t4Builder = t4Builder
						self.t3BuilderAlias = t3BuilderAlias
						self.t3Builder = t3Builder
					}

					@Instantiated let t6Builder: Instantiator<S4120_T6>
					@Instantiated let t4Builder: Instantiator<S4120_T4>
					@Received(fulfilledByDependencyNamed: "t3Builder", ofType: Instantiator<S4120_T3>.self) let t3BuilderAlias: Instantiator<S4120_T3>
					@Received(onlyIfAvailable: true) let t3Builder: Instantiator<S4120_T3>?
				}

				public protocol S4120_T0Protocol: AnyObject {}

				public final class S4120_AnyT0 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(_ value: S4120_T0) {
						self.value = value
					}

					public let value: S4120_T0
				}

				""",
				"S4120_T1.swift": """
				@Instantiable(generateMock: true)
				public final class S4120_T1: Instantiable, S4120_T1Protocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t6Builder: Instantiator<S4120_T6>, t3Builder: Instantiator<S4120_T3>) {
						self.t6Builder = t6Builder
						self.t3Builder = t3Builder
					}

					@Instantiated let t6Builder: Instantiator<S4120_T6>
					@Received let t3Builder: Instantiator<S4120_T3>
				}

				public protocol S4120_T1Protocol: AnyObject {}

				public final class S4120_AnyT1 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(_ value: S4120_T1) {
						self.value = value
					}

					public let value: S4120_T1
				}

				""",
				"S4120_T2.swift": """
				@Instantiable
				public final class S4120_T2: Instantiable, S4120_T2Protocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t2: S4120_T2, t3BuilderAliasAlias: Instantiator<S4120_T3>?) {
						self.t2 = t2
						self.t3BuilderAliasAlias = t3BuilderAliasAlias
					}

					@Forwarded let t2: S4120_T2
					@Received(fulfilledByDependencyNamed: "t3BuilderAlias", ofType: Instantiator<S4120_T3>.self, onlyIfAvailable: true) let t3BuilderAliasAlias: Instantiator<S4120_T3>?
				}

				public protocol S4120_T2Protocol: AnyObject {}

				public final class S4120_AnyT2 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(_ value: S4120_T2) {
						self.value = value
					}

					public let value: S4120_T2
				}

				""",
				"S4120_T3.swift": """
				@Instantiable(generateMock: true)
				public final class S4120_T3: Instantiable, S4120_T3Protocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(anyT3Builder: ErasedInstantiator<(), S4120_AnyT3>, t3Builder: Instantiator<S4120_T3>?) {
						self.anyT3Builder = anyT3Builder
						self.t3Builder = t3Builder
					}

					@Forwarded let anyT3Builder: ErasedInstantiator<(), S4120_AnyT3>
					@Received(onlyIfAvailable: true) let t3Builder: Instantiator<S4120_T3>?
				}

				public protocol S4120_T3Protocol: AnyObject {}

				public final class S4120_AnyT3 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(_ value: S4120_T3) {
						self.value = value
					}

					public let value: S4120_T3
				}

				""",
				"S4120_T4.swift": """
				@Instantiable
				public final class S4120_T4: Instantiable, S4120_T4Protocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t1Builder: Instantiator<S4120_T2>, anyT3Builder: ErasedInstantiator<ErasedInstantiator<(), S4120_AnyT3>, S4120_AnyT3>, t3BuilderAliasAlias: Instantiator<S4120_T3>?) {
						self.t1Builder = t1Builder
						self.anyT3Builder = anyT3Builder
						self.t3BuilderAliasAlias = t3BuilderAliasAlias
					}

					@Instantiated let t1Builder: Instantiator<S4120_T2>
					@Instantiated(fulfilledByType: "S4120_T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<ErasedInstantiator<(), S4120_AnyT3>, S4120_AnyT3>
					@Received(fulfilledByDependencyNamed: "t3BuilderAlias", ofType: Instantiator<S4120_T3>.self, onlyIfAvailable: true) let t3BuilderAliasAlias: Instantiator<S4120_T3>?
				}

				public protocol S4120_T4Protocol: AnyObject {}

				public final class S4120_AnyT4 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(_ value: S4120_T4) {
						self.value = value
					}

					public let value: S4120_T4
				}

				""",
				"S4120_T5.swift": """
				@Instantiable
				public final class S4120_T5: Instantiable, S4120_T5Protocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t1Builder: Instantiator<S4120_T1>) {
						self.t1Builder = t1Builder
					}

					@Instantiated let t1Builder: Instantiator<S4120_T1>
				}

				public protocol S4120_T5Protocol: AnyObject {}

				public final class S4120_AnyT5 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(_ value: S4120_T5) {
						self.value = value
					}

					public let value: S4120_T5
				}

				""",
				"S4120_T6.swift": """
				@Instantiable(generateMock: true)
				public final class S4120_T6: Instantiable, S4120_T6Protocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t0Builder: Instantiator<S4120_T0>) {
						self.t0Builder = t0Builder
					}

					@Instantiated let t0Builder: Instantiator<S4120_T0>
				}

				public protocol S4120_T6Protocol: AnyObject {}

				public final class S4120_AnyT6 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(_ value: S4120_T6) {
						self.value = value
					}

					public let value: S4120_T6
				}

				""",
				"S4120_T7.swift": """
				@Instantiable(generateMock: true)
				public final class S4120_T7: Instantiable, S4120_T7Protocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t8: S4120_T8, t9: S4120_T9) {
						self.t8 = t8
						self.t9 = t9
					}

					@Received let t8: S4120_T8
					@Received let t9: S4120_T9
				}

				public protocol S4120_T7Protocol: AnyObject {}

				public final class S4120_AnyT7 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(_ value: S4120_T7) {
						self.value = value
					}

					public let value: S4120_T7
				}

				""",
				"S4120_T8.swift": """
				@Instantiable
				public final class S4120_T8: Instantiable, S4120_T8Protocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t9: S4120_T9?, t5: S4120_Unbuildable1) {
						self.t9 = t9
						self.t5 = t5
					}

					@Received(onlyIfAvailable: true) let t9: S4120_T9?
					@Instantiated let t5: S4120_Unbuildable1
				}

				public protocol S4120_T8Protocol: AnyObject {}

				public final class S4120_AnyT8 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(_ value: S4120_T8) {
						self.value = value
					}

					public let value: S4120_T8
				}

				""",
				"S4120_T9.swift": """
				@Instantiable
				public final class S4120_T9: Instantiable, S4120_T9Protocol {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(t8: S4120_T8?) {
						self.t8 = t8
					}

					@Received(onlyIfAvailable: true) let t8: S4120_T8?
				}

				public protocol S4120_T9Protocol: AnyObject {}

				public final class S4120_AnyT9 {
					let differentialValueCreationStamp = S4120_CreationStamp.next()

					public init(_ value: S4120_T9) {
						self.value = value
					}

					public let value: S4120_T9
				}

				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles.map { Set($0.keys) } == ["S4120_HiddenCallRoot+SafeDIMock.swift", "S4120_NestRoot+SafeDI.swift", "S4120_RenamedLazyTop+SafeDI.swift", "S4120_RepeatRoot+SafeDIMock.swift", "S4120_Root0+SafeDI.swift", "S4120_Root1+SafeDI.swift", "S4120_Root2+SafeDI.swift", "S4120_T0+SafeDIMock.swift", "S4120_T1+SafeDIMock.swift", "S4120_T2+SafeDIMock.swift", "S4120_T3+SafeDIMock.swift", "S4120_T6+SafeDIMock.swift", "S4120_T7+SafeDIMock.swift", "SafeDIMockConfiguration.swift"])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
