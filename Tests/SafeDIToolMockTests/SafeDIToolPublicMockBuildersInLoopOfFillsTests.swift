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
import Testing
@testable import SafeDIToolTestSupport

/// The whole generated file of a public mock whose dependency loop runs through what it fills other modules' public mocks
/// with, where a place inside the loop has to be left to `mock()`.
struct SafeDIToolPublicMockBuildersInLoopOfFillsTests: ~Copyable {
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
	mutating func mock_takesSendableBuilderAlone_whenLoopOfFillsIsEnteredThroughTwoMocks() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: MockLibraryTypesApplication.mockTakesSendableBuilderInLoopOfFills.moduleFixtures(order: .declared),
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		// The text of the two `Pantry_Scope`s follows the order `Pantry` declares its properties in: with the order reversed they name
		// `kiosk_stockBuilder` less often. The mock takes and hands over the same either way.
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Fair {
		    nonisolated public enum SafeDIMockScope_Lamp {
		        nonisolated public enum Depot_Scope {
		            nonisolated public struct lamp_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let lamp: (lamp_Values) -> __safeDI_Built

		                public init(lamp: @escaping (lamp_Values) -> __safeDI_Built) {
		                    self.lamp = lamp
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(lamp: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        nonisolated public enum Pantry_Scope {
		            nonisolated public struct lamp_Values {
		                public let kiosk: Kiosk
		            }

		            nonisolated public struct kiosk_stockBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let lamp: (lamp_Values) -> __safeDI_Built
		                public let kiosk_stockBuilder: (kiosk_stockBuilder_Values) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(lamp: @escaping (lamp_Values) -> __safeDI_Built, kiosk_stockBuilder: @escaping (kiosk_stockBuilder_Values) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.lamp = lamp
		                    self.kiosk_stockBuilder = kiosk_stockBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(lamp: { _ in __safeDI_builder() }, kiosk_stockBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
		                }
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableMockScope_Lamp {
		        nonisolated public struct kioskBuilder_stockBuilder_Values: Sendable { public init() {} }

		        nonisolated public struct kioskBuilder_stockBuilder_Sendable_Values: Sendable { public init() {} }

		        nonisolated public struct booth_menuBuilder_Values: Sendable { public init() {} }

		        nonisolated public struct booth_menuBuilder_Sendable_Values: Sendable { public init() {} }

		        nonisolated public enum Depot_Scope {
		            nonisolated public struct boothBuilder_menuBuilder_Values: Sendable { public init() {} }

		            nonisolated public struct boothBuilder_menuBuilder_Sendable_Values: Sendable { public init() {} }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let boothBuilder_menuBuilder: @Sendable (boothBuilder_menuBuilder_Values) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let boothBuilder_menuBuilder_Sendable: @Sendable (boothBuilder_menuBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(boothBuilder_menuBuilder: @escaping @Sendable (boothBuilder_menuBuilder_Values) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>>, boothBuilder_menuBuilder_Sendable: @escaping @Sendable (boothBuilder_menuBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.boothBuilder_menuBuilder = boothBuilder_menuBuilder
		                    self.boothBuilder_menuBuilder_Sendable = boothBuilder_menuBuilder_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(boothBuilder_menuBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, boothBuilder_menuBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Pantry_Scope {
		            nonisolated public struct kiosk_stockBuilder_Values: Sendable { public init() {} }

		            nonisolated public struct kiosk_stockBuilder_Sendable_Values: Sendable { public init() {} }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let kiosk_stockBuilder: @Sendable (kiosk_stockBuilder_Values) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let kiosk_stockBuilder_Sendable: @Sendable (kiosk_stockBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(kiosk_stockBuilder: @escaping @Sendable (kiosk_stockBuilder_Values) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>>, kiosk_stockBuilder_Sendable: @escaping @Sendable (kiosk_stockBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.kiosk_stockBuilder = kiosk_stockBuilder
		                    self.kiosk_stockBuilder_Sendable = kiosk_stockBuilder_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(kiosk_stockBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, kiosk_stockBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let kioskBuilder_stockBuilder: @Sendable (kioskBuilder_stockBuilder_Values) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let kioskBuilder_stockBuilder_Sendable: @Sendable (kioskBuilder_stockBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>
		            public let booth_menuBuilder: @Sendable (booth_menuBuilder_Values) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let booth_menuBuilder_Sendable: @Sendable (booth_menuBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(kioskBuilder_stockBuilder: @escaping @Sendable (kioskBuilder_stockBuilder_Values) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>>, kioskBuilder_stockBuilder_Sendable: @escaping @Sendable (kioskBuilder_stockBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>, booth_menuBuilder: @escaping @Sendable (booth_menuBuilder_Values) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>>, booth_menuBuilder_Sendable: @escaping @Sendable (booth_menuBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.kioskBuilder_stockBuilder = kioskBuilder_stockBuilder
		                self.kioskBuilder_stockBuilder_Sendable = kioskBuilder_stockBuilder_Sendable
		                self.booth_menuBuilder = booth_menuBuilder
		                self.booth_menuBuilder_Sendable = booth_menuBuilder_Sendable
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(kioskBuilder_stockBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, kioskBuilder_stockBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) }, booth_menuBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, booth_menuBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init() {}
		    }

		    // SafeDI counts `Lamp` as `public`: no module it reads declares it narrower. If `Lamp` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    public static func mock(
		        lampSendableBuilder: @escaping @Sendable () -> Lamp,
		        menuBuilder: (() -> any Menu)? = nil,
		        menuSendableBuilder: (@Sendable () -> any Menu)? = nil,
		        stockSendableBuilder: (@Sendable () -> any Stock)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Fair {
		        Fair.__safeDI_mock(lampSendableBuilder: .init(__safeDI_noScope: lampSendableBuilder), menuBuilder: menuBuilder, menuSendableBuilder: menuSendableBuilder, stockSendableBuilder: stockSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        lampSendableBuilder __safeDI_lampSendableBuilder: Fair.SafeDISendableMockScope_Lamp.__safeDI_Builder<Lamp>,
		        menuBuilder __safeDI_menuBuilder: (() -> any Menu)? = nil,
		        menuSendableBuilder __safeDI_menuSendableBuilder: (@Sendable () -> any Menu)? = nil,
		        stockSendableBuilder __safeDI_stockSendableBuilder: (@Sendable () -> any Stock)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Fair {
		        @Sendable nonisolated func __safeDI_stockBuilder(up: Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<any Stock> {
		            .init(stock: { values in __safeDI_stock(up: up.stock(values), up_above: up_above) })
		        }
		        @Sendable nonisolated func __safeDI_stock(up: SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Depot {
		            let lamp: Lamp = up.lamp(SafeDIMockScope_Lamp.Depot_Scope.lamp_Values())
		            let up_above_boothBuilder_menuBuilder = up_above.boothBuilder_menuBuilder
		            let up_above_boothBuilder_menuBuilder_Sendable = up_above.boothBuilder_menuBuilder_Sendable
		            let boothBuilder = SendableInstantiator<Booth> {
		                __safeDI_boothBuilder(up: up_above_boothBuilder_menuBuilder(SafeDISendableMockScope_Lamp.Depot_Scope.boothBuilder_menuBuilder_Values()), up_above: up_above_boothBuilder_menuBuilder_Sendable(SafeDISendableMockScope_Lamp.Depot_Scope.boothBuilder_menuBuilder_Sendable_Values()))
		            }
		            return Depot(lamp: lamp, boothBuilder: boothBuilder)
		        }
		        @Sendable nonisolated func __safeDI_boothBuilder(up: Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Booth {
		            _ = Booth.__safeDI_Booth_mock_24FB48BDCC15978C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Booth.__safeDI_mock(menuBuilder: __safeDI_menuSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_menuBuilder_(up: up, up_above: up_above))
		        }
		        @Sendable nonisolated func __safeDI_menuBuilder_(up: Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<any Menu> {
		            .init(menu: { values in __safeDI_menu(up: up.menu(values), up_above: up_above) })
		        }
		        @Sendable nonisolated func __safeDI_menu(up: SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Pantry {
		            let kiosk: Kiosk = __safeDI_kiosk(up: up_above.kiosk_stockBuilder(SafeDISendableMockScope_Lamp.Pantry_Scope.kiosk_stockBuilder_Values()), up_above: up_above.kiosk_stockBuilder_Sendable(SafeDISendableMockScope_Lamp.Pantry_Scope.kiosk_stockBuilder_Sendable_Values()))
		            let lamp: Lamp = up.lamp(SafeDIMockScope_Lamp.Pantry_Scope.lamp_Values(kiosk: kiosk))
		            return Pantry(lamp: lamp, kiosk: kiosk)
		        }
		        @Sendable nonisolated func __safeDI_kiosk(up: Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Kiosk {
		            _ = Kiosk.__safeDI_Kiosk_mock_FC4B0361BC7C0907.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Kiosk.__safeDI_mock(stockBuilder: __safeDI_stockSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_stockBuilder(up: up, up_above: up_above))
		        }
		        @Sendable nonisolated func __safeDI_kioskBuilder(up: Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Kiosk {
		            _ = Kiosk.__safeDI_Kiosk_mock_FC4B0361BC7C0907.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Kiosk.__safeDI_mock(stockBuilder: __safeDI_stockSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_stockBuilder(up: up, up_above: up_above))
		        }
		        let __safeDI_lampSendableBuilder_kioskBuilder_stockBuilder = __safeDI_lampSendableBuilder.kioskBuilder_stockBuilder
		        let __safeDI_lampSendableBuilder_kioskBuilder_stockBuilder_Sendable = __safeDI_lampSendableBuilder.kioskBuilder_stockBuilder_Sendable
		        let kioskBuilder = SendableInstantiator<Kiosk> {
		            __safeDI_kioskBuilder(up: __safeDI_lampSendableBuilder_kioskBuilder_stockBuilder(SafeDISendableMockScope_Lamp.kioskBuilder_stockBuilder_Values()), up_above: __safeDI_lampSendableBuilder_kioskBuilder_stockBuilder_Sendable(SafeDISendableMockScope_Lamp.kioskBuilder_stockBuilder_Sendable_Values()))
		        }
		        func __safeDI_menuBuilder_3(up: Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<any Menu> {
		            .init(menu: { values in __safeDI_menu_(up: up.menu(values), up_above: up_above) })
		        }
		        func __safeDI_menu_(up: SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Pantry {
		            let kiosk: Kiosk = __safeDI_kiosk_(up: up_above.kiosk_stockBuilder(SafeDISendableMockScope_Lamp.Pantry_Scope.kiosk_stockBuilder_Values()), up_above: up_above.kiosk_stockBuilder_Sendable(SafeDISendableMockScope_Lamp.Pantry_Scope.kiosk_stockBuilder_Sendable_Values()))
		            let lamp: Lamp = up.lamp(SafeDIMockScope_Lamp.Pantry_Scope.lamp_Values(kiosk: kiosk))
		            return Pantry(lamp: lamp, kiosk: kiosk)
		        }
		        func __safeDI_kiosk_(up: Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Kiosk {
		            _ = Kiosk.__safeDI_Kiosk_mock_FC4B0361BC7C0907.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Kiosk.__safeDI_mock(stockBuilder: __safeDI_stockSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_stockBuilder_(up: up, up_above: up_above))
		        }
		        func __safeDI_stockBuilder_(up: Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<any Stock> {
		            .init(stock: { values in __safeDI_stock_(up: up.stock(values), up_above: up_above) })
		        }
		        func __safeDI_stock_(up: SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Depot {
		            let lamp: Lamp = up.lamp(SafeDIMockScope_Lamp.Depot_Scope.lamp_Values())
		            let up_above_boothBuilder_menuBuilder = up_above.boothBuilder_menuBuilder
		            let up_above_boothBuilder_menuBuilder_Sendable = up_above.boothBuilder_menuBuilder_Sendable
		            let boothBuilder = SendableInstantiator<Booth> {
		                __safeDI_boothBuilder(up: up_above_boothBuilder_menuBuilder(SafeDISendableMockScope_Lamp.Depot_Scope.boothBuilder_menuBuilder_Values()), up_above: up_above_boothBuilder_menuBuilder_Sendable(SafeDISendableMockScope_Lamp.Depot_Scope.boothBuilder_menuBuilder_Sendable_Values()))
		            }
		            return Depot(lamp: lamp, boothBuilder: boothBuilder)
		        }
		        func __safeDI_booth(up: Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Booth {
		            _ = Booth.__safeDI_Booth_mock_24FB48BDCC15978C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Booth.__safeDI_mock(menuBuilder: __safeDI_menuBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_menuBuilder_3(up: up, up_above: up_above))
		        }
		        let booth: Booth = __safeDI_booth(up: __safeDI_lampSendableBuilder.booth_menuBuilder(SafeDISendableMockScope_Lamp.booth_menuBuilder_Values()), up_above: __safeDI_lampSendableBuilder.booth_menuBuilder_Sendable(SafeDISendableMockScope_Lamp.booth_menuBuilder_Sendable_Values()))
		        return Fair(kioskBuilder: kioskBuilder, booth: booth)
		    }
		}

		extension Fair {
		    public enum __safeDI_Fair_mock_81716EDE020C6998 {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableBuilderAlone_whenPropertiesOfLoopOfFillsAreReversed() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: MockLibraryTypesApplication.mockTakesSendableBuilderInLoopOfFills.moduleFixtures(order: .reversed),
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Fair {
		    nonisolated public enum SafeDIMockScope_Lamp {
		        nonisolated public enum Pantry_Scope {
		            nonisolated public struct kiosk_stockBuilder_Values {}

		            nonisolated public struct lamp_Values {
		                public let kiosk: Kiosk
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let kiosk_stockBuilder: (kiosk_stockBuilder_Values) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let lamp: (lamp_Values) -> __safeDI_Built

		                public init(kiosk_stockBuilder: @escaping (kiosk_stockBuilder_Values) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>>, lamp: @escaping (lamp_Values) -> __safeDI_Built) {
		                    self.kiosk_stockBuilder = kiosk_stockBuilder
		                    self.lamp = lamp
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(kiosk_stockBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, lamp: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        nonisolated public enum Depot_Scope {
		            nonisolated public struct lamp_Values {
		                public let boothBuilder: SendableInstantiator<Booth>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let lamp: (lamp_Values) -> __safeDI_Built

		                public init(lamp: @escaping (lamp_Values) -> __safeDI_Built) {
		                    self.lamp = lamp
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(lamp: { _ in __safeDI_builder() })
		                }
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableMockScope_Lamp {
		        nonisolated public struct booth_menuBuilder_Values: Sendable { public init() {} }

		        nonisolated public struct booth_menuBuilder_Sendable_Values: Sendable { public init() {} }

		        nonisolated public struct kioskBuilder_stockBuilder_Values: Sendable { public init() {} }

		        nonisolated public struct kioskBuilder_stockBuilder_Sendable_Values: Sendable { public init() {} }

		        nonisolated public enum Pantry_Scope {
		            nonisolated public struct kiosk_stockBuilder_Sendable_Values: Sendable { public init() {} }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let kiosk_stockBuilder_Sendable: @Sendable (kiosk_stockBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(kiosk_stockBuilder_Sendable: @escaping @Sendable (kiosk_stockBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.kiosk_stockBuilder_Sendable = kiosk_stockBuilder_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(kiosk_stockBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Depot_Scope {
		            nonisolated public struct boothBuilder_menuBuilder_Values: Sendable { public init() {} }

		            nonisolated public struct boothBuilder_menuBuilder_Sendable_Values: Sendable { public init() {} }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let boothBuilder_menuBuilder: @Sendable (boothBuilder_menuBuilder_Values) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let boothBuilder_menuBuilder_Sendable: @Sendable (boothBuilder_menuBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(boothBuilder_menuBuilder: @escaping @Sendable (boothBuilder_menuBuilder_Values) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>>, boothBuilder_menuBuilder_Sendable: @escaping @Sendable (boothBuilder_menuBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.boothBuilder_menuBuilder = boothBuilder_menuBuilder
		                    self.boothBuilder_menuBuilder_Sendable = boothBuilder_menuBuilder_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(boothBuilder_menuBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, boothBuilder_menuBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let booth_menuBuilder: @Sendable (booth_menuBuilder_Values) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let booth_menuBuilder_Sendable: @Sendable (booth_menuBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>
		            public let kioskBuilder_stockBuilder: @Sendable (kioskBuilder_stockBuilder_Values) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let kioskBuilder_stockBuilder_Sendable: @Sendable (kioskBuilder_stockBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(booth_menuBuilder: @escaping @Sendable (booth_menuBuilder_Values) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>>, booth_menuBuilder_Sendable: @escaping @Sendable (booth_menuBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<__safeDI_Built>, kioskBuilder_stockBuilder: @escaping @Sendable (kioskBuilder_stockBuilder_Values) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>>, kioskBuilder_stockBuilder_Sendable: @escaping @Sendable (kioskBuilder_stockBuilder_Sendable_Values) -> SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.booth_menuBuilder = booth_menuBuilder
		                self.booth_menuBuilder_Sendable = booth_menuBuilder_Sendable
		                self.kioskBuilder_stockBuilder = kioskBuilder_stockBuilder
		                self.kioskBuilder_stockBuilder_Sendable = kioskBuilder_stockBuilder_Sendable
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(booth_menuBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, booth_menuBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) }, kioskBuilder_stockBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, kioskBuilder_stockBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init() {}
		    }

		    // SafeDI counts `Lamp` as `public`: no module it reads declares it narrower. If `Lamp` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    public static func mock(
		        lampSendableBuilder: @escaping @Sendable () -> Lamp,
		        menuBuilder: (() -> any Menu)? = nil,
		        menuSendableBuilder: (@Sendable () -> any Menu)? = nil,
		        stockSendableBuilder: (@Sendable () -> any Stock)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Fair {
		        Fair.__safeDI_mock(lampSendableBuilder: .init(__safeDI_noScope: lampSendableBuilder), menuBuilder: menuBuilder, menuSendableBuilder: menuSendableBuilder, stockSendableBuilder: stockSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        lampSendableBuilder __safeDI_lampSendableBuilder: Fair.SafeDISendableMockScope_Lamp.__safeDI_Builder<Lamp>,
		        menuBuilder __safeDI_menuBuilder: (() -> any Menu)? = nil,
		        menuSendableBuilder __safeDI_menuSendableBuilder: (@Sendable () -> any Menu)? = nil,
		        stockSendableBuilder __safeDI_stockSendableBuilder: (@Sendable () -> any Stock)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Fair {
		        func __safeDI_menuBuilder_(up: Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<any Menu> {
		            .init(menu: { values in __safeDI_menu(up: up.menu(values), up_above: up_above) })
		        }
		        func __safeDI_menu(up: SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Pantry {
		            let kiosk: Kiosk = __safeDI_kiosk(up: up.kiosk_stockBuilder(SafeDIMockScope_Lamp.Pantry_Scope.kiosk_stockBuilder_Values()), up_above: up_above.kiosk_stockBuilder_Sendable(SafeDISendableMockScope_Lamp.Pantry_Scope.kiosk_stockBuilder_Sendable_Values()))
		            let lamp: Lamp = up.lamp(SafeDIMockScope_Lamp.Pantry_Scope.lamp_Values(kiosk: kiosk))
		            return Pantry(lamp: lamp, kiosk: kiosk)
		        }
		        func __safeDI_kiosk(up: Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Kiosk {
		            _ = Kiosk.__safeDI_Kiosk_mock_FC4B0361BC7C0907.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Kiosk.__safeDI_mock(stockBuilder: __safeDI_stockSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_stockBuilder(up: up, up_above: up_above))
		        }
		        func __safeDI_stockBuilder(up: Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<any Stock> {
		            .init(stock: { values in __safeDI_stock(up: up.stock(values), up_above: up_above) })
		        }
		        func __safeDI_stock(up: SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Depot {
		            let up_above_boothBuilder_menuBuilder = up_above.boothBuilder_menuBuilder
		            let up_above_boothBuilder_menuBuilder_Sendable = up_above.boothBuilder_menuBuilder_Sendable
		            let boothBuilder = SendableInstantiator<Booth> {
		                __safeDI_boothBuilder(up: up_above_boothBuilder_menuBuilder(SafeDISendableMockScope_Lamp.Depot_Scope.boothBuilder_menuBuilder_Values()), up_above: up_above_boothBuilder_menuBuilder_Sendable(SafeDISendableMockScope_Lamp.Depot_Scope.boothBuilder_menuBuilder_Sendable_Values()))
		            }
		            let lamp: Lamp = up.lamp(SafeDIMockScope_Lamp.Depot_Scope.lamp_Values(boothBuilder: boothBuilder))
		            return Depot(lamp: lamp, boothBuilder: boothBuilder)
		        }
		        @Sendable nonisolated func __safeDI_boothBuilder(up: Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Booth {
		            _ = Booth.__safeDI_Booth_mock_24FB48BDCC15978C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Booth.__safeDI_mock(menuBuilder: __safeDI_menuSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_menuBuilder_3(up: up, up_above: up_above))
		        }
		        @Sendable nonisolated func __safeDI_menuBuilder_3(up: Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Booth.SafeDIMockScope_Menu.__safeDI_Builder<any Menu> {
		            .init(menu: { values in __safeDI_menu_(up: up.menu(values), up_above: up_above) })
		        }
		        @Sendable nonisolated func __safeDI_menu_(up: SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Pantry {
		            let kiosk: Kiosk = __safeDI_kiosk_(up: up.kiosk_stockBuilder(SafeDIMockScope_Lamp.Pantry_Scope.kiosk_stockBuilder_Values()), up_above: up_above.kiosk_stockBuilder_Sendable(SafeDISendableMockScope_Lamp.Pantry_Scope.kiosk_stockBuilder_Sendable_Values()))
		            let lamp: Lamp = up.lamp(SafeDIMockScope_Lamp.Pantry_Scope.lamp_Values(kiosk: kiosk))
		            return Pantry(lamp: lamp, kiosk: kiosk)
		        }
		        @Sendable nonisolated func __safeDI_kiosk_(up: Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Kiosk {
		            _ = Kiosk.__safeDI_Kiosk_mock_FC4B0361BC7C0907.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Kiosk.__safeDI_mock(stockBuilder: __safeDI_stockSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_stockBuilder_(up: up, up_above: up_above))
		        }
		        @Sendable nonisolated func __safeDI_stockBuilder_(up: Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<any Stock> {
		            .init(stock: { values in __safeDI_stock_(up: up.stock(values), up_above: up_above) })
		        }
		        @Sendable nonisolated func __safeDI_stock_(up: SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Depot {
		            let up_above_boothBuilder_menuBuilder = up_above.boothBuilder_menuBuilder
		            let up_above_boothBuilder_menuBuilder_Sendable = up_above.boothBuilder_menuBuilder_Sendable
		            let boothBuilder = SendableInstantiator<Booth> {
		                __safeDI_boothBuilder(up: up_above_boothBuilder_menuBuilder(SafeDISendableMockScope_Lamp.Depot_Scope.boothBuilder_menuBuilder_Values()), up_above: up_above_boothBuilder_menuBuilder_Sendable(SafeDISendableMockScope_Lamp.Depot_Scope.boothBuilder_menuBuilder_Sendable_Values()))
		            }
		            let lamp: Lamp = up.lamp(SafeDIMockScope_Lamp.Depot_Scope.lamp_Values(boothBuilder: boothBuilder))
		            return Depot(lamp: lamp, boothBuilder: boothBuilder)
		        }
		        func __safeDI_booth(up: Booth.SafeDIMockScope_Menu.__safeDI_Builder<SafeDIMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Pantry_Scope.__safeDI_Builder<Lamp>) -> Booth {
		            _ = Booth.__safeDI_Booth_mock_24FB48BDCC15978C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Booth.__safeDI_mock(menuBuilder: __safeDI_menuBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_menuBuilder_(up: up, up_above: up_above))
		        }
		        let booth: Booth = __safeDI_booth(up: __safeDI_lampSendableBuilder.booth_menuBuilder(SafeDISendableMockScope_Lamp.booth_menuBuilder_Values()), up_above: __safeDI_lampSendableBuilder.booth_menuBuilder_Sendable(SafeDISendableMockScope_Lamp.booth_menuBuilder_Sendable_Values()))
		        @Sendable nonisolated func __safeDI_kioskBuilder(up: Kiosk.SafeDIMockScope_Stock.__safeDI_Builder<SafeDIMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>>, up_above: SafeDISendableMockScope_Lamp.Depot_Scope.__safeDI_Builder<Lamp>) -> Kiosk {
		            _ = Kiosk.__safeDI_Kiosk_mock_FC4B0361BC7C0907.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Kiosk.__safeDI_mock(stockBuilder: __safeDI_stockSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_stockBuilder_(up: up, up_above: up_above))
		        }
		        let __safeDI_lampSendableBuilder_kioskBuilder_stockBuilder = __safeDI_lampSendableBuilder.kioskBuilder_stockBuilder
		        let __safeDI_lampSendableBuilder_kioskBuilder_stockBuilder_Sendable = __safeDI_lampSendableBuilder.kioskBuilder_stockBuilder_Sendable
		        let kioskBuilder = SendableInstantiator<Kiosk> {
		            __safeDI_kioskBuilder(up: __safeDI_lampSendableBuilder_kioskBuilder_stockBuilder(SafeDISendableMockScope_Lamp.kioskBuilder_stockBuilder_Values()), up_above: __safeDI_lampSendableBuilder_kioskBuilder_stockBuilder_Sendable(SafeDISendableMockScope_Lamp.kioskBuilder_stockBuilder_Sendable_Values()))
		        }
		        return Fair(kioskBuilder: kioskBuilder, booth: booth)
		    }
		}

		extension Fair {
		    public enum __safeDI_Fair_mock_C26C38E6237B8A2C {}
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
