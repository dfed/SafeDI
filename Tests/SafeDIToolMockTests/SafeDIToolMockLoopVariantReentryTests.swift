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
/// the builder a type's value is built with is the one of the place the type is built at. Each type of the loop is built
/// by one function, which takes the builder of the place it is called from.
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
		// function calls it: `Root`’s body hands it one builder, `b`’s function another.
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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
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
		a.b.a
		a.b.a.b
		b
		b.a
		b.a.b
		b.a.b.a

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_closesNestedCallOntoOwnFunction_whenLoopTypeBuildsItself() async throws {
		// `A` builds itself, so its function calls itself with the builder of the place it calls from.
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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let a = Instantiator<A> {
		        __safeDI_a(up: up, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(a: a))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(a: a, b: b))
		    return A.__safeDI_init(a: a, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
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
		a.b.a
		b.a
		b.a.b
		b.a.b.a

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFunctionLabelDeclaredBetween_whenAParentBeneathDeclaresLabelItReceivedRequired() async throws {
		// `B` declares a `mark` of its own, which `A` reads: the `a` of a `B` is built with `B`’s `mark`.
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
		func __safeDI_a(mark: Mark, up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(mark: mark))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(mark: mark, b: b))
		    return A.__safeDI_init(mark: mark, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values(mark: mark))
		    let a = Instantiator<A> {
		        __safeDI_a(mark: mark, up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(mark: mark, a: a))
		    return B.__safeDI_init(mark: mark, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(mark: mark))
		let a = Instantiator<A> {
		    __safeDI_a(mark: mark, up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(mark: mark, a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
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
		a.b.a
		a.b.a.b
		b.a
		b.a.b
		b.a.b.a

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFunctionLabelDeclaredBetween_whenAParentBeneathDeclaresLabelItReceivedOnlyIfAvailable() async throws {
		// `B` declares a `mark` of its own, which `A` reads: the `a` of a `B` is built with `B`’s `mark`.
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
		func __safeDI_a(mark: Mark?, up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(mark: mark))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(mark: mark, b: b))
		    return A.__safeDI_init(mark: mark, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values(mark: mark))
		    let a = Instantiator<A> {
		        __safeDI_a(mark: mark, up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(mark: mark, a: a))
		    return B.__safeDI_init(mark: mark, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(mark: mark))
		let a = Instantiator<A> {
		    __safeDI_a(mark: mark, up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(mark: mark, a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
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
		a.b.a
		a.b.a.b
		b.a
		b.a.b
		b.a.b.a

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_closesNestedCall_whenLoopIsOfErasedInstantiators() async throws {
		// The loop’s builders are `ErasedInstantiator`s.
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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = ErasedInstantiator<(), AnyB> {
		        AnyB(__safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b)))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = ErasedInstantiator<(), AnyA> {
		        AnyA(__safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration())))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = ErasedInstantiator<(), AnyA> {
		    AnyA(__safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a)))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = ErasedInstantiator<(), AnyB> {
		    AnyB(__safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b)))
		}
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
		a.b.a
		b.a.b

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachTypeByFunctionOfItsOwn_whenEveryLoopTypeUsesOneLabel() async throws {
		// Every type of the ring builds the next under the label `next`, so the functions’ names are told apart by number and each
		// takes the builder of its own type.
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
		func __safeDI_next(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_next = up.next(SafeDIMockScope_Engine.A_Scope.next_Values())
		    let next = Instantiator<B> {
		        __safeDI_next_(up: up_next, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.next, nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(next: next))
		    return A.__safeDI_init(next: next, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_next_(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_next = up.next(SafeDIMockScope_Engine.B_Scope.next_Values())
		    let next = Instantiator<C> {
		        __safeDI_next_3(up: up_next, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.next))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(next: next))
		    return B.__safeDI_init(next: next, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_next_3(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let up_next = up.next(SafeDIMockScope_Engine.C_Scope.next_Values())
		    let next = Instantiator<A> {
		        __safeDI_next(up: up_next, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(next: next))
		    return C.__safeDI_init(next: next, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_next = __safeDI_engineBuilder.next(SafeDIMockScope_Engine.next_Values())
		let next = Instantiator<A> {
		    __safeDI_next(up: __safeDI_engineBuilder_next, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.next))
		}
		let __safeDI_engineBuilder_start = __safeDI_engineBuilder.start(SafeDIMockScope_Engine.start_Values(next: next))
		let start = Instantiator<B> {
		    __safeDI_next_(up: __safeDI_engineBuilder_start, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.start))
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
		next.next.next.next
		start.next.next.next

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachTypeByFunctionOfItsOwn_whenEveryLoopTypeUsesOneLabelAndDeclarationsAreReversed() async throws {
		// The same ring with its types declared in the other order, and `Root`’s properties too.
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
		func __safeDI_start(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values())
		    let up_next = up.next(SafeDIMockScope_Engine.B_Scope.next_Values(engine: engine))
		    let next = Instantiator<C> {
		        __safeDI_next(up: up_next, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.next))
		    }
		    return B.__safeDI_init(engine: engine, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_next(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values())
		    let up_next = up.next(SafeDIMockScope_Engine.C_Scope.next_Values(engine: engine))
		    let next = Instantiator<A> {
		        __safeDI_next_(up: up_next, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    return C.__safeDI_init(engine: engine, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_next_(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values())
		    let up_next = up.next(SafeDIMockScope_Engine.A_Scope.next_Values(engine: engine))
		    let next = Instantiator<B> {
		        __safeDI_start(up: up_next, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.next, nearestOfType: true))
		    }
		    return A.__safeDI_init(engine: engine, next: next, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_start = __safeDI_engineBuilder.start(SafeDIMockScope_Engine.start_Values())
		let start = Instantiator<B> {
		    __safeDI_start(up: __safeDI_engineBuilder_start, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.start))
		}
		let __safeDI_engineBuilder_next = __safeDI_engineBuilder.next(SafeDIMockScope_Engine.next_Values(start: start))
		let next = Instantiator<A> {
		    __safeDI_next_(up: __safeDI_engineBuilder_next, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.next))
		}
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
		next.next.next.next
		start.next.next.next

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesOneFunctionPerType_whenTwoTypesBuildEachOtherUnderTwoLabels() async throws {
		// `A` builds two `B`s and `B` builds two `A`s, so four calls close the loop, each with the builder of its place.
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
		func __safeDI_e(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_c = up.c(SafeDIMockScope_Engine.A_Scope.c_Values())
		    let c = Instantiator<B> {
		        __safeDI_c(up: up_c, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true))
		    }
		    let up_d = up.d(SafeDIMockScope_Engine.A_Scope.d_Values(c: c))
		    let d = Instantiator<B> {
		        __safeDI_c(up: up_d, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.d, nearestOfType: true))
		    }
		    return A.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_c = up.c(SafeDIMockScope_Engine.B_Scope.c_Values())
		    let c = Instantiator<A> {
		        __safeDI_e(up: up_c, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    }
		    let up_d = up.d(SafeDIMockScope_Engine.B_Scope.d_Values(c: c))
		    let d = Instantiator<A> {
		        __safeDI_e(up: up_d, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c, d: d))
		    return B.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let e = Instantiator<A> {
		    __safeDI_e(up: __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values()), __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.e))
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
		e.c.c.d.d.c
		e.d.c.c.c.d

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesOneFunctionPerType_whenLoopTypesAreAlsoBuiltByValue() async throws {
		// `R` holds an `A` by value and `A` a `B`, and all three are built again through instantiators beneath them.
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
		func __safeDI_r(up: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_R_MockConfiguration>) -> R {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.engine_Values())
		    let up_r = up.r(SafeDIMockScope_Engine.r_Values(engine: engine))
		    let r = Instantiator<R> {
		        __safeDI_r(up: up_r, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_R_MockConfiguration()))
		    }
		    let a: A = __safeDI_a(up: up.a(SafeDIMockScope_Engine.a_Values(engine: engine, r: r)), __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    let up_b = up.b(SafeDIMockScope_Engine.b_Values(engine: engine, r: r, a: a))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.b, nearestOfType: true))
		    }
		    return R.__safeDI_init(engine: engine, r: r, a: a, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_r = up.r(SafeDIMockScope_Engine.A_Scope.r_Values())
		    let r = Instantiator<R> {
		        __safeDI_r(up: up_r, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.r))
		    }
		    let up_a = up.a(SafeDIMockScope_Engine.A_Scope.a_Values(r: r))
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    }
		    let b: B = __safeDI_b(up: up.b(SafeDIMockScope_Engine.A_Scope.b_Values(r: r, a: a)), __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.b, nearestOfType: true))
		    return A.__safeDI_init(r: r, a: a, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values())
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values(engine: engine))
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    }
		    return B.__safeDI_init(engine: engine, a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_r = __safeDI_engineBuilder.r(SafeDIMockScope_Engine.r_Values(engine: engine))
		let r = Instantiator<R> {
		    __safeDI_r(up: __safeDI_engineBuilder_r, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.r))
		}
		let a: A = __safeDI_a(up: __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(engine: engine, r: r)), __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.a, nearestOfType: true))
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(engine: engine, r: r, a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.b, nearestOfType: true))
		}
		return R(engine: engine, r: r, a: a, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_spellsFunctionAndValueNames_whenLabelIsKeyword() async throws {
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
		func __safeDI_default(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_in = up.`in`(SafeDIMockScope_Engine.A_Scope.in_Values())
		    let `in` = Instantiator<B> {
		        __safeDI_in(up: up_in, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.`in`))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(in: `in`))
		    return A.__safeDI_init(in: `in`, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_in(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_default = up.`default`(SafeDIMockScope_Engine.B_Scope.default_Values())
		    let `default` = Instantiator<A> {
		        __safeDI_default(up: up_default, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(default: `default`))
		    return B.__safeDI_init(default: `default`, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_default = __safeDI_engineBuilder.`default`(SafeDIMockScope_Engine.default_Values())
		let `default` = Instantiator<A> {
		    __safeDI_default(up: __safeDI_engineBuilder_default, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.`default`))
		}
		let __safeDI_engineBuilder_in = __safeDI_engineBuilder.`in`(SafeDIMockScope_Engine.in_Values(default: `default`))
		let `in` = Instantiator<B> {
		    __safeDI_in(up: __safeDI_engineBuilder_in, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.`in`))
		}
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
		default.in.default

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsOneFunction_whenTypeIsBuiltByValueAndThroughInstantiator() async throws {
		// `B` builds `a` by value and `C` through an `Instantiator`, so `A`’s function is called for a constant and inside a closure.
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
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let a: A = __safeDI_a(up: up.a(SafeDIMockScope_Engine.B_Scope.a_Values()), __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b))
		    }
		    let up_c = up.c(SafeDIMockScope_Engine.A_Scope.c_Values(b: b))
		    let c = Instantiator<C> {
		        __safeDI_c(up: up_c, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, c: c))
		    return A.__safeDI_init(b: b, c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let up_a = up.a(SafeDIMockScope_Engine.C_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(a: a))
		    return C.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values())
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.b))
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(b: b))
		let c = Instantiator<C> {
		    __safeDI_c(up: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.c))
		}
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
		b.a.c.a.b
		c.a.b.a.c
		c.a.c.a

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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_mock(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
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
		a.b.a
		b.a.b

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFunctionForwardedValue_whenLoopMemberForwards() async throws {
		// `A` forwards `name`, which each call gives another value: its function takes it beside the builder of its place.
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
		func __safeDI_a(name: String, up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(name: name))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(name: name, b: b))
		    return A.__safeDI_init(name: name, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(name: $0, up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(name: $0, up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
		return Root(a: a, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsLoopLazyWrapper_whenMockBindsLazyValueLoopReads() async throws {
		// The loop reads a `mark` that a mock binds as a `LazilyInstantiated`, which each function is handed as the wrapper.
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
		func __safeDI_mark(safeDIBuilder: (() -> Mark)?) -> Mark {
		    if let safeDIBuilder { safeDIBuilder() } else { Mark() }
		}
		let mark = LazilyInstantiated<Mark> {
		    __safeDI_mark(safeDIBuilder: safeDIOverrides.mark)
		}
		func __safeDI_tBuilder(mark: @escaping () -> LazilyInstantiated<Mark>, up: SafeDIMockScope_Engine.T_Scope.__safeDI_Builder<Engine>, up_above: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T_MockConfiguration>) -> T {
		    let next = Instantiator<C> {
		        __safeDI_next(up: up_above, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_C_MockConfiguration(), nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.T_Scope.engine_Values(mark: mark().instance, next: next))
		    return T.__safeDI_init(mark: mark().instance, next: next, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_next(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let up_tBuilder = up.tBuilder(SafeDIMockScope_Engine.C_Scope.tBuilder_Values(mark: mark))
		    let tBuilder = Instantiator<T> {
		        __safeDI_tBuilder(mark: { LazilyInstantiated<Mark> { mark } }, up: up_tBuilder, up_above: up, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.tBuilder))
		    }
		    return C.__safeDI_init(mark: mark, tBuilder: tBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_tBuilder = __safeDI_engineBuilder.tBuilder(SafeDIMockScope_Engine.tBuilder_Values(mark: mark))
		let __safeDI_engineBuilder_tBuilder2 = SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>(tBuilder: { [level = __safeDI_engineBuilder.tBuilder(SafeDIMockScope_Engine.tBuilder_Values(mark: mark))] _ in level })
		let tBuilder = Instantiator<T> {
		    __safeDI_tBuilder(mark: { mark }, up: __safeDI_engineBuilder_tBuilder, up_above: __safeDI_engineBuilder_tBuilder2, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.tBuilder))
		}
		let __safeDI_engineBuilder_cBuilder = __safeDI_engineBuilder.cBuilder(SafeDIMockScope_Engine.cBuilder_Values(mark: mark, tBuilder: tBuilder))
		let cBuilder = Instantiator<C> {
		    __safeDI_next(up: __safeDI_engineBuilder_cBuilder, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.cBuilder))
		}
		return Two(tBuilder: tBuilder, cBuilder: cBuilder, mark: mark)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsEachRoutesBuilder_whenTypeIsReachedByValueAndThroughInstantiator() async throws {
		// `C` holds a `B` by value and `A` builds one through an `Instantiator`; both build an `A` again.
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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values())
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(engine: engine))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, up_above: up, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true))
		    }
		    return A.__safeDI_init(engine: engine, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, up_above: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_above, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let up_c = up.c(SafeDIMockScope_Engine.B_Scope.c_Values(a: a))
		    let c = Instantiator<C> {
		        __safeDI_c(up: up_c, up_above: up_above, up_above2: up, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c))
		    }
		    return B.__safeDI_init(c: c, a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, up_above: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, up_above2: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_above, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let b: B = __safeDI_b(up: up_above2, up_above: up_above, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_B_MockConfiguration(), nearestOfType: true))
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(a: a, b: b))
		    return C.__safeDI_init(engine: engine, a: a, b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values()), __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		return Two(a: a)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsOneFunction_whenTypeIsSpelledWithAndWithoutAny() async throws {
		// `B` spells the type of its `a` `any Service` and `C` spells it `Service`: one function builds both.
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
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let a: any Service = __safeDI_a(up: up.a(SafeDIMockScope_Engine.B_Scope.a_Values()), __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration()))
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b))
		    }
		    let up_c = up.c(SafeDIMockScope_Engine.A_Scope.c_Values(b: b))
		    let c = Instantiator<C> {
		        __safeDI_c(up: up_c, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, c: c))
		    return A.__safeDI_init(b: b, c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let a: Service = __safeDI_a(up: up.a(SafeDIMockScope_Engine.C_Scope.a_Values()), __safeDI_entered: __safeDI_entered.entering(2, __safeDI_A_MockConfiguration()))
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(a: a))
		    return C.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values())
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.b))
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(b: b))
		let c = Instantiator<C> {
		    __safeDI_c(up: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.c))
		}
		return Root(b: b, c: c)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesPlainAndSendableFunctions_whenOneLabelHoldsBoth() async throws {
		// `d` is a plain and a `Sendable` builder of `T0`, built by a plain function and by a `@Sendable` one.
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
		let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		@Sendable nonisolated func __safeDI_d_(__safeDI_entered: __safeDI_SendableEntered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let __safeDI_c__overrides = __safeDI_entered.configuration.c
		    let c = SendableInstantiator<T2> {
		        __safeDI_c(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_c__overrides, nearestOfType: true))
		    }
		    let d = Instantiator<T0> {
		        __safeDI_d_(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_T0_MockConfiguration(), nearestOfType: true))
		    }
		    return T0.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_c(__safeDI_entered: __safeDI_SendableEntered<__safeDI_T2_MockConfiguration>) -> T2 {
		    let d = SendableInstantiator<T0> {
		        __safeDI_d_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_T0_MockConfiguration(), nearestOfType: true))
		    }
		    return T2.__safeDI_init(d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(__safeDI_entered: __safeDI_SendableEntered<__safeDI_T2_MockConfiguration>) -> T2 {
		    let d = SendableInstantiator<T0> {
		        __safeDI_d_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_T0_MockConfiguration(), nearestOfType: true))
		    }
		    return T2.__safeDI_init(d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let d = Instantiator<T2> {
		    __safeDI_d(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(safeDIOverrides.d))
		}
		func __safeDI_c_(up: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, safeDIOverrides: __safeDI_T1_MockConfiguration) -> T1 {
		    let __safeDI_c__overrides = safeDIOverrides.c
		    let c = SendableInstantiator<T2> {
		        __safeDI_c(__safeDI_entered: __safeDI_enteredSendable.entering(1, __safeDI_c__overrides, nearestOfType: true))
		    }
		    let d = Instantiator<T0> {
		        __safeDI_d_3(__safeDI_entered: __safeDI_enteredSendable.entering(2, safeDIOverrides.d, nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.T1_Scope.engine_Values(c: c, d: d))
		    return T1.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		func __safeDI_d_3(__safeDI_entered: __safeDI_SendableEntered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let __safeDI_c__overrides = __safeDI_entered.configuration.c
		    let c = SendableInstantiator<T2> {
		        __safeDI_c(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_c__overrides, nearestOfType: true))
		    }
		    let d = Instantiator<T0> {
		        __safeDI_d_3(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_T0_MockConfiguration(), nearestOfType: true))
		    }
		    return T0.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(d: d))
		let c = Instantiator<T1> {
		    __safeDI_c_(up: __safeDI_engineBuilder_c, safeDIOverrides: safeDIOverrides.c)
		}
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(d: d, c: c))
		let e = Instantiator<T1> {
		    __safeDI_c_(up: __safeDI_engineBuilder_e, safeDIOverrides: safeDIOverrides.e)
		}
		return R(c: c, d: d, e: e)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsEachRoutesBuilder_whenRingIsEnteredAtEveryType() async throws {
		// A ring of five, entered at each of its types: each function is called from `Root`’s body and from the one before it.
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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_c = up.c(SafeDIMockScope_Engine.B_Scope.c_Values())
		    let c = Instantiator<C> {
		        __safeDI_c(up: up_c, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c))
		    return B.__safeDI_init(c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let up_d = up.d(SafeDIMockScope_Engine.C_Scope.d_Values())
		    let d = Instantiator<D> {
		        __safeDI_d(up: up_d, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.d))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(d: d))
		    return C.__safeDI_init(d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(up: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let up_e = up.e(SafeDIMockScope_Engine.D_Scope.e_Values())
		    let e = Instantiator<E> {
		        __safeDI_e(up: up_e, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.e))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.D_Scope.engine_Values(e: e))
		    return D.__safeDI_init(e: e, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(up: SafeDIMockScope_Engine.E_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_E_MockConfiguration>) -> E {
		    let up_a = up.a(SafeDIMockScope_Engine.E_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.E_Scope.engine_Values(a: a))
		    return E.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(a: a, b: b))
		let c = Instantiator<C> {
		    __safeDI_c(up: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.c))
		}
		let __safeDI_engineBuilder_d = __safeDI_engineBuilder.d(SafeDIMockScope_Engine.d_Values(a: a, b: b, c: c))
		let d = Instantiator<D> {
		    __safeDI_d(up: __safeDI_engineBuilder_d, __safeDI_entered: __safeDI_entered.entering(3, safeDIOverrides.d))
		}
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(a: a, b: b, c: c, d: d))
		let e = Instantiator<E> {
		    __safeDI_e(up: __safeDI_engineBuilder_e, __safeDI_entered: __safeDI_entered.entering(4, safeDIOverrides.e))
		}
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
		c.d.e.a.b.c

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsEachRoutesBuilder_whenPlainBuilderStandsBesideSendableLoop() async throws {
		// `B` and `C` build each other through `SendableInstantiator`s, and `D`, a plain builder in both `A` and `C`, builds an `A` again.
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
		let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		@Sendable nonisolated func __safeDI_b(up: SafeDISendableMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_SendableEntered<__safeDI_B_MockConfiguration>) -> B {
		    let __safeDI_c__overrides = __safeDI_entered.configuration.c
		    let c = SendableInstantiator<C> {
		        __safeDI_c(up: up.c(SafeDISendableMockScope_Engine.B_Scope.c_Values()), up_above: up, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_c__overrides))
		    }
		    return B.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, up_above: SafeDISendableMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_SendableEntered<__safeDI_C_MockConfiguration>) -> C {
		    let b = SendableInstantiator<B> {
		        __safeDI_b(up: up_above, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_B_MockConfiguration()))
		    }
		    let up_d = up.d(SafeDIMockScope_Engine.C_Scope.d_Values(b: b))
		    let d = Instantiator<D> {
		        __safeDI_d(up: up_d, up_above: up_above, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d))
		    }
		    return C.__safeDI_init(b: b, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_d(up: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, up_above: SafeDISendableMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_SendableEntered<__safeDI_D_MockConfiguration>) -> D {
		    let a = Instantiator<A> {
		        __safeDI_a(up: up.a(SafeDIMockScope_Engine.D_Scope.a_Values()), up_above: up, up_above2: up_above, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration()))
		    }
		    return D.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, up_above: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, up_above2: SafeDISendableMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_SendableEntered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_b__overrides = __safeDI_entered.configuration.b
		    let b = SendableInstantiator<B> {
		        __safeDI_b(up: up_above2, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_b__overrides))
		    }
		    let d = Instantiator<D> {
		        __safeDI_d(up: up_above, up_above: up_above2, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.d))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, d: d))
		    return A.__safeDI_init(b: b, d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_b__overrides = safeDIOverrides.b
		let b = SendableInstantiator<B> {
		    __safeDI_b(up: __safeDI_engineSendableBuilder.b_Sendable(SafeDISendableMockScope_Engine.b_Sendable_Values()), __safeDI_entered: __safeDI_enteredSendable.entering(0, __safeDI_b__overrides))
		}
		return Root(b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFunctionNil_whenBodyMakesLabelAfterCall() async throws {
		// `C` makes its `mark` of `a`, so the `mark` that `a` takes isn’t there yet where `C` binds it.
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
		func __safeDI_a(mark: Mark?, up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_c = up.c(SafeDIMockScope_Engine.A_Scope.c_Values(mark: mark))
		    let c = Instantiator<C> {
		        __safeDI_c(up: up_c, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(mark: mark, c: c))
		    return A.__safeDI_init(c: c, engine: engine, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let up_a = up.a(SafeDIMockScope_Engine.C_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(mark: nil, up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder(a) } else { Mark(a: a) }
		    let up_b = up.b(SafeDIMockScope_Engine.C_Scope.b_Values(a: a, mark: mark))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, mark: mark, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(a: a, mark: mark, b: b))
		    return C.__safeDI_init(a: a, mark: mark, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, mark: Mark?, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(mark: mark, up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(mark: mark))
		let a = Instantiator<A> {
		    __safeDI_a(mark: mark, up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(mark: mark, a: a))
		let c = Instantiator<C> {
		    __safeDI_c(up: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.c))
		}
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
		a.c.a.c
		c.a.c.b
		a.c.a.c.b
		c.a.c.b.a
		a.c.a.c.a.c
		a.c.b.a.c.b
		c.a.c.b.a.c

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsEachRoutesBuilder_whenTypeIsBuiltAsItselfAndErased() async throws {
		// `B` builds an erased `A`, and `Two` and `C` build it as itself.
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
		func __safeDI_two(up: SafeDIMockScope_Engine.Two_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_Two_MockConfiguration>) -> Two {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.Two_Scope.engine_Values())
		    let up_a = up.a(SafeDIMockScope_Engine.Two_Scope.a_Values(engine: engine))
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true))
		    }
		    return Two.__safeDI_init(engine: engine, a: a, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(up: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_two = up.two(SafeDIMockScope_Engine.two_Values())
		    let two = Instantiator<Two> {
		        __safeDI_two(up: up_two, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.configuration.two))
		    }
		    let up_b = up.b(SafeDIMockScope_Engine.b_Values(two: two))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.configuration.b))
		    }
		    return A.__safeDI_init(two: two, b: b, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values())
		    let up_anya = up.anya(SafeDIMockScope_Engine.B_Scope.anya_Values(engine: engine))
		    let anya = ErasedInstantiator<(), AnyA> {
		        AnyA(__safeDI_a(up: up_anya, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(3, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true)))
		    }
		    let up_c = up.c(SafeDIMockScope_Engine.B_Scope.c_Values(engine: engine, anya: anya))
		    let c = Instantiator<C> {
		        __safeDI_c(up: up_c, __safeDI_entered: __safeDI_entered.enteringFieldFirst(4, __safeDI_entered.configuration.c))
		    }
		    return B.__safeDI_init(engine: engine, anya: anya, c: c, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let a = Instantiator<A> {
		        __safeDI_a(up: up.a(SafeDIMockScope_Engine.C_Scope.a_Values()), __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true))
		    }
		    return C.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_two = __safeDI_engineBuilder.two(SafeDIMockScope_Engine.two_Values())
		let two = Instantiator<Two> {
		    __safeDI_two(up: __safeDI_engineBuilder_two, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, safeDIOverrides.two))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(two: two))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, safeDIOverrides.b))
		}
		return A(two: two, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsEachRoutesBuilder_whenLoopReceivesValueRootTypeOfLoopBuilds() async throws {
		// `B` receives the `engine` that `Two` builds, and `Two` is built again beneath `B` as itself and erased.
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
		func __safeDI_b(engine: Engine, up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_anytwo = up.anytwo(SafeDIMockScope_Engine.B_Scope.anytwo_Values(engine: engine))
		    let anytwo = ErasedInstantiator<(), AnyTwo> {
		        AnyTwo(__safeDI_anytwo(up: up_anytwo, __safeDI_entered: __safeDI_entered.enteringFieldFirst(2, __safeDI_entered.configuration.anytwo)))
		    }
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values(engine: engine, anytwo: anytwo))
		    let a = Instantiator<A> {
		        __safeDI_a(engine: engine, up: up_a, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(3, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true))
		    }
		    return B.__safeDI_init(engine: engine, anytwo: anytwo, a: a, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_anytwo(up: SafeDIMockScope_Engine.Two_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_Two_MockConfiguration>) -> Two {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.Two_Scope.engine_Values())
		    let up_a = up.a(SafeDIMockScope_Engine.Two_Scope.a_Values(engine: engine))
		    let a = Instantiator<A> {
		        __safeDI_a(engine: engine, up: up_a, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(3, __safeDI_A_MockConfiguration(), ownFieldLeftOut: true))
		    }
		    return Two.__safeDI_init(engine: engine, a: a, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(engine: Engine, up: SafeDIMockScope_Engine.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.b_Values(engine: engine))
		    let b = Instantiator<B> {
		        __safeDI_b(engine: engine, up: up_b, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.configuration.b))
		    }
		    let up_two = up.two(SafeDIMockScope_Engine.two_Values(engine: engine, b: b))
		    let two = Instantiator<Two> {
		        __safeDI_anytwo(up: up_two, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.configuration.two))
		    }
		    return A.__safeDI_init(b: b, two: two, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(engine: engine))
		let b = Instantiator<B> {
		    __safeDI_b(engine: engine, up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, safeDIOverrides.b))
		}
		let __safeDI_engineBuilder_two = __safeDI_engineBuilder.two(SafeDIMockScope_Engine.two_Values(engine: engine, b: b))
		let two = Instantiator<Two> {
		    __safeDI_anytwo(up: __safeDI_engineBuilder_two, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, safeDIOverrides.two))
		}
		return A(b: b, two: two)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsValueUnderOneName_whenLoopTypeIsBuiltUnderTwoLabels() async throws {
		// `T0` is built as `c` and as `e`: one function builds both, named by the first label.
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
		func __safeDI_c(up: SafeDIMockScope_Engine.T0_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let up_c = up.c(SafeDIMockScope_Engine.T0_Scope.c_Values())
		    let c = Instantiator<T1> {
		        __safeDI_c_(up: up_c, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.T0_Scope.engine_Values(c: c))
		    return T0.__safeDI_init(c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c_(up: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let c = Instantiator<T0> {
		        __safeDI_c(up: up.c(SafeDIMockScope_Engine.T1_Scope.c_Values()), __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T0_MockConfiguration(), nearestOfType: true))
		    }
		    return T1.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values())
		let c = Instantiator<T0> {
		    __safeDI_c(up: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.c, nearestOfType: true))
		}
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(c: c))
		let e = Instantiator<T0> {
		    __safeDI_c(up: __safeDI_engineBuilder_e, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.e))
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
		c.c.c
		e.c.c
		c.c.c.c.c
		e.c.c.c.c

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_opensLevelInsideSendableFunction_whenLoopMixesPlainAndSendableBuilders() async throws {
		// A `@Sendable` function captures no builder that is not `Sendable`, so what `b`’s function needs of its place is
		// opened inside it.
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
		let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		@Sendable nonisolated func __safeDI_b(__safeDI_entered: __safeDI_SendableEntered<__safeDI_B_MockConfiguration>) -> B {
		    let a = Instantiator<A> {
		        __safeDI_a_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    return B.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_a_(__safeDI_entered: __safeDI_SendableEntered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_b__overrides = __safeDI_entered.configuration.b
		    let b = SendableInstantiator<B> {
		        __safeDI_b(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_b__overrides))
		    }
		    return A.__safeDI_init(b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(__safeDI_entered: __safeDI_SendableEntered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_b__overrides = __safeDI_entered.configuration.b
		    let b = SendableInstantiator<B> {
		        __safeDI_b(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_b__overrides))
		    }
		    return A.__safeDI_init(b: b, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let a = Instantiator<A> {
		    __safeDI_a(__safeDI_entered: __safeDI_enteredSendable.entering(0, safeDIOverrides.a))
		}
		@Sendable nonisolated func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_SendableEntered<__safeDI_C_MockConfiguration>) -> C {
		    let two = Instantiator<Two> {
		        __safeDI_two(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.two))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(two: two))
		    return C.__safeDI_init(engine: engine, two: two, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_two(__safeDI_entered: __safeDI_SendableEntered<__safeDI_Two_MockConfiguration>) -> Two {
		    let a = Instantiator<A> {
		        __safeDI_a_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.a))
		    }
		    let c = SendableInstantiator<C> {
		        __safeDI_c(up: __safeDI_engineSendableBuilder.c(SafeDISendableMockScope_Engine.c_Values()), __safeDI_entered: __safeDI_entered.entering(1, __safeDI_C_MockConfiguration()))
		    }
		    return Two.__safeDI_init(a: a, c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_c__overrides = safeDIOverrides.c
		let c = SendableInstantiator<C> {
		    __safeDI_c(up: __safeDI_engineSendableBuilder.c(SafeDISendableMockScope_Engine.c_Values()), __safeDI_entered: __safeDI_enteredSendable.entering(1, __safeDI_c__overrides))
		}
		return Two(a: a, c: c)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsEachRoutesBuilder_whenLoopTypeIsBuiltLazily() async throws {
		// `T1` is built lazily, so its function is called when the value is first read.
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
		func __safeDI_d(up: SafeDIMockScope_Engine.T0_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let up_b = up.b(SafeDIMockScope_Engine.T0_Scope.b_Values())
		    let b = LazilyInstantiated<T1> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b, nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.T0_Scope.engine_Values(b: b))
		    return T0.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let up_f = up.f(SafeDIMockScope_Engine.T1_Scope.f_Values())
		    let f = Instantiator<T0> {
		        __safeDI_d(up: up_f, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_T0_MockConfiguration(), nearestOfType: true))
		    }
		    let up_e = up.e(SafeDIMockScope_Engine.T1_Scope.e_Values(f: f))
		    let e = Instantiator<T1> {
		        __safeDI_b(up: up_e, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T1_MockConfiguration(), nearestOfType: true))
		    }
		    let up_a = up.a(SafeDIMockScope_Engine.T1_Scope.a_Values(f: f, e: e))
		    let a = Instantiator<T0> {
		        __safeDI_d(up: up_a, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_T0_MockConfiguration(), nearestOfType: true))
		    }
		    return T1.__safeDI_init(f: f, e: e, a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let d = Instantiator<T0> {
		    __safeDI_d(up: __safeDI_engineBuilder.d(SafeDIMockScope_Engine.d_Values()), __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.d))
		}
		return Root(d: d)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesLazyValueUnmade_whenLoopTypesReceiveItsLabelOnlyIfAvailable() async throws {
		// `Root` holds a lazy `mark`, which nothing of the loop may make before it is read.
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
		func __safeDI_mark(safeDIBuilder: (() -> Mark)?) -> Mark {
		    if let safeDIBuilder { safeDIBuilder() } else { Mark() }
		}
		let mark = LazilyInstantiated<Mark> {
		    __safeDI_mark(safeDIBuilder: safeDIOverrides.mark)
		}
		func __safeDI_e(mark: @escaping () -> LazilyInstantiated<Mark?>, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let d = Instantiator<T1> {
		        __safeDI_d(mark: mark, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.d, nearestOfType: true))
		    }
		    let a = Instantiator<T1> {
		        __safeDI_d(mark: mark, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.a, nearestOfType: true))
		    }
		    return T0.__safeDI_init(d: d, a: a, mark: mark().instance, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(mark: @escaping () -> LazilyInstantiated<Mark?>, __safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let c = Instantiator<T1> {
		        __safeDI_d(mark: mark, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_T1_MockConfiguration(), nearestOfType: true))
		    }
		    let d = Instantiator<T0> {
		        __safeDI_e(mark: mark, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_T0_MockConfiguration(), nearestOfType: true))
		    }
		    return T1.__safeDI_init(mark: mark().instance, c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let e = Instantiator<T0> {
		    __safeDI_e(mark: { LazilyInstantiated<Mark?> { mark.instance } }, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.e))
		}
		func __safeDI_d_(up: SafeDIMockScope_Engine.T3_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T3_MockConfiguration>) -> T3 {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let d = Instantiator<T2> {
		        __safeDI_d_3(mark: mark, __safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.d))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.T3_Scope.engine_Values(mark: mark, d: d))
		    let up_c = up.c(SafeDIMockScope_Engine.T3_Scope.c_Values(mark: mark, d: d, engine: engine))
		    let c = Instantiator<T3> {
		        __safeDI_d_(up: up_c, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T3_MockConfiguration(), nearestOfType: true))
		    }
		    return T3.__safeDI_init(engine: engine, d: d, c: c, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d_3(mark: Mark?, __safeDI_entered: __safeDI_Entered<__safeDI_T2_MockConfiguration>) -> T2 {
		    let d = Instantiator<T0> {
		        __safeDI_e(mark: { LazilyInstantiated<Mark?> { mark } }, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.d, nearestOfType: true))
		    }
		    return T2.__safeDI_init(d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_d = __safeDI_engineBuilder.d(SafeDIMockScope_Engine.d_Values(mark: mark, e: e))
		let d = Instantiator<T3> {
		    __safeDI_d_(up: __safeDI_engineBuilder_d, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.d))
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(mark: mark, e: e, d: d))
		let a = Instantiator<T3> {
		    __safeDI_d_(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.a))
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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let c = Instantiator<C> {
		        __safeDI_c(up: up.c(SafeDIMockScope_Engine.B_Scope.c_Values()), __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c))
		    }
		    return B.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let d = LazilyInstantiated<D> {
		        __safeDI_d(up: up.d(SafeDIMockScope_Engine.C_Scope.d_Values()), __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.d))
		    }
		    return C.__safeDI_init(d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(up: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let e = Instantiator<E> {
		        __safeDI_e(up: up.e(SafeDIMockScope_Engine.D_Scope.e_Values()), __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.e))
		    }
		    return D.__safeDI_init(e: e, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(up: SafeDIMockScope_Engine.E_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_E_MockConfiguration>) -> E {
		    let a = LazilyInstantiated<A> {
		        __safeDI_a(up: up.a(SafeDIMockScope_Engine.E_Scope.a_Values()), __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    }
		    return E.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(a: a))
		let e = Instantiator<E> {
		    __safeDI_e(up: __safeDI_engineBuilder_e, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.e))
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(a: a, e: e))
		let c = Instantiator<C> {
		    __safeDI_c(up: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.c))
		}
		return Root(a: a, e: e, c: c)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsEachRoutesBuilder_whenLabelOfLoopStartsWithAnotherLabel() async throws {
		// `A` builds a `B` as `a_reenter` and `B` builds an `A` as `a`: each function and value is found by its whole label.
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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_a_reenter = up.a_reenter(SafeDIMockScope_Engine.A_Scope.a_reenter_Values())
		    let a_reenter = Instantiator<B> {
		        __safeDI_a_reenter(up: up_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.a_reenter))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(a_reenter: a_reenter))
		    return A.__safeDI_init(a_reenter: a_reenter, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a_reenter(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_a_reenter = __safeDI_engineBuilder.a_reenter(SafeDIMockScope_Engine.a_reenter_Values(a: a))
		let a_reenter = Instantiator<B> {
		    __safeDI_a_reenter(up: __safeDI_engineBuilder_a_reenter, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.a_reenter))
		}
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
		a.a_reenter.a
		a_reenter.a.a_reenter
		a.a_reenter.a.a_reenter
		a_reenter.a.a_reenter.a
		a.a_reenter.a.a_reenter.a
		a_reenter.a.a_reenter.a.a_reenter

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesOneFunctionPerType_whenTypeIsBuiltUnderThreeLabels() async throws {
		// `A` builds a `B` as `c`, `d` and `c_known`: one function builds all three, each with the builder of its label.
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
		func __safeDI_e(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_c = up.c(SafeDIMockScope_Engine.A_Scope.c_Values())
		    let c = Instantiator<B> {
		        __safeDI_c(up: up_c, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c, nearestOfType: true))
		    }
		    let up_d = up.d(SafeDIMockScope_Engine.A_Scope.d_Values(c: c))
		    let d = Instantiator<B> {
		        __safeDI_c(up: up_d, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.d, nearestOfType: true))
		    }
		    let up_c_known = up.c_known(SafeDIMockScope_Engine.A_Scope.c_known_Values(c: c, d: d))
		    let c_known = Instantiator<B> {
		        __safeDI_c(up: up_c_known, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c_known, nearestOfType: true))
		    }
		    return A.__safeDI_init(c: c, d: d, c_known: c_known, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_c = up.c(SafeDIMockScope_Engine.B_Scope.c_Values())
		    let c = Instantiator<A> {
		        __safeDI_e(up: up_c, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    }
		    let up_d = up.d(SafeDIMockScope_Engine.B_Scope.d_Values(c: c))
		    let d = Instantiator<A> {
		        __safeDI_e(up: up_d, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c, d: d))
		    return B.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let e = Instantiator<A> {
		    __safeDI_e(up: __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values()), __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.e))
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
		e.c.c.c.d.c
		e.c.c.c_known.d.c
		e.c.d.d.d.c
		e.d.c.c.d.c
		e.d.c.c_known.d.c
		e.d.d.d.d.c
		e.c_known.c.c.d.c
		e.c_known.c.c_known.d.c

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsEachRoutesBuilder_whenRingIsEnteredAtEveryTypeAndHasShortcut() async throws {
		// A ring of five, entered at each of its types, whose first type builds the next under a second label, `e_reenter_for_b`.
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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b, nearestOfType: true))
		    }
		    let up_e_reenter_for_b = up.e_reenter_for_b(SafeDIMockScope_Engine.A_Scope.e_reenter_for_b_Values(b: b))
		    let e_reenter_for_b = Instantiator<B> {
		        __safeDI_b(up: up_e_reenter_for_b, __safeDI_entered: __safeDI_entered.entering(5, __safeDI_entered.configuration.e_reenter_for_b, nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b, e_reenter_for_b: e_reenter_for_b))
		    return A.__safeDI_init(b: b, e_reenter_for_b: e_reenter_for_b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_c = up.c(SafeDIMockScope_Engine.B_Scope.c_Values())
		    let c = Instantiator<C> {
		        __safeDI_c(up: up_c, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(c: c))
		    return B.__safeDI_init(c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let up_d = up.d(SafeDIMockScope_Engine.C_Scope.d_Values())
		    let d = Instantiator<D> {
		        __safeDI_d(up: up_d, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.d))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(d: d))
		    return C.__safeDI_init(d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(up: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let up_e = up.e(SafeDIMockScope_Engine.D_Scope.e_Values())
		    let e = Instantiator<E> {
		        __safeDI_e(up: up_e, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.e))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.D_Scope.engine_Values(e: e))
		    return D.__safeDI_init(e: e, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(up: SafeDIMockScope_Engine.E_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_E_MockConfiguration>) -> E {
		    let up_a = up.a(SafeDIMockScope_Engine.E_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.E_Scope.engine_Values(a: a))
		    return E.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b, nearestOfType: true))
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(a: a, b: b))
		let c = Instantiator<C> {
		    __safeDI_c(up: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.c))
		}
		let __safeDI_engineBuilder_d = __safeDI_engineBuilder.d(SafeDIMockScope_Engine.d_Values(a: a, b: b, c: c))
		let d = Instantiator<D> {
		    __safeDI_d(up: __safeDI_engineBuilder_d, __safeDI_entered: __safeDI_entered.entering(3, safeDIOverrides.d))
		}
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(a: a, b: b, c: c, d: d))
		let e = Instantiator<E> {
		    __safeDI_e(up: __safeDI_engineBuilder_e, __safeDI_entered: __safeDI_entered.entering(4, safeDIOverrides.e))
		}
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
		a.e_reenter_for_b.c.d.e.a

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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_App_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_App_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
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
		func __safeDI_api(up: SafeDIMockScope_Engine.LiveApi_Scope.__safeDI_Builder<Engine>, safeDIOverrides: __safeDI_App_LiveApi_MockConfiguration) -> LiveApi {
		    let up_a = up.a(SafeDIMockScope_Engine.LiveApi_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		    }
		    let up_b = up.b(SafeDIMockScope_Engine.LiveApi_Scope.b_Values(a: a))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		    }
		    return LiveApi.__safeDI_init(a: a, b: b, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_App_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_App_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_hub(up: SafeDIMockScope_Engine.Hub_Scope.__safeDI_Builder<Engine>, safeDIOverrides: __safeDI_App_Hub_MockConfiguration) -> Hub {
		    let api: any Api = __safeDI_api(up: up.api(SafeDIMockScope_Engine.Hub_Scope.api_Values()), safeDIOverrides: safeDIOverrides.api)
		    return Hub.__safeDI_init(api: api, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		let hub: Hub = __safeDI_hub(up: __safeDI_engineBuilder.hub(SafeDIMockScope_Engine.hub_Values()), safeDIOverrides: safeDIOverrides.hub)
		return Screen(hub: hub)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_closesNestedCall_whenSeamsOwnMockHasLoop() async throws {
		// A seam’s own public mock is a mock as any other, and its loop is written alike.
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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_App_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_App_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
		return Root(a: a, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWithOverride_whenOverriddenLoopMemberIsBuiltAgain() async throws {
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
	mutating func mock_releasesEngines_whenBuilderOfLoopOutlivesMock() async throws {
		// An `A` kept after its mock holds the builder that builds a `B` again. What it reaches is released with it: no function
		// of the loop holds an object it built.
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
		// each label builds six types. The files are parsed in the order of their paths: from each type on, in both directions.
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
		// A ring of seventy types entered at its first two: each engine still comes from the route its lap was entered by.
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

	/// A route copies the forms of 32 labels at once (`SeamSiteWays.FormsByLabel`). So what each type adds grows until the loop
	/// declares 32 labels, and no more from there.
	@Test(arguments: GrowingLoop.ringsEnteredAtTwoTypes)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_keepsAsManyFormsForEachFurtherType_whenTheLabelsFillABlock(loop: GrowingLoop) async throws {
		var counts = [Int]()
		for size in [64, 96, 128] {
			try await counts.append(stepsByKind(generating: loop.sources(size))[.keepingFormsOfSeamWays, default: 0])
		}
		#expect(counts[0] > 0)
		#expect(counts[2] - counts[1] <= counts[1] - counts[0], "\(counts)")
	}

	/// 12, 24 and 48 of what each shape repeats, whose mocks are written from the bodies of their types.
	@Test(arguments: GrowingLoop.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsFasterThanTheLoopOnlyInListedDebt_whenLoopOfMockGrows(loop: GrowingLoop) async throws {
		var workBySize = [[GenerationWork.Step: Int]]()
		for size in [12, 24, 48] {
			try await workBySize.append(stepsByKind(generating: loop.sources(size)))
		}
		#expect(workBySize[0].values.contains { $0 > 0 })
		var stepsThatGrowFaster = [GenerationWork.Step: [Int]]()
		for step in GenerationWork.Step.allCases {
			let counts = workBySize.map { $0[step, default: 0] }
			// A step in line with the size adds twice as much from 24 to 48 as from 12 to 24.
			if counts[2] - counts[1] > 2 * (counts[1] - counts[0]) {
				stepsThatGrowFaster[step] = counts
			}
		}
		// Too few labels for this step: `generate_keepsAsManyFormsForEachFurtherType_whenTheLabelsFillABlock` asks for it.
		let stepsAskedForInLargerLoops: [GenerationWork.Step] = GrowingLoop.ringsEnteredAtTwoTypes.contains(loop) ? [.keepingFormsOfSeamWays] : []
		#expect(stepsThatGrowFaster.filter { step, _ in !stepsAskedForInLargerLoops.contains(step) } == loop.growthDebt)
		// A step that grows with the cube of the size adds eight times as much from 24 to 48 as from 12 to 24, and none adds more.
		// Few ways are told apart in a small loop, so the hashing of their forms, which starts late, is held to the comparing instead.
		#expect(stepsThatGrowFaster.filter { step, counts in step != .hashingFormsOfSeamWays && counts[2] - counts[1] > 8 * (counts[1] - counts[0]) } == [:])
		#expect(workBySize.allSatisfy { 4 * $0[.hashingFormsOfSeamWays, default: 0] <= $0[.comparingFormsOfSeamWays, default: 0] })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesLoopOnce_whenRingEnteredAtEveryTypeGrows() async throws {
		// A ring entered at each of its types has one function per type and one call per builder, so its text doubles with it.
		let small = try await linesInBody(generating: Self.ring(of: 8, enteredAt: 8))
		let large = try await linesInBody(generating: Self.ring(of: 16, enteredAt: 16))
		#expect(large <= 2 * small, "\(small) \(large)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesLoopOnce_whenHubGrows() async throws {
		// A hub calls the function of each type it builds, and each of them the hub’s, so the text doubles with the types.
		let small = try await linesInBody(generating: Self.hub(of: 10))
		let large = try await linesInBody(generating: Self.hub(of: 20))
		#expect(large <= 2 * small, "\(small) \(large)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesLazyInstanceWhereItIsRead_whenLoopHandsItsLabelOn() async throws {
		// `A` reads `mark` through `x` alone, so the `Mark` that `Root` holds lazily is made when an `x` is instantiated.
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
		func __safeDI_mark(safeDIBuilder: (() -> Mark)?) -> Mark {
		    if let safeDIBuilder { safeDIBuilder() } else { Mark() }
		}
		let mark = LazilyInstantiated<Mark> {
		    __safeDI_mark(safeDIBuilder: safeDIOverrides.mark)
		}
		func __safeDI_c(__safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let c = Instantiator<C> {
		        __safeDI_c(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_C_MockConfiguration()))
		    }
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    return C.__safeDI_init(c: c, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let c = Instantiator<C> {
		    __safeDI_c(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.c))
		}
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let x = Instantiator<X> {
		        __safeDI_x(safeDIBuilder: __safeDI_entered.configuration.x)
		    }
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(x: x))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(x: x, b: b))
		    return A.__safeDI_init(b: b, x: x, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(up: up_a, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(a: a))
		    return B.__safeDI_init(a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_x(safeDIBuilder: ((Mark?) -> X)?) -> X {
		    if let safeDIBuilder { safeDIBuilder(mark.instance) } else { X(mark: mark.instance) }
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(mark: mark, c: c))
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(mark: mark, c: c, a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.b))
		}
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
	mutating func mock_buildsEachLapsOwnMark_whenLazilyBuiltLoopTypeIsEnteredAgain() async throws {
		// `A` builds `B` lazily, and each `B` makes a `mark` for the `a` it builds.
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
		func __safeDI_first(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = LazilyInstantiated<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b, nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values(mark: mark))
		    let a = Instantiator<A> {
		        __safeDI_first(up: up_a, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration(), nearestOfType: true))
		    }
		    return B.__safeDI_init(a: a, mark: mark, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_first = __safeDI_engineBuilder.first(SafeDIMockScope_Engine.first_Values())
		let first = Instantiator<A> {
		    __safeDI_first(up: __safeDI_engineBuilder_first, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.first))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(first: first))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.b))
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
		false

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_opensLevelInsideSendableFunctions_whenSendableBuilderOfLoopTakesLabel() async throws {
		// The loop’s builders are `SendableInstantiator`s, whose `@Sendable` functions open the level of their place and take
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
		let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		let engine: Engine = __safeDI_engineBuilder.engine(SafeDIMockScope_Engine.engine_Values(mark: mark))
		@Sendable nonisolated func __safeDI_a(mark: Mark, __safeDI_entered: __safeDI_SendableEntered<__safeDI_A_MockConfiguration>) -> A {
		    let __safeDI_b__overrides = __safeDI_entered.configuration.b
		    let b = SendableInstantiator<B> {
		        __safeDI_b(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_b__overrides))
		    }
		    return A.__safeDI_init(mark: mark, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		@Sendable nonisolated func __safeDI_b(__safeDI_entered: __safeDI_SendableEntered<__safeDI_B_MockConfiguration>) -> B {
		    let mark = if let safeDIBuilder = __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		    let a = SendableInstantiator<A> {
		        __safeDI_a(mark: mark, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    return B.__safeDI_init(mark: mark, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_a__overrides = safeDIOverrides.a
		let a = SendableInstantiator<A> {
		    __safeDI_a(mark: mark, __safeDI_entered: __safeDI_enteredSendable.entering(0, __safeDI_a__overrides))
		}
		let __safeDI_b__overrides = safeDIOverrides.b
		let b = SendableInstantiator<B> {
		    __safeDI_b(__safeDI_entered: __safeDI_enteredSendable.entering(1, __safeDI_b__overrides))
		}
		return Root(mark: mark, engine: engine, a: a, b: b)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFunctionForwardedClosure_whenEveryCallOfLoopForwardsTypealiasOfClosure() async throws {
		// `A` and `B` are each reached only through a call that hands the `onTap` a wrapper forwards.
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
		func __safeDI_b(onTap: @escaping Handler, up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values(onTap: onTap))
		    let a = Instantiator<A> {
		        __safeDI_a(onTap: onTap, up: up_a, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(onTap: onTap, a: a))
		    return B.__safeDI_init(onTap: onTap, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(onTap: @escaping Handler, up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(onTap: onTap))
		    let b = Instantiator<B> {
		        __safeDI_b(onTap: $0, up: up_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(onTap: onTap, b: b))
		    return A.__safeDI_init(onTap: onTap, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values())
		let b = Instantiator<B> {
		    __safeDI_b(onTap: $0, up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.b))
		}
		func __safeDI_s(onTap: @escaping Handler, up: SafeDIMockScope_Engine.S_Scope.__safeDI_Builder<Engine>, safeDIOverrides: __safeDI_S_MockConfiguration) -> S {
		    let up_a = up.a(SafeDIMockScope_Engine.S_Scope.a_Values(onTap: onTap))
		    let a = Instantiator<A> {
		        __safeDI_a(onTap: onTap, up: up_a, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.a))
		    }
		    return S.__safeDI_init(onTap: onTap, a: a, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		let __safeDI_engineBuilder_s = __safeDI_engineBuilder.s(SafeDIMockScope_Engine.s_Values(b: b))
		let s = Instantiator<S> {
		    __safeDI_s(onTap: $0, up: __safeDI_engineBuilder_s, safeDIOverrides: safeDIOverrides.s)
		}
		return Root(b: b, s: s)
		""")
	}

	@Test(arguments: ["Handler", "() -> Void"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFunctionEscapingClosure_whenLoopMemberForwardsClosureAnotherReceives(closure: String) async throws {
		// `C` forwards the `tap` that `A` receives, and `Root` enters the loop at `A` and `B`. The builder that `A`’s function
		// returns keeps `tap`, so its parameter is `@escaping`, under the name of a typealias as where the closure is spelled out.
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
		func __safeDI_a(tap: @escaping \(closure), up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(tap: tap))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(tap: tap, b: b))
		    return A.__safeDI_init(tap: tap, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let c = Instantiator<C> {
		        __safeDI_c(tap: $0, up: up.c(SafeDIMockScope_Engine.B_Scope.c_Values()), __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c))
		    }
		    return B.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(tap: @escaping \(closure), up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let up_a = up.a(SafeDIMockScope_Engine.C_Scope.a_Values(tap: tap))
		    let a = Instantiator<A> {
		        __safeDI_a(tap: tap, up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(tap: tap, a: a))
		    return C.__safeDI_init(tap: tap, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(tap: tap))
		let a = Instantiator<A> {
		    __safeDI_a(tap: tap, up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(tap: tap, a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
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
	mutating func mock_handsFunctionEscapingClosure_whenTwoTypesOfLoopForwardTypealiasOfClosureAnotherReceives() async throws {
		// `C` and `D` both forward the `tap` that `A` receives, so the loop declares it twice, and `A`’s function takes the one of
		// the function that calls it.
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
		func __safeDI_a(tap: @escaping Handler, up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(tap: tap))
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(tap: tap, b: b))
		    return A.__safeDI_init(tap: tap, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_c = up.c(SafeDIMockScope_Engine.B_Scope.c_Values())
		    let c = Instantiator<C> {
		        __safeDI_c(tap: $0, up: up_c, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c))
		    }
		    let up_d = up.d(SafeDIMockScope_Engine.B_Scope.d_Values(c: c))
		    let d = Instantiator<D> {
		        __safeDI_d(tap: $0, up: up_d, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.d))
		    }
		    return B.__safeDI_init(c: c, d: d, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(tap: @escaping Handler, up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let up_a = up.a(SafeDIMockScope_Engine.C_Scope.a_Values(tap: tap))
		    let a = Instantiator<A> {
		        __safeDI_a(tap: tap, up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(tap: tap, a: a))
		    return C.__safeDI_init(tap: tap, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(tap: @escaping Handler, up: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let up_a = up.a(SafeDIMockScope_Engine.D_Scope.a_Values(tap: tap))
		    let a = Instantiator<A> {
		        __safeDI_a(tap: tap, up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.D_Scope.engine_Values(tap: tap, a: a))
		    return D.__safeDI_init(tap: tap, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values(tap: tap))
		let a = Instantiator<A> {
		    __safeDI_a(tap: tap, up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values(tap: tap, a: a))
		let b = Instantiator<B> {
		    __safeDI_b(up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		}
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
	mutating func mock_handsFunctionEscapingClosure_whenTypeOutsideLoopHandsTypealiasOfClosureOn() async throws {
		// `S` enters the loop at `A` and `B` and hands both the `tap` that `Mid1` and `Mid2` forward. Neither `S` nor `A` declares
		// it, so neither has an initializer that says that it is `@escaping`, as their functions take it.
		let source = """
		public typealias Handler = () -> Void

		@Instantiable
		public final class A: Instantiable {
		    public init(b: Instantiator<B>, engine: Engine) {
		        self.b = b
		        self.engine = engine
		    }
		    @Instantiated public let b: Instantiator<B>
		    @Instantiated public let engine: Engine
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(tap: @escaping Handler, c: Instantiator<C>, engine: Engine) {
		        self.tap = tap
		        self.c = c
		        self.engine = engine
		    }
		    @Received public let tap: Handler
		    @Instantiated public let c: Instantiator<C>
		    @Instantiated public let engine: Engine
		}

		@Instantiable
		public final class C: Instantiable {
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

		@Instantiable
		public final class Mid1: Instantiable {
		    public init(tap: @escaping Handler, s: S) {
		        self.tap = tap
		        self.s = s
		    }
		    @Forwarded public let tap: Handler
		    @Instantiated public let s: S
		}

		@Instantiable
		public final class Mid2: Instantiable {
		    public init(tap: @escaping Handler, s: S) {
		        self.tap = tap
		        self.s = s
		    }
		    @Forwarded public let tap: Handler
		    @Instantiated public let s: S
		}

		@Instantiable
		public final class S: Instantiable {
		    public init(a: Instantiator<A>, b: Instantiator<B>) {
		        self.a = a
		        self.b = b
		    }
		    @Instantiated public let a: Instantiator<A>
		    @Instantiated public let b: Instantiator<B>
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(mid1: Instantiator<Mid1>, mid2: Instantiator<Mid2>) {
		        self.mid1 = mid1
		        self.mid2 = mid2
		    }
		    @Instantiated public let mid1: Instantiator<Mid1>
		    @Instantiated public let mid2: Instantiator<Mid2>
		}
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		func __safeDI_s(tap: @escaping Handler, up: SafeDIMockScope_Engine.S_Scope.__safeDI_Builder<Engine>, safeDIOverrides: __safeDI_S_MockConfiguration) -> S {
		    let up_a = up.a(SafeDIMockScope_Engine.S_Scope.a_Values())
		    let a = Instantiator<A> {
		        __safeDI_a(tap: tap, up: up_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		    }
		    let up_b = up.b(SafeDIMockScope_Engine.S_Scope.b_Values(a: a))
		    let b = Instantiator<B> {
		        __safeDI_b(tap: tap, up: up_b, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.b))
		    }
		    return S.__safeDI_init(a: a, b: b, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		func __safeDI_a(tap: @escaping Handler, up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(tap: tap))
		    let b = Instantiator<B> {
		        __safeDI_b(tap: tap, up: up_b, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(tap: tap, b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(tap: @escaping Handler, up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_c = up.c(SafeDIMockScope_Engine.B_Scope.c_Values(tap: tap))
		    let c = Instantiator<C> {
		        __safeDI_c(tap: $0, up: up_c, up_above: up, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(tap: tap, c: c))
		    return B.__safeDI_init(tap: tap, c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(tap: @escaping Handler, up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, up_above: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let b = Instantiator<B> {
		        __safeDI_b(tap: tap, up: up_above, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_B_MockConfiguration()))
		    }
		    let up_a = up.a(SafeDIMockScope_Engine.C_Scope.a_Values(tap: tap, b: b))
		    let a = Instantiator<A> {
		        __safeDI_a(tap: tap, up: up_a, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(tap: tap, b: b, a: a))
		    return C.__safeDI_init(tap: tap, a: a, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_mid1(tap: @escaping Handler, up: SafeDIMockScope_Engine.Mid1_Scope.__safeDI_Builder<Engine>, safeDIOverrides: __safeDI_Mid1_MockConfiguration) -> Mid1 {
		    let s: S = __safeDI_s(tap: tap, up: up.s(SafeDIMockScope_Engine.Mid1_Scope.s_Values(tap: tap)), safeDIOverrides: safeDIOverrides.s)
		    return Mid1.__safeDI_init(tap: tap, s: s, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		let __safeDI_engineBuilder_mid1 = __safeDI_engineBuilder.mid1(SafeDIMockScope_Engine.mid1_Values())
		let mid1 = Instantiator<Mid1> {
		    __safeDI_mid1(tap: $0, up: __safeDI_engineBuilder_mid1, safeDIOverrides: safeDIOverrides.mid1)
		}
		func __safeDI_mid2(tap: @escaping Handler, up: SafeDIMockScope_Engine.Mid2_Scope.__safeDI_Builder<Engine>, safeDIOverrides: __safeDI_Mid2_MockConfiguration) -> Mid2 {
		    let s: S = __safeDI_s(tap: tap, up: up.s(SafeDIMockScope_Engine.Mid2_Scope.s_Values(tap: tap)), safeDIOverrides: safeDIOverrides.s)
		    return Mid2.__safeDI_init(tap: tap, s: s, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		let __safeDI_engineBuilder_mid2 = __safeDI_engineBuilder.mid2(SafeDIMockScope_Engine.mid2_Values(mid1: mid1))
		let mid2 = Instantiator<Mid2> {
		    __safeDI_mid2(tap: $0, up: __safeDI_engineBuilder_mid2, safeDIOverrides: safeDIOverrides.mid2)
		}
		return Root(mid1: mid1, mid2: mid2)
		""")
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		let root = Root.mock(engineBuilder: { Engine(route: "engine") })
		let s = root.mid1.instantiate({ print("first") }).s
		s.a.instantiate().b.instantiate().tap()
		let c = s.b.instantiate().c.instantiate({ print("second") })
		c.b.instantiate().tap()
		c.a.instantiate().b.instantiate().tap()
		root.mid2.instantiate({ print("third") }).s.b.instantiate().tap()
		""")
		#expect(routes == nil || routes == """
		first
		second
		second
		third

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFunctionOptional_whenLoopMemberForwardsOptionalAnotherRequires() async throws {
		// `B` forwards the `mark: Mark?` that `A` receives as a `Mark?` that has to be there.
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
		func __safeDI_b(mark: Mark?, up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let up_a = up.a(SafeDIMockScope_Engine.B_Scope.a_Values(mark: mark))
		    let a = Instantiator<A> {
		        __safeDI_a(mark: mark, up: up_a, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration()))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.B_Scope.engine_Values(mark: mark, a: a))
		    return B.__safeDI_init(mark: mark, a: a, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_a(mark: Mark?, up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values(mark: mark))
		    let b = Instantiator<B> {
		        __safeDI_b(mark: $0, up: up_b, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(mark: mark, b: b))
		    return A.__safeDI_init(mark: mark, b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_b = __safeDI_engineBuilder.b(SafeDIMockScope_Engine.b_Values())
		let b = Instantiator<B> {
		    __safeDI_b(mark: $0, up: __safeDI_engineBuilder_b, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.b))
		}
		func __safeDI_s(mark: Mark?, up: SafeDIMockScope_Engine.S_Scope.__safeDI_Builder<Engine>, safeDIOverrides: __safeDI_S_MockConfiguration) -> S {
		    let up_a = up.a(SafeDIMockScope_Engine.S_Scope.a_Values(mark: mark))
		    let a = Instantiator<A> {
		        __safeDI_a(mark: mark, up: up_a, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.a))
		    }
		    return S.__safeDI_init(mark: mark, a: a, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		}
		let __safeDI_engineBuilder_s = __safeDI_engineBuilder.s(SafeDIMockScope_Engine.s_Values(b: b))
		let s = Instantiator<S> {
		    __safeDI_s(mark: $0, up: __safeDI_engineBuilder_s, safeDIOverrides: safeDIOverrides.s)
		}
		return Root(b: b, s: s)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsEachRoutesBuilder_whenTwoLoopsShareTypes() async throws {
		// `B`, `C` and `D` build each other in a loop, and `E` closes a wider one through `A`.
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
		func __safeDI_a(up: SafeDIMockScope_Engine.A_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		    let up_b = up.b(SafeDIMockScope_Engine.A_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.b))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.A_Scope.engine_Values(b: b))
		    return A.__safeDI_init(b: b, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_b(up: SafeDIMockScope_Engine.B_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_B_MockConfiguration>) -> B {
		    let c = Instantiator<C> {
		        __safeDI_c(up: up.c(SafeDIMockScope_Engine.B_Scope.c_Values()), __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c))
		    }
		    return B.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.C_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		    let up_d = up.d(SafeDIMockScope_Engine.C_Scope.d_Values())
		    let d = Instantiator<D> {
		        __safeDI_d(up: up_d, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.d))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.C_Scope.engine_Values(d: d))
		    return C.__safeDI_init(d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d(up: SafeDIMockScope_Engine.D_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_D_MockConfiguration>) -> D {
		    let up_b = up.b(SafeDIMockScope_Engine.D_Scope.b_Values())
		    let b = Instantiator<B> {
		        __safeDI_b(up: up_b, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_B_MockConfiguration()))
		    }
		    let up_e = up.e(SafeDIMockScope_Engine.D_Scope.e_Values(b: b))
		    let e = Instantiator<E> {
		        __safeDI_e(up: up_e, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.e))
		    }
		    return D.__safeDI_init(b: b, e: e, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_e(up: SafeDIMockScope_Engine.E_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_E_MockConfiguration>) -> E {
		    let a = Instantiator<A> {
		        __safeDI_a(up: up.a(SafeDIMockScope_Engine.E_Scope.a_Values()), __safeDI_entered: __safeDI_entered.entering(0, __safeDI_A_MockConfiguration()))
		    }
		    return E.__safeDI_init(a: a, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_a = __safeDI_engineBuilder.a(SafeDIMockScope_Engine.a_Values())
		let a = Instantiator<A> {
		    __safeDI_a(up: __safeDI_engineBuilder_a, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(a: a))
		let c = Instantiator<C> {
		    __safeDI_c(up: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.c))
		}
		return Root(a: a, c: c)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachLapsOwnEngine_whenLabelSpellsNameOfLoopBuilder() async throws {
		// `T0` is built as `c` and as `e`, and holds a builder labeled `c_Instantiator__T0_builder`. Every `engine` is the one
		// of the place it is built at.
		let source = """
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
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "R", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		func __safeDI_c(up: SafeDIMockScope_Engine.T0_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let up_c = up.c(SafeDIMockScope_Engine.T0_Scope.c_Values())
		    let c = Instantiator<T1> {
		        __safeDI_c_(up: up_c, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c))
		    }
		    let up_c_Instantiator__T0_builder = up.c_Instantiator__T0_builder(SafeDIMockScope_Engine.T0_Scope.c_Instantiator__T0_builder_Values(c: c))
		    let c_Instantiator__T0_builder = Instantiator<Z> {
		        __safeDI_c_Instantiator__T0_builder(up: up_c_Instantiator__T0_builder, safeDIBuilder: __safeDI_entered.configuration.c_Instantiator__T0_builder)
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.T0_Scope.engine_Values(c: c, c_Instantiator__T0_builder: c_Instantiator__T0_builder))
		    return T0.__safeDI_init(c: c, engine: engine, c_Instantiator__T0_builder: c_Instantiator__T0_builder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c_(up: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, __safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let c = Instantiator<T0> {
		        __safeDI_c(up: up.c(SafeDIMockScope_Engine.T1_Scope.c_Values()), __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T0_MockConfiguration(), nearestOfType: true))
		    }
		    return T1.__safeDI_init(c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c_Instantiator__T0_builder(up: SafeDIMockScope_Engine.Z_Scope.__safeDI_Builder<Engine>, safeDIBuilder: ((Engine) -> Z)?) -> Z {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.Z_Scope.engine_Values())
		    return if let safeDIBuilder { safeDIBuilder(engine) } else { Z(engine: engine) }
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values())
		let c = Instantiator<T0> {
		    __safeDI_c(up: __safeDI_engineBuilder_c, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.c, nearestOfType: true))
		}
		let __safeDI_engineBuilder_e = __safeDI_engineBuilder.e(SafeDIMockScope_Engine.e_Values(c: c))
		let e = Instantiator<T0> {
		    __safeDI_c(up: __safeDI_engineBuilder_e, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.e))
		}
		return R(c: c, e: e)
		""")
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInT0(_ route: String) -> R.SafeDIMockScope_Engine.T0_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInT1("\\(route).c") }, c_Instantiator__T0_builder: { _ in engineInZ("\\(route).z") }, engine: { _ in Engine(route: route) })
		}
		func engineInT1(_ route: String) -> R.SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInT0("\\(route).c") })
		}
		func engineInZ(_ route: String) -> R.SafeDIMockScope_Engine.Z_Scope.__safeDI_Builder<Engine> {
		    .init(engine: { _ in Engine(route: route) })
		}
		let root = R.__safeDI_mock(engineBuilder: .init(c: { _ in engineInT0("c") }, e: { _ in engineInT0("e") }))
		print(root.c.instantiate().engine.route)
		print(root.e.instantiate().c_Instantiator__T0_builder.instantiate().engine.route)
		let again = root.c.instantiate().c.instantiate().c.instantiate()
		print(again.engine.route)
		print(again.c_Instantiator__T0_builder.instantiate().engine.route)
		""")
		#expect(routes == nil || routes == """
		c
		e.z
		c.c.c
		c.c.c.z

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachLapsOwnValues_whenLoopTakesBuildersOfTwoTypes() async throws {
		// `mock()` takes a builder of `Engine` and one of `Other`, and both pass through the whole loop. Every `engine` and
		// `other` is the one of the place it is built at.
		let source = """
		public final class Other: Sendable {
		    public init(route: String) {
		        self.route = route
		    }

		    public let route: String
		}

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
		"""
		let mockFiles = try await mockFiles(of: source)
		#expect(Self.bodyOfLoops(of: "Root", in: mockFiles) == """
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		func __safeDI_d(up: SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine>, up_above: SafeDIMockScope_Other.T1_Scope.__safeDI_Builder<Other>, __safeDI_entered: __safeDI_Entered<__safeDI_T1_MockConfiguration>) -> T1 {
		    let up_above_d = up_above.d(SafeDIMockScope_Other.T1_Scope.d_Values())
		    let up_d = up.d(SafeDIMockScope_Engine.T1_Scope.d_Values())
		    let d = Instantiator<T0> {
		        __safeDI_d_(up: up_d, up_above: up_above_d, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.d, nearestOfType: true))
		    }
		    let up_above_c = up_above.c(SafeDIMockScope_Other.T1_Scope.c_Values(d: d))
		    let up_c = up.c(SafeDIMockScope_Engine.T1_Scope.c_Values(d: d))
		    let c = Instantiator<T1> {
		        __safeDI_d(up: up_c, up_above: up_above_c, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_T1_MockConfiguration(), nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.T1_Scope.engine_Values(d: d, c: c))
		    return T1.__safeDI_init(d: d, c: c, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d_(up: SafeDIMockScope_Engine.T0_Scope.__safeDI_Builder<Engine>, up_above: SafeDIMockScope_Other.T0_Scope.__safeDI_Builder<Other>, __safeDI_entered: __safeDI_Entered<__safeDI_T0_MockConfiguration>) -> T0 {
		    let up_above_c = up_above.c(SafeDIMockScope_Other.T0_Scope.c_Values())
		    let up_c = up.c(SafeDIMockScope_Engine.T0_Scope.c_Values())
		    let c = Instantiator<T0> {
		        __safeDI_d_(up: up_c, up_above: up_above_c, __safeDI_entered: __safeDI_entered.entering(5, __safeDI_T0_MockConfiguration(), nearestOfType: true))
		    }
		    let up_above_d = up_above.d(SafeDIMockScope_Other.T0_Scope.d_Values(c: c))
		    let up_d = up.d(SafeDIMockScope_Engine.T0_Scope.d_Values(c: c))
		    let d = Instantiator<T2> {
		        __safeDI_d_3(up: up_d, up_above: up_above_d, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.d, nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.T0_Scope.engine_Values(c: c, d: d))
		    return T0.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_d_3(up: SafeDIMockScope_Engine.T2_Scope.__safeDI_Builder<Engine>, up_above: SafeDIMockScope_Other.T2_Scope.__safeDI_Builder<Other>, __safeDI_entered: __safeDI_Entered<__safeDI_T2_MockConfiguration>) -> T2 {
		    let up_above_c = up_above.c(SafeDIMockScope_Other.T2_Scope.c_Values())
		    let up_c = up.c(SafeDIMockScope_Engine.T2_Scope.c_Values())
		    let c = Instantiator<T3> {
		        __safeDI_c(up: up_c, up_above: up_above_c, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.c, nearestOfType: true))
		    }
		    let up_above_d = up_above.d(SafeDIMockScope_Other.T2_Scope.d_Values(c: c))
		    let up_d = up.d(SafeDIMockScope_Engine.T2_Scope.d_Values(c: c))
		    let d = Instantiator<T3> {
		        __safeDI_c(up: up_d, up_above: up_above_d, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.d, nearestOfType: true))
		    }
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.T2_Scope.engine_Values(c: c, d: d))
		    return T2.__safeDI_init(c: c, d: d, engine: engine, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		func __safeDI_c(up: SafeDIMockScope_Engine.T3_Scope.__safeDI_Builder<Engine>, up_above: SafeDIMockScope_Other.T3_Scope.__safeDI_Builder<Other>, __safeDI_entered: __safeDI_Entered<__safeDI_T3_MockConfiguration>) -> T3 {
		    let engine: Engine = up.engine(SafeDIMockScope_Engine.T3_Scope.engine_Values())
		    let up_above_d = up_above.d(SafeDIMockScope_Other.T3_Scope.d_Values(engine: engine))
		    let up_d = up.d(SafeDIMockScope_Engine.T3_Scope.d_Values(engine: engine))
		    let d = Instantiator<T2> {
		        __safeDI_d_3(up: up_d, up_above: up_above_d, __safeDI_entered: __safeDI_entered.entering(4, __safeDI_T2_MockConfiguration(), nearestOfType: true))
		    }
		    let other: Other = up_above.other(SafeDIMockScope_Other.T3_Scope.other_Values(engine: engine, d: d))
		    let up_above_c = up_above.c(SafeDIMockScope_Other.T3_Scope.c_Values(engine: engine, d: d, other: other))
		    let up_c = up.c(SafeDIMockScope_Engine.T3_Scope.c_Values(engine: engine, d: d, other: other))
		    let c = Instantiator<T1> {
		        __safeDI_d(up: up_c, up_above: up_above_c, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_T1_MockConfiguration(), nearestOfType: true))
		    }
		    return T3.__safeDI_init(engine: engine, d: d, other: other, c: c, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		}
		let __safeDI_engineBuilder_d = __safeDI_engineBuilder.d(SafeDIMockScope_Engine.d_Values())
		let __safeDI_otherBuilder_d = __safeDI_otherBuilder.d(SafeDIMockScope_Other.d_Values())
		let d = Instantiator<T1> {
		    __safeDI_d(up: __safeDI_engineBuilder_d, up_above: __safeDI_otherBuilder_d, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.d))
		}
		let __safeDI_engineBuilder_c = __safeDI_engineBuilder.c(SafeDIMockScope_Engine.c_Values(d: d))
		let __safeDI_otherBuilder_c = __safeDI_otherBuilder.c(SafeDIMockScope_Other.c_Values(d: d))
		let c = Instantiator<T2> {
		    __safeDI_d_3(up: __safeDI_engineBuilder_c, up_above: __safeDI_otherBuilder_c, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.c))
		}
		return Root(d: d, c: c)
		""")
		let routes = try await printed(source: source, mockFiles: mockFiles, running: """
		func engineInT0(_ route: String) -> Root.SafeDIMockScope_Engine.T0_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInT0("\\(route).c") }, d: { _ in engineInT2("\\(route).d") }, engine: { _ in Engine(route: route) })
		}
		func engineInT1(_ route: String) -> Root.SafeDIMockScope_Engine.T1_Scope.__safeDI_Builder<Engine> {
		    .init(d: { _ in engineInT0("\\(route).d") }, c: { _ in engineInT1("\\(route).c") }, engine: { _ in Engine(route: route) })
		}
		func engineInT2(_ route: String) -> Root.SafeDIMockScope_Engine.T2_Scope.__safeDI_Builder<Engine> {
		    .init(c: { _ in engineInT3("\\(route).c") }, d: { _ in engineInT3("\\(route).d") }, engine: { _ in Engine(route: route) })
		}
		func engineInT3(_ route: String) -> Root.SafeDIMockScope_Engine.T3_Scope.__safeDI_Builder<Engine> {
		    .init(engine: { _ in Engine(route: route) }, d: { _ in engineInT2("\\(route).d") }, c: { _ in engineInT1("\\(route).c") })
		}
		func otherInT0(_ route: String) -> Root.SafeDIMockScope_Other.T0_Scope.__safeDI_Builder<Other> {
		    .init(c: { _ in otherInT0("\\(route).c") }, d: { _ in otherInT2("\\(route).d") })
		}
		func otherInT1(_ route: String) -> Root.SafeDIMockScope_Other.T1_Scope.__safeDI_Builder<Other> {
		    .init(d: { _ in otherInT0("\\(route).d") }, c: { _ in otherInT1("\\(route).c") })
		}
		func otherInT2(_ route: String) -> Root.SafeDIMockScope_Other.T2_Scope.__safeDI_Builder<Other> {
		    .init(c: { _ in otherInT3("\\(route).c") }, d: { _ in otherInT3("\\(route).d") })
		}
		func otherInT3(_ route: String) -> Root.SafeDIMockScope_Other.T3_Scope.__safeDI_Builder<Other> {
		    .init(d: { _ in otherInT2("\\(route).d") }, other: { _ in Other(route: route) }, c: { _ in otherInT1("\\(route).c") })
		}
		let root = Root.__safeDI_mock(engineBuilder: .init(d: { _ in engineInT1("d") }, c: { _ in engineInT2("c") }), otherBuilder: .init(d: { _ in otherInT1("d") }, c: { _ in otherInT2("c") }))
		let first = root.c.instantiate().d.instantiate()
		print(first.engine.route, first.other.route)
		let again = root.d.instantiate().d.instantiate().d.instantiate().c.instantiate()
		print(again.engine.route, again.other.route)
		let later = again.c.instantiate().c.instantiate().d.instantiate().d.instantiate().d.instantiate()
		print(later.engine.route, later.other.route)
		""")
		#expect(routes == nil || routes == """
		c.d c.d
		d.d.d.c d.d.d.c
		d.d.d.c.c.c.d.d.d d.d.d.c.c.c.d.d.d

		""")
	}

	// MARK: Shapes

	enum GrowingLoop: CaseIterable {
		/// A ring of types that the mock enters at two of them.
		case ring
		/// A ring of types that the mock enters at each of them.
		case ringEnteredAtEveryType
		/// A type that builds many others, each of which builds it.
		case hub
		/// A ring in which each type declares a value that each reads through a child.
		case ringDeclaringMarks
		/// A ring in which each type forwards closures that the type it builds receives.
		case ringForwardingClosures
		/// A ring in which each type forwards more closures the larger the shape.
		case ringForwardingMoreClosures
		/// Mocks that enter one ring at the same two types.
		case mocksThatShareRing
		/// Rings that share no type.
		case separateRings

		/// The rings with two ways in, whose routes keep as many forms for each further type.
		static let ringsEnteredAtTwoTypes = [ring, ringDeclaringMarks, ringForwardingClosures]

		/// Growth debt: the steps that grow faster than the loop, each held to its counts at every size so that
		/// none gets worse.
		@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
		var growthDebt: [GenerationWork.Step: [Int]] {
			switch self {
			case .ring:
				// Each type of the loop is reached over both ways in, and each way is compared by the labels of the types above it.
				// What the later rounds hold is found, and the types beneath each place are listed, once for each type above.
				[
					.comparingFormsOfSeamWays: [1_019, 3_917, 15_329],
					.findingValuesOfLaterRounds: [208, 850, 3_430],
					.listingPlacesInTrees: [212, 716, 2_588],
				]
			case .ringDeclaringMarks:
				// As in `ring`.
				[
					.comparingFormsOfSeamWays: [1_082, 4_040, 15_572],
					.findingValuesOfLaterRounds: [208, 850, 3_430],
					.listingPlacesInTrees: [212, 716, 2_588],
				]
			case .ringForwardingClosures:
				// As in `ring`.
				[
					.comparingFormsOfSeamWays: [1_175, 4_071, 15_047],
					.findingValuesOfLaterRounds: [134, 558, 2_270],
					.listingPlacesInTrees: [107, 347, 1_211],
				]
			case .ringEnteredAtEveryType:
				// The mock's caller can leave the loop at each type for each way in, so as many ways as the types' square lead to the
				// types, and most steps look at each way once. The ways are compared by the labels of the types above them, which adds
				// another factor of the size: the cube, as 2.4.6’s time on this shape grows with it. A form of a label that is hashed
				// (`hashingFormsOfSeamWays`) is hashed once, however often the set of known forms grows. What lies on every way round to
				// a type is found once for the type, each time over the calls of the whole loop (`findingSeamReentrySteps`). What the
				// loop declares is listed once for each of its types (`collectingDeclarationsOfACycle`), and every call shares the list.
				// What is kept of each label (`keepingFormsOfSeamWays`) is kept once per way, until a place’s fields are read per declaring
				// type, in a small release after 2.4.7. The ways stay as many as the types’ square.
				[
					.answeringReadsFromAbove: [236, 614, 1_802],
					.collectingCycleReentriesFromFacts: [144, 576, 2_304],
					.collectingDeclarationsOfACycle: [120, 528, 2_208],
					.comparingFormsOfSeamWays: [7_427, 57_479, 451_343],
					.findingSeamReentrySteps: [864, 3_456, 13_824],
					.findingSeamRouteChildren: [600, 2_352, 9_312],
					.findingSeamWays: [144, 576, 2_304],
					.findingValuesOfLaterRounds: [1_156, 9_224, 73_744],
					.foldingPromotionRecordFacts: [582, 1_734, 5_766],
					.hashingFormsOfSeamWays: [657, 10_935, 101_907],
					.keepingFormsOfSeamWays: [1_860, 14_376, 79_872],
					.listingPlacesInTrees: [1_212, 8_328, 61_008],
					.makingDeclarationsPlacesLack: [247, 925, 3_577],
					.orderingRowsOfTypeBodies: [126, 396, 1_368],
					.readingPlacesOfEveryHoleType: [145, 577, 2_305],
					.walkingTreeForBuilders: [1_312, 5_212, 20_788],
				]
			case .hub:
				// Each type the hub builds leads back to the hub and from there to every other, so there are as many ways as in a ring
				// entered at every type, and as much to compare.
				[
					.answeringReadsFromAbove: [332, 944, 3_032],
					.collectingCycleReentriesFromFacts: [313, 1_201, 4_705],
					.collectingDeclarationsOfACycle: [145, 577, 2_305],
					.comparingFormsOfSeamWays: [7_769, 51_533, 371_477],
					.findingSeamReentrySteps: [1_216, 4_456, 16_984],
					.findingSeamRouteChildren: [962, 3_650, 14_210],
					.findingSeamWays: [169, 625, 2_401],
					.findingValuesOfLaterRounds: [300, 1_176, 4_656],
					.foldingPromotionRecordFacts: [1_017, 3_165, 10_917],
					.keepingFormsOfSeamWays: [2_354, 16_226, 69_556],
					.listingPlacesInTrees: [588, 2_328, 9_264],
					.makingDeclarationsPlacesLack: [336, 1_248, 4_800],
					.orderingRowsOfTypeBodies: [242, 770, 2_690],
					.readingPlacesOfEveryHoleType: [170, 626, 2_402],
					.walkingTreeForBuilders: [1_655, 6_179, 23_867],
				]
			case .ringForwardingMoreClosures, .mocksThatShareRing, .separateRings:
				[:]
			}
		}

		func sources(_ size: Int) -> [String] {
			switch self {
			case .ring:
				[SafeDIToolMockLoopVariantReentryTests.ring(of: size)]
			case .ringEnteredAtEveryType:
				[SafeDIToolMockLoopVariantReentryTests.ring(of: size, enteredAt: size)]
			case .hub:
				[SafeDIToolMockLoopVariantReentryTests.hub(of: size)]
			case .ringDeclaringMarks:
				[SafeDIToolMockLoopVariantReentryTests.ringDeclaringMarks(of: size)]
			case .ringForwardingClosures:
				[SafeDIToolMockLoopVariantReentryTests.ringForwardingClosures(of: size, closureCount: 4)]
			case .ringForwardingMoreClosures:
				[SafeDIToolMockLoopVariantReentryTests.ringForwardingClosures(of: 6, closureCount: size)]
			case .mocksThatShareRing:
				[SafeDIToolMockLoopVariantReentryTests.ring(of: 6)] + SafeDIToolMockLoopVariantReentryTests.rootsEnteringRing(count: size)
			case .separateRings:
				(0..<size).map { SafeDIToolMockLoopVariantReentryTests.ring(of: 4, typePrefix: "Ring\($0)") }
			}
		}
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

	/// `count` more mocks that enter a ring at the two types its `Root` does.
	private static func rootsEnteringRing(count: Int) -> [String] {
		(1...count).map { index in
			seamFixtureType(named: "Root\(index)", declarations: ["@Instantiated public let t0: Instantiator<T0>", "@Instantiated public let t1: Instantiator<T1>"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
		}
	}

	/// The steps of each kind `generate` counts over `sources`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsByKind(generating sources: [String]) async throws -> [GenerationWork.Step: Int] {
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
		return Dictionary(workTotals.recorded.map { ($0.step, $0.elementCount) }, uniquingKeysWith: +)
	}

	/// How many lines the body of `Root`'s mock has from its loop's functions on.
	private mutating func linesInBody(generating source: String) async throws -> Int {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Engine.swift": Self.engine, "Types.swift": source], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		let generatedFiles = try #require(output.generatedFiles)
		return try #require(Self.bodyOfLoops(of: "Root", in: generatedFiles)).components(separatedBy: "\n").count
	}

	/// The statements of the function that builds `root`'s mock, after the declarations every mock with a loop starts with.
	private static func bodyOfLoops(of root: String, in mockFiles: [String: String]) -> String? {
		guard let mock = mockFiles.values.first(where: { $0.contains("\nextension \(root) {\n    nonisolated public enum ") }) else { return nil }
		let lines = mock.components(separatedBy: "\n")
		guard let first = lines.firstIndex(where: { $0.hasPrefix("        let __safeDI_entered") }),
		      let last = lines[first...].firstIndex(of: "    }")
		else { return nil }
		return lines[first..<last].map { $0.hasPrefix("        ") ? String($0.dropFirst(8)) : $0 }.joined(separator: "\n")
	}
}
