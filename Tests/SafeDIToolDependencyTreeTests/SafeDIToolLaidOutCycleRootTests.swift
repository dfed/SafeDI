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

/// The code a production root that reaches a cycle is laid out with from its node records: one function per body,
/// declared in the root's body, called at each call place. Each test pins that the root is laid out from its records,
/// and the file they write.
struct SafeDIToolLaidOutCycleRootTests: ~Copyable {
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
	mutating func generate_declaresOneFunctionPerBody_whenScreensOpenEachOther() async throws {
		// `Screen` and `Next` open each other beneath `Shell`, which is on no cycle: the plan has one body of each, whose
		// functions capture what their trees read from above, `clock`, which every call resolves to the root's.
		try await generate(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let clock: Clock
		    @Instantiated let shell: Shell
		    public init(clock: Clock, shell: Shell) { self.clock = clock; self.shell = shell }
		}

		@Instantiable public final class Clock: Instantiable { public init() {} }

		@Instantiable public final class Shell: Instantiable {
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
		}

		@Instantiable public final class Screen: Instantiable {
		    @Received let clock: Clock
		    @Instantiated let nextBuilder: Instantiator<Next>
		    public init(clock: Clock, nextBuilder: Instantiator<Next>) { self.clock = clock; self.nextBuilder = nextBuilder }
		}

		@Instantiable public final class Next: Instantiable {
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
		}
		""")

		#expect(rootsLaidOutFromNodeRecords == ["Root"])
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let clock = Clock()
		        func __safeDI_screenBuilder() -> Screen {
		            let nextBuilder = Instantiator<Next>(__safeDI_nextBuilder)
		            return Screen(clock: clock, nextBuilder: nextBuilder)
		        }
		        func __safeDI_nextBuilder() -> Next {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Next(screenBuilder: screenBuilder)
		        }
		        func __safeDI_shell() -> Shell {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Shell(screenBuilder: screenBuilder)
		        }
		        let shell: Shell = __safeDI_shell()
		        self.init(clock: clock, shell: shell)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNothingForLabelOnlyIfAvailable_whenRootBuildsTypeOnCycleTwiceBeneathDeclarationOfLabelsOtherType() async throws {
		// `Root` builds `Middle` as `t0` and again as `t1`, and `Loop`, on `Middle`'s cycle, receives a `Loop` named `t0` only
		// if available: `Root`'s `t0` is a `Middle`, so every read of it is `nil`. The `Middle` that `Loop`'s function builds
		// again beneath `t1` reads no `t0` itself, its `Loop` a call of the function declared above: what `t0` resolves to
		// there, `Root`'s, is handed to no read, so `Middle`'s function takes no `t0`, and the root is laid out.
		try await generate(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let t0: Middle
		    @Instantiated let t1: Middle
		    public init(t0: Middle, t1: Middle) { self.t0 = t0; self.t1 = t1 }
		}

		@Instantiable public final class Middle: Instantiable {
		    @Instantiated(fulfilledByType: "Loop", erasedToConcreteExistential: true) let anyLoopBuilder: ErasedInstantiator<(), AnyLoop>
		    public init(anyLoopBuilder: ErasedInstantiator<(), AnyLoop>) { self.anyLoopBuilder = anyLoopBuilder }
		}

		@Instantiable public final class Loop: Instantiable {
		    @Instantiated(fulfilledByType: "Middle", erasedToConcreteExistential: true) let anyMiddleBuilder: ErasedInstantiator<(), AnyMiddle>
		    @Received(onlyIfAvailable: true) let t0: Loop?
		    public init(anyMiddleBuilder: ErasedInstantiator<(), AnyMiddle>, t0: Loop?) { self.anyMiddleBuilder = anyMiddleBuilder; self.t0 = t0 }
		}

		public final class AnyLoop: Sendable { public init(_ loop: Loop) { fatalError("SafeDI doesn't inspect the initializer body") } }

		public final class AnyMiddle: Sendable { public init(_ middle: Middle) { fatalError("SafeDI doesn't inspect the initializer body") } }
		""")

		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t0() -> Middle {
		            let anyLoopBuilder = ErasedInstantiator<(), AnyLoop> {
		                AnyLoop(__safeDI_anyLoopBuilder())
		            }
		            return Middle(anyLoopBuilder: anyLoopBuilder)
		        }
		        func __safeDI_anyLoopBuilder() -> Loop {
		            let anyMiddleBuilder = ErasedInstantiator<(), AnyMiddle> {
		                AnyMiddle(__safeDI_t0())
		            }
		            return Loop(anyMiddleBuilder: anyMiddleBuilder, t0: nil)
		        }
		        let t0: Middle = __safeDI_t0()
		        let t1: Middle = __safeDI_t0()
		        self.init(t0: t0, t1: t1)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionSendable_whenItIsCalledInsideSendableFunction() async throws {
		// `Next` is built in a `@Sendable` function, from which its body calls `Screen`'s: both functions are `@Sendable`,
		// and `Shell`'s, which calls `Screen`'s outside every `@Sendable` function, is not.
		try await generate(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let shell: Shell
		    public init(shell: Shell) { self.shell = shell }
		}

		@Instantiable public final class Shell: Instantiable {
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
		}

		@Instantiable public final class Screen: Instantiable {
		    @Instantiated let nextBuilder: SendableInstantiator<Next>
		    public init(nextBuilder: SendableInstantiator<Next>) { self.nextBuilder = nextBuilder }
		}

		@Instantiable public final class Next: Instantiable {
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
		}
		""")

		#expect(rootsLaidOutFromNodeRecords == ["Root"])
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            let nextBuilder = SendableInstantiator<Next>(__safeDI_nextBuilder)
		            return Screen(nextBuilder: nextBuilder)
		        }
		        @Sendable nonisolated func __safeDI_nextBuilder() -> Next {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Next(screenBuilder: screenBuilder)
		        }
		        func __safeDI_shell() -> Shell {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Shell(screenBuilder: screenBuilder)
		        }
		        let shell: Shell = __safeDI_shell()
		        self.init(shell: shell)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresParameterEscaping_whenBodyOnlyPassesOnTypealiasedClosureItsTreeTakesEscaping() async throws {
		// `A` only passes `callback` on to `B`, whose initializer takes it `@escaping`: SafeDI cannot see that `Callback` is a
		// function type, so `A`'s function learns it from the tree it builds, which a call place of `B` stands for.
		try await generate(of: """
		public typealias Callback = () -> Void

		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let sessionBuilder: Instantiator<Session>
		    public init(sessionBuilder: Instantiator<Session>) { self.sessionBuilder = sessionBuilder }
		}

		@Instantiable public final class Session: Instantiable {
		    @Forwarded let callback: Callback
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(callback: @escaping Callback, aBuilder: Instantiator<A>) { self.callback = callback; self.aBuilder = aBuilder }
		}

		@Instantiable public final class A: Instantiable {
		    @Instantiated let bBuilder: Instantiator<B>
		    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
		}

		@Instantiable public final class B: Instantiable {
		    @Received let callback: Callback
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(callback: @escaping Callback, aBuilder: Instantiator<A>) { self.callback = callback; self.aBuilder = aBuilder }
		}
		""")

		#expect(rootsLaidOutFromNodeRecords == ["Root"])
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_aBuilder(callback: @escaping Callback) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(callback: callback)
		            }
		            return A(bBuilder: bBuilder)
		        }
		        func __safeDI_bBuilder(callback: @escaping Callback) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(callback: callback)
		            }
		            return B(callback: callback, aBuilder: aBuilder)
		        }
		        func __safeDI_sessionBuilder(callback: @escaping Callback) -> Session {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(callback: callback)
		            }
		            return Session(callback: callback, aBuilder: aBuilder)
		        }
		        let sessionBuilder = Instantiator<Session> {
		            __safeDI_sessionBuilder(callback: $0)
		        }
		        self.init(sessionBuilder: sessionBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsRenameSourceFirst_whenCalledTreeRequiresRenameOnlyIfAvailable() async throws {
		// `Detail` requires `y`, which `Screen` renames from `x` only if available, so `x` is built before `screenBuilder`,
		// as today: `X` is passed `nil` for the builder it receives only if available, and `Screen` and `Detail` read `x`.
		try await generate(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public init(x: X, screenBuilder: Instantiator<Screen>) { self.x = x; self.screenBuilder = screenBuilder }
		}

		@Instantiable public final class X: Instantiable {
		    @Received(onlyIfAvailable: true) let screenBuilder: Instantiator<Screen>?
		    public init(screenBuilder: Instantiator<Screen>?) { self.screenBuilder = screenBuilder }
		}

		@Instantiable public final class Screen: Instantiable {
		    @Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let y: X?
		    @Instantiated let nextBuilder: Instantiator<Next>
		    @Instantiated let detailBuilder: Instantiator<Detail>
		    public init(y: X?, nextBuilder: Instantiator<Next>, detailBuilder: Instantiator<Detail>) { self.y = y; self.nextBuilder = nextBuilder; self.detailBuilder = detailBuilder }
		}

		@Instantiable public final class Detail: Instantiable {
		    @Received let y: X?
		    public init(y: X?) { self.y = y }
		}

		@Instantiable public final class Next: Instantiable {
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
		}
		""")

		#expect(rootsLaidOutFromNodeRecords == ["Root"])
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let x = X(screenBuilder: nil)
		        func __safeDI_screenBuilder() -> Screen {
		            let y: X? = x // Declared as Screen.y
		            let nextBuilder = Instantiator<Next>(__safeDI_nextBuilder)
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(y: y)
		            }
		            return Screen(y: y, nextBuilder: nextBuilder, detailBuilder: detailBuilder)
		        }
		        func __safeDI_nextBuilder() -> Next {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Next(screenBuilder: screenBuilder)
		        }
		        func __safeDI_detailBuilder(y: X?) -> Detail {
		            Detail(y: y)
		        }
		        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		        self.init(x: x, screenBuilder: screenBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsFunctionOfRootsLazyValue_whenCycleClosesOnItBeneathFunctionOfSameLabel() async throws {
		// `Screen` builds a `page: Detail`, which closes on the root's lazy `page` beneath `Shell`'s `page: Panel`, whose
		// function is declared in the root's body under a name apart. The call builds `Detail`, never `Panel`.
		try await generate(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let page: LazilyInstantiated<Detail>
		    @Instantiated let shell: Shell
		    public init(page: LazilyInstantiated<Detail>, shell: Shell) { self.page = page; self.shell = shell }
		}

		@Instantiable public final class Shell: Instantiable {
		    @Instantiated let page: Panel
		    public init(page: Panel) { self.page = page }
		}

		@Instantiable public final class Panel: Instantiable {
		    @Instantiated let screen: Screen
		    public init(screen: Screen) { self.screen = screen }
		}

		@Instantiable public final class Screen: Instantiable {
		    @Instantiated let page: Detail
		    @Instantiated let nextBuilder: Instantiator<Next>
		    public init(page: Detail, nextBuilder: Instantiator<Next>) { self.page = page; self.nextBuilder = nextBuilder }
		}

		@Instantiable public final class Next: Instantiable {
		    @Instantiated let shell: Shell
		    public init(shell: Shell) { self.shell = shell }
		}

		@Instantiable public final class Detail: Instantiable {
		    @Instantiated let footer: Footer
		    public init(footer: Footer) { self.footer = footer }
		}

		@Instantiable public final class Footer: Instantiable {
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
		}
		""")

		#expect(rootsLaidOutFromNodeRecords == ["Root"])
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_page() -> Detail {
		            let footer: Footer = __safeDI_footer()
		            return Detail(footer: footer)
		        }
		        func __safeDI_footer() -> Footer {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Footer(screenBuilder: screenBuilder)
		        }
		        func __safeDI_screenBuilder() -> Screen {
		            let page: Detail = __safeDI_page()
		            let nextBuilder = Instantiator<Next>(__safeDI_nextBuilder)
		            return Screen(page: page, nextBuilder: nextBuilder)
		        }
		        func __safeDI_nextBuilder() -> Next {
		            let shell: Shell = __safeDI_shell()
		            return Next(shell: shell)
		        }
		        func __safeDI_shell() -> Shell {
		            let page: Panel = __safeDI_page_()
		            return Shell(page: page)
		        }
		        func __safeDI_page_() -> Panel {
		            let screen: Screen = __safeDI_screenBuilder()
		            return Panel(screen: screen)
		        }
		        let page = LazilyInstantiated<Detail>(__safeDI_page)
		        let shell: Shell = __safeDI_shell()
		        self.init(page: page, shell: shell)
		    }
		}
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
	/// The files the last run of `generate(of:)` generated, by name, and the roots it laid out from their node records,
	/// in report order.
	private var generatedFiles = [String: String]()
	private var rootsLaidOutFromNodeRecords = [String]()

	/// Generates from `swiftFileContent`, keeping the files it generated and the roots it laid out from their node records.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generate(of swiftFileContent: String) async throws {
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { report in
			reportContinuation.yield(report)
		}) {
			try await executeSafeDIToolTest(
				swiftFileContent: [swiftFileContent],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		reportContinuation.finish()
		generatedFiles = output.generatedFiles ?? [:]
		rootsLaidOutFromNodeRecords = []
		for await report in reportStream where report.isLaidOutFromNodeRecords {
			rootsLaidOutFromNodeRecords.append(report.root)
		}
	}
}
