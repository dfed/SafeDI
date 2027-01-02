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
@testable import SafeDIToolTestSupport

/// `House` opens `Hall` directly and through `Passage`. `Hall` holds `Porch`, a library type of another module, whose place `Pole`
/// fills, and `Pole` opens `Hall` again. Where `Pole` opens `Porch` again too, through a `Sendable` builder, `House`’s direct way
/// needs a member for the plain level of `Hall` as the way through `Passage` does.
struct SafeDIToolLibraryLoopOpenedDirectlyTests: ~Copyable {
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

	@Test(arguments: Loop.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenHouseOpensLoopDirectlyAndThroughPassage(loop: Loop, reversed: Bool) async throws {
		let app = loop.app
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	/// `House`’s levels that aren’t `Sendable` have a member for `hall` beside the one for `passage`, so `House` asks for a plain
	/// builder too. The initializer without it, for code people write, stays and hands on the `Sendable` one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksForPlainBuilderAndKeepsInitializerWithoutIt_whenHouseOpensLoopDirectlyAndThroughPassage() async throws {
		var loop = Loop(testDescription: "initializers for code people write")
		loop.configuresPlainInitializers = true
		let output = try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Houses"]?.generatedFiles["Houses.swift"] == generatedFileHeader + """
		#if canImport(Porches)
		import Porches
		#endif

		extension House {
		    nonisolated public enum SafeDIScope_WindowOptional {
		        nonisolated public struct hall_Values {}

		        nonisolated public struct passage_Values {
		            public let hall: Hall
		        }

		        nonisolated public enum Hall_Scope {
		            nonisolated public struct porch_postBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let porch_postBuilder: (porch_postBuilder_Values) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(porch_postBuilder: @escaping (porch_postBuilder_Values) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.porch_postBuilder = porch_postBuilder
		                }
		            }
		        }

		        nonisolated public enum Passage_Scope {
		            nonisolated public struct hall_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let hall: (hall_Values) -> SafeDIScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hall: @escaping (hall_Values) -> SafeDIScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hall = hall
		                }
		            }
		        }

		        nonisolated public enum Pole_Scope {
		            nonisolated public struct window_Values {
		                public let lamp: Lamp
		                public let porch: SendableInstantiator<Porch>
		                public let hall: Instantiator<Hall>
		            }

		            nonisolated public struct hall_Values {
		                public let lamp: Lamp
		                public let porch: SendableInstantiator<Porch>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let window: (window_Values) -> __safeDI_Built
		                public let hall: (hall_Values) -> SafeDIScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(window: @escaping (window_Values) -> __safeDI_Built, hall: @escaping (hall_Values) -> SafeDIScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.window = window
		                    self.hall = hall
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let hall: (hall_Values) -> SafeDIScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>
		            public let passage: (passage_Values) -> SafeDIScope_WindowOptional.Passage_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(hall: @escaping (hall_Values) -> SafeDIScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>, passage: @escaping (passage_Values) -> SafeDIScope_WindowOptional.Passage_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.hall = hall
		                self.passage = passage
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_WindowOptional {
		        nonisolated public struct hall_Sendable_Values: Sendable {}

		        nonisolated public struct passage_Sendable_Values: Sendable {}

		        nonisolated public enum Hall_Scope {
		            nonisolated public struct porch_postBuilder_Values: Sendable { public init() {} }

		            nonisolated public struct porch_postBuilder_Sendable_Values: Sendable { public init() {} }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let porch_postBuilder: @Sendable (porch_postBuilder_Values) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let porch_postBuilder_Sendable: @Sendable (porch_postBuilder_Sendable_Values) -> SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(porch_postBuilder: @escaping @Sendable (porch_postBuilder_Values) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built>>, porch_postBuilder_Sendable: @escaping @Sendable (porch_postBuilder_Sendable_Values) -> SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.porch_postBuilder = porch_postBuilder
		                    self.porch_postBuilder_Sendable = porch_postBuilder_Sendable
		                }
		            }
		        }

		        nonisolated public enum Passage_Scope {
		            nonisolated public struct hall_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let hall_Sendable: @Sendable (hall_Sendable_Values) -> SafeDISendableScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hall_Sendable: @escaping @Sendable (hall_Sendable_Values) -> SafeDISendableScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hall_Sendable = hall_Sendable
		                }
		            }
		        }

		        nonisolated public enum Pole_Scope {
		            nonisolated public struct hall_Sendable_Values: Sendable {}

		            nonisolated public struct porch_postBuilder_Values: Sendable { public init() {} }

		            nonisolated public struct porch_postBuilder_Sendable_Values: Sendable { public init() {} }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let hall_Sendable: @Sendable (hall_Sendable_Values) -> SafeDISendableScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>
		                public let porch_postBuilder: @Sendable (porch_postBuilder_Values) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let porch_postBuilder_Sendable: @Sendable (porch_postBuilder_Sendable_Values) -> SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(hall_Sendable: @escaping @Sendable (hall_Sendable_Values) -> SafeDISendableScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>, porch_postBuilder: @escaping @Sendable (porch_postBuilder_Values) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built>>, porch_postBuilder_Sendable: @escaping @Sendable (porch_postBuilder_Sendable_Values) -> SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.hall_Sendable = hall_Sendable
		                    self.porch_postBuilder = porch_postBuilder
		                    self.porch_postBuilder_Sendable = porch_postBuilder_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let hall_Sendable: @Sendable (hall_Sendable_Values) -> SafeDISendableScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>
		            public let passage_Sendable: @Sendable (passage_Sendable_Values) -> SafeDISendableScope_WindowOptional.Passage_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(hall_Sendable: @escaping @Sendable (hall_Sendable_Values) -> SafeDISendableScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built>, passage_Sendable: @escaping @Sendable (passage_Sendable_Values) -> SafeDISendableScope_WindowOptional.Passage_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.hall_Sendable = hall_Sendable
		                self.passage_Sendable = passage_Sendable
		            }
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(windowOptionalBuilder: @escaping () -> (any Window)?, windowOptionalSendableBuilder: @escaping @Sendable () -> (any Window)?) {
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDIScope_WindowOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDIScope_WindowOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(hall: { _ in __safeDI_noScope_House_SafeDIScope_WindowOptional_Hall_Scope(__safeDI_builder) }, passage: { _ in __safeDI_noScope_House_SafeDIScope_WindowOptional_Passage_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDIScope_WindowOptional_Hall_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDIScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(porch_postBuilder: { _ in __safeDI_noScope_Porch_SafeDICarrierScope_Post({ __safeDI_noScope_House_SafeDIScope_WindowOptional_Pole_Scope(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Porch_SafeDICarrierScope_Post<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<__safeDI_Built> {
		            .init(post: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDIScope_WindowOptional_Pole_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(window: { _ in __safeDI_builder() }, hall: { _ in __safeDI_noScope_House_SafeDIScope_WindowOptional_Hall_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDIScope_WindowOptional_Passage_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDIScope_WindowOptional.Passage_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(hall: { _ in __safeDI_noScope_House_SafeDIScope_WindowOptional_Hall_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDISendableScope_WindowOptional<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDISendableScope_WindowOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(hall_Sendable: { _ in __safeDI_noScope_House_SafeDISendableScope_WindowOptional_Hall_Scope(__safeDI_builder) }, passage_Sendable: { _ in __safeDI_noScope_House_SafeDISendableScope_WindowOptional_Passage_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDISendableScope_WindowOptional_Hall_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDISendableScope_WindowOptional.Hall_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(porch_postBuilder: { _ in __safeDI_noScope_Porch_SafeDICarrierScope_Post({ __safeDI_noScope_House_SafeDIScope_WindowOptional_Pole_Scope(__safeDI_builder) }) }, porch_postBuilder_Sendable: { _ in __safeDI_noScope_House_SafeDISendableScope_WindowOptional_Pole_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDISendableScope_WindowOptional_Pole_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(hall_Sendable: { _ in __safeDI_noScope_House_SafeDISendableScope_WindowOptional_Hall_Scope(__safeDI_builder) }, porch_postBuilder: { _ in __safeDI_noScope_Porch_SafeDICarrierScope_Post({ __safeDI_noScope_House_SafeDIScope_WindowOptional_Pole_Scope(__safeDI_builder) }) }, porch_postBuilder_Sendable: { _ in __safeDI_noScope_House_SafeDISendableScope_WindowOptional_Pole_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDISendableScope_WindowOptional_Passage_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDISendableScope_WindowOptional.Passage_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(hall_Sendable: { _ in __safeDI_noScope_House_SafeDISendableScope_WindowOptional_Hall_Scope(__safeDI_builder) })
		        }
		        self.init(__safeDI_windowOptionalBuilder: __safeDI_noScope_House_SafeDIScope_WindowOptional(windowOptionalBuilder), __safeDI_windowOptionalSendableBuilder: __safeDI_noScope_House_SafeDISendableScope_WindowOptional(windowOptionalSendableBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_windowOptionalBuilder: SafeDIScope_WindowOptional.__safeDI_Builder<(any Window)?>, __safeDI_windowOptionalSendableBuilder: SafeDISendableScope_WindowOptional.__safeDI_Builder<(any Window)?>) {
		        @inline(never) func __safeDI_hall(up: SafeDIScope_WindowOptional.Hall_Scope.__safeDI_Builder<(any Window)?>, up_above: SafeDISendableScope_WindowOptional.Hall_Scope.__safeDI_Builder<(any Window)?>) -> Hall {
		            let porch: Porch = __safeDI_porch(up: up.porch_postBuilder(SafeDIScope_WindowOptional.Hall_Scope.porch_postBuilder_Values()), up_above: up_above.porch_postBuilder_Sendable(SafeDISendableScope_WindowOptional.Hall_Scope.porch_postBuilder_Sendable_Values()))
		            return Hall(porch: porch)
		        }
		        @inline(never) func __safeDI_porch(up: __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>>, up_above: SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>) -> Porch {
		            _ = Porch.__safeDI_Porch_C299A61A150EFF3B.self // If this line does not compile, compile the code SafeDI generates for module Porches into Porches: under Bazel, add Porches’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Porch(__safeDI_postBuilder: __safeDI_postBuilder(up: up, up_above: up_above))
		        }
		        @inline(never) func __safeDI_postBuilder(up: __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>>, up_above: SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<any Post> {
		            .init(post: { __safeDI_post(up: up.post(), up_above: up_above) })
		        }
		        @inline(never) func __safeDI_post(up: SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>, up_above: SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>) -> Pole {
		            let lamp = Lamp()
		            let up_above_porch_postBuilder = up_above.porch_postBuilder
		            let up_above_porch_postBuilder_Sendable = up_above.porch_postBuilder_Sendable
		            let porch = SendableInstantiator<Porch> {
		                __safeDI_porch_(up: up_above_porch_postBuilder(SafeDISendableScope_WindowOptional.Pole_Scope.porch_postBuilder_Values()), up_above: up_above_porch_postBuilder_Sendable(SafeDISendableScope_WindowOptional.Pole_Scope.porch_postBuilder_Sendable_Values()))
		            }
		            let up_above_hall_Sendable = up_above.hall_Sendable(SafeDISendableScope_WindowOptional.Pole_Scope.hall_Sendable_Values())
		            let up_hall = up.hall(SafeDIScope_WindowOptional.Pole_Scope.hall_Values(lamp: lamp, porch: porch))
		            let hall = Instantiator<Hall> {
		                __safeDI_hall(up: up_hall, up_above: up_above_hall_Sendable)
		            }
		            let window: (any Window)? = up.window(SafeDIScope_WindowOptional.Pole_Scope.window_Values(lamp: lamp, porch: porch, hall: hall))
		            return Pole(window: window, lamp: lamp, hall: hall, porch: porch)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_porch_(up: __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>>, up_above: SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>) -> Porch {
		            _ = Porch.__safeDI_Porch_C299A61A150EFF3B.self // If this line does not compile, compile the code SafeDI generates for module Porches into Porches: under Bazel, add Porches’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Porch(__safeDI_postBuilder: __safeDI_postBuilder_(up: up, up_above: up_above))
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_postBuilder_(up: __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>>, up_above: SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<any Post> {
		            .init(post: { __safeDI_post_(up: up.post(), up_above: up_above) })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_post_(up: SafeDIScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>, up_above: SafeDISendableScope_WindowOptional.Pole_Scope.__safeDI_Builder<(any Window)?>) -> Pole {
		            let lamp = Lamp()
		            let up_above_porch_postBuilder = up_above.porch_postBuilder
		            let up_above_porch_postBuilder_Sendable = up_above.porch_postBuilder_Sendable
		            let porch = SendableInstantiator<Porch> {
		                __safeDI_porch_(up: up_above_porch_postBuilder(SafeDISendableScope_WindowOptional.Pole_Scope.porch_postBuilder_Values()), up_above: up_above_porch_postBuilder_Sendable(SafeDISendableScope_WindowOptional.Pole_Scope.porch_postBuilder_Sendable_Values()))
		            }
		            let up_above_hall_Sendable = up_above.hall_Sendable(SafeDISendableScope_WindowOptional.Pole_Scope.hall_Sendable_Values())
		            let hall = Instantiator<Hall> {
		                __safeDI_hall_(up: up_above_hall_Sendable)
		            }
		            let window: (any Window)? = up.window(SafeDIScope_WindowOptional.Pole_Scope.window_Values(lamp: lamp, porch: porch, hall: hall))
		            return Pole(window: window, lamp: lamp, hall: hall, porch: porch)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_hall_(up: SafeDISendableScope_WindowOptional.Hall_Scope.__safeDI_Builder<(any Window)?>) -> Hall {
		            let porch: Porch = __safeDI_porch_(up: up.porch_postBuilder(SafeDISendableScope_WindowOptional.Hall_Scope.porch_postBuilder_Values()), up_above: up.porch_postBuilder_Sendable(SafeDISendableScope_WindowOptional.Hall_Scope.porch_postBuilder_Sendable_Values()))
		            return Hall(porch: porch)
		        }
		        let hall: Hall = __safeDI_hall(up: __safeDI_windowOptionalBuilder.hall(SafeDIScope_WindowOptional.hall_Values()), up_above: __safeDI_windowOptionalSendableBuilder.hall_Sendable(SafeDISendableScope_WindowOptional.hall_Sendable_Values()))
		        @inline(never) func __safeDI_passage(up: SafeDIScope_WindowOptional.Passage_Scope.__safeDI_Builder<(any Window)?>, up_above: SafeDISendableScope_WindowOptional.Passage_Scope.__safeDI_Builder<(any Window)?>) -> Passage {
		            let hall = Instantiator<Hall> {
		                __safeDI_hall(up: up.hall(SafeDIScope_WindowOptional.Passage_Scope.hall_Values()), up_above: up_above.hall_Sendable(SafeDISendableScope_WindowOptional.Passage_Scope.hall_Sendable_Values()))
		            }
		            return Passage(hall: hall)
		        }
		        let passage: Passage = __safeDI_passage(up: __safeDI_windowOptionalBuilder.passage(SafeDIScope_WindowOptional.passage_Values(hall: hall)), up_above: __safeDI_windowOptionalSendableBuilder.passage_Sendable(SafeDISendableScope_WindowOptional.passage_Sendable_Values()))
		        self.init(hall: hall, passage: passage)
		    }

		    /// For code you write that gives no `windowOptionalBuilder`: `windowOptionalSendableBuilder` also builds what `windowOptionalBuilder` would.
		    /// To give it, call the initializer that takes it.
		    public convenience init(windowOptionalSendableBuilder: @escaping @Sendable () -> (any Window)?) {
		        self.init(windowOptionalBuilder: windowOptionalSendableBuilder, windowOptionalSendableBuilder: windowOptionalSendableBuilder)
		    }
		}

		public typealias __safeDI_Houses_House = House

		extension House {
		    public enum __safeDI_House_6682FDF350E70AF7 {}
		}
		""")
	}

	/// `House` opens `Hall` under many labels. Each gets its member for the plain level once, when the first way through `Passage`
	/// shows that `Hall` has one.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsDeclarationsInProportionToTheirNumber_whenHouseOpensLoopUnderManyLabels() async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			var loop = Loop(testDescription: "\(count) labels")
			loop.house += (0..<count).map { "@Instantiated let hall\($0): Hall" }
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .readingPlacesOfEveryHoleType ? $0 + $1.elementCount : $0 })
		}
		// Whether a `@Sendable` function reads a level bound outside it takes a few more steps, as many whatever the number of labels.
		#expect(steps == [338, 546, 962])
	}

	/// `House` opens a loop at each of its types, so the app’s call of `House` has a level for each, and a level holds a field for
	/// each value that `House` makes before it: the fields grow with the square of the types, and so does the work. The order that
	/// `House`’s values are listed in is read for its bodies too, which adds as much for each further type.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsFieldsOfLibrarysPlaceInProportionToTheSquareOfItsTypes_whenHouseOpensLoopAtEveryType() async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			try await steps.append(work(by: .bindingTypeBodies, whenHouseOpensLoopAtEachOf: count))
		}
		#expect(steps == [361, 829, 2_341])
	}

	/// Each reader of a place’s fields makes their list anew. The app’s call of `House` asks two things of it for each level,
	/// where a field is declared and whether it is the library’s parameter, and makes it once for both.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_listsFieldsOfPlaceOnceForEachReader_whenHouseHasOnePlace() async throws {
		let listed = try await work(by: .listingFieldsOfEveryWay, whenHouseOpensLoopAtEachOf: 1)
		#expect(listed == 9)
	}

	// MARK: Loop

	/// The app’s `Pane` fills the window.
	struct Loop: CustomTestStringConvertible {
		let testDescription: String
		var passage = ["@Instantiated let hall: Instantiator<Hall>"]
		var house = ["@Instantiated let hall: Hall", "@Instantiated let passage: Passage"]
		var pane = [String]()
		var configuresPlainInitializers = false

		static let all = [
			Loop(testDescription: "Hall as a value"),
			Loop(
				testDescription: "Passage needs a window and opens itself again",
				passage: ["@Instantiated let window: any Window", "@Instantiated let hall: Instantiator<Hall>", "@Instantiated let passage: Instantiator<Passage>"],
			),
			Loop(
				testDescription: "Hall through a Sendable builder",
				house: ["@Instantiated let hall: SendableInstantiator<Hall>", "@Instantiated let passage: Passage"],
			),
			Loop(
				testDescription: "Hall through a builder, and a window that reads the lamp",
				house: ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let passage: Instantiator<Passage>"],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
		]

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let text = """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			\(type.type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]))
			// module: Houses package: shop
			import Porches
			\(configuresPlainInitializers ? "#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)" : "")
			public protocol Window: Sendable {}
			\(type.type("Lamp", []))
			\(type.type("Passage", passage))
			\(type.type("Hall", ["@Instantiated let porch: Porch"]))
			\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let lamp: Lamp", "@Instantiated let hall: Instantiator<Hall>", "@Instantiated let porch: SendableInstantiator<Porch>"]))
			\(type.type("House", isLibraryType: true, house))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", pane))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "loop-opened-directly", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	/// The work of `step` for an app whose library `House` opens a loop at each of `count` types.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(by step: GenerationWork.Step, whenHouseOpensLoopAtEachOf count: Int) async throws -> Int {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let steppingStones = (0..<count).map { stone in
			type.type("Stone\(stone)", [stone == count - 1 ? "@Instantiated let hall: Hall" : "@Instantiated let stone\(stone + 1): Stone\(stone + 1)"])
		}
		let text = """
		// module: Houses package: shop
		public protocol Window: Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Passage", ["@Instantiated let stone0: Stone0", "@Instantiated let lamp: Lamp"]))
		\(type.type("Hall", ["@Instantiated let window: any Window", "@Instantiated let passage: Instantiator<Passage>"]))
		\(steppingStones.joined(separator: "\n"))
		\(type.type("House", isLibraryType: true, ["@Instantiated let lamp: Lamp", "@Instantiated let passage: Passage"] + (0..<count).map { "@Instantiated let stone\($0): Stone\($0)" }))
		// module: App package: shop
		import Houses
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		"""
		let app = LibraryOwnTreeApp(name: "loop-opened-at-every-type", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
	}

	private var filesToDelete: [URL]
}
