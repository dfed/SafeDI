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

/// A public mock whose types build each other through instantiators takes a builder for each value it cannot build, and
/// the builder a type's value is built with is the one of the place the type was entered afresh at. A function of the
/// loop hands itself down as a wrapper, its re-entry, and a call reads the re-entry it holds before it enters afresh
/// (`LoopReentryPlan`).
///
/// Each test compares the part of the mock the loop's functions are written in; the whole output is compiled.
struct SafeDIToolMockLoopVariantReentryTests: ~Copyable {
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
	mutating func mock_callsEachRoutesBuilder_whenLoopIsEnteredAtTwoTypes() async throws {
		// `Root` enters the loop of `A` and `B` at both, so what `a`’s function builds its `engine` with depends on which
		// function is open around the call: `a`’s own, or the `b` the loop was entered at.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>) {
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: Instantiator<A> = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values())] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		return Root(a: a, b: b)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in engineInB("\\(route).b") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(a: { _ in engineInA("a") }, b: { _ in engineInB("b") }))
		for engine in [
		    root.a.instantiate().engine,
		    root.a.instantiate().b.instantiate().engine,
		    root.a.instantiate().b.instantiate().a.instantiate().engine,
		    root.a.instantiate().b.instantiate().a.instantiate().b.instantiate().engine,
		    root.b.instantiate().engine,
		    root.b.instantiate().a.instantiate().engine,
		    root.b.instantiate().a.instantiate().b.instantiate().engine,
		    root.b.instantiate().a.instantiate().b.instantiate().a.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		a
		a.b
		a
		a.b
		b
		b.a
		b
		b.a

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesWholeFile_whenLoopIsEnteredAtTwoTypes() async throws {
		// The other tests compare the statements of the function that builds the mock. This one compares the whole file: the scopes
		// and builders `Engine`’s values are asked for by, the overrides, and the declarations a loop’s functions read.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>) {
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(mockFiles["Types+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    nonisolated public enum SafeDIMockScope_Engine {
		        nonisolated public struct a_Values {}

		        nonisolated public struct b_Values {
		            public let a: Instantiator<A>
		        }

		        nonisolated public enum A_Scope {
		            nonisolated public struct b_Values {}

		            nonisolated public struct engine_Values {
		                public let b: Instantiator<B>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let b: (b_Values) -> SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<__safeDI_Built>
		                public let engine: (engine_Values) -> __safeDI_Built

		                public init(b: @escaping (b_Values) -> SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<__safeDI_Built>, engine: @escaping (engine_Values) -> __safeDI_Built) {
		                    self.b = b
		                    self.engine = engine
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(b: { _ in .init(__safeDI_noScope: __safeDI_builder) }, engine: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        nonisolated public enum B_Scope {
		            nonisolated public struct a_Values {}

		            nonisolated public struct engine_Values {
		                public let a: Instantiator<A>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let a: (a_Values) -> SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<__safeDI_Built>
		                public let engine: (engine_Values) -> __safeDI_Built

		                public init(a: @escaping (a_Values) -> SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<__safeDI_Built>, engine: @escaping (engine_Values) -> __safeDI_Built) {
		                    self.a = a
		                    self.engine = engine
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(a: { _ in .init(__safeDI_noScope: __safeDI_builder) }, engine: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let a: (a_Values) -> SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<__safeDI_Built>
		            public let b: (b_Values) -> SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(a: @escaping (a_Values) -> SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<__safeDI_Built>, b: @escaping (b_Values) -> SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.a = a
		                self.b = b
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(a: { _ in .init(__safeDI_noScope: __safeDI_builder) }, b: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            a: __safeDI_A_MockConfiguration = .init(),
		            b: __safeDI_B_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                a: a,
		                b: b
		            )
		        }

		        public var a: __safeDI_A_MockConfiguration { __safeDI_storage.a }
		        public var b: __safeDI_B_MockConfiguration { __safeDI_storage.b }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                a: __safeDI_A_MockConfiguration,
		                b: __safeDI_B_MockConfiguration
		            ) {
		                self.a = a
		                self.b = b
		            }

		            let a: __safeDI_A_MockConfiguration
		            let b: __safeDI_B_MockConfiguration
		        }
		    }

		    public static func mock(
		        engineBuilder: @escaping () -> Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(engineBuilder: .init(__safeDI_noScope: engineBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        engineBuilder __safeDI_engineBuilder: Root.SafeDIMockScope_Engine.__safeDI_Builder<Engine>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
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
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		        func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		            let __safeDI_a_reenter: Instantiator<A> = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		            let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values())] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		            let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		            return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		            let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		            let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		            let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		            return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		        let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		        let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		        return Root(a: a, b: b)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_407252399219121F {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_closesNestedCallOntoOwnFunction_whenLoopTypeBuildsItself() async throws {
		// `A` builds itself, so its function’s own re-entry is what its call reads.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>, engine: Engine) {
		        self.a = a
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>) {
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: Instantiator<A> = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let a = __safeDI_a_reenter
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(a: a))] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(a: a, b: b))
		    return A.__safeDI_init(a: a, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		return Root(a: a, b: b)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in engineInB("\\(route).b") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(a: { _ in engineInA("a") }, b: { _ in engineInB("b") }))
		for engine in [
		    root.a.instantiate().a.instantiate().engine,
		    root.a.instantiate().b.instantiate().a.instantiate().engine,
		    root.b.instantiate().a.instantiate().a.instantiate().engine,
		    root.b.instantiate().a.instantiate().b.instantiate().engine,
		    root.b.instantiate().a.instantiate().a.instantiate().b.instantiate().a.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		a
		a
		b.a
		b
		b.a

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReentryLabelDeclaredBetween_whenAParentBeneathDeclaresLabelItReceivedRequired() async throws {
		// `B` declares a `mark` of its own, which `A` reads: the `a` of a `B` is built by the function open around it, which
		// takes `B`’s `mark`.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(mark: Mark, b: Instantiator<B>, engine: Engine) {
		        self.mark = mark
		        self.b = b
		        self.engine = engine
		    }

		    @Received let mark: Mark
		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(mark: Mark, a: Instantiator<A>, engine: Engine) {
		        self.mark = mark
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let mark: Mark
		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class Mark: Instantiable {
		    public init() {}
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(mark: Mark, a: Instantiator<A>, b: Instantiator<B>) {
		        self.mark = mark
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let mark: Mark
		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(mark: mark))
		func __safeDI_a(mark: Mark, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: (Mark) -> Instantiator<A> = { (mark: Mark) in Instantiator<A> { __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) } }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(mark: mark))] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(mark: mark, b: b))
		    return A.__safeDI_init(mark: mark, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: ((Mark) -> Instantiator<A>)?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter(mark) } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values(mark: mark))] in __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(mark: mark, a: a))
		    return B.__safeDI_init(mark: mark, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(mark: mark, a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		return Root(mark: mark, a: a, b: b)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in engineInB("\\(route).b") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(a: { _ in engineInA("a") }, b: { _ in engineInB("b") }))
		for engine in [
		    root.a.instantiate().engine,
		    root.a.instantiate().b.instantiate().engine,
		    root.a.instantiate().b.instantiate().a.instantiate().engine,
		    root.a.instantiate().b.instantiate().a.instantiate().b.instantiate().engine,
		    root.b.instantiate().a.instantiate().engine,
		    root.b.instantiate().a.instantiate().b.instantiate().engine,
		    root.b.instantiate().a.instantiate().b.instantiate().a.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		a
		a.b
		a
		a.b
		b.a
		b
		b.a

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReentryLabelDeclaredBetween_whenAParentBeneathDeclaresLabelItReceivedOnlyIfAvailable() async throws {
		// `B` declares a `mark` of its own, which `A` reads: the `a` of a `B` is built by the function open around it, which
		// takes `B`’s `mark`.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(mark: Mark?, b: Instantiator<B>, engine: Engine) {
		        self.mark = mark
		        self.b = b
		        self.engine = engine
		    }

		    @Received(onlyIfAvailable: true) let mark: Mark?
		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(mark: Mark, a: Instantiator<A>, engine: Engine) {
		        self.mark = mark
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let mark: Mark
		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class Mark: Instantiable {
		    public init() {}
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(mark: Mark, a: Instantiator<A>, b: Instantiator<B>) {
		        self.mark = mark
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let mark: Mark
		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(mark: mark))
		func __safeDI_a(mark: Mark?, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: (Mark?) -> Instantiator<A> = { (mark: Mark?) in Instantiator<A> { __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) } }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(mark: mark))] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(mark: mark, b: b))
		    return A.__safeDI_init(mark: mark, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: ((Mark?) -> Instantiator<A>)?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter(mark) } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values(mark: mark))] in __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(mark: mark, a: a))
		    return B.__safeDI_init(mark: mark, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(mark: mark, a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		return Root(mark: mark, a: a, b: b)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in engineInB("\\(route).b") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(a: { _ in engineInA("a") }, b: { _ in engineInB("b") }))
		for engine in [
		    root.a.instantiate().engine,
		    root.a.instantiate().b.instantiate().engine,
		    root.a.instantiate().b.instantiate().a.instantiate().engine,
		    root.a.instantiate().b.instantiate().a.instantiate().b.instantiate().engine,
		    root.b.instantiate().a.instantiate().engine,
		    root.b.instantiate().a.instantiate().b.instantiate().engine,
		    root.b.instantiate().a.instantiate().b.instantiate().a.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		a
		a.b
		a
		a.b
		b.a
		b
		b.a

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_closesNestedCall_whenLoopIsOfErasedInstantiators() async throws {
		// The loop’s builders are `ErasedInstantiator`s, whose re-entry is one too.
		let source = """
		public final class AnyA: Sendable {
		    public let value: A
		    public init(_ value: A) { self.value = value }
		}
		public final class AnyB: Sendable {
		    public let value: B
		    public init(_ value: B) { self.value = value }
		}
		@Instantiable
		public final class A: Instantiable, @unchecked Sendable {
		    public init(b: ErasedInstantiator<(), AnyB>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) let b: ErasedInstantiator<(), AnyB>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable, @unchecked Sendable {
		    public init(a: ErasedInstantiator<(), AnyA>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) let a: ErasedInstantiator<(), AnyA>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(a: ErasedInstantiator<(), AnyA>, b: ErasedInstantiator<(), AnyB>) {
		        self.a = a
		        self.b = b
		    }

		    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) let a: ErasedInstantiator<(), AnyA>
		    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) let b: ErasedInstantiator<(), AnyB>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: ErasedInstantiator<(), AnyB>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> AnyA {
		    let __safeDI_a_reenter: ErasedInstantiator<(), AnyA> = ErasedInstantiator<(), AnyA> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { ErasedInstantiator<(), AnyB> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values())] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return AnyA(A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder))
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: ErasedInstantiator<(), AnyA>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> AnyB {
		    let __safeDI_b_reenter: ErasedInstantiator<(), AnyB> = ErasedInstantiator<(), AnyB> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else { ErasedInstantiator<(), AnyA> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return AnyB(B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder))
		}
		let a = ErasedInstantiator<(), AnyA> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = ErasedInstantiator<(), AnyB> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		return Root(a: a, b: b)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in engineInB("\\(route).b") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(a: { _ in engineInA("a") }, b: { _ in engineInB("b") }))
		for engine in [
		    root.a.instantiate().value.b.instantiate().value.a.instantiate().value.engine,
		    root.b.instantiate().value.a.instantiate().value.b.instantiate().value.engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		a
		b

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesReentriesAndValuesByType_whenEveryLoopTypeUsesOneLabel() async throws {
		// Every type of the ring builds the next under the label `next`, so each re-entry and each value carries the type it
		// builds.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(next: Instantiator<B>, engine: Engine) {
		        self.next = next
		        self.engine = engine
		    }

		    @Instantiated let next: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(next: Instantiator<C>, engine: Engine) {
		        self.next = next
		        self.engine = engine
		    }

		    @Instantiated let next: Instantiator<C>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(next: Instantiator<A>, engine: Engine) {
		        self.next = next
		        self.engine = engine
		    }

		    @Instantiated let next: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(next: Instantiator<A>, start: Instantiator<B>) {
		        self.next = next
		        self.start = start
		    }

		    @Instantiated let next: Instantiator<A>
		    @Instantiated let start: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_next = __safeDI_engineBuilder.next(SafeDIMockScope_Engine.next_Values())
		func __safeDI_next(__safeDI_engineBuilder_next: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_next_reenter_Instantiator__C: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_next_reenter_Instantiator__A: Instantiator<A> = Instantiator<A> { __safeDI_next(__safeDI_engineBuilder_next: __safeDI_engineBuilder_next, __safeDI_next_reenter_Instantiator__C: __safeDI_next_reenter_Instantiator__C, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_engineBuilder_next_ = __safeDI_engineBuilder_next.next(SafeDIMockScope_Engine.A_Scope.next_Values())
		    let next = Instantiator<B> { __safeDI_next_(__safeDI_engineBuilder_next_: __safeDI_engineBuilder_next_, __safeDI_next_reenter_Instantiator__A: __safeDI_next_reenter_Instantiator__A, __safeDI_next_reenter_Instantiator__C: __safeDI_next_reenter_Instantiator__C, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.next, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_next.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(next: next))
		    return A.__safeDI_init(next: next, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_next_(__safeDI_engineBuilder_next_: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_next_reenter_Instantiator__A: Instantiator<A>, __safeDI_next_reenter_Instantiator__C: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let next = if let __safeDI_next_reenter_Instantiator__C { __safeDI_next_reenter_Instantiator__C } else { Instantiator<C> { [__safeDI_engineBuilder_next__ = __safeDI_engineBuilder_next_.next(SafeDIMockScope_Engine.B_Scope.next_Values())] in __safeDI_next__(__safeDI_engineBuilder_next__: __safeDI_engineBuilder_next__, __safeDI_next_reenter_Instantiator__A: __safeDI_next_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.next, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_next_.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(next: next))
		    return B.__safeDI_init(next: next, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_next__(__safeDI_engineBuilder_next__: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_next_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_next_reenter_Instantiator__C: Instantiator<C> = Instantiator<C> { __safeDI_next__(__safeDI_engineBuilder_next__: __safeDI_engineBuilder_next__, __safeDI_next_reenter_Instantiator__A: __safeDI_next_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered) }
		    let next = if let __safeDI_next_reenter_Instantiator__A { __safeDI_next_reenter_Instantiator__A } else { Instantiator<A> { [__safeDI_engineBuilder_next = __safeDI_engineBuilder_next__.next(SafeDIMockScope_Engine.C_Scope.next_Values())] in __safeDI_next(__safeDI_engineBuilder_next: __safeDI_engineBuilder_next, __safeDI_next_reenter_Instantiator__C: __safeDI_next_reenter_Instantiator__C, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_next__.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(next: next))
		    return C.__safeDI_init(next: next, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let next = Instantiator<A> { __safeDI_next(__safeDI_engineBuilder_next: __safeDI_engineBuilder_next, __safeDI_next_reenter_Instantiator__C: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.next, nearestOfType: true)) }
		let __safeDI_engineBuilder_start = __safeDI_engineBuilder.start(SafeDIMockScope_Engine.start_Values(next: next))
		func __safeDI_start(__safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_engineBuilder_next__ = __safeDI_engineBuilder_start.next(SafeDIMockScope_Engine.B_Scope.next_Values())
		    let next = Instantiator<C> { __safeDI_next__(__safeDI_engineBuilder_next__: __safeDI_engineBuilder_next__, __safeDI_next_reenter_Instantiator__A: nil, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.next, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_start.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(next: next))
		    return B.__safeDI_init(next: next, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let start = Instantiator<B> {
		    __safeDI_start(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.start))
		}
		return Root(next: next, start: start)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(next: { _ in engineInB("\\(route).next") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(next: { _ in engineInC("\\(route).next") }, engine: { _ in Engine(route: route) })
		}
		func engineInC(_ route: String) -> Root.SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine> {
		    .init(next: { _ in engineInA("\\(route).next") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(next: { _ in engineInA("next") }, start: { _ in engineInB("start") }))
		for engine in [
		    root.next.instantiate().engine,
		    root.next.instantiate().next.instantiate().engine,
		    root.next.instantiate().next.instantiate().next.instantiate().engine,
		    root.next.instantiate().next.instantiate().next.instantiate().next.instantiate().engine,
		    root.start.instantiate().next.instantiate().next.instantiate().next.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		next
		next.next
		next.next.next
		next
		start.next.next.next

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesReentriesAndValuesByType_whenEveryLoopTypeUsesOneLabelAndDeclarationsAreReversed() async throws {
		// The same ring with its types declared in the other order, and `Root`’s properties too: the names are the same.
		let source = """
		@Instantiable
		public final class C: Instantiable {
		    public init(engine: Engine, next: Instantiator<A>) {
		        self.engine = engine
		        self.next = next
		    }

		    @Instantiated let engine: Engine
		    @Instantiated let next: Instantiator<A>
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(engine: Engine, next: Instantiator<C>) {
		        self.engine = engine
		        self.next = next
		    }

		    @Instantiated let engine: Engine
		    @Instantiated let next: Instantiator<C>
		}

		@Instantiable
		public final class A: Instantiable {
		    public init(engine: Engine, next: Instantiator<B>) {
		        self.engine = engine
		        self.next = next
		    }

		    @Instantiated let engine: Engine
		    @Instantiated let next: Instantiator<B>
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(start: Instantiator<B>, next: Instantiator<A>) {
		        self.start = start
		        self.next = next
		    }

		    @Instantiated let start: Instantiator<B>
		    @Instantiated let next: Instantiator<A>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_start = __safeDI_engineBuilder.start(SafeDIMockScope_Engine.start_Values())
		func __safeDI_next(__safeDI_engineBuilder_next__: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_next_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_next_reenter_Instantiator__C: Instantiator<C> = Instantiator<C> { __safeDI_next(__safeDI_engineBuilder_next__: __safeDI_engineBuilder_next__, __safeDI_next_reenter_Instantiator__A: __safeDI_next_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered) }
		    let engine: Engine = __safeDI_engineBuilder_next__.engine(SafeDIMockScope_Engine.C_Scope.engine_Values())
		    let next = if let __safeDI_next_reenter_Instantiator__A { __safeDI_next_reenter_Instantiator__A } else { Instantiator<A> { [__safeDI_engineBuilder_next = __safeDI_engineBuilder_next__.next(SafeDIMockScope_Engine.C_Scope.next_Values(engine: engine))] in __safeDI_next_(__safeDI_engineBuilder_next: __safeDI_engineBuilder_next, __safeDI_next_reenter_Instantiator__C: __safeDI_next_reenter_Instantiator__C, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    return C.__safeDI_init(engine: engine, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_next_(__safeDI_engineBuilder_next: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_next_reenter_Instantiator__C: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_next_reenter_Instantiator__A: Instantiator<A> = Instantiator<A> { __safeDI_next_(__safeDI_engineBuilder_next: __safeDI_engineBuilder_next, __safeDI_next_reenter_Instantiator__C: __safeDI_next_reenter_Instantiator__C, __safeDI_entered: __safeDI_entered) }
		    let engine: Engine = __safeDI_engineBuilder_next.engine(SafeDIMockScope_Engine.A_Scope.engine_Values())
		    let __safeDI_engineBuilder_next_ = __safeDI_engineBuilder_next.next(SafeDIMockScope_Engine.A_Scope.next_Values(engine: engine))
		    let next = Instantiator<B> { __safeDI_next__(__safeDI_engineBuilder_next_: __safeDI_engineBuilder_next_, __safeDI_next_reenter_Instantiator__A: __safeDI_next_reenter_Instantiator__A, __safeDI_next_reenter_Instantiator__C: __safeDI_next_reenter_Instantiator__C, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.next, nearestOfType: true)) }
		    return A.__safeDI_init(engine: engine, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_next__(__safeDI_engineBuilder_next_: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_next_reenter_Instantiator__A: Instantiator<A>, __safeDI_next_reenter_Instantiator__C: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let engine: Engine = __safeDI_engineBuilder_next_.engine(SafeDIMockScope_Engine.B_Scope.engine_Values())
		    let next = if let __safeDI_next_reenter_Instantiator__C { __safeDI_next_reenter_Instantiator__C } else { Instantiator<C> { [__safeDI_engineBuilder_next__ = __safeDI_engineBuilder_next_.next(SafeDIMockScope_Engine.B_Scope.next_Values(engine: engine))] in __safeDI_next(__safeDI_engineBuilder_next__: __safeDI_engineBuilder_next__, __safeDI_next_reenter_Instantiator__A: __safeDI_next_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.next, nearestOfType: true)) } }
		    return B.__safeDI_init(engine: engine, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_start(__safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let engine: Engine = __safeDI_engineBuilder_start.engine(SafeDIMockScope_Engine.B_Scope.engine_Values())
		    let __safeDI_engineBuilder_next__ = __safeDI_engineBuilder_start.next(SafeDIMockScope_Engine.B_Scope.next_Values(engine: engine))
		    let next = Instantiator<C> { __safeDI_next(__safeDI_engineBuilder_next__: __safeDI_engineBuilder_next__, __safeDI_next_reenter_Instantiator__A: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.next, nearestOfType: true)) }
		    return B.__safeDI_init(engine: engine, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let start = Instantiator<B> {
		    __safeDI_start(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.start))
		}
		let __safeDI_engineBuilder_next = __safeDI_engineBuilder.next(SafeDIMockScope_Engine.next_Values(start: start))
		let next = Instantiator<A> { __safeDI_next_(__safeDI_engineBuilder_next: __safeDI_engineBuilder_next, __safeDI_next_reenter_Instantiator__C: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.next, nearestOfType: true)) }
		return Root(start: start, next: next)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(engine: { _ in Engine(route: route) }, next: { _ in engineInC("\\(route).next") })
		}
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(engine: { _ in Engine(route: route) }, next: { _ in engineInB("\\(route).next") })
		}
		func engineInC(_ route: String) -> Root.SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine> {
		    .init(engine: { _ in Engine(route: route) }, next: { _ in engineInA("\\(route).next") })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(start: { _ in engineInB("start") }, next: { _ in engineInA("next") }))
		for engine in [
		    root.next.instantiate().engine,
		    root.next.instantiate().next.instantiate().engine,
		    root.next.instantiate().next.instantiate().next.instantiate().engine,
		    root.next.instantiate().next.instantiate().next.instantiate().next.instantiate().engine,
		    root.start.instantiate().next.instantiate().next.instantiate().next.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		next
		next.next
		next.next.next
		next
		start.next.next.next

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsFunctionWithoutValue_whenHeldReentriesMakeItUnneeded() async throws {
		// A `B` called where both `c` and `d` are open builds nothing afresh, so it is built by a second function, which takes no
		// builder value and takes both re-entries without `?`.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(c: Instantiator<B>, d: Instantiator<B>) {
		        self.c = c
		        self.d = d
		    }

		    @Instantiated let c: Instantiator<B>
		    @Instantiated let d: Instantiator<B>
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(c: Instantiator<A>, d: Instantiator<A>, engine: Engine) {
		        self.c = c
		        self.d = d
		        self.engine = engine
		    }

		    @Instantiated let c: Instantiator<A>
		    @Instantiated let d: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(e: Instantiator<A>) {
		        self.e = e
		    }

		    @Instantiated let e: Instantiator<A>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values())
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_d_reenter_Instantiator__B: Instantiator<B>?, __safeDI_d_reenter_Instantiator__A: Instantiator<A>?, __safeDI_c_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_c_reenter_Instantiator__B: Instantiator<B> = Instantiator<B> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_c_known: Instantiator<A>? = if let __safeDI_d_reenter_Instantiator__B { Instantiator<A> { __safeDI_c_(__safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let c = if let __safeDI_c_reenter_Instantiator__A { __safeDI_c_reenter_Instantiator__A } else if let __safeDI_c_known { __safeDI_c_known } else { Instantiator<A> { [__safeDI_engineBuilder_c_ = __safeDI_engineBuilder_c.c(SafeDIMockScope_Engine.B_Scope.c_Values())] in __safeDI_c__(__safeDI_engineBuilder_c_: __safeDI_engineBuilder_c_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let __safeDI_d_known: Instantiator<A>? = if let __safeDI_d_reenter_Instantiator__B { Instantiator<A> { __safeDI_d_(__safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let d = if let __safeDI_d_reenter_Instantiator__A { __safeDI_d_reenter_Instantiator__A } else if let __safeDI_d_known { __safeDI_d_known } else { Instantiator<A> { [__safeDI_engineBuilder_d_ = __safeDI_engineBuilder_c.d(SafeDIMockScope_Engine.B_Scope.d_Values(c: c))] in __safeDI_d__(__safeDI_engineBuilder_d_: __safeDI_engineBuilder_d_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c, d: d))
		    return B.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c__(__safeDI_engineBuilder_c_: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_d_reenter_Instantiator__B: Instantiator<B>?, __safeDI_d_reenter_Instantiator__A: Instantiator<A>?, __safeDI_c_reenter_Instantiator__B: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_c_reenter_Instantiator__A: Instantiator<A> = Instantiator<A> { __safeDI_c__(__safeDI_engineBuilder_c_: __safeDI_engineBuilder_c_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered) }
		    let c = if let __safeDI_c_reenter_Instantiator__B { __safeDI_c_reenter_Instantiator__B } else { Instantiator<B> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_c_.c(SafeDIMockScope_Engine.A_Scope.c_Values())] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true)) } }
		    let d = if let __safeDI_d_reenter_Instantiator__B { __safeDI_d_reenter_Instantiator__B } else { Instantiator<B> { [__safeDI_engineBuilder_d = __safeDI_engineBuilder_c_.d(SafeDIMockScope_Engine.A_Scope.d_Values(c: c))] in __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d, nearestOfType: true)) } }
		    return A.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(__safeDI_engineBuilder_d: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter_Instantiator__B: Instantiator<B>?, __safeDI_d_reenter_Instantiator__A: Instantiator<A>?, __safeDI_c_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_d_reenter_Instantiator__B: Instantiator<B> = Instantiator<B> { __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_c_known: Instantiator<A>? = if let __safeDI_c_reenter_Instantiator__B { Instantiator<A> { __safeDI_c_(__safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let c = if let __safeDI_c_reenter_Instantiator__A { __safeDI_c_reenter_Instantiator__A } else if let __safeDI_c_known { __safeDI_c_known } else { Instantiator<A> { [__safeDI_engineBuilder_c_ = __safeDI_engineBuilder_d.c(SafeDIMockScope_Engine.B_Scope.c_Values())] in __safeDI_c__(__safeDI_engineBuilder_c_: __safeDI_engineBuilder_c_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let __safeDI_d_known: Instantiator<A>? = if let __safeDI_c_reenter_Instantiator__B { Instantiator<A> { __safeDI_d_(__safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let d = if let __safeDI_d_reenter_Instantiator__A { __safeDI_d_reenter_Instantiator__A } else if let __safeDI_d_known { __safeDI_d_known } else { Instantiator<A> { [__safeDI_engineBuilder_d_ = __safeDI_engineBuilder_d.d(SafeDIMockScope_Engine.B_Scope.d_Values(c: c))] in __safeDI_d__(__safeDI_engineBuilder_d_: __safeDI_engineBuilder_d_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_d.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c, d: d))
		    return B.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d__(__safeDI_engineBuilder_d_: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_d_reenter_Instantiator__B: Instantiator<B>?, __safeDI_c_reenter_Instantiator__A: Instantiator<A>?, __safeDI_c_reenter_Instantiator__B: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_d_reenter_Instantiator__A: Instantiator<A> = Instantiator<A> { __safeDI_d__(__safeDI_engineBuilder_d_: __safeDI_engineBuilder_d_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered) }
		    let c = if let __safeDI_c_reenter_Instantiator__B { __safeDI_c_reenter_Instantiator__B } else { Instantiator<B> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_d_.c(SafeDIMockScope_Engine.A_Scope.c_Values())] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true)) } }
		    let d = if let __safeDI_d_reenter_Instantiator__B { __safeDI_d_reenter_Instantiator__B } else { Instantiator<B> { [__safeDI_engineBuilder_d = __safeDI_engineBuilder_d_.d(SafeDIMockScope_Engine.A_Scope.d_Values(c: c))] in __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d, nearestOfType: true)) } }
		    return A.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c_(__safeDI_c_reenter_Instantiator__B: Instantiator<B>, __safeDI_d_reenter_Instantiator__B: Instantiator<B>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let c = __safeDI_c_reenter_Instantiator__B
		    let d = __safeDI_d_reenter_Instantiator__B
		    return A.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d_(__safeDI_c_reenter_Instantiator__B: Instantiator<B>, __safeDI_d_reenter_Instantiator__B: Instantiator<B>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let c = __safeDI_c_reenter_Instantiator__B
		    let d = __safeDI_d_reenter_Instantiator__B
		    return A.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_engineBuilder_c = __safeDI_engineBuilder_e.c(SafeDIMockScope_Engine.A_Scope.c_Values())
		    let c = Instantiator<B> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_d_reenter_Instantiator__B: nil, __safeDI_d_reenter_Instantiator__A: nil, __safeDI_c_reenter_Instantiator__A: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true)) }
		    let __safeDI_engineBuilder_d = __safeDI_engineBuilder_e.d(SafeDIMockScope_Engine.A_Scope.d_Values(c: c))
		    let d = Instantiator<B> { __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_c_reenter_Instantiator__B: nil, __safeDI_d_reenter_Instantiator__A: nil, __safeDI_c_reenter_Instantiator__A: nil, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d, nearestOfType: true)) }
		    return A.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let e = Instantiator<A> {
		    __safeDI_e(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.e))
		}
		return Root(e: e)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInB("\\(route).c") }, d: { _ in engineInB("\\(route).d") })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInA("\\(route).c") }, d: { _ in engineInA("\\(route).d") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(e: { _ in engineInA("e") }))
		for engine in [
		    root.e.instantiate().c.instantiate().engine,
		    root.e.instantiate().d.instantiate().engine,
		    root.e.instantiate().c.instantiate().c.instantiate().d.instantiate().engine,
		    root.e.instantiate().c.instantiate().c.instantiate().d.instantiate().d.instantiate().c.instantiate().engine,
		    root.e.instantiate().d.instantiate().c.instantiate().c.instantiate().c.instantiate().d.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		e.c
		e.d
		e.c.c.d
		e.c
		e.d

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesEachNilConditionOnce_whenReentryIsUnneededBesideTwoOthers() async throws {
		// The call that builds `R`’s `b` needs one re-entry only where two others are missing, which is bound once under a name
		// of its own.
		let source = """
		@Instantiable(generateMock: .public)
		public final class R: Instantiable {
		 public init(engine: Engine, r: Instantiator<R>, a: A, b: Instantiator<B>) { self.engine = engine ; self.r = r ; self.a = a ; self.b = b }
		 @Instantiated let engine: Engine
		 @Instantiated let r: Instantiator<R>
		 @Instantiated let a: A
		 @Instantiated let b: Instantiator<B>
		}
		@Instantiable
		public final class A: Instantiable {
		 public init(r: Instantiator<R>, a: Instantiator<A>, b: B) { self.r = r ; self.a = a ; self.b = b }
		 @Instantiated let r: Instantiator<R>
		 @Instantiated let a: Instantiator<A>
		 @Instantiated let b: B
		}
		@Instantiable
		public final class B: Instantiable {
		 public init(engine: Engine, a: Instantiator<A>) { self.engine = engine ; self.a = a }
		 @Instantiated let engine: Engine
		 @Instantiated let a: Instantiator<A>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "R", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let engine: Engine = __safeDI_engineBuilder.engine(SafeDIMockScope_Engine.engine_Values())
		let __safeDI_engineBuilder_r = __safeDI_engineBuilder.r(SafeDIMockScope_Engine.r_Values(engine: engine))
		func __safeDI_r(__safeDI_engineBuilder_r: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, __safeDI_b_reenter_B: ErasedInstantiator<(), B>?, __safeDI_a_reenter_Instantiator__A: Instantiator<A>?, __safeDI_b_reenter_Instantiator__B: Instantiator<B>?, __safeDI_a_reenter_A: ErasedInstantiator<(), A>?, __safeDI_entered: __safeDI_Entered<__safeDI_R_MockConfiguration>) -> R {
		    let __safeDI_r_reenter: Instantiator<R> = Instantiator<R> { __safeDI_r(__safeDI_engineBuilder_r: __safeDI_engineBuilder_r, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_b_reenter_Instantiator__B: __safeDI_b_reenter_Instantiator__B, __safeDI_a_reenter_A: __safeDI_a_reenter_A, __safeDI_entered: __safeDI_entered) }
		    let engine: Engine = __safeDI_engineBuilder_r.engine(SafeDIMockScope_Engine.engine_Values())
		    let r = __safeDI_r_reenter
		    let __safeDI_a_known: A? = if __safeDI_a_reenter_A == nil, let __safeDI_b_reenter_B { __safeDI_a(__safeDI_r_reenter: __safeDI_r_reenter, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } else { nil }
		    let a: A = if let __safeDI_a_reenter_A { __safeDI_a_reenter_A.instantiate() } else if let __safeDI_a_known { __safeDI_a_known } else { __safeDI_a__(__safeDI_engineBuilder_a: __safeDI_engineBuilder_r.a(SafeDIMockScope_Engine.a_Values(engine: engine, r: r)), __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_b_reenter_Instantiator__B: nil, __safeDI_r_reenter: __safeDI_r_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let b = if let __safeDI_b_reenter_Instantiator__B { __safeDI_b_reenter_Instantiator__B } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_r.b(SafeDIMockScope_Engine.b_Values(engine: engine, r: r, a: a)), __safeDI_r_reenter = __safeDI_a_reenter_Instantiator__A == nil ? __safeDI_r_reenter : nil, __safeDI_b_reenter_B = __safeDI_a_reenter_Instantiator__A == nil ? __safeDI_b_reenter_B : nil] in __safeDI_b_(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_r_reenter: __safeDI_r_reenter, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_a_reenter_A: nil, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    return R.__safeDI_init(engine: engine, r: r, a: a, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a__(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter_B: ErasedInstantiator<(), B>?, __safeDI_a_reenter_Instantiator__A: Instantiator<A>?, __safeDI_b_reenter_Instantiator__B: Instantiator<B>?, __safeDI_r_reenter: Instantiator<R>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter_A: ErasedInstantiator<(), A> = ErasedInstantiator<(), A> { __safeDI_a__(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_b_reenter_Instantiator__B: __safeDI_b_reenter_Instantiator__B, __safeDI_r_reenter: __safeDI_r_reenter, __safeDI_entered: __safeDI_entered) }
		    let r = if let __safeDI_r_reenter { __safeDI_r_reenter } else { Instantiator<R> { [__safeDI_engineBuilder_r = __safeDI_engineBuilder_a.r(SafeDIMockScope_Engine.A_Scope.r_Values())] in __safeDI_r(__safeDI_engineBuilder_r: __safeDI_engineBuilder_r, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_b_reenter_Instantiator__B: __safeDI_b_reenter_Instantiator__B, __safeDI_a_reenter_A: __safeDI_a_reenter_A, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.r, nearestOfType: true)) } }
		    let __safeDI_a_known: Instantiator<A>? = if let __safeDI_r_reenter, let __safeDI_b_reenter_B { Instantiator<A> { __safeDI_a_(__safeDI_r_reenter: __safeDI_r_reenter, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let a = if let __safeDI_a_reenter_Instantiator__A { __safeDI_a_reenter_Instantiator__A } else if let __safeDI_a_known { __safeDI_a_known } else { Instantiator<A> { [__safeDI_engineBuilder_a_ = __safeDI_engineBuilder_a.a(SafeDIMockScope_Engine.A_Scope.a_Values(r: r)), __safeDI_b_reenter_Instantiator__B = __safeDI_r_reenter == nil ? __safeDI_b_reenter_Instantiator__B : nil, __safeDI_a_reenter_A = __safeDI_r_reenter == nil ? __safeDI_a_reenter_A : nil] in __safeDI_a___(__safeDI_engineBuilder_a_: __safeDI_engineBuilder_a_, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_b_reenter_Instantiator__B: __safeDI_b_reenter_Instantiator__B, __safeDI_a_reenter_A: __safeDI_a_reenter_A, __safeDI_r_reenter: __safeDI_r_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let __safeDI_a_reenter_A_for_b = __safeDI_r_reenter == nil && __safeDI_a_reenter_Instantiator__A == nil
		    let __safeDI_b_reenter_Instantiator__B_for_b = __safeDI_r_reenter == nil && __safeDI_a_reenter_Instantiator__A == nil
		    let b: B = if let __safeDI_b_reenter_B { __safeDI_b_reenter_B.instantiate() } else { __safeDI_b(__safeDI_engineBuilder_b_: __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(r: r, a: a)), __safeDI_r_reenter: __safeDI_a_reenter_Instantiator__A == nil ? __safeDI_r_reenter : nil, __safeDI_b_reenter_Instantiator__B: __safeDI_b_reenter_Instantiator__B_for_b ? __safeDI_b_reenter_Instantiator__B : nil, __safeDI_a_reenter_A: __safeDI_a_reenter_A_for_b ? __safeDI_a_reenter_A : nil, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    return A.__safeDI_init(r: r, a: a, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a___(__safeDI_engineBuilder_a_: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter_B: ErasedInstantiator<(), B>?, __safeDI_b_reenter_Instantiator__B: Instantiator<B>?, __safeDI_a_reenter_A: ErasedInstantiator<(), A>?, __safeDI_r_reenter: Instantiator<R>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter_Instantiator__A: Instantiator<A> = Instantiator<A> { __safeDI_a___(__safeDI_engineBuilder_a_: __safeDI_engineBuilder_a_, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_b_reenter_Instantiator__B: __safeDI_b_reenter_Instantiator__B, __safeDI_a_reenter_A: __safeDI_a_reenter_A, __safeDI_r_reenter: __safeDI_r_reenter, __safeDI_entered: __safeDI_entered) }
		    let r = if let __safeDI_r_reenter { __safeDI_r_reenter } else { Instantiator<R> { [__safeDI_engineBuilder_r = __safeDI_engineBuilder_a_.r(SafeDIMockScope_Engine.A_Scope.r_Values())] in __safeDI_r(__safeDI_engineBuilder_r: __safeDI_engineBuilder_r, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_b_reenter_Instantiator__B: __safeDI_b_reenter_Instantiator__B, __safeDI_a_reenter_A: __safeDI_a_reenter_A, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.r, nearestOfType: true)) } }
		    let a = __safeDI_a_reenter_Instantiator__A
		    let b: B = if let __safeDI_b_reenter_B { __safeDI_b_reenter_B.instantiate() } else { __safeDI_b(__safeDI_engineBuilder_b_: __safeDI_engineBuilder_a_.b(SafeDIMockScope_Engine.A_Scope.b_Values(r: r, a: a)), __safeDI_r_reenter: nil, __safeDI_b_reenter_Instantiator__B: nil, __safeDI_a_reenter_A: nil, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    return A.__safeDI_init(r: r, a: a, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b_: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_r_reenter: Instantiator<R>?, __safeDI_b_reenter_Instantiator__B: Instantiator<B>?, __safeDI_a_reenter_A: ErasedInstantiator<(), A>?, __safeDI_a_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter_B: ErasedInstantiator<(), B> = ErasedInstantiator<(), B> { __safeDI_b(__safeDI_engineBuilder_b_: __safeDI_engineBuilder_b_, __safeDI_r_reenter: __safeDI_r_reenter, __safeDI_b_reenter_Instantiator__B: __safeDI_b_reenter_Instantiator__B, __safeDI_a_reenter_A: __safeDI_a_reenter_A, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered) }
		    let engine: Engine = __safeDI_engineBuilder_b_.engine(SafeDIMockScope_Engine.B_Scope.engine_Values())
		    let __safeDI_a_known: Instantiator<A>? = if let __safeDI_r_reenter { Instantiator<A> { __safeDI_a_(__safeDI_r_reenter: __safeDI_r_reenter, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let a = if let __safeDI_a_reenter_Instantiator__A { __safeDI_a_reenter_Instantiator__A } else if let __safeDI_a_known { __safeDI_a_known } else { Instantiator<A> { [__safeDI_engineBuilder_a_ = __safeDI_engineBuilder_b_.a(SafeDIMockScope_Engine.B_Scope.a_Values(engine: engine)), __safeDI_b_reenter_Instantiator__B = __safeDI_r_reenter == nil ? __safeDI_b_reenter_Instantiator__B : nil, __safeDI_a_reenter_A = __safeDI_r_reenter == nil ? __safeDI_a_reenter_A : nil] in __safeDI_a___(__safeDI_engineBuilder_a_: __safeDI_engineBuilder_a_, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_b_reenter_Instantiator__B: __safeDI_b_reenter_Instantiator__B, __safeDI_a_reenter_A: __safeDI_a_reenter_A, __safeDI_r_reenter: __safeDI_r_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    return B.__safeDI_init(engine: engine, a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b_(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_r_reenter: Instantiator<R>?, __safeDI_b_reenter_B: ErasedInstantiator<(), B>?, __safeDI_a_reenter_A: ErasedInstantiator<(), A>?, __safeDI_a_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter_Instantiator__B: Instantiator<B> = Instantiator<B> { __safeDI_b_(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_r_reenter: __safeDI_r_reenter, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_a_reenter_A: __safeDI_a_reenter_A, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered) }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values())
		    let __safeDI_a_known: Instantiator<A>? = if let __safeDI_r_reenter, let __safeDI_b_reenter_B { Instantiator<A> { __safeDI_a_(__safeDI_r_reenter: __safeDI_r_reenter, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let a = if let __safeDI_a_reenter_Instantiator__A { __safeDI_a_reenter_Instantiator__A } else if let __safeDI_a_known { __safeDI_a_known } else { Instantiator<A> { [__safeDI_engineBuilder_a_ = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values(engine: engine)), __safeDI_b_reenter_Instantiator__B = __safeDI_r_reenter == nil ? __safeDI_b_reenter_Instantiator__B : nil, __safeDI_a_reenter_A = __safeDI_r_reenter == nil ? __safeDI_a_reenter_A : nil] in __safeDI_a___(__safeDI_engineBuilder_a_: __safeDI_engineBuilder_a_, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_b_reenter_Instantiator__B: __safeDI_b_reenter_Instantiator__B, __safeDI_a_reenter_A: __safeDI_a_reenter_A, __safeDI_r_reenter: __safeDI_r_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    return B.__safeDI_init(engine: engine, a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(__safeDI_r_reenter: Instantiator<R>, __safeDI_b_reenter_B: ErasedInstantiator<(), B>, __safeDI_a_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let r = __safeDI_r_reenter
		    let a = if let __safeDI_a_reenter_Instantiator__A { __safeDI_a_reenter_Instantiator__A } else { Instantiator<A> { __safeDI_a_(__safeDI_r_reenter: __safeDI_r_reenter, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let b = __safeDI_b_reenter_B.instantiate()
		    return A.__safeDI_init(r: r, a: a, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a_(__safeDI_r_reenter: Instantiator<R>, __safeDI_b_reenter_B: ErasedInstantiator<(), B>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter_Instantiator__A: Instantiator<A> = Instantiator<A> { __safeDI_a_(__safeDI_r_reenter: __safeDI_r_reenter, __safeDI_b_reenter_B: __safeDI_b_reenter_B, __safeDI_entered: __safeDI_entered) }
		    let r = __safeDI_r_reenter
		    let a = __safeDI_a_reenter_Instantiator__A
		    let b = __safeDI_b_reenter_B.instantiate()
		    return A.__safeDI_init(r: r, a: a, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let r = Instantiator<R> { __safeDI_r(__safeDI_engineBuilder_r: __safeDI_engineBuilder_r, __safeDI_b_reenter_B: nil, __safeDI_a_reenter_Instantiator__A: nil, __safeDI_b_reenter_Instantiator__B: nil, __safeDI_a_reenter_A: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.r, nearestOfType: true)) }
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(engine: engine, r: r))
		let a: A = __safeDI_a__(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter_B: nil, __safeDI_a_reenter_Instantiator__A: nil, __safeDI_b_reenter_Instantiator__B: nil, __safeDI_r_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.a, nearestOfType: true))
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(engine: engine, r: r, a: a))
		let b = Instantiator<B> { __safeDI_b_(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_r_reenter: nil, __safeDI_b_reenter_B: nil, __safeDI_a_reenter_A: nil, __safeDI_a_reenter_Instantiator__A: nil, __safeDI_entered: __safeDI_entered.entering(4, safeDIOverrides.b, nearestOfType: true)) }
		return R(engine: engine, r: r, a: a, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_spellsReentryName_whenLabelIsKeyword() async throws {
		// `default` is a label the loop’s names join to other text.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(`in`: Instantiator<B>, engine: Engine) {
		        self.`in` = `in`
		        self.engine = engine
		    }

		    @Instantiated let `in`: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(`default`: Instantiator<A>, engine: Engine) {
		        self.`default` = `default`
		        self.engine = engine
		    }

		    @Instantiated let `default`: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(`default`: Instantiator<A>, `in`: Instantiator<B>) {
		        self.`default` = `default`
		        self.`in` = `in`
		    }

		    @Instantiated let `default`: Instantiator<A>
		    @Instantiated let `in`: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_default = __safeDI_engineBuilder.`default`(SafeDIMockScope_Engine.default_Values())
		func __safeDI_default(__safeDI_engineBuilder_default: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_in_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_default_reenter: Instantiator<A> = Instantiator<A> { __safeDI_default(__safeDI_engineBuilder_default: __safeDI_engineBuilder_default, __safeDI_in_reenter: __safeDI_in_reenter, __safeDI_entered: __safeDI_entered) }
		    let `in` = if let __safeDI_in_reenter { __safeDI_in_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_in = __safeDI_engineBuilder_default.`in`(SafeDIMockScope_Engine.A_Scope.in_Values())] in __safeDI_in(__safeDI_engineBuilder_in: __safeDI_engineBuilder_in, __safeDI_default_reenter: __safeDI_default_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.`in`, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_default.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(in: `in`))
		    return A.__safeDI_init(in: `in`, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_in(__safeDI_engineBuilder_in: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_default_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_in_reenter: Instantiator<B> = Instantiator<B> { __safeDI_in(__safeDI_engineBuilder_in: __safeDI_engineBuilder_in, __safeDI_default_reenter: __safeDI_default_reenter, __safeDI_entered: __safeDI_entered) }
		    let `default` = if let __safeDI_default_reenter { __safeDI_default_reenter } else { Instantiator<A> { [__safeDI_engineBuilder_default = __safeDI_engineBuilder_in.`default`(SafeDIMockScope_Engine.B_Scope.default_Values())] in __safeDI_default(__safeDI_engineBuilder_default: __safeDI_engineBuilder_default, __safeDI_in_reenter: __safeDI_in_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_in.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(default: `default`))
		    return B.__safeDI_init(default: `default`, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let `default` = Instantiator<A> { __safeDI_default(__safeDI_engineBuilder_default: __safeDI_engineBuilder_default, __safeDI_in_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.`default`, nearestOfType: true)) }
		let __safeDI_engineBuilder_in = __safeDI_engineBuilder.`in`(SafeDIMockScope_Engine.in_Values(default: `default`))
		let `in` = Instantiator<B> { __safeDI_in(__safeDI_engineBuilder_in: __safeDI_engineBuilder_in, __safeDI_default_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.`in`, nearestOfType: true)) }
		return Root(default: `default`, in: `in`)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(`in`: { _ in engineInB("\\(route).in") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(`default`: { _ in engineInA("\\(route).default") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(`default`: { _ in engineInA("default") }, `in`: { _ in engineInB("in") }))
		for engine in [
		    root.`default`.instantiate().`in`.instantiate().`default`.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		default

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsNoKind_whenFunctionIsEnteredAsConstantAndWrapper() async throws {
		// `B` builds `a` by value and `C` through an `Instantiator`, so `A`’s function is entered as two kinds and hands on no
		// re-entry of its own.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, c: Instantiator<C>, engine: Engine) {
		        self.b = b
		        self.c = c
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let c: Instantiator<C>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: A, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: A
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(b: Instantiator<B>, c: Instantiator<C>) {
		        self.b = b
		        self.c = c
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let c: Instantiator<C>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values())
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a: A = __safeDI_a(__safeDI_b_reenter: __safeDI_b_reenter, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(__safeDI_b_reenter: Instantiator<B>, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let b = __safeDI_b_reenter
		    let c = if let __safeDI_c_reenter { __safeDI_c_reenter } else { Instantiator<C> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_a.c(SafeDIMockScope_Engine.A_Scope.c_Values(b: b))] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_C_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, c: c))
		    return A.__safeDI_init(b: b, c: c, engine: engine, safeDIBuilder: nil)
		}
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_c_reenter: Instantiator<C> = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_engineBuilder_a_ = __safeDI_engineBuilder_c.a(SafeDIMockScope_Engine.C_Scope.a_Values())
		    let a = Instantiator<A> { __safeDI_a_(__safeDI_engineBuilder_a_: __safeDI_engineBuilder_a_, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(a: a))
		    return C.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a_(__safeDI_engineBuilder_a_: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a_.b(SafeDIMockScope_Engine.A_Scope.b_Values())] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_B_MockConfiguration(), nearestOfType: true)) } }
		    let c = __safeDI_c_reenter
		    let engine: Engine = __safeDI_engineBuilder_a_.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, c: c))
		    return A.__safeDI_init(b: b, c: c, engine: engine, safeDIBuilder: nil)
		}
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_c_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.b, nearestOfType: true)) }
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(b: b))
		let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.c, nearestOfType: true)) }
		return Root(b: b, c: c)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		func engineInC(_ route: String) -> Root.SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in engineInB("\\(route).b") }, c: { _ in engineInC("\\(route).c") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(b: { _ in engineInB("b") }, c: { _ in engineInC("c") }))
		for engine in [
		    root.b.instantiate().a.c.instantiate().a.instantiate().b.instantiate().engine,
		    root.c.instantiate().a.instantiate().b.instantiate().a.c.instantiate().engine,
		    root.c.instantiate().a.instantiate().c.instantiate().a.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		b
		c
		c.a

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsLoopMembersMock_whenLoopMemberHasHandWrittenMock() async throws {
		// `A` has a `mock()` of its own, which its function calls in place of the initializer.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine

		    public static func mock(b: Instantiator<B>, engine: Engine) -> A {
		        A(b: b, engine: engine)
		    }
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>) {
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: Instantiator<A> = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values())] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_mock(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration())) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		return Root(a: a, b: b)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in engineInB("\\(route).b") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(a: { _ in engineInA("a") }, b: { _ in engineInB("b") }))
		for engine in [
		    root.a.instantiate().b.instantiate().a.instantiate().engine,
		    root.b.instantiate().a.instantiate().b.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		a
		b

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoReentryOfItsOwn_whenLoopMemberForwards() async throws {
		// `A` forwards `name`, which each call gives another value, so no function takes a re-entry of `A`’s; `B`’s is handed on
		// as elsewhere.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(name: String, b: Instantiator<B>, engine: Engine) {
		        self.name = name
		        self.b = b
		        self.engine = engine
		    }

		    @Forwarded let name: String
		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>) {
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(name: String, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(name: name))
		    let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(name: name, b: b))
		    return A.__safeDI_init(name: name, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> { __safeDI_a(name: $0, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(name: $0, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		return Root(a: a, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsOutputWithoutReentries_whenMockHandsLoopLazyWrapper() async throws {
		// The loop reads a `mark` that a mock binds as a `LazilyInstantiated`, which no function of the loop is handed as the
		// value it takes: the mock is written as it was before loops had re-entries.
		let source = """
		@Instantiable
		public final class Mark: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class T: Instantiable {
		    public init(mark: Mark?, next: Instantiator<C>, engine: Engine) {
		        self.mark = mark
		        self.next = next
		        self.engine = engine
		    }
		    @Received(onlyIfAvailable: true) public let mark: Mark?
		    @Instantiated public let next: Instantiator<C>
		    @Instantiated public let engine: Engine
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(mark: Mark, tBuilder: Instantiator<T>) {
		        self.mark = mark
		        self.tBuilder = tBuilder
		    }
		    @Instantiated public let mark: Mark
		    @Instantiated public let tBuilder: Instantiator<T>
		}

		@Instantiable(generateMock: .public)
		public final class Two: Instantiable {
		    public init(tBuilder: Instantiator<T>, cBuilder: Instantiator<C>, mark: LazilyInstantiated<Mark>) {
		        self.tBuilder = tBuilder
		        self.cBuilder = cBuilder
		        self.mark = mark
		    }
		    @Instantiated public let tBuilder: Instantiator<T>
		    @Instantiated public let cBuilder: Instantiator<C>
		    @Instantiated public let mark: LazilyInstantiated<Mark>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Two", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		func __safeDI_mark() -> Mark {
		    if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		}
		let mark = LazilyInstantiated<Mark>(__safeDI_mark)
		let __safeDI_engineBuilder_tBuilder = __safeDI_engineBuilder.tBuilder(SafeDIMockScope_Engine.tBuilder_Values(mark: mark))
		func __safeDI_tBuilder(mark: Mark?, __safeDI_engineBuilder_tBuilder: SafeDIMockScope_Engine.T_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T_MockConfiguration>) -> T {
		    let next = Instantiator<C> { __safeDI_next(__safeDI_engineBuilder_tBuilder: __safeDI_engineBuilder_tBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_C_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_tBuilder.engine(SafeDIMockScope_Engine.T_Scope.engine_Values(mark: mark, next: next))
		    return T.__safeDI_init(mark: mark, next: next, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_next(__safeDI_engineBuilder_tBuilder: SafeDIMockScope_Engine.T_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let tBuilder = Instantiator<T> { __safeDI_tBuilder(mark: mark, __safeDI_engineBuilder_tBuilder: __safeDI_engineBuilder_tBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.tBuilder, nearestOfType: true)) }
		    return C.__safeDI_init(mark: mark, tBuilder: tBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let tBuilder = Instantiator<T> { __safeDI_tBuilder(mark: mark.instance, __safeDI_engineBuilder_tBuilder: __safeDI_engineBuilder_tBuilder, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.tBuilder, nearestOfType: true)) }
		let __safeDI_engineBuilder_cBuilder = __safeDI_engineBuilder.cBuilder(SafeDIMockScope_Engine.cBuilder_Values(mark: mark, tBuilder: tBuilder))
		func __safeDI_tBuilder_(mark: Mark?, __safeDI_engineBuilder_tBuilder: SafeDIMockScope_Engine.T_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T_MockConfiguration>) -> T {
		    let next = Instantiator<C> { __safeDI_next(__safeDI_engineBuilder_tBuilder: __safeDI_engineBuilder_tBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_C_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_tBuilder.engine(SafeDIMockScope_Engine.T_Scope.engine_Values(mark: mark, next: next))
		    return T.__safeDI_init(mark: mark, next: next, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let __safeDI_engineBuilder_tBuilder = __safeDI_engineBuilder_cBuilder.tBuilder(SafeDIMockScope_Engine.C_Scope.tBuilder_Values(mark: mark))
		    let tBuilder = Instantiator<T> { __safeDI_tBuilder_(mark: mark, __safeDI_engineBuilder_tBuilder: __safeDI_engineBuilder_tBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.tBuilder, nearestOfType: true)) }
		    return C.__safeDI_init(mark: mark, tBuilder: tBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let cBuilder = Instantiator<C> {
		    __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.cBuilder))
		}
		return Two(tBuilder: tBuilder, cBuilder: cBuilder, mark: mark)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsFunctionWithoutValue_whenTypeHasTwoWaysToNeedNoValue() async throws {
		// `B` needs no builder value where `c`’s function is open, and none where `a`’s is.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(engine: Engine, b: Instantiator<B>) {
		        self.engine = engine
		        self.b = b
		    }

		    @Instantiated let engine: Engine
		    @Instantiated let b: Instantiator<B>
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(c: Instantiator<C>, a: Instantiator<A>) {
		        self.c = c
		        self.a = a
		    }

		    @Instantiated let c: Instantiator<C>
		    @Instantiated let a: Instantiator<A>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(engine: Engine, a: Instantiator<A>, b: B) {
		        self.engine = engine
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let engine: Engine
		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: B
		}

		@Instantiable(generateMock: .public)
		public final class Two: Instantiable {
		    public init(a: Instantiator<A>) {
		        self.a = a
		    }

		    @Instantiated let a: Instantiator<A>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Two", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values())
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(engine: engine))
		    let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    return A.__safeDI_init(engine: engine, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let a = Instantiator<A> { __safeDI_a(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let __safeDI_engineBuilder_c = __safeDI_engineBuilder_b.c(SafeDIMockScope_Engine.B_Scope.c_Values(a: a))
		    let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c, nearestOfType: true)) }
		    return B.__safeDI_init(c: c, a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let a = Instantiator<A> { __safeDI_a(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let b: B = __safeDI_b_(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_B_MockConfiguration(), nearestOfType: true))
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(a: a, b: b))
		    return C.__safeDI_init(engine: engine, a: a, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b_(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let a = Instantiator<A> { __safeDI_a(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c, nearestOfType: true)) }
		    return B.__safeDI_init(c: c, a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		return Two(a: a)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsOneReentryAtEverySpelling_whenTypeIsSpelledWithAndWithoutAny() async throws {
		// `B` spells the type of its `a` `any Service` and `C` spells it `Service`: one kind, which the label alone names, in the
		// spelling that says `any`.
		let source = """
		public protocol Service {}
		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class A: Instantiable, Service {
		    public init(b: Instantiator<B>, c: Instantiator<C>, engine: Engine) {
		        self.b = b
		        self.c = c
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let c: Instantiator<C>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: any Service, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: any Service
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(a: Service, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Service
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(b: Instantiator<B>, c: Instantiator<C>) {
		        self.b = b
		        self.c = c
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let c: Instantiator<C>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values())
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_a_reenter: ErasedInstantiator<(), any Service>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let a: any Service = if let __safeDI_a_reenter { __safeDI_a_reenter.instantiate() } else { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values()), __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> any Service {
		    let __safeDI_a_reenter: ErasedInstantiator<(), any Service> = ErasedInstantiator<(), any Service> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values())] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_c_reenter: nil, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_B_MockConfiguration(), nearestOfType: true)) } }
		    let c = if let __safeDI_c_reenter { __safeDI_c_reenter } else { Instantiator<C> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_a.c(SafeDIMockScope_Engine.A_Scope.c_Values(b: b))] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: nil, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_C_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, c: c))
		    return A.__safeDI_init(b: b, c: c, engine: engine, safeDIBuilder: nil)
		}
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_a_reenter: ErasedInstantiator<(), any Service>?, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_c_reenter: Instantiator<C> = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let a: Service = if let __safeDI_a_reenter { __safeDI_a_reenter.instantiate() } else { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_c.a(SafeDIMockScope_Engine.C_Scope.a_Values()), __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(a: a))
		    return C.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_c_reenter: nil, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.b, nearestOfType: true)) }
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(b: b))
		let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: nil, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.c, nearestOfType: true)) }
		return Root(b: b, c: c)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsOneTypeByTwoFunctions_whenOneLabelIsSpelledAsTypealiasAndAsItsTarget() async throws {
		// `B` spells the type of its `a` `any Service` and `C` spells it by a typealias of it, which SafeDI does not resolve: two
		// kinds under one label, so `A` gets a function for each, and each makes its `engine` with the value of its own place.
		let source = """
		public protocol Service {}
		public typealias ServiceAlias = any Service
		@Instantiable(fulfillingAdditionalTypes: [Service.self, ServiceAlias.self])
		public final class A: Instantiable, Service {
		    public init(b: Instantiator<B>, c: Instantiator<C>, engine: Engine) {
		        self.b = b
		        self.c = c
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let c: Instantiator<C>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: any Service, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: any Service
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(a: ServiceAlias, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: ServiceAlias
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(b: Instantiator<B>, c: Instantiator<C>) {
		        self.b = b
		        self.c = c
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let c: Instantiator<C>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values())
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a: any Service = __safeDI_a(__safeDI_b_reenter: __safeDI_b_reenter, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(1, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true))
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(__safeDI_b_reenter: Instantiator<B>, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> any Service {
		    let b = __safeDI_b_reenter
		    let c = if let __safeDI_c_reenter { __safeDI_c_reenter } else { Instantiator<C> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_a.c(SafeDIMockScope_Engine.A_Scope.c_Values(b: b))] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(2, __safeDI_C_MockConfiguration(), ownFieldLeftOut: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, c: c))
		    return A.__safeDI_init(b: b, c: c, engine: engine, safeDIBuilder: nil)
		}
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_c_reenter: Instantiator<C> = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_engineBuilder_a_ = __safeDI_engineBuilder_c.a(SafeDIMockScope_Engine.C_Scope.a_Values())
		    let a: ServiceAlias = __safeDI_a_(__safeDI_engineBuilder_a_: __safeDI_engineBuilder_a_, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(3, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true))
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(a: a))
		    return C.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a_(__safeDI_engineBuilder_a_: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> ServiceAlias {
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a_.b(SafeDIMockScope_Engine.A_Scope.b_Values())] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_B_MockConfiguration(), ownFieldLeftOut: true)) } }
		    let c = __safeDI_c_reenter
		    let engine: Engine = __safeDI_engineBuilder_a_.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, c: c))
		    return A.__safeDI_init(b: b, c: c, engine: engine, safeDIBuilder: nil)
		}
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_c_reenter: nil, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, safeDIOverrides.b)) }
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(b: b))
		let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.enteringFieldFirst(2, safeDIOverrides.c)) }
		return Root(b: b, c: c)
		""")
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in engineInB("\\(route).b") }, c: { _ in engineInC("\\(route).c") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		func engineInC(_ route: String) -> Root.SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(b: { _ in engineInB("b") }, c: { _ in engineInC("c") }))
		let aOfB = root.b.instantiate().a as! A
		let aOfC = root.c.instantiate().a as! A
		for engine in [
		    root.b.instantiate().engine,
		    aOfB.engine,
		    aOfB.b.instantiate().engine,
		    aOfB.c.instantiate().engine,
		    root.c.instantiate().engine,
		    aOfC.engine,
		    aOfC.b.instantiate().engine,
		    aOfC.c.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		b
		b.a
		b
		b.a.c
		c
		c.a
		c.a.b
		c

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesReentriesApart_whenOneLabelHoldsPlainAndSendable() async throws {
		// `d` is a plain and a `Sendable` builder of `T0`, two kinds under one label, which the type in their names tells apart.
		let source = """
		@Instantiable
		public final class T0: Instantiable {
		    public init(c: SendableInstantiator<T2>, d: Instantiator<T0>) { self.c = c; self.d = d; }
		    @Instantiated let c: SendableInstantiator<T2>
		    @Instantiated let d: Instantiator<T0>
		}
		@Instantiable
		public final class T1: Instantiable {
		    public init(c: SendableInstantiator<T2>, d: Instantiator<T0>, engine: Engine) { self.c = c; self.d = d; self.engine = engine; }
		    @Instantiated let c: SendableInstantiator<T2>
		    @Instantiated let d: Instantiator<T0>
		    @Instantiated let engine: Engine
		}
		@Instantiable
		public final class T2: Instantiable {
		    public init(d: SendableInstantiator<T0>) { self.d = d; }
		    @Instantiated let d: SendableInstantiator<T0>
		}
		@Instantiable(generateMock: .public)
		public final class R: Instantiable {
		    public init(c: Instantiator<T1>, d: Instantiator<T2>, e: Instantiator<T1>) { self.c = c; self.d = d; self.e = e; }
		    @Instantiated let c: Instantiator<T1>
		    @Instantiated let d: Instantiator<T2>
		    @Instantiated let e: Instantiator<T1>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "R", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		@Sendable nonisolated func __safeDI_d_(__safeDI_c_reenter: SendableInstantiator<T2>?, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let __safeDI_d_reenter_SendableInstantiator__T0: SendableInstantiator<T0> = SendableInstantiator<T0> { __safeDI_d_(__safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered) }
		    let c = if let __safeDI_c_reenter { __safeDI_c_reenter } else { SendableInstantiator<T2> { __safeDI_c(__safeDI_d_reenter_SendableInstantiator__T0: __safeDI_d_reenter_SendableInstantiator__T0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true)) } }
		    let d = Instantiator<T0> { __safeDI_d__(__safeDI_d_reenter_SendableInstantiator__T0: __safeDI_d_reenter_SendableInstantiator__T0, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T0_MockConfiguration(), nearestOfType: true)) }
		    return T0.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_c(__safeDI_d_reenter_SendableInstantiator__T0: SendableInstantiator<T0>?, __safeDI_entered: __safeDI_Entered<__safeDI_T2_MockConfiguration>) -> T2 {
		    let __safeDI_c_reenter: SendableInstantiator<T2> = SendableInstantiator<T2> { __safeDI_c(__safeDI_d_reenter_SendableInstantiator__T0: __safeDI_d_reenter_SendableInstantiator__T0, __safeDI_entered: __safeDI_entered) }
		    let d = if let __safeDI_d_reenter_SendableInstantiator__T0 { __safeDI_d_reenter_SendableInstantiator__T0 } else { SendableInstantiator<T0> { __safeDI_d_(__safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_T0_MockConfiguration(), nearestOfType: true)) } }
		    return T2.__safeDI_init(d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_d__(__safeDI_d_reenter_SendableInstantiator__T0: SendableInstantiator<T0>, __safeDI_c_reenter: SendableInstantiator<T2>?, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let __safeDI_d_reenter_Instantiator__T0: Instantiator<T0> = Instantiator<T0> { __safeDI_d__(__safeDI_d_reenter_SendableInstantiator__T0: __safeDI_d_reenter_SendableInstantiator__T0, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered) }
		    let c = if let __safeDI_c_reenter { __safeDI_c_reenter } else { SendableInstantiator<T2> { __safeDI_c(__safeDI_d_reenter_SendableInstantiator__T0: __safeDI_d_reenter_SendableInstantiator__T0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true)) } }
		    let d = __safeDI_d_reenter_Instantiator__T0
		    return T0.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(__safeDI_entered: __safeDI_Entered<__safeDI_T2_MockConfiguration>) -> T2 {
		    let d = SendableInstantiator<T0> { __safeDI_d_(__safeDI_c_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_T0_MockConfiguration(), nearestOfType: true)) }
		    return T2.__safeDI_init(d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let d = Instantiator<T2> {
		    __safeDI_d(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.d))
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(d: d))
		func __safeDI_d___(__safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let __safeDI_d_reenter_Instantiator__T0: Instantiator<T0> = Instantiator<T0> { __safeDI_d___(__safeDI_entered: __safeDI_entered) }
		    let c = SendableInstantiator<T2> { __safeDI_c(__safeDI_d_reenter_SendableInstantiator__T0: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true)) }
		    let d = __safeDI_d_reenter_Instantiator__T0
		    return T0.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c_(safeDIOverrides: __safeDI_T1_MockConfiguration) -> T1 {
		    let __safeDI_c__overrides = safeDIOverrides.c
		    let c = SendableInstantiator<T2> { __safeDI_c(__safeDI_d_reenter_SendableInstantiator__T0: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_c__overrides, nearestOfType: true)) }
		    let d = Instantiator<T0> { __safeDI_d___(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.d, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.T1_Scope.engine_Values(c: c, d: d))
		    return T1.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		let c = Instantiator<T1> {
		    __safeDI_c_(safeDIOverrides: safeDIOverrides.c)
		}
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(d: d, c: c))
		func __safeDI_e(safeDIOverrides: __safeDI_T1_MockConfiguration) -> T1 {
		    let __safeDI_c__overrides = safeDIOverrides.c
		    let c = SendableInstantiator<T2> { __safeDI_c(__safeDI_d_reenter_SendableInstantiator__T0: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_c__overrides, nearestOfType: true)) }
		    let d = Instantiator<T0> { __safeDI_d___(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.d, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_e.engine(SafeDIMockScope_Engine.T1_Scope.engine_Values(c: c, d: d))
		    return T1.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		let e = Instantiator<T1> {
		    __safeDI_e(safeDIOverrides: safeDIOverrides.e)
		}
		return R(c: c, d: d, e: e)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesEachNilConditionOfAnother_whenRingIsEnteredAtEveryType() async throws {
		// A ring of five, entered at each of its types: the call of each function passes `nil` for a re-entry that those nearer
		// to it make unneeded, by a condition that names the one before it and the one re-entry more.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(c: Instantiator<C>, engine: Engine) {
		        self.c = c
		        self.engine = engine
		    }

		    @Instantiated let c: Instantiator<C>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(d: Instantiator<D>, engine: Engine) {
		        self.d = d
		        self.engine = engine
		    }

		    @Instantiated let d: Instantiator<D>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class D: Instantiable {
		    public init(e: Instantiator<E>, engine: Engine) {
		        self.e = e
		        self.engine = engine
		    }

		    @Instantiated let e: Instantiator<E>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class E: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>, c: Instantiator<C>, d: Instantiator<D>, e: Instantiator<E>) {
		        self.a = a
		        self.b = b
		        self.c = c
		        self.d = d
		        self.e = e
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		    @Instantiated let c: Instantiator<C>
		    @Instantiated let d: Instantiator<D>
		    @Instantiated let e: Instantiator<E>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_d_reenter: Instantiator<D>?, __safeDI_e_reenter: Instantiator<E>?, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: Instantiator<A> = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_e_reenter_for_b = __safeDI_c_reenter == nil && __safeDI_d_reenter == nil
		    let __safeDI_a_reenter_for_b = __safeDI_e_reenter_for_b && __safeDI_e_reenter == nil
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values()), __safeDI_d_reenter = __safeDI_c_reenter == nil ? __safeDI_d_reenter : nil, __safeDI_e_reenter = __safeDI_e_reenter_for_b ? __safeDI_e_reenter : nil, __safeDI_a_reenter = __safeDI_a_reenter_for_b ? __safeDI_a_reenter : nil] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_d_reenter: Instantiator<D>?, __safeDI_e_reenter: Instantiator<E>?, __safeDI_a_reenter: Instantiator<A>?, __safeDI_c_reenter: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_a_reenter_for_c = __safeDI_d_reenter == nil && __safeDI_e_reenter == nil
		    let __safeDI_b_reenter_for_c = __safeDI_a_reenter_for_c && __safeDI_a_reenter == nil
		    let c = if let __safeDI_c_reenter { __safeDI_c_reenter } else { Instantiator<C> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_b.c(SafeDIMockScope_Engine.B_Scope.c_Values()), __safeDI_a_reenter = __safeDI_a_reenter_for_c ? __safeDI_a_reenter : nil, __safeDI_e_reenter = __safeDI_d_reenter == nil ? __safeDI_e_reenter : nil, __safeDI_b_reenter = __safeDI_b_reenter_for_c ? __safeDI_b_reenter : nil] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c))
		    return B.__safeDI_init(c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_e_reenter: Instantiator<E>?, __safeDI_b_reenter: Instantiator<B>?, __safeDI_d_reenter: Instantiator<D>?, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_c_reenter: Instantiator<C> = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_b_reenter_for_d = __safeDI_a_reenter == nil && __safeDI_e_reenter == nil
		    let __safeDI_c_reenter_for_d = __safeDI_b_reenter_for_d && __safeDI_b_reenter == nil
		    let d = if let __safeDI_d_reenter { __safeDI_d_reenter } else { Instantiator<D> { [__safeDI_engineBuilder_d = __safeDI_engineBuilder_c.d(SafeDIMockScope_Engine.C_Scope.d_Values()), __safeDI_a_reenter = __safeDI_e_reenter == nil ? __safeDI_a_reenter : nil, __safeDI_b_reenter = __safeDI_b_reenter_for_d ? __safeDI_b_reenter : nil, __safeDI_c_reenter = __safeDI_c_reenter_for_d ? __safeDI_c_reenter : nil] in __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.d, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(d: d))
		    return C.__safeDI_init(d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(__safeDI_engineBuilder_d: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_b_reenter: Instantiator<B>?, __safeDI_c_reenter: Instantiator<C>?, __safeDI_e_reenter: Instantiator<E>?, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let __safeDI_d_reenter: Instantiator<D> = Instantiator<D> { __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_c_reenter_for_e = __safeDI_a_reenter == nil && __safeDI_b_reenter == nil
		    let __safeDI_d_reenter_for_e = __safeDI_c_reenter_for_e && __safeDI_c_reenter == nil
		    let e = if let __safeDI_e_reenter { __safeDI_e_reenter } else { Instantiator<E> { [__safeDI_engineBuilder_e = __safeDI_engineBuilder_d.e(SafeDIMockScope_Engine.D_Scope.e_Values()), __safeDI_b_reenter = __safeDI_a_reenter == nil ? __safeDI_b_reenter : nil, __safeDI_c_reenter = __safeDI_c_reenter_for_e ? __safeDI_c_reenter : nil, __safeDI_d_reenter = __safeDI_d_reenter_for_e ? __safeDI_d_reenter : nil] in __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.e, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_d.engine(SafeDIMockScope_Engine.D_Scope.engine_Values(e: e))
		    return D.__safeDI_init(e: e, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(__safeDI_engineBuilder_e: SafeDIMockScope_Engine.E_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_c_reenter: Instantiator<C>?, __safeDI_d_reenter: Instantiator<D>?, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_E_MockConfiguration>) -> E {
		    let __safeDI_e_reenter: Instantiator<E> = Instantiator<E> { __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_d_reenter_for_a = __safeDI_b_reenter == nil && __safeDI_c_reenter == nil
		    let __safeDI_e_reenter_for_a = __safeDI_d_reenter_for_a && __safeDI_d_reenter == nil
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_e.a(SafeDIMockScope_Engine.E_Scope.a_Values()), __safeDI_c_reenter = __safeDI_b_reenter == nil ? __safeDI_c_reenter : nil, __safeDI_d_reenter = __safeDI_d_reenter_for_a ? __safeDI_d_reenter : nil, __safeDI_e_reenter = __safeDI_e_reenter_for_a ? __safeDI_e_reenter : nil] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_e.engine(SafeDIMockScope_Engine.E_Scope.engine_Values(a: a))
		    return E.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: nil, __safeDI_d_reenter: nil, __safeDI_e_reenter: nil, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_d_reenter: nil, __safeDI_e_reenter: nil, __safeDI_a_reenter: nil, __safeDI_c_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(a: a, b: b))
		let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_a_reenter: nil, __safeDI_e_reenter: nil, __safeDI_b_reenter: nil, __safeDI_d_reenter: nil, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.c, nearestOfType: true)) }
		let __safeDI_engineBuilder_d = __safeDI_engineBuilder.d(SafeDIMockScope_Engine.d_Values(a: a, b: b, c: c))
		let d = Instantiator<D> { __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_a_reenter: nil, __safeDI_b_reenter: nil, __safeDI_c_reenter: nil, __safeDI_e_reenter: nil, __safeDI_entered: __safeDI_entered.entering(3, safeDIOverrides.d, nearestOfType: true)) }
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(a: a, b: b, c: c, d: d))
		let e = Instantiator<E> { __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_b_reenter: nil, __safeDI_c_reenter: nil, __safeDI_d_reenter: nil, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(4, safeDIOverrides.e, nearestOfType: true)) }
		return Root(a: a, b: b, c: c, d: d, e: e)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in engineInB("\\(route).b") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInC("\\(route).c") }, engine: { _ in Engine(route: route) })
		}
		func engineInC(_ route: String) -> Root.SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine> {
		    .init(d: { _ in engineInD("\\(route).d") }, engine: { _ in Engine(route: route) })
		}
		func engineInD(_ route: String) -> Root.SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine> {
		    .init(e: { _ in engineInE("\\(route).e") }, engine: { _ in Engine(route: route) })
		}
		func engineInE(_ route: String) -> Root.SafeDIMockScope_Engine.E_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(a: { _ in engineInA("a") }, b: { _ in engineInB("b") }, c: { _ in engineInC("c") }, d: { _ in engineInD("d") }, e: { _ in engineInE("e") }))
		for engine in [
		    root.a.instantiate().engine,
		    root.d.instantiate().engine,
		    root.b.instantiate().c.instantiate().engine,
		    root.e.instantiate().a.instantiate().engine,
		    root.c.instantiate().d.instantiate().e.instantiate().engine,
		    root.a.instantiate().b.instantiate().c.instantiate().d.instantiate().engine,
		    root.d.instantiate().e.instantiate().a.instantiate().b.instantiate().engine,
		    root.b.instantiate().c.instantiate().d.instantiate().e.instantiate().a.instantiate().engine,
		    root.e.instantiate().a.instantiate().b.instantiate().c.instantiate().d.instantiate().engine,
		    root.c.instantiate().d.instantiate().e.instantiate().a.instantiate().b.instantiate().c.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		a
		d
		b.c
		e.a
		c.d.e
		a.b.c.d
		d.e.a.b
		b.c.d.e.a
		e.a.b.c.d
		c

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesHeldReentry_whenWhatLeavesItsValueUnreadIsHeldOnlyBesideIt() async throws {
		// What `D` builds needs no value where `a` is open, which it only ever is beneath a re-entry the call of `D`’s builder
		// tries anyway: holding that re-entry is enough.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: SendableInstantiator<B>, d: Instantiator<D>, engine: Engine) {
		        self.b = b
		        self.d = d
		        self.engine = engine
		    }

		    @Instantiated let b: SendableInstantiator<B>
		    @Instantiated let d: Instantiator<D>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(c: SendableInstantiator<C>) {
		        self.c = c
		    }

		    @Instantiated let c: SendableInstantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(b: SendableInstantiator<B>, d: Instantiator<D>) {
		        self.b = b
		        self.d = d
		    }

		    @Instantiated let b: SendableInstantiator<B>
		    @Instantiated let d: Instantiator<D>
		}

		@Instantiable
		public final class D: Instantiable {
		    public init(a: Instantiator<A>) {
		        self.a = a
		    }

		    @Instantiated let a: Instantiator<A>
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(b: SendableInstantiator<B>) {
		        self.b = b
		    }

		    @Instantiated let b: SendableInstantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_b__overrides = safeDIOverrides.b
		@Sendable nonisolated func __safeDI_b(__safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_engineSendableBuilder_b_Sendable = __safeDI_engineSendableBuilder.b_Sendable(SafeDISendableMockScope_Engine.b_Sendable_Values())
		    let c = SendableInstantiator<C> { __safeDI_c(__safeDI_engineSendableBuilder_b_Sendable: __safeDI_engineSendableBuilder_b_Sendable, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c)) }
		    return B.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_c(__safeDI_engineSendableBuilder_b_Sendable: SafeDISendableMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_engineSendableBuilder_c = __safeDI_engineSendableBuilder_b_Sendable.c(SafeDISendableMockScope_Engine.B_Scope.c_Values())
		    let b = SendableInstantiator<B> { __safeDI_b(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_B_MockConfiguration())) }
		    let __safeDI_engineSendableBuilder_d = __safeDI_engineSendableBuilder_c.d(SafeDIMockScope_Engine.C_Scope.d_Values(b: b))
		    let d = Instantiator<D> { __safeDI_d(__safeDI_engineSendableBuilder_d: __safeDI_engineSendableBuilder_d, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d)) }
		    return C.__safeDI_init(b: b, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_d(__safeDI_engineSendableBuilder_d: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let __safeDI_engineSendableBuilder_a = __safeDI_engineSendableBuilder_d.a(SafeDIMockScope_Engine.D_Scope.a_Values())
		    let a = Instantiator<A> { __safeDI_a(__safeDI_engineSendableBuilder_d: __safeDI_engineSendableBuilder_d, __safeDI_engineSendableBuilder_a: __safeDI_engineSendableBuilder_a, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    return D.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_a(__safeDI_engineSendableBuilder_d: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_engineSendableBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let b = SendableInstantiator<B> { __safeDI_b(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_B_MockConfiguration())) }
		    let d = Instantiator<D> { __safeDI_d(__safeDI_engineSendableBuilder_d: __safeDI_engineSendableBuilder_d, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_D_MockConfiguration())) }
		    let engine: Engine = __safeDI_engineSendableBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, d: d))
		    return A.__safeDI_init(b: b, d: d, engine: engine, safeDIBuilder: nil)
		}
		let b = SendableInstantiator<B> { __safeDI_b(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_b__overrides)) }
		return Root(b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReentryNil_whenBodyMakesLabelAfterCall() async throws {
		// `C` makes its `mark` of `a`, so the `mark` the re-entry of `a` takes isn’t there yet where `C` calls it.
		let source = """
		@Instantiable
		public final class Mark: Instantiable {
		    public init(a: Instantiator<A>) {
		        self.a = a
		    }

		    @Received let a: Instantiator<A>
		}

		@Instantiable
		public final class A: Instantiable {
		    public init(c: Instantiator<C>, engine: Engine, mark: Mark?) {
		        self.c = c
		        self.engine = engine
		        self.mark = mark
		    }

		    @Instantiated let c: Instantiator<C>
		    @Instantiated let engine: Engine
		    @Received(onlyIfAvailable: true) let mark: Mark?
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(a: Instantiator<A>, mark: Mark, b: Instantiator<B>, engine: Engine) {
		        self.a = a
		        self.mark = mark
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let mark: Mark
		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, c: Instantiator<C>) {
		        self.a = a
		        self.c = c
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let c: Instantiator<C>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(mark: mark))
		func __safeDI_a(mark: Mark?, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: (Mark?) -> Instantiator<A> = { (mark: Mark?) in Instantiator<A> { __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered) } }
		    let c = if let __safeDI_c_reenter { __safeDI_c_reenter } else { Instantiator<C> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_a.c(SafeDIMockScope_Engine.A_Scope.c_Values(mark: mark))] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(mark: mark, c: c))
		    return A.__safeDI_init(c: c, engine: engine, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: ((Mark?) -> Instantiator<A>)?, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_c_reenter: Instantiator<C> = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter(nil) } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_c.a(SafeDIMockScope_Engine.C_Scope.a_Values())] in __safeDI_a(mark: nil, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder(a) } else { Mark(a: a) }
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_c.b(SafeDIMockScope_Engine.C_Scope.b_Values(a: a, mark: mark))
		    let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, mark: mark, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(a: a, mark: mark, b: b))
		    return C.__safeDI_init(a: a, mark: mark, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, mark: Mark?, __safeDI_c_reenter: Instantiator<C>, __safeDI_a_reenter: ((Mark?) -> Instantiator<A>)?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter(mark) } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())] in __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(mark: mark, a: a))
		let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.c, nearestOfType: true)) }
		return Root(a: a, c: c)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInC("\\(route).c") }, engine: { _ in Engine(route: route) })
		}
		func engineInC(_ route: String) -> Root.SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, b: { _ in engineInB("\\(route).b") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(a: { _ in engineInA("a") }, c: { _ in engineInC("c") }))
		for engine in [
		    root.a.instantiate().engine,
		    root.c.instantiate().a.instantiate().engine,
		    root.a.instantiate().c.instantiate().b.instantiate().engine,
		    root.a.instantiate().c.instantiate().a.instantiate().c.instantiate().engine,
		    root.c.instantiate().a.instantiate().c.instantiate().b.instantiate().engine,
		    root.a.instantiate().c.instantiate().a.instantiate().c.instantiate().b.instantiate().engine,
		    root.c.instantiate().a.instantiate().c.instantiate().b.instantiate().a.instantiate().engine,
		    root.a.instantiate().c.instantiate().a.instantiate().c.instantiate().a.instantiate().c.instantiate().engine,
		    root.a.instantiate().c.instantiate().b.instantiate().a.instantiate().c.instantiate().b.instantiate().engine,
		    root.c.instantiate().a.instantiate().c.instantiate().b.instantiate().a.instantiate().c.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		a
		c.a
		a.c.b
		a.c
		c.b
		a.c.b
		c.b.a
		a.c
		a.c.b
		c

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOtherWayToNeedNoValue_whenFirstLeavesARouteOpen() async throws {
		// One of `A`’s functions needs no value in two ways, and the first leaves a value made that nothing reads.
		let source = """
		public final class AnyA {
		    public let value: A
		    public init(_ value: A) { self.value = value }
		}
		@Instantiable
		public final class Two: Instantiable {
		    public init(engine: Engine, a: Instantiator<A>) {
		        self.engine = engine
		        self.a = a
		    }

		    @Instantiated let engine: Engine
		    @Instantiated let a: Instantiator<A>
		}

		@Instantiable(generateMock: .public)
		public final class A: Instantiable {
		    public init(two: Instantiator<Two>, b: Instantiator<B>) {
		        self.two = two
		        self.b = b
		    }

		    @Instantiated let two: Instantiator<Two>
		    @Instantiated let b: Instantiator<B>
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(engine: Engine, anya: ErasedInstantiator<(), AnyA>, c: Instantiator<C>) {
		        self.engine = engine
		        self.anya = anya
		        self.c = c
		    }

		    @Instantiated let engine: Engine
		    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) let anya: ErasedInstantiator<(), AnyA>
		    @Instantiated let c: Instantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(a: Instantiator<A>) {
		        self.a = a
		    }

		    @Instantiated let a: Instantiator<A>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "A", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_two = __safeDI_engineBuilder.two(SafeDIMockScope_Engine.two_Values())
		func __safeDI_two(__safeDI_engineBuilder_two: SafeDIMockScope_Engine.Two_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_Two_MockConfiguration>) -> Two {
		    let __safeDI_two_reenter: Instantiator<Two> = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_two: __safeDI_engineBuilder_two, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let engine: Engine = __safeDI_engineBuilder_two.engine(SafeDIMockScope_Engine.Two_Scope.engine_Values())
		    let __safeDI_a_known: Instantiator<A>? = if let __safeDI_b_reenter { Instantiator<A> { __safeDI_a(__safeDI_two_reenter: __safeDI_two_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(1, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } } else { nil }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else if let __safeDI_a_known { __safeDI_a_known } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_two.a(SafeDIMockScope_Engine.Two_Scope.a_Values(engine: engine))] in __safeDI_a_(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(1, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } }
		    return Two.__safeDI_init(engine: engine, a: a, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a_(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_two_reenter: Instantiator<Two>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: Instantiator<A> = Instantiator<A> { __safeDI_a_(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_entered: __safeDI_entered) }
		    let two = if let __safeDI_two_reenter { __safeDI_two_reenter } else { Instantiator<Two> { [__safeDI_engineBuilder_two = __safeDI_engineBuilder_a.two(SafeDIMockScope_Engine.two_Values())] in __safeDI_two(__safeDI_engineBuilder_two: __safeDI_engineBuilder_two, __safeDI_b_reenter: nil, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_Two_MockConfiguration(), ownFieldLeftOut: true)) } }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.b_Values(two: two))] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(2, __safeDI_B_MockConfiguration(), ownFieldLeftOut: true)) } }
		    return A.__safeDI_init(two: two, b: b, safeDIBuilder: nil)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_two_reenter: Instantiator<Two>?, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values())
		    let __safeDI_anya_known: ErasedInstantiator<(), AnyA>? = if let __safeDI_two_reenter { ErasedInstantiator<(), AnyA> { __safeDI_anya(__safeDI_two_reenter: __safeDI_two_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(3, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } } else { nil }
		    let anya = if let __safeDI_anya_known { __safeDI_anya_known } else { ErasedInstantiator<(), AnyA> { [__safeDI_engineBuilder_anya = __safeDI_engineBuilder_b.anya(SafeDIMockScope_Engine.B_Scope.anya_Values(engine: engine))] in __safeDI_anya_(__safeDI_engineBuilder_anya: __safeDI_engineBuilder_anya, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(3, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } }
		    let __safeDI_c_known: Instantiator<C>? = if let __safeDI_a_reenter { Instantiator<C> { __safeDI_c(__safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(4, __safeDI_entered.isLeftOut ? __safeDI_C_MockConfiguration() : __safeDI_entered.configuration.c)) } } else { nil }
		    let c = if let __safeDI_c_known { __safeDI_c_known } else { Instantiator<C> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_b.c(SafeDIMockScope_Engine.B_Scope.c_Values(engine: engine, anya: anya))] in __safeDI_c_(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(4, __safeDI_entered.isLeftOut ? __safeDI_C_MockConfiguration() : __safeDI_entered.configuration.c)) } }
		    return B.__safeDI_init(engine: engine, anya: anya, c: c, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_anya_(__safeDI_engineBuilder_anya: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> AnyA {
		    let __safeDI_engineBuilder_two = __safeDI_engineBuilder_anya.two(SafeDIMockScope_Engine.two_Values())
		    let two = Instantiator<Two> { [__safeDI_b_reenter = __safeDI_a_reenter == nil ? __safeDI_b_reenter : nil] in __safeDI_two(__safeDI_engineBuilder_two: __safeDI_engineBuilder_two, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_Two_MockConfiguration(), ownFieldLeftOut: true)) }
		    let b = __safeDI_b_reenter
		    return AnyA(A.__safeDI_init(two: two, b: b, safeDIBuilder: nil))
		}
		func __safeDI_c_(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_two_reenter: Instantiator<Two>?, __safeDI_b_reenter: Instantiator<B>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_a_known: Instantiator<A>? = if let __safeDI_two_reenter { Instantiator<A> { __safeDI_a(__safeDI_two_reenter: __safeDI_two_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(1, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } } else { nil }
		    let a = if let __safeDI_a_known { __safeDI_a_known } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_c.a(SafeDIMockScope_Engine.C_Scope.a_Values())] in __safeDI_a_(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(1, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } }
		    return C.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(__safeDI_two_reenter: Instantiator<Two>, __safeDI_b_reenter: Instantiator<B>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let two = __safeDI_two_reenter
		    let b = __safeDI_b_reenter
		    return A.__safeDI_init(two: two, b: b, safeDIBuilder: nil)
		}
		func __safeDI_anya(__safeDI_two_reenter: Instantiator<Two>, __safeDI_b_reenter: Instantiator<B>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> AnyA {
		    let two = __safeDI_two_reenter
		    let b = __safeDI_b_reenter
		    return AnyA(A.__safeDI_init(two: two, b: b, safeDIBuilder: nil))
		}
		func __safeDI_c(__safeDI_a_reenter: Instantiator<A>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let a = __safeDI_a_reenter
		    return C.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_two: __safeDI_engineBuilder_two, __safeDI_b_reenter: nil, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, safeDIOverrides.two)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(two: two))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_two_reenter: nil, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.enteringFieldFirst(2, safeDIOverrides.b)) }
		return A(two: two, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesValue_whenRouteLacksTwoReentriesThatMakeItUnneeded() async throws {
		// A function is entered where neither of the two re-entries is held that would leave its value unread, and where one of
		// them is: it takes the value and each re-entry it may hold.
		let source = """
		public final class AnyTwo {
		    public let value: Two
		    public init(_ value: Two) { self.value = value }
		}
		@Instantiable
		public final class Two: Instantiable {
		    public init(engine: Engine, a: Instantiator<A>) {
		        self.engine = engine
		        self.a = a
		    }

		    @Instantiated let engine: Engine
		    @Instantiated let a: Instantiator<A>
		}

		@Instantiable(generateMock: .public)
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, two: Instantiator<Two>) {
		        self.b = b
		        self.two = two
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let two: Instantiator<Two>
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(engine: Engine, anytwo: ErasedInstantiator<(), AnyTwo>, a: Instantiator<A>) {
		        self.engine = engine
		        self.anytwo = anytwo
		        self.a = a
		    }

		    @Received let engine: Engine
		    @Instantiated(fulfilledByType: "Two", erasedToConcreteExistential: true) let anytwo: ErasedInstantiator<(), AnyTwo>
		    @Instantiated let a: Instantiator<A>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "A", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(engine: engine))
		func __safeDI_b(engine: Engine, __safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_two_reenter: Instantiator<Two>?, __safeDI_a_reenter: ((Engine) -> Instantiator<A>)?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: (Engine) -> Instantiator<B> = { (engine: Engine) in Instantiator<B> { __safeDI_b(engine: engine, __safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) } }
		    let __safeDI_engineBuilder_anytwo = __safeDI_engineBuilder_b.anytwo(SafeDIMockScope_Engine.B_Scope.anytwo_Values(engine: engine))
		    let anytwo = ErasedInstantiator<(), AnyTwo> { [__safeDI_two_reenter = __safeDI_a_reenter == nil ? __safeDI_two_reenter : nil] in __safeDI_anytwo(__safeDI_engineBuilder_anytwo: __safeDI_engineBuilder_anytwo, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? __safeDI_Two_MockConfiguration() : __safeDI_entered.configuration.anytwo)) }
		    let __safeDI_a_known: Instantiator<A>? = if let __safeDI_two_reenter { Instantiator<A> { __safeDI_a(__safeDI_b_reenter: __safeDI_b_reenter, engine: engine, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } } else { nil }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter(engine) } else if let __safeDI_a_known { __safeDI_a_known } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values(engine: engine, anytwo: anytwo))] in __safeDI_a__(__safeDI_b_reenter: __safeDI_b_reenter, engine: engine, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } }
		    return B.__safeDI_init(engine: engine, anytwo: anytwo, a: a, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_anytwo(__safeDI_engineBuilder_anytwo: SafeDIMockScope_Engine.Two_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: @escaping (Engine) -> Instantiator<B>, __safeDI_two_reenter: Instantiator<Two>?, __safeDI_a_reenter: ((Engine) -> Instantiator<A>)?, __safeDI_entered: __safeDI_Entered<__safeDI_Two_MockConfiguration>) -> AnyTwo {
		    let engine: Engine = __safeDI_engineBuilder_anytwo.engine(SafeDIMockScope_Engine.Two_Scope.engine_Values())
		    let __safeDI_a_known: Instantiator<A>? = if let __safeDI_two_reenter { Instantiator<A> { __safeDI_a(__safeDI_b_reenter: __safeDI_b_reenter, engine: engine, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } } else { nil }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter(engine) } else if let __safeDI_a_known { __safeDI_a_known } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_anytwo.a(SafeDIMockScope_Engine.Two_Scope.a_Values(engine: engine))] in __safeDI_a_(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, engine: engine, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } }
		    return AnyTwo(Two.__safeDI_init(engine: engine, a: a, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder))
		}
		func __safeDI_a_(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, engine: Engine, __safeDI_two_reenter: Instantiator<Two>?, __safeDI_b_reenter: ((Engine) -> Instantiator<B>)?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: (Engine) -> Instantiator<A> = { (engine: Engine) in Instantiator<A> { __safeDI_a_(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, engine: engine, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) } }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter(engine) } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.b_Values(engine: engine))] in __safeDI_b(engine: engine, __safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_two_reenter: nil, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_B_MockConfiguration(), ownFieldLeftOut: true)) } }
		    let two = if let __safeDI_two_reenter { __safeDI_two_reenter } else { Instantiator<Two> { [__safeDI_engineBuilder_two = __safeDI_engineBuilder_a.two(SafeDIMockScope_Engine.two_Values(engine: engine, b: b))] in __safeDI_two(__safeDI_engineBuilder_two: __safeDI_engineBuilder_two, __safeDI_b_reenter: nil, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_Two_MockConfiguration(), ownFieldLeftOut: true)) } }
		    return A.__safeDI_init(b: b, two: two, safeDIBuilder: nil)
		}
		func __safeDI_two(__safeDI_engineBuilder_two: SafeDIMockScope_Engine.Two_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: ((Engine) -> Instantiator<B>)?, __safeDI_a_reenter: ((Engine) -> Instantiator<A>)?, __safeDI_entered: __safeDI_Entered<__safeDI_Two_MockConfiguration>) -> Two {
		    let __safeDI_two_reenter: Instantiator<Two> = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_two: __safeDI_engineBuilder_two, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let engine: Engine = __safeDI_engineBuilder_two.engine(SafeDIMockScope_Engine.Two_Scope.engine_Values())
		    let __safeDI_a_known: Instantiator<A>? = if let __safeDI_b_reenter { Instantiator<A> { __safeDI_a(__safeDI_b_reenter: __safeDI_b_reenter, engine: engine, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } } else { nil }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter(engine) } else if let __safeDI_a_known { __safeDI_a_known } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_two.a(SafeDIMockScope_Engine.Two_Scope.a_Values(engine: engine))] in __safeDI_a_(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, engine: engine, __safeDI_two_reenter: __safeDI_two_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)) } }
		    return Two.__safeDI_init(engine: engine, a: a, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a__(__safeDI_b_reenter: @escaping (Engine) -> Instantiator<B>, engine: Engine, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: (Engine) -> Instantiator<A> = { (engine: Engine) in Instantiator<A> { __safeDI_a__(__safeDI_b_reenter: __safeDI_b_reenter, engine: engine, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered) } }
		    let b = __safeDI_b_reenter(engine)
		    let __safeDI_engineBuilder_two = __safeDI_engineBuilder_a.two(SafeDIMockScope_Engine.two_Values(engine: engine, b: b))
		    let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_two: __safeDI_engineBuilder_two, __safeDI_b_reenter: nil, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_Two_MockConfiguration(), ownFieldLeftOut: true)) }
		    return A.__safeDI_init(b: b, two: two, safeDIBuilder: nil)
		}
		func __safeDI_a(__safeDI_b_reenter: @escaping (Engine) -> Instantiator<B>, engine: Engine, __safeDI_two_reenter: Instantiator<Two>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let b = __safeDI_b_reenter(engine)
		    let two = __safeDI_two_reenter
		    return A.__safeDI_init(b: b, two: two, safeDIBuilder: nil)
		}
		let b = Instantiator<B> { __safeDI_b(engine: engine, __safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_two_reenter: nil, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, safeDIOverrides.b)) }
		let __safeDI_engineBuilder_two = __safeDI_engineBuilder.two(SafeDIMockScope_Engine.two_Values(engine: engine, b: b))
		let two = Instantiator<Two> { __safeDI_two(__safeDI_engineBuilder_two: __safeDI_engineBuilder_two, __safeDI_b_reenter: nil, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.enteringFieldFirst(3, safeDIOverrides.two)) }
		return A(b: b, two: two)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsValueUnderOneName_whenLoopTypeIsBuiltUnderTwoLabels() async throws {
		// `T0` is built as `c` and as `e`, so its function takes its value under a name of its own, which its body reads by the
		// label’s.
		let source = """
		@Instantiable
		public final class T0: Instantiable {
		    public init(c: Instantiator<T1>, engine: Engine) {
		        self.c = c
		        self.engine = engine
		    }

		    @Instantiated let c: Instantiator<T1>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class T1: Instantiable {
		    public init(c: Instantiator<T0>) {
		        self.c = c
		    }

		    @Instantiated let c: Instantiator<T0>
		}

		@Instantiable(generateMock: .public)
		public final class R: Instantiable {
		    public init(c: Instantiator<T0>, e: Instantiator<T0>) {
		        self.c = c
		        self.e = e
		    }

		    @Instantiated let c: Instantiator<T0>
		    @Instantiated let e: Instantiator<T0>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "R", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_c_Instantiator__T0_builder = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values())
		func __safeDI_c(__safeDI_c_Instantiator__T0_builder: SafeDIMockScope_Engine.T0_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter_Instantiator__T1: Instantiator<T1>?, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let __safeDI_c_reenter_Instantiator__T0: Instantiator<T0> = Instantiator<T0> { __safeDI_c(__safeDI_c_Instantiator__T0_builder: __safeDI_c_Instantiator__T0_builder, __safeDI_c_reenter_Instantiator__T1: __safeDI_c_reenter_Instantiator__T1, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_engineBuilder_c = __safeDI_c_Instantiator__T0_builder
		    let c = if let __safeDI_c_reenter_Instantiator__T1 { __safeDI_c_reenter_Instantiator__T1 } else { Instantiator<T1> { __safeDI_c_(__safeDI_c_reenter_Instantiator__T0: __safeDI_c_reenter_Instantiator__T0, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c)) } }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.T0_Scope.engine_Values(c: c))
		    return T0.__safeDI_init(c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c_(__safeDI_c_reenter_Instantiator__T0: Instantiator<T0>, __safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let c = __safeDI_c_reenter_Instantiator__T0
		    return T1.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let c = Instantiator<T0> { __safeDI_c(__safeDI_c_Instantiator__T0_builder: __safeDI_c_Instantiator__T0_builder, __safeDI_c_reenter_Instantiator__T1: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.c, nearestOfType: true)) }
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(c: c))
		func __safeDI_c__(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let __safeDI_c_reenter_Instantiator__T1: Instantiator<T1> = Instantiator<T1> { __safeDI_c__(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_c_Instantiator__T0_builder = __safeDI_engineBuilder_c.c(SafeDIMockScope_Engine.T1_Scope.c_Values())
		    let c = Instantiator<T0> { __safeDI_c(__safeDI_c_Instantiator__T0_builder: __safeDI_c_Instantiator__T0_builder, __safeDI_c_reenter_Instantiator__T1: __safeDI_c_reenter_Instantiator__T1, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T0_MockConfiguration(), nearestOfType: true)) }
		    return T1.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(__safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let __safeDI_engineBuilder_c = __safeDI_engineBuilder_e.c(SafeDIMockScope_Engine.T0_Scope.c_Values())
		    let c = Instantiator<T1> { __safeDI_c__(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c)) }
		    let engine: Engine = __safeDI_engineBuilder_e.engine(SafeDIMockScope_Engine.T0_Scope.engine_Values(c: c))
		    return T0.__safeDI_init(c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let e = Instantiator<T0> {
		    __safeDI_e(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.e))
		}
		return R(c: c, e: e)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInT0(_ route: String) -> R.SafeDIMockScope_Engine.T0_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInT1("\\(route).c") }, engine: { _ in Engine(route: route) })
		}
		func engineInT1(_ route: String) -> R.SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInT0("\\(route).c") })
		}
		let root = R.__safeDI_mock(engineBuilder: .init(c: { _ in engineInT0("c") }, e: { _ in engineInT0("e") }))
		for engine in [
		    root.c.instantiate().engine,
		    root.e.instantiate().engine,
		    root.c.instantiate().c.instantiate().c.instantiate().engine,
		    root.e.instantiate().c.instantiate().c.instantiate().engine,
		    root.c.instantiate().c.instantiate().c.instantiate().c.instantiate().c.instantiate().engine,
		    root.e.instantiate().c.instantiate().c.instantiate().c.instantiate().c.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		c
		e
		c
		e.c.c
		c
		e.c.c

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSendableFunctionNoPlainReentry_whenLoopMixesPlainAndSendableBuilders() async throws {
		// A `@Sendable` function closes on no function outside it that is not `@Sendable`, so `b`’s is handed no re-entry of
		// `a`’s.
		let source = """
		@Instantiable
		public final class A: Instantiable, @unchecked Sendable {
		    public init(b: SendableInstantiator<B>) {
		        self.b = b
		    }

		    @Instantiated let b: SendableInstantiator<B>
		}

		@Instantiable
		public final class B: Instantiable, @unchecked Sendable {
		    public init(a: Instantiator<A>) {
		        self.a = a
		    }

		    @Instantiated let a: Instantiator<A>
		}

		@Instantiable
		public final class C: Instantiable, @unchecked Sendable {
		    public init(engine: Engine, two: Instantiator<Two>) {
		        self.engine = engine
		        self.two = two
		    }

		    @Instantiated let engine: Engine
		    @Instantiated let two: Instantiator<Two>
		}

		@Instantiable(generateMock: .public)
		public final class Two: Instantiable, @unchecked Sendable {
		    public init(a: Instantiator<A>, c: SendableInstantiator<C>) {
		        self.a = a
		        self.c = c
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let c: SendableInstantiator<C>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Two", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		@Sendable nonisolated func __safeDI_a(__safeDI_b_reenter: SendableInstantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { SendableInstantiator<B> { __safeDI_b(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b)) } }
		    return A.__safeDI_init(b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_b(__safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: SendableInstantiator<B> = SendableInstantiator<B> { __safeDI_b(__safeDI_entered: __safeDI_entered) }
		    let a = Instantiator<A> { __safeDI_a(__safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration())) }
		    return B.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a)) }
		let __safeDI_c__overrides = safeDIOverrides.c
		@Sendable nonisolated func __safeDI_c(__safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_engineSendableBuilder_c = __safeDI_engineSendableBuilder.c(SafeDISendableMockScope_Engine.c_Values())
		    let __safeDI_c_reenter: SendableInstantiator<C> = SendableInstantiator<C> { __safeDI_c(__safeDI_entered: __safeDI_entered) }
		    let two = Instantiator<Two> { __safeDI_two(__safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.two)) }
		    let engine: Engine = __safeDI_engineSendableBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(two: two))
		    return C.__safeDI_init(engine: engine, two: two, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_two(__safeDI_c_reenter: SendableInstantiator<C>, __safeDI_entered: __safeDI_Entered<__safeDI_Two_MockConfiguration>) -> Two {
		    let a = Instantiator<A> { __safeDI_a_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.a)) }
		    let c = __safeDI_c_reenter
		    return Two.__safeDI_init(a: a, c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_a_(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let b = SendableInstantiator<B> { __safeDI_b(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b)) }
		    return A.__safeDI_init(b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let c = SendableInstantiator<C> { __safeDI_c(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_c__overrides, nearestOfType: true)) }
		return Two(a: a, c: c)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNoReentry_whenLoopTypeIsBuiltLazily() async throws {
		// `T1` is built lazily, so no re-entry is made of it.
		let source = """
		@Instantiable
		public final class T0: Instantiable {
		    public init(b: LazilyInstantiated<T1>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let b: LazilyInstantiated<T1>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class T1: Instantiable {
		    public init(f: Instantiator<T0>, e: Instantiator<T1>, a: Instantiator<T0>) {
		        self.f = f
		        self.e = e
		        self.a = a
		    }

		    @Instantiated let f: Instantiator<T0>
		    @Instantiated let e: Instantiator<T1>
		    @Instantiated let a: Instantiator<T0>
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(d: Instantiator<T0>) {
		        self.d = d
		    }

		    @Instantiated let d: Instantiator<T0>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_d = __safeDI_engineBuilder.d(SafeDIMockScope_Engine.d_Values())
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let __safeDI_engineBuilder_f = __safeDI_engineBuilder_b.f(SafeDIMockScope_Engine.T1_Scope.f_Values())
		    let f = Instantiator<T0> { __safeDI_f(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_engineBuilder_f: __safeDI_engineBuilder_f, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_T0_MockConfiguration(), nearestOfType: true)) }
		    let __safeDI_engineBuilder_e = __safeDI_engineBuilder_b.e(SafeDIMockScope_Engine.T1_Scope.e_Values(f: f))
		    let e = Instantiator<T1> { __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T1_MockConfiguration(), nearestOfType: true)) }
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.T1_Scope.a_Values(f: f, e: e))
		    let a = Instantiator<T0> { __safeDI_a(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_T0_MockConfiguration(), nearestOfType: true)) }
		    return T1.__safeDI_init(f: f, e: e, a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_f(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_f: SafeDIMockScope_Engine.T0_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let b = LazilyInstantiated<T1> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_f.engine(SafeDIMockScope_Engine.T0_Scope.engine_Values(b: b))
		    return T0.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(__safeDI_engineBuilder_e: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_b: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let __safeDI_engineBuilder_f = __safeDI_engineBuilder_e.f(SafeDIMockScope_Engine.T1_Scope.f_Values())
		    let f = Instantiator<T0> { __safeDI_f(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_engineBuilder_f: __safeDI_engineBuilder_f, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_T0_MockConfiguration(), nearestOfType: true)) }
		    let e = Instantiator<T1> { __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T1_MockConfiguration(), nearestOfType: true)) }
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_e.a(SafeDIMockScope_Engine.T1_Scope.a_Values(f: f, e: e))
		    let a = Instantiator<T0> { __safeDI_a(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_T0_MockConfiguration(), nearestOfType: true)) }
		    return T1.__safeDI_init(f: f, e: e, a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.T0_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let b = LazilyInstantiated<T1> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.T0_Scope.engine_Values(b: b))
		    return T0.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(__safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_d.b(SafeDIMockScope_Engine.T0_Scope.b_Values())
		    let b = LazilyInstantiated<T1> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_d.engine(SafeDIMockScope_Engine.T0_Scope.engine_Values(b: b))
		    return T0.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let d = Instantiator<T0> { __safeDI_d(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.d)) }
		return Root(d: d)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNoReentry_whenReentryWouldTakeInstanceOfLazyLabel() async throws {
		// `Root` holds a lazy `mark`. A re-entry that takes a `Mark?` would be handed its instance before anything reads it.
		let source = """
		@Instantiable
		public final class Mark: Instantiable, @unchecked Sendable {
		    public init() {}
		}

		@Instantiable
		public final class T0: Instantiable {
		    public init(d: Instantiator<T1>, a: Instantiator<T1>, mark: Mark?) {
		        self.d = d
		        self.a = a
		        self.mark = mark
		    }

		    @Instantiated let d: Instantiator<T1>
		    @Instantiated let a: Instantiator<T1>
		    @Received(onlyIfAvailable: true) let mark: Mark?
		}

		@Instantiable
		public final class T1: Instantiable {
		    public init(mark: Mark?, c: Instantiator<T1>, d: Instantiator<T0>) {
		        self.mark = mark
		        self.c = c
		        self.d = d
		    }

		    @Received(onlyIfAvailable: true) let mark: Mark?
		    @Instantiated let c: Instantiator<T1>
		    @Instantiated let d: Instantiator<T0>
		}

		@Instantiable
		public final class T2: Instantiable {
		    public init(d: Instantiator<T0>) {
		        self.d = d
		    }

		    @Instantiated let d: Instantiator<T0>
		}

		@Instantiable
		public final class T3: Instantiable {
		    public init(engine: Engine, d: Instantiator<T2>, c: Instantiator<T3>, mark: Mark) {
		        self.engine = engine
		        self.d = d
		        self.c = c
		        self.mark = mark
		    }

		    @Instantiated let engine: Engine
		    @Instantiated let d: Instantiator<T2>
		    @Instantiated let c: Instantiator<T3>
		    @Instantiated let mark: Mark
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(d: Instantiator<T3>, mark: LazilyInstantiated<Mark>, a: Instantiator<T3>, e: Instantiator<T0>) {
		        self.d = d
		        self.mark = mark
		        self.a = a
		        self.e = e
		    }

		    @Instantiated let d: Instantiator<T3>
		    @Instantiated let mark: LazilyInstantiated<Mark>
		    @Instantiated let a: Instantiator<T3>
		    @Instantiated let e: Instantiator<T0>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		func __safeDI_mark() -> Mark {
		    if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		}
		let mark = LazilyInstantiated<Mark>(__safeDI_mark)
		func __safeDI_e(__safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let d = Instantiator<T1> { __safeDI_d(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.d, nearestOfType: true)) }
		    let a = Instantiator<T1> { __safeDI_d(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.a, nearestOfType: true)) }
		    return T0.__safeDI_init(d: d, a: a, mark: mark.instance, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(__safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let c = Instantiator<T1> { __safeDI_d(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_T1_MockConfiguration(), nearestOfType: true)) }
		    let d = Instantiator<T0> { __safeDI_e(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_T0_MockConfiguration(), nearestOfType: true)) }
		    return T1.__safeDI_init(mark: mark.instance, c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let e = Instantiator<T0> { __safeDI_e(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.e)) }
		let __safeDI_engineBuilder_d = __safeDI_engineBuilder.d(SafeDIMockScope_Engine.d_Values(mark: mark, e: e))
		func __safeDI_d__(mark: Mark?, __safeDI_entered: __safeDI_Entered<__safeDI_T2_MockConfiguration>) -> T2 {
		    let d = Instantiator<T0> { __safeDI_d___(mark: mark, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.d, nearestOfType: true)) }
		    return T2.__safeDI_init(d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d___(mark: Mark?, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let d = Instantiator<T1> { __safeDI_d____(mark: mark, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.d, nearestOfType: true)) }
		    let a = Instantiator<T1> { __safeDI_d____(mark: mark, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.a, nearestOfType: true)) }
		    return T0.__safeDI_init(d: d, a: a, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d____(mark: Mark?, __safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let c = Instantiator<T1> { __safeDI_d____(mark: mark, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T1_MockConfiguration(), nearestOfType: true)) }
		    let d = Instantiator<T0> { __safeDI_d___(mark: mark, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T0_MockConfiguration(), nearestOfType: true)) }
		    return T1.__safeDI_init(mark: mark, c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.T3_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T3_MockConfiguration>) -> T3 {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let d = Instantiator<T2> { __safeDI_d__(mark: mark, __safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.d)) }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.T3_Scope.engine_Values(mark: mark, d: d))
		    let c = Instantiator<T3> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_T3_MockConfiguration(), nearestOfType: true)) }
		    return T3.__safeDI_init(engine: engine, d: d, c: c, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d_(__safeDI_entered: __safeDI_Entered<__safeDI_T3_MockConfiguration>) -> T3 {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let d = Instantiator<T2> { __safeDI_d__(mark: mark, __safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.d)) }
		    let engine: Engine = __safeDI_engineBuilder_d.engine(SafeDIMockScope_Engine.T3_Scope.engine_Values(mark: mark, d: d))
		    let __safeDI_engineBuilder_c = __safeDI_engineBuilder_d.c(SafeDIMockScope_Engine.T3_Scope.c_Values(mark: mark, d: d, engine: engine))
		    let c = Instantiator<T3> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_T3_MockConfiguration(), nearestOfType: true)) }
		    return T3.__safeDI_init(engine: engine, d: d, c: c, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let d = Instantiator<T3> {
		    __safeDI_d_(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.d))
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(mark: mark, e: e, d: d))
		func __safeDI_a(__safeDI_entered: __safeDI_Entered<__safeDI_T3_MockConfiguration>) -> T3 {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let d = Instantiator<T2> { __safeDI_d__(mark: mark, __safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.d)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.T3_Scope.engine_Values(mark: mark, d: d))
		    let __safeDI_engineBuilder_c = __safeDI_engineBuilder_a.c(SafeDIMockScope_Engine.T3_Scope.c_Values(mark: mark, d: d, engine: engine))
		    let c = Instantiator<T3> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_T3_MockConfiguration(), nearestOfType: true)) }
		    return T3.__safeDI_init(engine: engine, d: d, c: c, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<T3> {
		    __safeDI_a(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.a))
		}
		return Root(d: d, mark: mark, a: a, e: e)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesLazyWrapperOfFunction_whenLoopCallIsLazy() async throws {
		// A lazy place of the loop calls its function as a builder does.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(c: Instantiator<C>) {
		        self.c = c
		    }

		    @Instantiated let c: Instantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(d: LazilyInstantiated<D>) {
		        self.d = d
		    }

		    @Instantiated let d: LazilyInstantiated<D>
		}

		@Instantiable
		public final class D: Instantiable {
		    public init(e: Instantiator<E>) {
		        self.e = e
		    }

		    @Instantiated let e: Instantiator<E>
		}

		@Instantiable
		public final class E: Instantiable {
		    public init(a: LazilyInstantiated<A>) {
		        self.a = a
		    }

		    @Instantiated let a: LazilyInstantiated<A>
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, e: Instantiator<E>, c: Instantiator<C>) {
		        self.a = a
		        self.e = e
		        self.c = c
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let e: Instantiator<E>
		    @Instantiated let c: Instantiator<C>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_engineBuilder_c = __safeDI_engineBuilder_b.c(SafeDIMockScope_Engine.B_Scope.c_Values())
		    let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c)) }
		    return B.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_c_reenter: Instantiator<C> = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_engineBuilder_d = __safeDI_engineBuilder_c.d(SafeDIMockScope_Engine.C_Scope.d_Values())
		    let d = LazilyInstantiated<D> { __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d)) }
		    return C.__safeDI_init(d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(__safeDI_engineBuilder_d: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let __safeDI_engineBuilder_e = __safeDI_engineBuilder_d.e(SafeDIMockScope_Engine.D_Scope.e_Values())
		    let e = Instantiator<E> { [__safeDI_c_reenter = __safeDI_b_reenter == nil ? __safeDI_c_reenter : nil] in __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.e)) }
		    return D.__safeDI_init(e: e, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(__safeDI_engineBuilder_e: SafeDIMockScope_Engine.E_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_E_MockConfiguration>) -> E {
		    let __safeDI_e_reenter: Instantiator<E> = Instantiator<E> { __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_engineBuilder_a_ = __safeDI_engineBuilder_e.a(SafeDIMockScope_Engine.E_Scope.a_Values())
		    let a = LazilyInstantiated<A> { [__safeDI_c_reenter = __safeDI_b_reenter == nil ? __safeDI_c_reenter : nil] in __safeDI_a_(__safeDI_e_reenter: __safeDI_e_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_engineBuilder_a_: __safeDI_engineBuilder_a_, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    return E.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a_(__safeDI_e_reenter: Instantiator<E>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_engineBuilder_a_: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { __safeDI_b_(__safeDI_e_reenter: __safeDI_e_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b)) } }
		    let engine: Engine = __safeDI_engineBuilder_a_.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b_(__safeDI_e_reenter: Instantiator<E>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let c = if let __safeDI_c_reenter { __safeDI_c_reenter } else { Instantiator<C> { __safeDI_c_(__safeDI_e_reenter: __safeDI_e_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c)) } }
		    return B.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c_(__safeDI_e_reenter: Instantiator<E>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let d = LazilyInstantiated<D> { __safeDI_d_(__safeDI_e_reenter: __safeDI_e_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d)) }
		    return C.__safeDI_init(d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d_(__safeDI_e_reenter: Instantiator<E>, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let e = __safeDI_e_reenter
		    return D.__safeDI_init(e: e, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> {
		    __safeDI_a(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(a: a))
		let e = Instantiator<E> { __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_c_reenter: nil, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(3, safeDIOverrides.e)) }
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(a: a, e: e))
		let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.c)) }
		return Root(a: a, e: e, c: c)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesReentryByTypeToo_whenAnotherLabelSpellsItsName() async throws {
		// `A` holds a property labelled `a_reenter`, whose builder is a function of the name that the re-entry of `a` would take:
		// the re-entry’s name says its type too, and the calls still reach the function.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(a_reenter: Instantiator<B>, engine: Engine) {
		        self.a_reenter = a_reenter
		        self.engine = engine
		    }

		    @Instantiated let a_reenter: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, a_reenter: Instantiator<B>) {
		        self.a = a
		        self.a_reenter = a_reenter
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let a_reenter: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter_Instantiator__A: Instantiator<A> = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_a_reenter_reenter: __safeDI_a_reenter_reenter, __safeDI_entered: __safeDI_entered) }
		    let a_reenter = if let __safeDI_a_reenter_reenter { __safeDI_a_reenter_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_a_reenter = __safeDI_engineBuilder_a.a_reenter(SafeDIMockScope_Engine.A_Scope.a_reenter_Values())] in __safeDI_a_reenter(__safeDI_engineBuilder_a_reenter: __safeDI_engineBuilder_a_reenter, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.a_reenter, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(a_reenter: a_reenter))
		    return A.__safeDI_init(a_reenter: a_reenter, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a_reenter(__safeDI_engineBuilder_a_reenter: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_a_reenter_reenter: Instantiator<B> = Instantiator<B> { __safeDI_a_reenter(__safeDI_engineBuilder_a_reenter: __safeDI_engineBuilder_a_reenter, __safeDI_a_reenter_Instantiator__A: __safeDI_a_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered) }
		    let a = if let __safeDI_a_reenter_Instantiator__A { __safeDI_a_reenter_Instantiator__A } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_a_reenter.a(SafeDIMockScope_Engine.B_Scope.a_Values())] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_a_reenter_reenter: __safeDI_a_reenter_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a_reenter.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_a_reenter_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_a_reenter = __safeDI_engineBuilder.a_reenter(SafeDIMockScope_Engine.a_reenter_Values(a: a))
		let a_reenter = Instantiator<B> { __safeDI_a_reenter(__safeDI_engineBuilder_a_reenter: __safeDI_engineBuilder_a_reenter, __safeDI_a_reenter_Instantiator__A: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.a_reenter, nearestOfType: true)) }
		return Root(a: a, a_reenter: a_reenter)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(a_reenter: { _ in engineInB("\\(route).a_reenter") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(a: { _ in engineInA("a") }, a_reenter: { _ in engineInB("a_reenter") }))
		for engine in [
		    root.a.instantiate().engine,
		    root.a_reenter.instantiate().engine,
		    root.a.instantiate().a_reenter.instantiate().engine,
		    root.a_reenter.instantiate().a.instantiate().engine,
		    root.a.instantiate().a_reenter.instantiate().a.instantiate().engine,
		    root.a_reenter.instantiate().a.instantiate().a_reenter.instantiate().engine,
		    root.a.instantiate().a_reenter.instantiate().a.instantiate().a_reenter.instantiate().engine,
		    root.a_reenter.instantiate().a.instantiate().a_reenter.instantiate().a.instantiate().engine,
		    root.a.instantiate().a_reenter.instantiate().a.instantiate().a_reenter.instantiate().a.instantiate().engine,
		    root.a_reenter.instantiate().a.instantiate().a_reenter.instantiate().a.instantiate().a_reenter.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		a
		a_reenter
		a.a_reenter
		a_reenter.a
		a
		a_reenter
		a.a_reenter
		a_reenter.a
		a
		a_reenter

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesKnownValueByTypeToo_whenAnotherLabelSpellsItsName() async throws {
		// `c_known` is a label beside `c`, so the value that the function taking none reads of `c` says its type too.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(c: Instantiator<B>, d: Instantiator<B>, c_known: Instantiator<B>) {
		        self.c = c
		        self.d = d
		        self.c_known = c_known
		    }

		    @Instantiated let c: Instantiator<B>
		    @Instantiated let d: Instantiator<B>
		    @Instantiated let c_known: Instantiator<B>
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(c: Instantiator<A>, d: Instantiator<A>, engine: Engine) {
		        self.c = c
		        self.d = d
		        self.engine = engine
		    }

		    @Instantiated let c: Instantiator<A>
		    @Instantiated let d: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(e: Instantiator<A>) {
		        self.e = e
		    }

		    @Instantiated let e: Instantiator<A>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values())
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_d_reenter_Instantiator__B: Instantiator<B>?, __safeDI_c_known_reenter: Instantiator<B>?, __safeDI_d_reenter_Instantiator__A: Instantiator<A>?, __safeDI_c_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_c_reenter_Instantiator__B: Instantiator<B> = Instantiator<B> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_c_known_Instantiator__A: Instantiator<A>? = if let __safeDI_d_reenter_Instantiator__B, let __safeDI_c_known_reenter { Instantiator<A> { __safeDI_c_(__safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let c = if let __safeDI_c_reenter_Instantiator__A { __safeDI_c_reenter_Instantiator__A } else if let __safeDI_c_known_Instantiator__A { __safeDI_c_known_Instantiator__A } else { Instantiator<A> { [__safeDI_engineBuilder_c_ = __safeDI_engineBuilder_c.c(SafeDIMockScope_Engine.B_Scope.c_Values())] in __safeDI_c__(__safeDI_engineBuilder_c_: __safeDI_engineBuilder_c_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let __safeDI_d_known: Instantiator<A>? = if let __safeDI_d_reenter_Instantiator__B, let __safeDI_c_known_reenter { Instantiator<A> { __safeDI_d_(__safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let d = if let __safeDI_d_reenter_Instantiator__A { __safeDI_d_reenter_Instantiator__A } else if let __safeDI_d_known { __safeDI_d_known } else { Instantiator<A> { [__safeDI_engineBuilder_d_ = __safeDI_engineBuilder_c.d(SafeDIMockScope_Engine.B_Scope.d_Values(c: c))] in __safeDI_d__(__safeDI_engineBuilder_d_: __safeDI_engineBuilder_d_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c, d: d))
		    return B.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c__(__safeDI_engineBuilder_c_: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_d_reenter_Instantiator__B: Instantiator<B>?, __safeDI_c_known_reenter: Instantiator<B>?, __safeDI_d_reenter_Instantiator__A: Instantiator<A>?, __safeDI_c_reenter_Instantiator__B: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_c_reenter_Instantiator__A: Instantiator<A> = Instantiator<A> { __safeDI_c__(__safeDI_engineBuilder_c_: __safeDI_engineBuilder_c_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered) }
		    let c = if let __safeDI_c_reenter_Instantiator__B { __safeDI_c_reenter_Instantiator__B } else { Instantiator<B> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_c_.c(SafeDIMockScope_Engine.A_Scope.c_Values())] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true)) } }
		    let d = if let __safeDI_d_reenter_Instantiator__B { __safeDI_d_reenter_Instantiator__B } else { Instantiator<B> { [__safeDI_engineBuilder_d = __safeDI_engineBuilder_c_.d(SafeDIMockScope_Engine.A_Scope.d_Values(c: c))] in __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d, nearestOfType: true)) } }
		    let c_known = if let __safeDI_c_known_reenter { __safeDI_c_known_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_c_known = __safeDI_engineBuilder_c_.c_known(SafeDIMockScope_Engine.A_Scope.c_known_Values(c: c, d: d))] in __safeDI_c_known(__safeDI_engineBuilder_c_known: __safeDI_engineBuilder_c_known, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.c_known, nearestOfType: true)) } }
		    return A.__safeDI_init(c: c, d: d, c_known: c_known, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(__safeDI_engineBuilder_d: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter_Instantiator__B: Instantiator<B>?, __safeDI_c_known_reenter: Instantiator<B>?, __safeDI_d_reenter_Instantiator__A: Instantiator<A>?, __safeDI_c_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_d_reenter_Instantiator__B: Instantiator<B> = Instantiator<B> { __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_c_known_Instantiator__A: Instantiator<A>? = if let __safeDI_c_reenter_Instantiator__B, let __safeDI_c_known_reenter { Instantiator<A> { __safeDI_c_(__safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let c = if let __safeDI_c_reenter_Instantiator__A { __safeDI_c_reenter_Instantiator__A } else if let __safeDI_c_known_Instantiator__A { __safeDI_c_known_Instantiator__A } else { Instantiator<A> { [__safeDI_engineBuilder_c_ = __safeDI_engineBuilder_d.c(SafeDIMockScope_Engine.B_Scope.c_Values())] in __safeDI_c__(__safeDI_engineBuilder_c_: __safeDI_engineBuilder_c_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let __safeDI_d_known: Instantiator<A>? = if let __safeDI_c_reenter_Instantiator__B, let __safeDI_c_known_reenter { Instantiator<A> { __safeDI_d_(__safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let d = if let __safeDI_d_reenter_Instantiator__A { __safeDI_d_reenter_Instantiator__A } else if let __safeDI_d_known { __safeDI_d_known } else { Instantiator<A> { [__safeDI_engineBuilder_d_ = __safeDI_engineBuilder_d.d(SafeDIMockScope_Engine.B_Scope.d_Values(c: c))] in __safeDI_d__(__safeDI_engineBuilder_d_: __safeDI_engineBuilder_d_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_d.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c, d: d))
		    return B.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d__(__safeDI_engineBuilder_d_: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_d_reenter_Instantiator__B: Instantiator<B>?, __safeDI_c_known_reenter: Instantiator<B>?, __safeDI_c_reenter_Instantiator__A: Instantiator<A>?, __safeDI_c_reenter_Instantiator__B: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_d_reenter_Instantiator__A: Instantiator<A> = Instantiator<A> { __safeDI_d__(__safeDI_engineBuilder_d_: __safeDI_engineBuilder_d_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered) }
		    let c = if let __safeDI_c_reenter_Instantiator__B { __safeDI_c_reenter_Instantiator__B } else { Instantiator<B> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_d_.c(SafeDIMockScope_Engine.A_Scope.c_Values())] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true)) } }
		    let d = if let __safeDI_d_reenter_Instantiator__B { __safeDI_d_reenter_Instantiator__B } else { Instantiator<B> { [__safeDI_engineBuilder_d = __safeDI_engineBuilder_d_.d(SafeDIMockScope_Engine.A_Scope.d_Values(c: c))] in __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d, nearestOfType: true)) } }
		    let c_known = if let __safeDI_c_known_reenter { __safeDI_c_known_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_c_known = __safeDI_engineBuilder_d_.c_known(SafeDIMockScope_Engine.A_Scope.c_known_Values(c: c, d: d))] in __safeDI_c_known(__safeDI_engineBuilder_c_known: __safeDI_engineBuilder_c_known, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.c_known, nearestOfType: true)) } }
		    return A.__safeDI_init(c: c, d: d, c_known: c_known, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c_known(__safeDI_engineBuilder_c_known: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter_Instantiator__B: Instantiator<B>?, __safeDI_d_reenter_Instantiator__B: Instantiator<B>?, __safeDI_d_reenter_Instantiator__A: Instantiator<A>?, __safeDI_c_reenter_Instantiator__A: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_c_known_reenter: Instantiator<B> = Instantiator<B> { __safeDI_c_known(__safeDI_engineBuilder_c_known: __safeDI_engineBuilder_c_known, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_c_known_Instantiator__A: Instantiator<A>? = if let __safeDI_c_reenter_Instantiator__B, let __safeDI_d_reenter_Instantiator__B { Instantiator<A> { __safeDI_c_(__safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let c = if let __safeDI_c_reenter_Instantiator__A { __safeDI_c_reenter_Instantiator__A } else if let __safeDI_c_known_Instantiator__A { __safeDI_c_known_Instantiator__A } else { Instantiator<A> { [__safeDI_engineBuilder_c_ = __safeDI_engineBuilder_c_known.c(SafeDIMockScope_Engine.B_Scope.c_Values())] in __safeDI_c__(__safeDI_engineBuilder_c_: __safeDI_engineBuilder_c_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_d_reenter_Instantiator__A: __safeDI_d_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let __safeDI_d_known: Instantiator<A>? = if let __safeDI_c_reenter_Instantiator__B, let __safeDI_d_reenter_Instantiator__B { Instantiator<A> { __safeDI_d_(__safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) } } else { nil }
		    let d = if let __safeDI_d_reenter_Instantiator__A { __safeDI_d_reenter_Instantiator__A } else if let __safeDI_d_known { __safeDI_d_known } else { Instantiator<A> { [__safeDI_engineBuilder_d_ = __safeDI_engineBuilder_c_known.d(SafeDIMockScope_Engine.B_Scope.d_Values(c: c))] in __safeDI_d__(__safeDI_engineBuilder_d_: __safeDI_engineBuilder_d_, __safeDI_d_reenter_Instantiator__B: __safeDI_d_reenter_Instantiator__B, __safeDI_c_known_reenter: __safeDI_c_known_reenter, __safeDI_c_reenter_Instantiator__A: __safeDI_c_reenter_Instantiator__A, __safeDI_c_reenter_Instantiator__B: __safeDI_c_reenter_Instantiator__B, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_c_known.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c, d: d))
		    return B.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c_(__safeDI_c_reenter_Instantiator__B: Instantiator<B>, __safeDI_d_reenter_Instantiator__B: Instantiator<B>, __safeDI_c_known_reenter: Instantiator<B>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let c = __safeDI_c_reenter_Instantiator__B
		    let d = __safeDI_d_reenter_Instantiator__B
		    let c_known = __safeDI_c_known_reenter
		    return A.__safeDI_init(c: c, d: d, c_known: c_known, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d_(__safeDI_c_reenter_Instantiator__B: Instantiator<B>, __safeDI_d_reenter_Instantiator__B: Instantiator<B>, __safeDI_c_known_reenter: Instantiator<B>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let c = __safeDI_c_reenter_Instantiator__B
		    let d = __safeDI_d_reenter_Instantiator__B
		    let c_known = __safeDI_c_known_reenter
		    return A.__safeDI_init(c: c, d: d, c_known: c_known, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_engineBuilder_c = __safeDI_engineBuilder_e.c(SafeDIMockScope_Engine.A_Scope.c_Values())
		    let c = Instantiator<B> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_d_reenter_Instantiator__B: nil, __safeDI_c_known_reenter: nil, __safeDI_d_reenter_Instantiator__A: nil, __safeDI_c_reenter_Instantiator__A: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true)) }
		    let __safeDI_engineBuilder_d = __safeDI_engineBuilder_e.d(SafeDIMockScope_Engine.A_Scope.d_Values(c: c))
		    let d = Instantiator<B> { __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_c_reenter_Instantiator__B: nil, __safeDI_c_known_reenter: nil, __safeDI_d_reenter_Instantiator__A: nil, __safeDI_c_reenter_Instantiator__A: nil, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d, nearestOfType: true)) }
		    let __safeDI_engineBuilder_c_known = __safeDI_engineBuilder_e.c_known(SafeDIMockScope_Engine.A_Scope.c_known_Values(c: c, d: d))
		    let c_known = Instantiator<B> { __safeDI_c_known(__safeDI_engineBuilder_c_known: __safeDI_engineBuilder_c_known, __safeDI_c_reenter_Instantiator__B: nil, __safeDI_d_reenter_Instantiator__B: nil, __safeDI_d_reenter_Instantiator__A: nil, __safeDI_c_reenter_Instantiator__A: nil, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.c_known, nearestOfType: true)) }
		    return A.__safeDI_init(c: c, d: d, c_known: c_known, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let e = Instantiator<A> {
		    __safeDI_e(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.e))
		}
		return Root(e: e)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInB("\\(route).c") }, d: { _ in engineInB("\\(route).d") }, c_known: { _ in engineInB("\\(route).c_known") })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInA("\\(route).c") }, d: { _ in engineInA("\\(route).d") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(e: { _ in engineInA("e") }))
		for engine in [
		    root.e.instantiate().c.instantiate().engine,
		    root.e.instantiate().d.instantiate().d.instantiate().c.instantiate().engine,
		    root.e.instantiate().c.instantiate().c.instantiate().c.instantiate().d.instantiate().c.instantiate().engine,
		    root.e.instantiate().c.instantiate().c.instantiate().c_known.instantiate().d.instantiate().c.instantiate().engine,
		    root.e.instantiate().c.instantiate().d.instantiate().d.instantiate().d.instantiate().c.instantiate().engine,
		    root.e.instantiate().d.instantiate().c.instantiate().c.instantiate().d.instantiate().c.instantiate().engine,
		    root.e.instantiate().d.instantiate().c.instantiate().c_known.instantiate().d.instantiate().c.instantiate().engine,
		    root.e.instantiate().d.instantiate().d.instantiate().d.instantiate().d.instantiate().c.instantiate().engine,
		    root.e.instantiate().c_known.instantiate().c.instantiate().c.instantiate().d.instantiate().c.instantiate().engine,
		    root.e.instantiate().c_known.instantiate().c.instantiate().c_known.instantiate().d.instantiate().c.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		e.c
		e.d.d.c
		e.c
		e.c
		e.c
		e.d.c.c
		e.d.c.c_known.d.c
		e.d.d.c
		e.c_known.c.c
		e.c_known.d.c

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesNilConditionByTypeToo_whenAnotherLabelSpellsItsName() async throws {
		// `e_reenter_for_b` is a label, so the condition under which `b`’s call passes no re-entry of `e` says its type too.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, e_reenter_for_b: Instantiator<B>, engine: Engine) {
		        self.b = b
		        self.e_reenter_for_b = e_reenter_for_b
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let e_reenter_for_b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(c: Instantiator<C>, engine: Engine) {
		        self.c = c
		        self.engine = engine
		    }

		    @Instantiated let c: Instantiator<C>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(d: Instantiator<D>, engine: Engine) {
		        self.d = d
		        self.engine = engine
		    }

		    @Instantiated let d: Instantiator<D>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class D: Instantiable {
		    public init(e: Instantiator<E>, engine: Engine) {
		        self.e = e
		        self.engine = engine
		    }

		    @Instantiated let e: Instantiator<E>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class E: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>, c: Instantiator<C>, d: Instantiator<D>, e: Instantiator<E>) {
		        self.a = a
		        self.b = b
		        self.c = c
		        self.d = d
		        self.e = e
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		    @Instantiated let c: Instantiator<C>
		    @Instantiated let d: Instantiator<D>
		    @Instantiated let e: Instantiator<E>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_d_reenter: Instantiator<D>?, __safeDI_e_reenter: Instantiator<E>?, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: Instantiator<A> = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_e_reenter_for_b_Instantiator__B = __safeDI_c_reenter == nil && __safeDI_d_reenter == nil
		    let __safeDI_a_reenter_for_b = __safeDI_e_reenter_for_b_Instantiator__B && __safeDI_e_reenter == nil
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values()), __safeDI_d_reenter = __safeDI_c_reenter == nil ? __safeDI_d_reenter : nil, __safeDI_e_reenter = __safeDI_e_reenter_for_b_Instantiator__B ? __safeDI_e_reenter : nil, __safeDI_a_reenter = __safeDI_a_reenter_for_b ? __safeDI_a_reenter : nil] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let __safeDI_engineBuilder_e_reenter_for_b = __safeDI_engineBuilder_a.e_reenter_for_b(SafeDIMockScope_Engine.A_Scope.e_reenter_for_b_Values(b: b))
		    let __safeDI_e_reenter_for_e_reenter_for_b = __safeDI_c_reenter == nil && __safeDI_d_reenter == nil
		    let e_reenter_for_b = Instantiator<B> { [__safeDI_d_reenter = __safeDI_c_reenter == nil ? __safeDI_d_reenter : nil, __safeDI_e_reenter = __safeDI_e_reenter_for_e_reenter_for_b ? __safeDI_e_reenter : nil] in __safeDI_e_reenter_for_b(__safeDI_engineBuilder_e_reenter_for_b: __safeDI_engineBuilder_e_reenter_for_b, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered.entering(5, __safeDI_entered.configuration.e_reenter_for_b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, e_reenter_for_b: e_reenter_for_b))
		    return A.__safeDI_init(b: b, e_reenter_for_b: e_reenter_for_b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_d_reenter: Instantiator<D>?, __safeDI_e_reenter: Instantiator<E>?, __safeDI_a_reenter: Instantiator<A>?, __safeDI_c_reenter: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_a_reenter_for_c = __safeDI_d_reenter == nil && __safeDI_e_reenter == nil
		    let __safeDI_b_reenter_for_c = __safeDI_a_reenter_for_c && __safeDI_a_reenter == nil
		    let c = if let __safeDI_c_reenter { __safeDI_c_reenter } else { Instantiator<C> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_b.c(SafeDIMockScope_Engine.B_Scope.c_Values()), __safeDI_a_reenter = __safeDI_a_reenter_for_c ? __safeDI_a_reenter : nil, __safeDI_e_reenter = __safeDI_d_reenter == nil ? __safeDI_e_reenter : nil, __safeDI_b_reenter = __safeDI_b_reenter_for_c ? __safeDI_b_reenter : nil] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c))
		    return B.__safeDI_init(c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_e_reenter: Instantiator<E>?, __safeDI_b_reenter: Instantiator<B>?, __safeDI_d_reenter: Instantiator<D>?, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_c_reenter: Instantiator<C> = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_b_reenter_for_d = __safeDI_a_reenter == nil && __safeDI_e_reenter == nil
		    let __safeDI_c_reenter_for_d = __safeDI_a_reenter == nil && __safeDI_e_reenter == nil
		    let d = if let __safeDI_d_reenter { __safeDI_d_reenter } else { Instantiator<D> { [__safeDI_engineBuilder_d = __safeDI_engineBuilder_c.d(SafeDIMockScope_Engine.C_Scope.d_Values()), __safeDI_a_reenter = __safeDI_e_reenter == nil ? __safeDI_a_reenter : nil, __safeDI_c_reenter = __safeDI_c_reenter_for_d ? __safeDI_c_reenter : nil, __safeDI_b_reenter = __safeDI_b_reenter_for_d ? __safeDI_b_reenter : nil] in __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.d, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(d: d))
		    return C.__safeDI_init(d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(__safeDI_engineBuilder_d: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_c_reenter: Instantiator<C>?, __safeDI_b_reenter: Instantiator<B>?, __safeDI_e_reenter: Instantiator<E>?, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let __safeDI_d_reenter: Instantiator<D> = Instantiator<D> { __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_d_reenter_for_e = __safeDI_a_reenter == nil && __safeDI_c_reenter == nil
		    let e = if let __safeDI_e_reenter { __safeDI_e_reenter } else { Instantiator<E> { [__safeDI_engineBuilder_e = __safeDI_engineBuilder_d.e(SafeDIMockScope_Engine.D_Scope.e_Values()), __safeDI_c_reenter = __safeDI_a_reenter == nil ? __safeDI_c_reenter : nil, __safeDI_d_reenter = __safeDI_d_reenter_for_e ? __safeDI_d_reenter : nil, __safeDI_b_reenter = __safeDI_a_reenter == nil ? __safeDI_b_reenter : nil] in __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.e, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_d.engine(SafeDIMockScope_Engine.D_Scope.engine_Values(e: e))
		    return D.__safeDI_init(e: e, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(__safeDI_engineBuilder_e: SafeDIMockScope_Engine.E_Scope.__safeDI_Builder<Engine>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_d_reenter: Instantiator<D>?, __safeDI_b_reenter: Instantiator<B>?, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_E_MockConfiguration>) -> E {
		    let __safeDI_e_reenter: Instantiator<E> = Instantiator<E> { __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_e_reenter_for_a = __safeDI_c_reenter == nil && __safeDI_d_reenter == nil
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_e.a(SafeDIMockScope_Engine.E_Scope.a_Values()), __safeDI_d_reenter = __safeDI_c_reenter == nil ? __safeDI_d_reenter : nil, __safeDI_e_reenter = __safeDI_e_reenter_for_a ? __safeDI_e_reenter : nil] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: __safeDI_c_reenter, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_e.engine(SafeDIMockScope_Engine.E_Scope.engine_Values(a: a))
		    return E.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e_reenter_for_b(__safeDI_engineBuilder_e_reenter_for_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_d_reenter: Instantiator<D>?, __safeDI_e_reenter: Instantiator<E>?, __safeDI_a_reenter: Instantiator<A>, __safeDI_c_reenter: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_a_reenter_for_c = __safeDI_d_reenter == nil && __safeDI_e_reenter == nil
		    let c = if let __safeDI_c_reenter { __safeDI_c_reenter } else { Instantiator<C> { [__safeDI_engineBuilder_c = __safeDI_engineBuilder_e_reenter_for_b.c(SafeDIMockScope_Engine.B_Scope.c_Values()), __safeDI_a_reenter = __safeDI_a_reenter_for_c ? __safeDI_a_reenter : nil, __safeDI_e_reenter = __safeDI_d_reenter == nil ? __safeDI_e_reenter : nil] in __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_e_reenter: __safeDI_e_reenter, __safeDI_b_reenter: nil, __safeDI_d_reenter: __safeDI_d_reenter, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_e_reenter_for_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c))
		    return B.__safeDI_init(c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_c_reenter: nil, __safeDI_d_reenter: nil, __safeDI_e_reenter: nil, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_d_reenter: nil, __safeDI_e_reenter: nil, __safeDI_a_reenter: nil, __safeDI_c_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(a: a, b: b))
		let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_a_reenter: nil, __safeDI_e_reenter: nil, __safeDI_b_reenter: nil, __safeDI_d_reenter: nil, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.c, nearestOfType: true)) }
		let __safeDI_engineBuilder_d = __safeDI_engineBuilder.d(SafeDIMockScope_Engine.d_Values(a: a, b: b, c: c))
		let d = Instantiator<D> { __safeDI_d(__safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_a_reenter: nil, __safeDI_c_reenter: nil, __safeDI_b_reenter: nil, __safeDI_e_reenter: nil, __safeDI_entered: __safeDI_entered.entering(3, safeDIOverrides.d, nearestOfType: true)) }
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(a: a, b: b, c: c, d: d))
		let e = Instantiator<E> { __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_c_reenter: nil, __safeDI_d_reenter: nil, __safeDI_b_reenter: nil, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(4, safeDIOverrides.e, nearestOfType: true)) }
		return Root(a: a, b: b, c: c, d: d, e: e)
		""")
		// Each `engine` is the one built for the place its type was entered afresh at.
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInA(_ route: String) -> Root.SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> {
		    .init(b: { _ in engineInB("\\(route).b") }, e_reenter_for_b: { _ in engineInB("\\(route).e_reenter_for_b") }, engine: { _ in Engine(route: route) })
		}
		func engineInB(_ route: String) -> Root.SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInC("\\(route).c") }, engine: { _ in Engine(route: route) })
		}
		func engineInC(_ route: String) -> Root.SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine> {
		    .init(d: { _ in engineInD("\\(route).d") }, engine: { _ in Engine(route: route) })
		}
		func engineInD(_ route: String) -> Root.SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine> {
		    .init(e: { _ in engineInE("\\(route).e") }, engine: { _ in Engine(route: route) })
		}
		func engineInE(_ route: String) -> Root.SafeDIMockScope_Engine.E_Scope.__safeDI_Builder<Engine> {
		    .init(a: { _ in engineInA("\\(route).a") }, engine: { _ in Engine(route: route) })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(a: { _ in engineInA("a") }, b: { _ in engineInB("b") }, c: { _ in engineInC("c") }, d: { _ in engineInD("d") }, e: { _ in engineInE("e") }))
		for engine in [
		    root.a.instantiate().engine,
		    root.e.instantiate().engine,
		    root.c.instantiate().d.instantiate().engine,
		    root.a.instantiate().e_reenter_for_b.instantiate().c.instantiate().engine,
		    root.e.instantiate().a.instantiate().b.instantiate().engine,
		    root.b.instantiate().c.instantiate().d.instantiate().e.instantiate().engine,
		    root.e.instantiate().a.instantiate().b.instantiate().c.instantiate().engine,
		    root.b.instantiate().c.instantiate().d.instantiate().e.instantiate().a.instantiate().engine,
		    root.d.instantiate().e.instantiate().a.instantiate().e_reenter_for_b.instantiate().c.instantiate().engine,
		    root.a.instantiate().e_reenter_for_b.instantiate().c.instantiate().d.instantiate().e.instantiate().a.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		a
		e
		c.d
		a.e_reenter_for_b.c
		e.a.b
		b.c.d.e
		e.a.b.c
		b.c.d.e.a
		d.e.a.e_reenter_for_b.c
		a

		""")
	}

	@Test(arguments: [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_closesNestedCall_whenLoopIsDeclaredInAnotherModule(integration: MultiModuleIntegration) async throws {
		// The loop’s types and `Engine` are `Feature`’s, and `App`’s `Root` builds them in a public mock of its own.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public final class Engine { public init() {} }",
					seamFixtureType(named: "A", declarations: ["@Instantiated public let b: Instantiator<B>", "@Instantiated public let engine: Engine"]),
					seamFixtureType(named: "B", declarations: ["@Instantiated public let a: Instantiator<A>", "@Instantiated public let engine: Engine"]),
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"import Feature\n\n" + seamFixtureType(named: "Root", declarations: ["@Instantiated public let a: Instantiator<A>", "@Instantiated public let b: Instantiator<B>"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n"),
				], dependencies: ["Feature"]),
			],
			integration: integration,
			filesToDelete: &filesToDelete,
		)
		let body = try Self.bodyOfLoops(of: "Root", in: #require(output.modules["App"]).generatedFiles)
		#expect(body == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_App_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: Instantiator<A> = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values())] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_App_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		return Root(a: a, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_closesNestedCall_whenLoopIsInsideFillOfAnotherModulesMock() async throws {
		// `Screen`’s public mock calls `Hub`’s, which takes a builder for its `api`, and fills it with `LiveApi`, whose loop
		// is entered at both its types: the loop’s functions stand inside the fill.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Api {}",
					seamFixtureType(named: "Hub", declarations: ["@Instantiated public let api: any Api"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n"),
				]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					"public final class Engine { public init() {} }",
					seamFixtureType(named: "A", declarations: ["@Instantiated public let b: Instantiator<B>", "@Instantiated public let engine: Engine"]),
					seamFixtureType(named: "B", declarations: ["@Instantiated public let a: Instantiator<A>", "@Instantiated public let engine: Engine"]),
					"import Feature\n\n" + seamFixtureType(named: "LiveApi", declarations: ["@Instantiated public let a: Instantiator<A>", "@Instantiated public let b: Instantiator<B>"], conformances: ", Api")
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n"),
					"import Feature\n\n" + seamFixtureType(named: "Screen", declarations: ["@Instantiated public let hub: Hub"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n"),
				], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		let body = try Self.bodyOfLoops(of: "Screen", in: #require(output.modules["App"]).generatedFiles)
		#expect(body == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_hub = __safeDI_engineBuilder.hub(SafeDIMockScope_Engine.hub_Values())
		func __safeDI_api(__safeDI_engineBuilder_api: SafeDIMockScope_Engine.LiveApi_Scope.__safeDI_Builder<Engine>, safeDIOverrides: __safeDI_App_LiveApi_MockConfiguration) -> any Api {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_api.a(SafeDIMockScope_Engine.LiveApi_Scope.a_Values())
		    let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_api.b(SafeDIMockScope_Engine.LiveApi_Scope.b_Values(a: a))
		    let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		    return LiveApi.__safeDI_init(a: a, b: b, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_App_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: Instantiator<A> = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values())] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_App_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_hub(safeDIOverrides: __safeDI_App_Hub_MockConfiguration) -> Hub {
		    let __safeDI_engineBuilder_api = __safeDI_engineBuilder_hub.api(SafeDIMockScope_Engine.Hub_Scope.api_Values())
		    let api: any Api = __safeDI_api(__safeDI_engineBuilder_api: __safeDI_engineBuilder_api, safeDIOverrides: safeDIOverrides.api)
		    return Hub.__safeDI_init(api: api, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		let hub: Hub = __safeDI_hub(safeDIOverrides: safeDIOverrides.hub)
		return Screen(hub: hub)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_closesNestedCall_whenSeamsOwnMockHasLoopVariants() async throws {
		// A seam’s own public mock is a mock as any other, whose loop’s calls read the re-entries they hold.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"public final class Engine { public init() {} }",
					seamFixtureType(named: "A", declarations: ["@Instantiated public let b: Instantiator<B>", "@Instantiated public let engine: Engine"]),
					seamFixtureType(named: "B", declarations: ["@Instantiated public let a: Instantiator<A>", "@Instantiated public let engine: Engine"]),
					seamFixtureType(named: "Root", declarations: ["@Instantiated public let a: Instantiator<A>", "@Instantiated public let b: Instantiator<B>"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateDependencyTree: true, generateMock: .public)\n"),
				]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		let body = try Self.bodyOfLoops(of: "Root", in: #require(output.modules["App"]).generatedFiles)
		#expect(body == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_App_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: Instantiator<A> = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values())] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_a_reenter: Instantiator<A>?, __safeDI_entered: __safeDI_Entered<__safeDI_App_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter } else { Instantiator<A> { [__safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())] in __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_A_MockConfiguration(), nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		return Root(a: a, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWithOverride_whenOverriddenLoopMemberIsReadThroughReentry() async throws {
		// The override of the `b` beneath `a` builds that `b`, and the `b` reached again beneath it is the same function’s, so
		// the override builds it too.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>) {
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		let root = Root.mock(engineBuilder: { Engine(route: "engine") }, safeDIOverrides: .init(a: .init(b: .init { a, _ in B(a: a, engine: Engine(route: "override")) })))
		for engine in [
		    root.a.instantiate().b.instantiate().engine,
		    root.a.instantiate().b.instantiate().a.instantiate().b.instantiate().engine,
		    root.b.instantiate().engine,
		] { print(engine.route) }
		""")
		#expect(routes == nil || routes == """
		override
		override
		engine

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_releasesEngines_whenStoredReentryOutlivesMock() async throws {
		// An `A` kept after its mock holds the wrapper that enters `B` again. What it reaches is released with it: no function
		// of the loop holds an object it built, and a re-entry holds only the functions above it.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>) {
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		let printed = try await printed(source: source, mockFiles: mockFiles, running: """
		final class Marker {}
		@MainActor func run() {
		    weak var marker: Marker?
		    weak var engineBeneath: Engine?
		    var kept: A?
		    do {
		        let held = Marker()
		        marker = held
		        let root = Root.mock(engineBuilder: { _ = held; return Engine(route: "engine") })
		        let b = root.b.instantiate()
		        engineBeneath = b.engine
		        kept = b.a.instantiate()
		    }
		    print(marker == nil, engineBeneath == nil, kept?.b.instantiate().a.instantiate().engine.route ?? "")
		    kept = nil
		    print(marker == nil)
		}
		await MainActor.run { run() }
		""")
		#expect(printed == nil || printed == """
		false true engine
		true

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesSameFunctions_whenLoopTypesAreParsedInAnyOrder() async throws {
		// Six types in a ring, each of which builds the next under `next` and the one before it under `previous`, so that
		// every re-entry shares its label with five of another type. The files are parsed in the order of their paths: from
		// each type on, in both directions.
		let types = (0..<6).map { index in
			seamFixtureType(named: "T\(index)", declarations: ["@Instantiated public let next: Instantiator<T\((index + 1) % 6)>", "@Instantiated public let previous: Instantiator<T\((index + 5) % 6)>", "@Instantiated public let engine: Engine"])
		}
		let root = seamFixtureType(named: "Root", declarations: ["@Instantiated public let next: Instantiator<T0>", "@Instantiated public let previous: Instantiator<T1>"])
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
		var bodies = Set<String>()
		for order in (0..<6).flatMap({ [Array(types[$0...] + types[..<$0]), (types[$0...] + types[..<$0]).reversed()] }) {
			var files = ["Engine.swift": Self.engine, "Root.swift": root]
			for (position, type) in order.enumerated() {
				files["Type\(position).swift"] = type
			}
			let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			let generatedFiles = try #require(output.generatedFiles)
			try bodies.insert(#require(Self.bodyOfLoops(of: "Root", in: generatedFiles)))
		}
		#expect(bodies.count == 1)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsEachRoutesBuilder_whenLoopHasSeventyLabels() async throws {
		// A ring of seventy types entered at its first two: which functions may be open is a set of more than sixty-four.
		let source = Self.ring(of: 70)
		let mockFiles = try await mockFiles(of: source)
		let lap = (1..<70).map { ".t\($0).instantiate()" }.joined()
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engine(_ member: Int, _ route: String) -> Engine { Engine(route: "\\(member) from \\(route)") }
		\((0..<70).map { index in
			let next = (index + 1) % 70
			return """
			func engineInT\(index)(_ route: String) -> Root.SafeDIMockScope_Engine.T\(index)_Scope.__safeDI_Builder<Engine> {
			    .init(t\(next): { _ in engineInT\(next)(route) }, engine: { _ in engine(\(index), route) })
			}
			"""
		}.joined(separator: "\n"))
		let root = Root.__safeDI_mock(engineBuilder: .init(t0: { _ in engineInT0("t0") }, t1: { _ in engineInT1("t1") }))
		print(root.t0.instantiate()\(lap).t0.instantiate().engine.route)
		print(root.t1.instantiate()\(lap.replacingOccurrences(of: ".t1.instantiate()", with: "")).t0.instantiate().t1.instantiate().engine.route)
		print(root.t1.instantiate()\(lap.replacingOccurrences(of: ".t1.instantiate()", with: "")).t0.instantiate().engine.route)
		""")
		#expect(routes == nil || routes == """
		0 from t0
		1 from t1
		0 from t1

		""")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func zz_measure() async throws {
		func chain(_ n: Int) -> [String] {
			[Self.ring(of: 10)] + (0..<n).map { i in
				seamFixtureType(named: "M\(i)", declarations: i == n - 1 ? ["@Instantiated public let t0: Instantiator<T0>", "@Instantiated public let t1: Instantiator<T1>"] : ["@Instantiated public let m\(i + 1): M\(i + 1)"]).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
			}
		}
		func dense(_ n: Int) -> [String] {
			[(0..<n).map { i in seamFixtureType(named: "T\(i)", declarations: (0..<n).filter { $0 != i }.map { "@Instantiated public let t\($0): Instantiator<T\($0)>" } + ["@Instantiated public let engine: Engine"]) }.joined(separator: "\n\n") + "\n\n" + seamFixtureType(named: "Root", declarations: ["@Instantiated public let t0: Instantiator<T0>"]).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")]
		}
		func privateMocks(_ n: Int) -> [String] {
			[Self.ring(of: 10).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")] + (n > 1 ? Self.rootsEnteringRing(count: n - 1) : [])
		}
		var shapes = [(String, [String])]()
		func inst(_ label: String, _ type: String) -> String {
			"@Instantiated public let \(label): Instantiator<\(type)>"
		}
		let engine = "@Instantiated public let engine: Engine"
		func gadgets(_ n: Int, all: Bool) -> String {
			((0..<n).flatMap { i in [
				seamFixtureType(named: "A\(i)", declarations: [inst("b\(i)", "B\(i)"), engine]),
				seamFixtureType(named: "B\(i)", declarations: [inst("c\(i)", "C\(i)")]),
				seamFixtureType(named: "C\(i)", declarations: [inst("d\(i)", "D\(i)"), engine]),
				seamFixtureType(named: "D\(i)", declarations: [inst("b\(i)", "B\(i)"), inst("e\(i)", "E\(i)")]),
				seamFixtureType(named: "E\(i)", declarations: [inst("a\((i + 1) % n)", "A\((i + 1) % n)")]),
			] } + [seamFixtureType(named: "Root", declarations: (all ? Array(0..<n) : [0]).flatMap { [inst("a\($0)", "A\($0)"), inst("c\($0)", "C\($0)")] }).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")]).joined(separator: "\n\n")
		}
		func shared(_ n: Int) -> String {
			([seamFixtureType(named: "A", declarations: (0..<n).map { inst("b\($0)", "B\($0)") } + [engine])] + (0..<n).flatMap { i in [
				seamFixtureType(named: "B\(i)", declarations: [inst("c\(i)", "C\(i)")]),
				seamFixtureType(named: "C\(i)", declarations: [inst("d\(i)", "D\(i)"), engine]),
				seamFixtureType(named: "D\(i)", declarations: [inst("b\(i)", "B\(i)"), inst("e\(i)", "E\(i)")]),
				seamFixtureType(named: "E\(i)", declarations: [inst("a", "A")]),
			] } + [seamFixtureType(named: "Root", declarations: [inst("a", "A")] + (0..<n).map { inst("c\($0)", "C\($0)") }).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")]).joined(separator: "\n\n")
		}
		for n in [1, 2, 4, 8, 16] {
			shapes.append(("gadget first \(n)", [gadgets(n, all: false)]))
		}
		for n in [1, 2, 4, 8, 16] {
			shapes.append(("gadget all \(n)", [gadgets(n, all: true)]))
		}
		for n in [1, 2, 4, 8, 16] {
			shapes.append(("gadget shared \(n)", [shared(n)]))
		}
		for (name, sources) in shapes {
			print("SHAPE \(name)")
			let reading = try await steps(of: .readingLoopReentries, generating: sources)
			let folding = try await steps(of: .foldingLoopReentries, generating: sources)
			var files = ["Engine.swift": Self.engine]
			for (index, source) in sources.enumerated() {
				files["Types\(index).swift"] = source
			}
			let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			let texts = try #require(output.generatedFiles).values
			print("ZZ\t\(name)\t\(reading)\t\(folding)\t\(texts.reduce(0) { $0 + $1.split(separator: "\n").count })\t\(texts.reduce(0) { $0 + $1.utf8.count })\t\(texts.reduce(0) { $0 + $1.components(separatedBy: "_reenter").count - 1 })\t\(texts.reduce(0) { $0 + $1.matches(of: /[A-Za-z_][A-Za-z0-9_]*:/).count })\t\(texts.reduce(0) { $0 + $1.matches(of: /_reenter[A-Za-z0-9_]*[^:A-Za-z0-9_]/).count })")
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_foldsLoopReentriesLinearly_whenRingEnteredAtTwoTypesGrows() async throws {
		// A ring of n types entered at two has n + 2 calls and n kinds, but no call can use the re-entry of a type other than
		// those two: the folds grow with the calls alone.
		let small = try await steps(of: .foldingLoopReentries, generating: [Self.ring(of: 10)])
		let large = try await steps(of: .foldingLoopReentries, generating: [Self.ring(of: 40)])
		#expect(small > 0)
		// What finds dominators takes a logarithm more than its edges; a square would be 16 times as many.
		#expect(large <= 5 * small, "\(small) \(large)")
	}

	@Test(arguments: [GenerationWork.Step.foldingLoopReentries, .readingLoopReentries])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopsReentriesNoFasterThanMockNamesThem_whenRingEnteredAtEveryTypeGrows(step: GenerationWork.Step) async throws {
		// Each function of a ring entered at each of its n types takes the re-entries of the n - 1 others, so the mock
		// names about n times n of them: the steps grow no faster than those names.
		let small = try await steps(of: step, generating: [Self.ring(of: 10, enteredAt: 10)])
		let large = try await steps(of: step, generating: [Self.ring(of: 40, enteredAt: 40)])
		let smallNames = try await namesInBody(generating: Self.ring(of: 10, enteredAt: 10))
		let largeNames = try await namesInBody(generating: Self.ring(of: 40, enteredAt: 40))
		#expect(small > 0)
		#expect(large * smallNames <= small * largeNames, "\(small) \(large) \(smallNames) \(largeNames)")
	}

	@Test(arguments: [GenerationWork.Step.foldingLoopReentries, .readingLoopReentries])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopsReentriesNoFasterThanMockNamesThem_whenHubGrows(step: GenerationWork.Step) async throws {
		// A hub that builds n types, each of which builds it, hands each of them the re-entries of the others.
		let small = try await steps(of: step, generating: [Self.hub(of: 10)])
		let large = try await steps(of: step, generating: [Self.hub(of: 40)])
		let smallNames = try await namesInBody(generating: Self.hub(of: 10))
		let largeNames = try await namesInBody(generating: Self.hub(of: 40))
		#expect(small > 0)
		// The names have a part that does not grow, so the steps may grow by a quarter more; a factor of n would be 4 times.
		#expect(4 * large * smallNames <= 5 * small * largeNames, "\(small) \(large) \(smallNames) \(largeNames)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_foldsLoopReentriesNoFasterThanNamesWritten_whenManyFunctionsReadTheWaysBack() async throws {
		// Each link adds five types and as many functions, a constant count of arguments each, so the names written double
		// with the links.
		let small = try await steps(of: .foldingLoopReentries, generating: [Self.linkedLoops(of: 4)])
		let large = try await steps(of: .foldingLoopReentries, generating: [Self.linkedLoops(of: 16)])
		#expect(small > 0)
		#expect(large <= 5 * small, "\(small) \(large)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsDeclarationsOfHandedLabelOnce_whenLoopTypesThatDeclareItGrow() async throws {
		// Each type of a ring entered at two declares the `mark` that each reads through a child: the labels the re-entries
		// take are read from the declarations once, not once per re-entry.
		let small = try await steps(of: .readingLoopReentries, generating: [Self.ringDeclaringMarks(of: 10)])
		let large = try await steps(of: .readingLoopReentries, generating: [Self.ringDeclaringMarks(of: 40)])
		#expect(small > 0)
		#expect(large <= 4 * small, "\(small) \(large)")
	}

	@Test(arguments: [(types: 48, closures: 4, factor: 4), (types: 12, closures: 64, factor: 16)])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsClosuresOfLoopTypesOnce_whenTypesOrTheClosuresEachDeclaresGrow(types: Int, closures: Int, factor: Int) async throws {
		// Each type of a ring forwards closures that the type it builds receives: whether an initializer declares one
		// `@escaping` is read from the initializer once, not once per dependency or per re-entry.
		let small = try await steps(of: .readingLoopReentries, generating: [Self.ringForwardingClosures(of: 12, closureCount: 4)])
		let large = try await steps(of: .readingLoopReentries, generating: [Self.ringForwardingClosures(of: types, closureCount: closures)])
		#expect(small > 0)
		#expect(large <= factor * small, "\(small) \(large)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_foldsEachLoopOnce_whenMocksEnterItAtTheSameTypes() async throws {
		// Each `Root` enters the ring at the same two types, so the module folds the ring once.
		let single = try await steps(of: .foldingLoopReentries, generating: [Self.ring(of: 6)])
		let several = try await steps(of: .foldingLoopReentries, generating: [Self.ring(of: 6)] + Self.rootsEnteringRing(count: 4))
		#expect(several == single)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachMocksOwnLoopOnce_whenMocksEnterItAtTheSameTypes() async throws {
		// Each `Root` writes the ring's functions, so it reads the ring's calls once, whatever other mocks the module holds.
		let single = try await steps(of: .readingLoopReentries, generating: [Self.ring(of: 6)])
		#expect(single > 0)
		let several = try await steps(of: .readingLoopReentries, generating: [Self.ring(of: 6)] + Self.rootsEnteringRing(count: 4))
		#expect(several == 5 * single)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopsCallsLinearly_whenRingGrows() async throws {
		// A ring of n types entered at two: what a mock reads of its loop grows with the ring's calls, not with their square.
		let small = try await steps(of: .readingLoopReentries, generating: [Self.ring(of: 10)])
		let large = try await steps(of: .readingLoopReentries, generating: [Self.ring(of: 40)])
		#expect(small > 0)
		#expect(large <= 4 * small, "\(small) \(large)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_addsEachLoopsStepsOnce_whenModuleHoldsSeparateLoops() async throws {
		// Rings of four, five and six types that share no type are folded apart, each in its own steps.
		var single = 0
		for count in 4...6 {
			single += try await steps(of: .foldingLoopReentries, generating: [Self.ring(of: count)])
		}
		let several = try await steps(of: .foldingLoopReentries, generating: [Self.ring(of: 4), Self.ring(of: 5, typePrefix: "Second"), Self.ring(of: 6, typePrefix: "Third")])
		#expect(several == single)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesConditionsLinearlyInArguments_whenRingEnteredAtEveryTypeGrows() async throws {
		// Each call of a ring’s function passes `nil` for a re-entry where any nearer one is held: each condition names the
		// one before it, so the mock’s names grow with the ring’s calls times its kinds.
		let small = try await namesInBody(generating: Self.ring(of: 8, enteredAt: 8))
		let large = try await namesInBody(generating: Self.ring(of: 16, enteredAt: 16))
		#expect(large <= 4 * small + small / 2, "\(small) \(large)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesConditionsLinearlyInArguments_whenHubGrows() async throws {
		// The calls of a hub’s body pass `nil` for a re-entry others make unneeded, by conditions of one
		// other: the mock’s names grow with the hub’s calls times its kinds.
		let small = try await namesInBody(generating: Self.hub(of: 10))
		let large = try await namesInBody(generating: Self.hub(of: 20))
		#expect(large <= 4 * small + small / 2, "\(small) \(large)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesLazyInstanceWhereItIsRead_whenReentryWouldTakeItsLabel() async throws {
		// `A` reads `mark` through `x` alone, so the `Mark` that `Root` holds lazily is made when an `x` is instantiated. A
		// re-entry would take the `Mark` before, so the loop is written without re-entries.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, x: Instantiator<X>, engine: Engine) {
		        self.b = b
		        self.x = x
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let x: Instantiator<X>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, engine: Engine) {
		        self.a = a
		        self.engine = engine
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(c: Instantiator<C>, mark: Mark) {
		        self.c = c
		        self.mark = mark
		    }

		    @Instantiated let c: Instantiator<C>
		    @Instantiated let mark: Mark
		}

		@Instantiable
		public final class Mark: Instantiable {
		    public init() {
		        print("Mark")
		    }
		}

		@Instantiable
		public final class X: Instantiable {
		    public init(mark: Mark?) {
		        self.mark = mark
		    }

		    @Received(onlyIfAvailable: true) let mark: Mark?
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(mark: LazilyInstantiated<Mark>, a: Instantiator<A>, b: Instantiator<B>, c: Instantiator<C>) {
		        self.mark = mark
		        self.a = a
		        self.b = b
		        self.c = c
		    }

		    @Instantiated let mark: LazilyInstantiated<Mark>
		    @Instantiated let a: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		    @Instantiated let c: Instantiator<C>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		func __safeDI_mark() -> Mark {
		    if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		}
		let mark = LazilyInstantiated<Mark>(__safeDI_mark)
		func __safeDI_c(__safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let c = Instantiator<C> { __safeDI_c(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_C_MockConfiguration())) }
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    return C.__safeDI_init(c: c, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let c = Instantiator<C> { __safeDI_c(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.c)) }
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(mark: mark, c: c))
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let x = Instantiator<X> {
		        __safeDI_x(safeDIOverrides: __safeDI_entered.configuration.x)
		    }
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(x: x))
		    let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(x: x, b: b))
		    return A.__safeDI_init(b: b, x: x, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_x(safeDIOverrides: ((Mark?) -> X)?) -> X {
		    if let safeDIBuilder = safeDIOverrides { safeDIBuilder(mark.instance) } else { X(mark: mark.instance) }
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(mark: mark, c: c, a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true)) }
		return Root(mark: mark, a: a, b: b, c: c)
		""")
		let printed = try await printed(source: source, mockFiles: mockFiles, running: """
		let root = Root.__safeDI_mock(engineBuilder: .init(__safeDI_noScope: { Engine(route: "") }))
		let b = root.a.instantiate().b.instantiate()
		print("b")
		let a = b.a.instantiate()
		print("a")
		_ = a.b.instantiate().a.instantiate().x.instantiate()
		print("x")
		""")
		#expect(printed == nil || printed == """
		b
		a
		Mark
		x

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNoReentry_whenLazilyBuiltLoopTypeIsEnteredAgain() async throws {
		// `A` builds `B` lazily, so no re-entry of a `B` is bound. An `A` beneath a `B` can’t tell that the `B` is open, whose
		// value makes the `a` of each `B` of that `B`’s own `mark`, so the loop is written without re-entries.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: LazilyInstantiated<B>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let b: LazilyInstantiated<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(a: Instantiator<A>, mark: Mark) {
		        self.a = a
		        self.mark = mark
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let mark: Mark
		}

		@Instantiable
		public final class Mark: Instantiable {
		    public init() {}
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(first: Instantiator<A>, b: Instantiator<B>) {
		        self.first = first
		        self.b = b
		    }

		    @Instantiated let first: Instantiator<A>
		    @Instantiated let b: Instantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_first = __safeDI_engineBuilder.first(SafeDIMockScope_Engine.first_Values())
		func __safeDI_b(__safeDI_engineBuilder_a_make: @escaping (Mark) -> SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_a_make(mark)
		    let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a_make: __safeDI_engineBuilder_a_make, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    return B.__safeDI_init(a: a, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(__safeDI_engineBuilder_a_make: @escaping (Mark) -> SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let b = LazilyInstantiated<B> { __safeDI_b(__safeDI_engineBuilder_a_make: __safeDI_engineBuilder_a_make, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_first(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_first.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let __safeDI_engineBuilder_a_make: (Mark) -> SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> = { (mark: Mark) in __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values(mark: mark)) }
		    let b = LazilyInstantiated<B> { __safeDI_b(__safeDI_engineBuilder_a_make: __safeDI_engineBuilder_a_make, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_first.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let first = Instantiator<A> {
		    __safeDI_first(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.first))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(first: first))
		func __safeDI_b_(__safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values(mark: mark))
		    let __safeDI_engineBuilder_a_make: (Mark) -> SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine> = { (_: Mark) in __safeDI_engineBuilder_a }
		    let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a_make: __safeDI_engineBuilder_a_make, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    return B.__safeDI_init(a: a, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let b = Instantiator<B> {
		    __safeDI_b_(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.b))
		}
		return Root(first: first, b: b)
		""")
		let printed = try await printed(source: source, mockFiles: mockFiles, running: """
		var handed: Mark?
		let root = Root.__safeDI_mock(engineBuilder: .init(first: { _ in
		    .init(b: { _ in
		        .init(a: { values in
		            .init(b: { _ in .init(__safeDI_noScope: { Engine(route: "") }) }, engine: { _ in
		                handed = values.mark
		                return Engine(route: "")
		            })
		        })
		    }, engine: { _ in Engine(route: "") })
		}, b: { _ in .init(__safeDI_noScope: { Engine(route: "") }) }))
		let b = root.first.instantiate().b.instance.a.instantiate().b.instance
		_ = b.a.instantiate()
		print(handed === b.mark)
		""")
		#expect(printed == nil || printed == """
		true

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_capturesReentryInSendableFunctions_whenReentryOfSendableBuilderTakesLabel() async throws {
		// The loop’s builders are `SendableInstantiator`s, whose `@Sendable` closures capture the re-entry of `a`, which takes
		// the `mark` that `B` makes.
		let source = """
		@Instantiable
		public final class Mark: Instantiable, Sendable { public init() {} }

		@Instantiable
		public final class A: Instantiable {
		    public init(mark: Mark, b: SendableInstantiator<B>, engine: Engine) {
		        self.mark = mark
		        self.b = b
		        self.engine = engine
		    }
		    @Received public let mark: Mark
		    @Instantiated public let b: SendableInstantiator<B>
		    @Received public let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(mark: Mark, a: SendableInstantiator<A>, engine: Engine) {
		        self.mark = mark
		        self.a = a
		        self.engine = engine
		    }
		    @Instantiated public let mark: Mark
		    @Instantiated public let a: SendableInstantiator<A>
		    @Received public let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(mark: Mark, engine: Engine, a: SendableInstantiator<A>, b: SendableInstantiator<B>) {
		        self.mark = mark
		        self.engine = engine
		        self.a = a
		        self.b = b
		    }
		    @Instantiated public let mark: Mark
		    @Instantiated public let engine: Engine
		    @Instantiated public let a: SendableInstantiator<A>
		    @Instantiated public let b: SendableInstantiator<B>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		let engine: Engine = __safeDI_engineBuilder.engine(SafeDIMockScope_Engine.engine_Values(mark: mark))
		let __safeDI_a__overrides = safeDIOverrides.a
		@Sendable nonisolated func __safeDI_a(mark: Mark, __safeDI_b_reenter: SendableInstantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_a_reenter: @Sendable (Mark) -> SendableInstantiator<A> = { (mark: Mark) in SendableInstantiator<A> { __safeDI_a(mark: mark, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered) } }
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { SendableInstantiator<B> { __safeDI_b(__safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b)) } }
		    return A.__safeDI_init(mark: mark, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_b(__safeDI_a_reenter: (@Sendable (Mark) -> SendableInstantiator<A>)?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: SendableInstantiator<B> = SendableInstantiator<B> { __safeDI_b(__safeDI_a_reenter: __safeDI_a_reenter, __safeDI_entered: __safeDI_entered) }
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let a = if let __safeDI_a_reenter { __safeDI_a_reenter(mark) } else { SendableInstantiator<A> { __safeDI_a(mark: mark, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration())) } }
		    return B.__safeDI_init(mark: mark, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = SendableInstantiator<A> { __safeDI_a(mark: mark, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_a__overrides)) }
		let __safeDI_b__overrides = safeDIOverrides.b
		let b = SendableInstantiator<B> { __safeDI_b(__safeDI_a_reenter: nil, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_b__overrides)) }
		return Root(mark: mark, engine: engine, a: a, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNoReentry_whenEveryCallOfLoopIsHandedTypealiasOfClosureAfresh() async throws {
		// `A` and `B` are each reached only through a call that hands the `onTap` a wrapper forwards, so no call reads a re-entry.
		let source = """
		public typealias Handler = () -> Void

		@Instantiable
		public final class A: Instantiable {
		    public init(onTap: @escaping Handler, b: Instantiator<B>, engine: Engine) {
		        self.onTap = onTap
		        self.b = b
		        self.engine = engine
		    }
		    @Received public let onTap: Handler
		    @Instantiated public let b: Instantiator<B>
		    @Instantiated public let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(onTap: @escaping Handler, a: Instantiator<A>, engine: Engine) {
		        self.onTap = onTap
		        self.a = a
		        self.engine = engine
		    }
		    @Forwarded public let onTap: Handler
		    @Instantiated public let a: Instantiator<A>
		    @Instantiated public let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(b: Instantiator<B>, s: Instantiator<S>) {
		        self.b = b
		        self.s = s
		    }
		    @Instantiated public let b: Instantiator<B>
		    @Instantiated public let s: Instantiator<S>
		}

		@Instantiable
		public final class S: Instantiable {
		    public init(onTap: @escaping Handler, a: Instantiator<A>) {
		        self.onTap = onTap
		        self.a = a
		    }
		    @Forwarded public let onTap: Handler
		    @Instantiated public let a: Instantiator<A>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values())
		func __safeDI_b(onTap: @escaping Handler, __safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values(onTap: onTap))
		    let a = Instantiator<A> { __safeDI_a(onTap: onTap, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(onTap: onTap, a: a))
		    return B.__safeDI_init(onTap: onTap, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(onTap: @escaping Handler, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(onTap: onTap))
		    let b = Instantiator<B> { __safeDI_b(onTap: $0, __safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(onTap: onTap, b: b))
		    return A.__safeDI_init(onTap: onTap, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let b = Instantiator<B> { __safeDI_b(onTap: $0, __safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.b, nearestOfType: true)) }
		let __safeDI_engineBuilder_s = __safeDI_engineBuilder.s(SafeDIMockScope_Engine.s_Values(b: b))
		func __safeDI_s(onTap: @escaping Handler, safeDIOverrides: __safeDI_S_MockConfiguration) -> S {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_s.a(SafeDIMockScope_Engine.S_Scope.a_Values(onTap: onTap))
		    let a = Instantiator<A> { __safeDI_a(onTap: onTap, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.a, nearestOfType: true)) }
		    return S.__safeDI_init(onTap: onTap, a: a, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		let s = Instantiator<S> {
		    __safeDI_s(onTap: $0, safeDIOverrides: safeDIOverrides.s)
		}
		return Root(b: b, s: s)
		""")
	}

	@Test(arguments: ["Handler", "() -> Void"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsOutputWithoutReentries_whenReentryWouldTakeEscapingClosure(closure: String) async throws {
		// `C` forwards the `tap` that `A` receives, and `Root` enters the loop at `A` and `B`, so `A`’s re-entry would be a
		// closure that takes `tap`. The builder it returns keeps `tap`, so its parameter would have to be `@escaping`, which a
		// typealias shows only in the initializers: no function takes a re-entry, however the closure is spelled.
		let source = """
		public typealias Handler = () -> Void

		@Instantiable
		public final class A: Instantiable {
		    public init(tap: @escaping \(closure), b: Instantiator<B>, engine: Engine) {
		        self.tap = tap
		        self.b = b
		        self.engine = engine
		    }
		    @Received public let tap: \(closure)
		    @Instantiated public let b: Instantiator<B>
		    @Instantiated public let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(c: Instantiator<C>) {
		        self.c = c
		    }
		    @Instantiated public let c: Instantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(tap: @escaping \(closure), a: Instantiator<A>, engine: Engine) {
		        self.tap = tap
		        self.a = a
		        self.engine = engine
		    }
		    @Forwarded public let tap: \(closure)
		    @Instantiated public let a: Instantiator<A>
		    @Instantiated public let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(tap: @escaping \(closure), a: Instantiator<A>, b: Instantiator<B>, engine: Engine) {
		        self.tap = tap
		        self.a = a
		        self.b = b
		        self.engine = engine
		    }
		    @Forwarded public let tap: \(closure)
		    @Instantiated public let a: Instantiator<A>
		    @Instantiated public let b: Instantiator<B>
		    @Instantiated public let engine: Engine
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(tap: tap))
		func __safeDI_a(tap: @escaping \(closure), __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(tap: tap))
		    let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(tap: tap, b: b))
		    return A.__safeDI_init(tap: tap, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_engineBuilder_c = __safeDI_engineBuilder_b.c(SafeDIMockScope_Engine.B_Scope.c_Values())
		    let c = Instantiator<C> { __safeDI_c(tap: $0, __safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c, nearestOfType: true)) }
		    return B.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(tap: @escaping \(closure), __safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_c.a(SafeDIMockScope_Engine.C_Scope.a_Values(tap: tap))
		    let a = Instantiator<A> { __safeDI_a(tap: tap, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(tap: tap, a: a))
		    return C.__safeDI_init(tap: tap, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(tap: tap, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(tap: tap, a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b)) }
		let engine: Engine = __safeDI_engineBuilder.engine(SafeDIMockScope_Engine.engine_Values(tap: tap, a: a, b: b))
		return Root(tap: tap, a: a, b: b, engine: engine)
		""")
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		let root = Root.mock(tap: { print("root") }, engineBuilder: { Engine(route: "engine") })
		root.a.instantiate().tap()
		let c = root.b.instantiate().c.instantiate({ print("first") })
		c.a.instantiate().tap()
		c.a.instantiate().b.instantiate().c.instantiate({ print("second") }).a.instantiate().tap()
		""")
		#expect(routes == nil || routes == """
		root
		first
		second

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsOutputWithoutReentries_whenTwoTypesOfLoopForwardTypealiasOfClosureAnotherReceives() async throws {
		// `C` and `D` both forward the `tap` that `A` receives, so the loop declares it twice, each time with an initializer that
		// spells it `@escaping`: `A`’s re-entry can't take it, and no function takes a re-entry.
		// Both have to spell it so: a type that hands `tap` on to a builder captures it, so with an initializer that takes a plain
		// `Handler` its function would not compile. One that hands it to nothing could take a plain one, which it could not
		// store either, so no test has it.
		let source = """
		public typealias Handler = () -> Void

		@Instantiable
		public final class A: Instantiable {
		    public init(tap: @escaping Handler, b: Instantiator<B>, engine: Engine) {
		        self.tap = tap
		        self.b = b
		        self.engine = engine
		    }
		    @Received public let tap: Handler
		    @Instantiated public let b: Instantiator<B>
		    @Instantiated public let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(c: Instantiator<C>, d: Instantiator<D>) {
		        self.c = c
		        self.d = d
		    }
		    @Instantiated public let c: Instantiator<C>
		    @Instantiated public let d: Instantiator<D>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(tap: @escaping Handler, a: Instantiator<A>, engine: Engine) {
		        self.tap = tap
		        self.a = a
		        self.engine = engine
		    }
		    @Forwarded public let tap: Handler
		    @Instantiated public let a: Instantiator<A>
		    @Instantiated public let engine: Engine
		}

		@Instantiable
		public final class D: Instantiable {
		    public init(tap: @escaping Handler, a: Instantiator<A>, engine: Engine) {
		        self.tap = tap
		        self.a = a
		        self.engine = engine
		    }
		    @Forwarded public let tap: Handler
		    @Instantiated public let a: Instantiator<A>
		    @Instantiated public let engine: Engine
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(tap: @escaping Handler, a: Instantiator<A>, b: Instantiator<B>, engine: Engine) {
		        self.tap = tap
		        self.a = a
		        self.b = b
		        self.engine = engine
		    }
		    @Forwarded public let tap: Handler
		    @Instantiated public let a: Instantiator<A>
		    @Instantiated public let b: Instantiator<B>
		    @Instantiated public let engine: Engine
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(tap: tap))
		func __safeDI_a(tap: @escaping Handler, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(tap: tap))
		    let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(tap: tap, b: b))
		    return A.__safeDI_init(tap: tap, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_engineBuilder_c = __safeDI_engineBuilder_b.c(SafeDIMockScope_Engine.B_Scope.c_Values())
		    let c = Instantiator<C> { __safeDI_c(tap: $0, __safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c, nearestOfType: true)) }
		    let __safeDI_engineBuilder_d = __safeDI_engineBuilder_b.d(SafeDIMockScope_Engine.B_Scope.d_Values(c: c))
		    let d = Instantiator<D> { __safeDI_d(tap: $0, __safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.d, nearestOfType: true)) }
		    return B.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(tap: @escaping Handler, __safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_c.a(SafeDIMockScope_Engine.C_Scope.a_Values(tap: tap))
		    let a = Instantiator<A> { __safeDI_a(tap: tap, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(tap: tap, a: a))
		    return C.__safeDI_init(tap: tap, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(tap: @escaping Handler, __safeDI_engineBuilder_d: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_d.a(SafeDIMockScope_Engine.D_Scope.a_Values(tap: tap))
		    let a = Instantiator<A> { __safeDI_a(tap: tap, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_d.engine(SafeDIMockScope_Engine.D_Scope.engine_Values(tap: tap, a: a))
		    return D.__safeDI_init(tap: tap, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(tap: tap, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(tap: tap, a: a))
		let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b)) }
		let engine: Engine = __safeDI_engineBuilder.engine(SafeDIMockScope_Engine.engine_Values(tap: tap, a: a, b: b))
		return Root(tap: tap, a: a, b: b, engine: engine)
		""")
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		let root = Root.mock(tap: { print("root") }, engineBuilder: { Engine(route: "engine") })
		root.a.instantiate().tap()
		let b = root.b.instantiate()
		b.c.instantiate({ print("first") }).a.instantiate().tap()
		b.d.instantiate({ print("second") }).a.instantiate().b.instantiate().c.instantiate({ print("third") }).a.instantiate().tap()
		b.d.instantiate({ print("second") }).a.instantiate().tap()
		""")
		#expect(routes == nil || routes == """
		root
		first
		third
		second

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsOutputWithoutReentries_whenLoopMemberForwardsOptionalAnotherRequires() async throws {
		// `B` forwards the `mark: Mark?` that `A` receives as a `Mark?` that has to be there, which no re-entry is handed.
		let source = """
		public final class Mark { public init() {} }

		@Instantiable
		public final class A: Instantiable {
		    public init(mark: Mark?, b: Instantiator<B>, engine: Engine) {
		        self.mark = mark
		        self.b = b
		        self.engine = engine
		    }
		    @Received public let mark: Mark?
		    @Instantiated public let b: Instantiator<B>
		    @Instantiated public let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(mark: Mark?, a: Instantiator<A>, engine: Engine) {
		        self.mark = mark
		        self.a = a
		        self.engine = engine
		    }
		    @Forwarded public let mark: Mark?
		    @Instantiated public let a: Instantiator<A>
		    @Instantiated public let engine: Engine
		}

		@Instantiable
		public final class S: Instantiable {
		    public init(mark: Mark?, a: Instantiator<A>) {
		        self.mark = mark
		        self.a = a
		    }
		    @Forwarded public let mark: Mark?
		    @Instantiated public let a: Instantiator<A>
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(b: Instantiator<B>, s: Instantiator<S>) {
		        self.b = b
		        self.s = s
		    }
		    @Instantiated public let b: Instantiator<B>
		    @Instantiated public let s: Instantiator<S>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values())
		func __safeDI_b(mark: Mark?, __safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values(mark: mark))
		    let a = Instantiator<A> { __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(mark: mark, a: a))
		    return B.__safeDI_init(mark: mark, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(mark: Mark?, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(mark: mark))
		    let b = Instantiator<B> { __safeDI_b(mark: $0, __safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b, nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(mark: mark, b: b))
		    return A.__safeDI_init(mark: mark, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let b = Instantiator<B> { __safeDI_b(mark: $0, __safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.b, nearestOfType: true)) }
		let __safeDI_engineBuilder_s = __safeDI_engineBuilder.s(SafeDIMockScope_Engine.s_Values(b: b))
		func __safeDI_s(mark: Mark?, safeDIOverrides: __safeDI_S_MockConfiguration) -> S {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_s.a(SafeDIMockScope_Engine.S_Scope.a_Values(mark: mark))
		    let a = Instantiator<A> { __safeDI_a(mark: mark, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.a, nearestOfType: true)) }
		    return S.__safeDI_init(mark: mark, a: a, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		let s = Instantiator<S> {
		    __safeDI_s(mark: $0, safeDIOverrides: safeDIOverrides.s)
		}
		return Root(b: b, s: s)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNoReentry_whenEachWayToNeedNoValueLeavesARouteOpen() async throws {
		// A type of the loop needs no value in two ways, each of which some route holds without the other: the mock is written as
		// it was before loops had re-entries.
		let source = """
		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(c: Instantiator<C>) {
		        self.c = c
		    }

		    @Instantiated let c: Instantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(d: Instantiator<D>, engine: Engine) {
		        self.d = d
		        self.engine = engine
		    }

		    @Instantiated let d: Instantiator<D>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class D: Instantiable {
		    public init(b: Instantiator<B>, e: Instantiator<E>) {
		        self.b = b
		        self.e = e
		    }

		    @Instantiated let b: Instantiator<B>
		    @Instantiated let e: Instantiator<E>
		}

		@Instantiable
		public final class E: Instantiable {
		    public init(a: Instantiator<A>) {
		        self.a = a
		    }

		    @Instantiated let a: Instantiator<A>
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(a: Instantiator<A>, c: Instantiator<C>) {
		        self.a = a
		        self.c = c
		    }

		    @Instantiated let a: Instantiator<A>
		    @Instantiated let c: Instantiator<C>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		func __safeDI_a(__safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let __safeDI_engineBuilder_c_make: () -> SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine> = { () in __safeDI_engineBuilder_b.c(SafeDIMockScope_Engine.B_Scope.c_Values()) }
		    let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_c_make: __safeDI_engineBuilder_c_make, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b)) }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_c_make: @escaping () -> SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_engineBuilder_c = __safeDI_engineBuilder_c_make()
		    let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_engineBuilder_c_make: __safeDI_engineBuilder_c_make, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c, nearestOfType: true)) }
		    return B.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(__safeDI_engineBuilder_c: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_c_make: @escaping () -> SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let __safeDI_engineBuilder_d = __safeDI_engineBuilder_c.d(SafeDIMockScope_Engine.C_Scope.d_Values())
		    let d = Instantiator<D> { __safeDI_d(__safeDI_engineBuilder_c_make: __safeDI_engineBuilder_c_make, __safeDI_engineBuilder_d: __safeDI_engineBuilder_d, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.d)) }
		    let engine: Engine = __safeDI_engineBuilder_c.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(d: d))
		    return C.__safeDI_init(d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(__safeDI_engineBuilder_c_make: @escaping () -> SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_engineBuilder_d: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let b = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_c_make: __safeDI_engineBuilder_c_make, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_B_MockConfiguration())) }
		    let __safeDI_engineBuilder_e = __safeDI_engineBuilder_d.e(SafeDIMockScope_Engine.D_Scope.e_Values(b: b))
		    let e = Instantiator<E> { __safeDI_e(__safeDI_engineBuilder_e: __safeDI_engineBuilder_e, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.e)) }
		    return D.__safeDI_init(b: b, e: e, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(__safeDI_engineBuilder_e: SafeDIMockScope_Engine.E_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_E_MockConfiguration>) -> E {
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_e.a(SafeDIMockScope_Engine.E_Scope.a_Values())
		    let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    return E.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(__safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(a: a))
		let __safeDI_engineBuilder_c_make: () -> SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine> = { () in __safeDI_engineBuilder_c }
		let c = Instantiator<C> { __safeDI_c(__safeDI_engineBuilder_c: __safeDI_engineBuilder_c, __safeDI_engineBuilder_c_make: __safeDI_engineBuilder_c_make, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.c, nearestOfType: true)) }
		return Root(a: a, c: c)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesMock_whenLabelSpellsNameOfLoopFunctionsValue() async {
		// `T0` is built as `c` and as `e`, so its function would take its value under a name that the function building
		// `c_Instantiator__T0_builder` has.
		let messages = await errorMessagesOfGenerate(of: """
		@Instantiable
		public final class T0: Instantiable {
		    public init(c: Instantiator<T1>, engine: Engine, c_Instantiator__T0_builder: Instantiator<Z>) { self.c_Instantiator__T0_builder = c_Instantiator__T0_builder; self.c = c; self.engine = engine; }
		    @Instantiated let c: Instantiator<T1>
		    @Instantiated let c_Instantiator__T0_builder: Instantiator<Z>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class T1: Instantiable {
		    public init(c: Instantiator<T0>) { self.c = c; }
		    @Instantiated let c: Instantiator<T0>
		}

		@Instantiable(generateMock: .public)
		public final class R: Instantiable {
		    public init(c: Instantiator<T0>, e: Instantiator<T0>) { self.c = c; self.e = e; }
		    @Instantiated let c: Instantiator<T0>
		    @Instantiated let e: Instantiator<T0>
		}

		@Instantiable
		public final class Z: Instantiable {
		    public init(engine: Engine) { self.engine = engine; }
		    @Instantiated let engine: Engine
		}
		""")
		#expect(messages == ["SafeDI cannot yet generate code for `R`: mock built after records refused (notLaidOut). Please file an issue with this graph."])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesMock_whenLoopFunctionTakesValuesOfTwoTypesUnderNamesOfItsOwn() async {
		// The function that builds `T1` would take values of two types, each under a name made of what it builds.
		let messages = await errorMessagesOfGenerate(of: """
		public final class Other: Sendable { public init() {} }

		@Instantiable
		public final class T0: Instantiable {
		    public init(c: Instantiator<T0>, d: Instantiator<T2>, engine: Engine) {
		        self.c = c
		        self.d = d
		        self.engine = engine
		    }

		    @Instantiated let c: Instantiator<T0>
		    @Instantiated let d: Instantiator<T2>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class T1: Instantiable {
		    public init(d: Instantiator<T0>, c: Instantiator<T1>, engine: Engine) {
		        self.d = d
		        self.c = c
		        self.engine = engine
		    }

		    @Instantiated let d: Instantiator<T0>
		    @Instantiated let c: Instantiator<T1>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class T2: Instantiable {
		    public init(c: Instantiator<T3>, d: Instantiator<T3>, engine: Engine) {
		        self.c = c
		        self.d = d
		        self.engine = engine
		    }

		    @Instantiated let c: Instantiator<T3>
		    @Instantiated let d: Instantiator<T3>
		    @Instantiated let engine: Engine
		}

		@Instantiable
		public final class T3: Instantiable {
		    public init(engine: Engine, d: Instantiator<T2>, other: Other, c: Instantiator<T1>) {
		        self.engine = engine
		        self.d = d
		        self.other = other
		        self.c = c
		    }

		    @Instantiated let engine: Engine
		    @Instantiated let d: Instantiator<T2>
		    @Instantiated let other: Other
		    @Instantiated let c: Instantiator<T1>
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(d: Instantiator<T1>, c: Instantiator<T2>) {
		        self.d = d
		        self.c = c
		    }

		    @Instantiated let d: Instantiator<T1>
		    @Instantiated let c: Instantiator<T2>
		}
		""")
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."])
	}

	// MARK: Private

	private static let engine = """
	public final class Engine: Sendable {
	    public init(route: String) {
	        self.route = route
	    }

	    public let route: String
	}
	"""

	private var filesToDelete: [URL]

	/// The mock files generated for `source` and the `Engine` no mock can build.
	private mutating func mockFiles(of source: String) async throws -> [String: String] {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: ["Engine.swift": Self.engine, "Types.swift": source],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		return try #require(output.generatedFiles)
	}

	/// What `main` prints, compiled with the mocks, or `nil` where compiled checks are off.
	private mutating func printed(source: String, mockFiles: [String: String], running main: String) async throws -> String? {
		try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: ["Engine.swift": Self.engine, "Types.swift": source], generatedFiles: mockFiles),
			running: main,
			filesToDelete: &filesToDelete,
		)
	}

	/// A ring of `count` types that each build the next, and an `Engine` no mock can build, which a public mock enters at
	/// its first `entryCount`.
	private static func ring(of count: Int, enteredAt entryCount: Int = 2, typePrefix: String = "") -> String {
		(0..<count).map { index in
			let next = (index + 1) % count
			return seamFixtureType(named: "\(typePrefix)T\(index)", declarations: ["@Instantiated public let t\(next): Instantiator<\(typePrefix)T\(next)>", "@Instantiated public let engine: Engine"])
		}.joined(separator: "\n\n") + "\n\n" + seamFixtureType(named: "\(typePrefix)Root", declarations: (0..<entryCount).map { "@Instantiated public let t\($0): Instantiator<\(typePrefix)T\($0)>" })
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
	}

	/// A ring of `count` types, a multiple of three, entered at its first two: of each three, the last forwards `closureCount`
	/// closures, named by a typealias, that the next type receives, and the middle one builds no `Engine`, so that the plan
	/// has re-entries to hand down and asks which labels they take.
	private static func ringForwardingClosures(of count: Int, closureCount: Int) -> String {
		"public typealias Handler = () -> Void\n\n" + ((0..<count).map { index in
			let next = (index + 1) % count
			let builder = "@Instantiated public let t\(next): Instantiator<T\(next)>"
			guard index % 3 != 1 else { return seamFixtureType(named: "T\(index)", declarations: [builder]) }
			let source = index % 3 == 2 ? "@Forwarded" : "@Received"
			return seamFixtureType(named: "T\(index)", declarations: (0..<closureCount).map { "\(source) public let tap\($0): Handler" } + [builder, "@Instantiated public let engine: Engine"])
		}
			+ [seamFixtureType(named: "Root", declarations: (0..<closureCount).map { "@Forwarded public let tap\($0): Handler" } + ["@Instantiated public let t0: Instantiator<T0>", "@Instantiated public let t1: Instantiator<T1>", "@Instantiated public let engine: Engine"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")])
			.joined(separator: "\n\n")
			.replacingOccurrences(of: ": Handler,", with: ": @escaping Handler,")
	}

	/// A ring of `count` types entered at its first two, each of which declares the `mark` that the one it builds reads where
	/// it is there.
	private static func ringDeclaringMarks(of count: Int) -> String {
		([seamFixtureType(named: "Mark", declarations: [])] + (0..<count).map { index in
			let next = (index + 1) % count
			return seamFixtureType(named: "T\(index)", declarations: ["@Instantiated public let t\(next): Instantiator<T\(next)>", "@Instantiated public let engine: Engine", index.isMultiple(of: 2) ? "@Instantiated public let mark: Mark" : "@Received(onlyIfAvailable: true) public let mark: Mark?"])
		}
			+ [seamFixtureType(named: "Root", declarations: ["@Instantiated public let t0: Instantiator<T0>", "@Instantiated public let t1: Instantiator<T1>"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")])
			.joined(separator: "\n\n")
	}

	/// A type that builds `count` others, each of which builds it and an `Engine`, with a public mock that enters all.
	private static func hub(of count: Int) -> String {
		([seamFixtureType(named: "Hub", declarations: (0..<count).map { "@Instantiated public let t\($0): Instantiator<T\($0)>" })]
			+ (0..<count).map { seamFixtureType(named: "T\($0)", declarations: ["@Instantiated public let hub: Instantiator<Hub>", "@Instantiated public let engine: Engine"]) }
			+ [seamFixtureType(named: "Root", declarations: ["@Instantiated public let hub: Instantiator<Hub>"] + (0..<count).map { "@Instantiated public let t\($0): Instantiator<T\($0)>" })
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")])
			.joined(separator: "\n\n")
	}

	/// `count` links of one loop, entered at each link's `A` and `C`: `A` builds `B`, `B` builds `C`, `C` builds `D`, `D`
	/// builds `B` again and `E`, and `E` builds the next link's `A`. Only `A` and `C` build an `Engine`, so many functions read
	/// the ways back to a type.
	private static func linkedLoops(of count: Int) -> String {
		func builder(_ name: String, _ index: Int) -> String {
			"@Instantiated public let \(name.lowercased())\(index): Instantiator<\(name)\(index)>"
		}
		let engine = "@Instantiated public let engine: Engine"
		return ((0..<count).flatMap { index in
			[
				seamFixtureType(named: "A\(index)", declarations: [builder("B", index), engine]),
				seamFixtureType(named: "B\(index)", declarations: [builder("C", index)]),
				seamFixtureType(named: "C\(index)", declarations: [builder("D", index), engine]),
				seamFixtureType(named: "D\(index)", declarations: [builder("B", index), builder("E", index)]),
				seamFixtureType(named: "E\(index)", declarations: [builder("A", (index + 1) % count)]),
			]
		} + [seamFixtureType(named: "Root", declarations: (0..<count).flatMap { [builder("A", $0), builder("C", $0)] })
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")])
			.joined(separator: "\n\n")
	}

	/// `count` more mocks that enter a ring at the two types its `Root` does.
	private static func rootsEnteringRing(count: Int) -> [String] {
		(1...count).map { index in
			seamFixtureType(named: "Root\(index)", declarations: ["@Instantiated public let t0: Instantiator<T0>", "@Instantiated public let t1: Instantiator<T1>"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
		}
	}

	/// The steps `generate` counts under `step` over `sources`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func steps(of step: GenerationWork.Step, generating sources: [String]) async throws -> Int {
		let workTotals = GenerationWorkTotals()
		var files = ["Engine.swift": Self.engine]
		for (index, source) in sources.enumerated() {
			files["Types\(index).swift"] = source
		}
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: true)
		}
		return workTotals.recorded.filter { $0.step == step }.map(\.elementCount).reduce(0, +)
	}

	/// What `generate` reports over `source` and the `Engine` no mock can build, where it throws.
	private mutating func errorMessagesOfGenerate(of source: String) async -> [String] {
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Engine.swift": Self.engine, "Types.swift": source], buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
			return []
		} catch {
			return "\(error)".split(separator: "\n").map { $0.components(separatedBy: ": error: ").last ?? String($0) }
		}
	}

	/// How many times the loop's functions name a re-entry or a condition of one.
	private mutating func namesInBody(generating source: String) async throws -> Int {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Engine.swift": Self.engine, "Types.swift": source], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		let generatedFiles = try #require(output.generatedFiles)
		return try #require(Self.bodyOfLoops(of: "Root", in: generatedFiles)).components(separatedBy: "_reenter").count - 1
	}

	/// The statements of the function that builds `root`'s mock, after the declarations every mock with a loop starts with.
	private static func bodyOfLoops(of root: String, in mockFiles: [String: String]) -> String? {
		guard let mock = mockFiles.values.first(where: { $0.contains("\nextension \(root) {\n    nonisolated public enum ") }) else { return nil }
		let lines = mock.components(separatedBy: "\n")
		guard let first = lines.firstIndex(where: { $0.hasPrefix("        let __safeDI_entered = ") }),
		      let last = lines[first...].firstIndex(of: "    }")
		else { return nil }
		return lines[first..<last].map { $0.hasPrefix("        ") ? String($0.dropFirst(8)) : $0 }.joined(separator: "\n")
	}
}
