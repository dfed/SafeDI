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
	mutating func mock_handsReentryLabelDeclaredBetween_whenAParentBeneathDeclaresLabelItReceivedOptional() async throws {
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

		    @Received let mark: Mark?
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
		func __safeDI_a(name: String, __safeDI_engineBuilder_a: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_b_reenter: Instantiator<B>?, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let b = if let __safeDI_b_reenter { __safeDI_b_reenter } else { Instantiator<B> { [__safeDI_engineBuilder_b = __safeDI_engineBuilder_a.b(SafeDIMockScope_Engine.A_Scope.b_Values(name: name))] in __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true)) } }
		    let engine: Engine = __safeDI_engineBuilder_a.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(name: name, b: b))
		    return A.__safeDI_init(name: name, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(__safeDI_engineBuilder_b: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_b_reenter: Instantiator<B> = Instantiator<B> { __safeDI_b(__safeDI_engineBuilder_b: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered) }
		    let __safeDI_engineBuilder_a = __safeDI_engineBuilder_b.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> { __safeDI_a(name: $0, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: __safeDI_b_reenter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true)) }
		    let engine: Engine = __safeDI_engineBuilder_b.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> { __safeDI_a(name: $0, __safeDI_engineBuilder_a: __safeDI_engineBuilder_a, __safeDI_b_reenter: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a, nearestOfType: true)) }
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
		#expect(bodies.first?.contains("__safeDI_next_reenter_Instantiator__T0") == true)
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

	@Test(arguments: [10, 20, 40])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsLoopReentriesByCallsTimesKinds_whenRingGrows(count: Int) async throws {
		// A ring of n types entered at two has n + 2 calls and n kinds. The folds go once along each call for each kind: their
		// steps stay under a fixed multiple of calls times kinds.
		let steps = try await steps(of: .foldingLoopReentries, generating: [Self.ring(of: count)])
		#expect(steps > 0)
		#expect(steps <= 8 * (count + 2) * count, "\(steps)")
	}

	@Test(arguments: [10, 20, 40])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsLoopReentriesByCallsTimesKinds_whenHubGrows(count: Int) async throws {
		// A hub that builds n types, each of which builds it: 2n calls and n + 1 kinds.
		let steps = try await steps(of: .foldingLoopReentries, generating: [Self.hub(of: count)])
		#expect(steps > 0)
		#expect(steps <= 30 * 2 * count * (count + 1), "\(steps)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsEachLoopOnce_whenMocksEnterItAtTheSameTypes() async throws {
		// Each `Root` enters the ring at the same two types, so the module folds the ring once.
		let single = try await steps(of: .foldingLoopReentries, generating: [Self.ring(of: 6)])
		let several = try await steps(of: .foldingLoopReentries, generating: [Self.ring(of: 6)] + (1...4).map { index in
			seamFixtureType(named: "Root\(index)", declarations: ["@Instantiated public let t0: Instantiator<T0>", "@Instantiated public let t1: Instantiator<T1>"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
		})
		#expect(several == single)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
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
	mutating func mock_namesConditionsLinearlyInArguments_whenHubGrows() async throws {
		// The calls of a hub’s body pass `nil` for a re-entry others make unneeded, by conditions each named from the one it
		// extends: the mock’s lines grow with the hub’s calls times its kinds.
		let small = try await namesInBody(generating: Self.hub(of: 10))
		let large = try await namesInBody(generating: Self.hub(of: 20))
		#expect(large <= 4 * small + small / 2, "\(small) \(large)")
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
	/// its first two.
	private static func ring(of count: Int, typePrefix: String = "") -> String {
		(0..<count).map { index in
			let next = (index + 1) % count
			return seamFixtureType(named: "\(typePrefix)T\(index)", declarations: ["@Instantiated public let t\(next): Instantiator<\(typePrefix)T\(next)>", "@Instantiated public let engine: Engine"])
		}.joined(separator: "\n\n") + "\n\n" + seamFixtureType(named: "\(typePrefix)Root", declarations: ["@Instantiated public let t0: Instantiator<\(typePrefix)T0>", "@Instantiated public let t1: Instantiator<\(typePrefix)T1>"])
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
	}

	/// A type that builds `count` others, each of which builds it and an `Engine`, with a public mock that enters all.
	private static func hub(of count: Int) -> String {
		([seamFixtureType(named: "Hub", declarations: (0..<count).map { "@Instantiated public let t\($0): Instantiator<T\($0)>" })]
			+ (0..<count).map { seamFixtureType(named: "T\($0)", declarations: ["@Instantiated public let hub: Instantiator<Hub>", "@Instantiated public let engine: Engine"]) }
			+ [seamFixtureType(named: "Root", declarations: ["@Instantiated public let hub: Instantiator<Hub>"] + (0..<count).map { "@Instantiated public let t\($0): Instantiator<T\($0)>" })
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")])
			.joined(separator: "\n\n")
	}

	/// The steps `generate` counts under `step` over `sources`.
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
