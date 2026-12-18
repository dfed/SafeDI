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

/// An app whose dependency loop runs through seams of another module: `App`'s types fill the places of `Feature`'s seams
/// and build those seams again, so a call inside a fill names the functions of the calls around it. Each function a
/// `@Sendable` one names is `@Sendable` or declared inside it, whichever route reaches the call, and in either order of
/// the declarations.
struct SafeDIToolSeamLoopThroughAnotherModuleTests: ~Copyable {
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
	mutating func generate_marksFunctionsOfCallSendable_whenSendableBuilderInAnotherCallsFillLoopsOnItsOwnSeam() async throws {
		// `Root` builds `Drawer`, whose place `App` fills with a type that holds a `@Sendable` builder of `Panel`, whose own place
		// loops back on `Panel`.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol DrawerService {}",
				"public protocol PanelService {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawer: Drawer"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                        func __safeDI_panelService() -> DefaultPanelService {
		                            func __safeDI_panelBuilder() -> Panel {
		                                _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                            }
		                            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                            return DefaultPanelService(panelBuilder: panelBuilder)
		                        }
		                        let panelService: any PanelService = __safeDI_panelService()
		                        return panelService
		                    }
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultDrawerService(panelBuilder: panelBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawer() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawer: Drawer = __safeDI_drawer()
		        self.init(drawer: drawer)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsOfCallSendable_whenSendableBuilderInAnotherCallsFillLoopsOnItsOwnSeamInReverseOrder() async throws {
		// `Root` builds `Drawer`, whose place `App` fills with a type that holds a `@Sendable` builder of `Panel`, whose own place
		// loops back on `Panel`. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				"public protocol PanelService {}",
				"public protocol DrawerService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawer: Drawer"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                        func __safeDI_panelService() -> DefaultPanelService {
		                            func __safeDI_panelBuilder() -> Panel {
		                                _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                            }
		                            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                            return DefaultPanelService(panelBuilder: panelBuilder)
		                        }
		                        let panelService: any PanelService = __safeDI_panelService()
		                        return panelService
		                    }
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultDrawerService(panelBuilder: panelBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawer() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawer: Drawer = __safeDI_drawer()
		        self.init(drawer: drawer)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresCallsFunctionsWhereEachRouteReachesIt_whenLoopOfSeamPassesCallOfAnotherSeamThatClosesIt() async throws {
		// `Root` builds `Panel`, whose place holds a builder of `Panel` again beside one of `Drawer`, whose own place builds `Panel`
		// once more: one call on the loop of another.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol DrawerService {}",
				"public protocol PanelService {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            func __safeDI_panelService() -> DefaultPanelService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultPanelService(panelBuilder: panelBuilder, drawerBuilder: drawerBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_panel() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panel: Panel = __safeDI_panel()
		                return DefaultDrawerService(panel: panel)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        func __safeDI_panel() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panel: Panel = __safeDI_panel()
		        self.init(panel: panel)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresCallsFunctionsWhereEachRouteReachesIt_whenLoopOfSeamPassesCallOfAnotherSeamThatClosesItInReverseOrder() async throws {
		// `Root` builds `Panel`, whose place holds a builder of `Panel` again beside one of `Drawer`, whose own place builds `Panel`
		// once more: one call on the loop of another. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				"public protocol PanelService {}",
				"public protocol DrawerService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>", "@Instantiated let panelBuilder: Instantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panel: Panel"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            func __safeDI_panelService() -> DefaultPanelService {
		                func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultPanelService(drawerBuilder: drawerBuilder, panelBuilder: panelBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_panel() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panel: Panel = __safeDI_panel()
		                return DefaultDrawerService(panel: panel)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        func __safeDI_panel() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panel: Panel = __safeDI_panel()
		        self.init(panel: panel)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsPlainFillInsideSendableBuilder_whenTwoSeamsLoopOnEachOtherThroughOne() async throws {
		// `Drawer` and `Panel` build each other through the types that fill their places, `Panel` in a `@Sendable` builder, and
		// `Root` enters the loop at both.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol ShelfService {}",
				"public protocol DrawerService {}",
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let drawerBuilder: SendableInstantiator<Drawer>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let shelf: Shelf"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawer: Drawer", "@Instantiated let shelf: Shelf"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            @Sendable nonisolated func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_shelf() -> Shelf {
		                    _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                        func __safeDI_shelfService() -> DefaultShelfService {
		                            @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                                _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                            }
		                            let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                            return DefaultShelfService(drawerBuilder: drawerBuilder)
		                        }
		                        let shelfService: any ShelfService = __safeDI_shelfService()
		                        return shelfService
		                    }
		                    func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                        .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		                    }
		                    return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                }
		                let shelf: Shelf = __safeDI_shelf()
		                return DefaultDrawerService(shelf: shelf)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                        func __safeDI_drawerService() -> DefaultDrawerService {
		                            func __safeDI_shelf() -> Shelf {
		                                _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                            }
		                            let shelf: Shelf = __safeDI_shelf()
		                            return DefaultDrawerService(shelf: shelf)
		                        }
		                        let drawerService: any DrawerService = __safeDI_drawerService()
		                        return drawerService
		                    }
		                    func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                        .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                    }
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultShelfService(drawerBuilder: drawerBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		        }
		        func __safeDI_drawer() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawer: Drawer = __safeDI_drawer()
		        func __safeDI_shelf() -> Shelf {
		            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        self.init(drawer: drawer, shelf: shelf)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsPlainFillInsideSendableBuilder_whenTwoSeamsLoopOnEachOtherThroughOneInReverseOrder() async throws {
		// `Drawer` and `Panel` build each other through the types that fill their places, `Panel` in a `@Sendable` builder, and
		// `Root` enters the loop at both. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				"public protocol DrawerService {}",
				"public protocol ShelfService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shelf: Shelf", "@Instantiated let drawer: Drawer"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let shelf: Shelf"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let drawerBuilder: SendableInstantiator<Drawer>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                        func __safeDI_drawerService() -> DefaultDrawerService {
		                            func __safeDI_shelf() -> Shelf {
		                                _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                            }
		                            let shelf: Shelf = __safeDI_shelf()
		                            return DefaultDrawerService(shelf: shelf)
		                        }
		                        let drawerService: any DrawerService = __safeDI_drawerService()
		                        return drawerService
		                    }
		                    func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                        .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                    }
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultShelfService(drawerBuilder: drawerBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            @Sendable nonisolated func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_shelf() -> Shelf {
		                    _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                        func __safeDI_shelfService() -> DefaultShelfService {
		                            @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                                _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                            }
		                            let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                            return DefaultShelfService(drawerBuilder: drawerBuilder)
		                        }
		                        let shelfService: any ShelfService = __safeDI_shelfService()
		                        return shelfService
		                    }
		                    func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                        .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		                    }
		                    return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                }
		                let shelf: Shelf = __safeDI_shelf()
		                return DefaultDrawerService(shelf: shelf)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_shelf() -> Shelf {
		            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        func __safeDI_drawer() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawer: Drawer = __safeDI_drawer()
		        self.init(shelf: shelf, drawer: drawer)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsPlainFunctionsInsideSendableBuilder_whenLoopOfThreeSeamsPassesOneAndRootEntersItTwice() async throws {
		// Three seams loop on each other through types of `App` that hold their calls, one in a `@Sendable` builder, and `Root`
		// enters the loop at two of them.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol ShelfService {}",
				"public protocol DrawerService {}",
				"public protocol PanelService {}",
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let drawer: Drawer"]),
				seamFixtureType(named: "DrawerContent", declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let content: DrawerContent"]),
				seamFixtureType(named: "PanelContent", declarations: ["@Instantiated let shelfBuilder: SendableInstantiator<Shelf>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let content: PanelContent"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel", "@Instantiated let drawer: Drawer"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_content() -> DrawerContent {
		                    func __safeDI_panel() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panel: Panel = __safeDI_panel()
		                    return DrawerContent(panel: panel)
		                }
		                let content: DrawerContent = __safeDI_content()
		                return DefaultDrawerService(content: content)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                func __safeDI_panelService() -> DefaultPanelService {
		                    func __safeDI_content() -> PanelContent {
		                        @Sendable nonisolated func __safeDI_shelfBuilder() -> Shelf {
		                            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                                func __safeDI_shelfService() -> DefaultShelfService {
		                                    func __safeDI_drawer() -> Drawer {
		                                        _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                        return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                                    }
		                                    let drawer: Drawer = __safeDI_drawer()
		                                    return DefaultShelfService(drawer: drawer)
		                                }
		                                let shelfService: any ShelfService = __safeDI_shelfService()
		                                return shelfService
		                            }
		                            func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                                .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		                            }
		                            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                        }
		                        let shelfBuilder = SendableInstantiator<Shelf>(__safeDI_shelfBuilder)
		                        return PanelContent(shelfBuilder: shelfBuilder)
		                    }
		                    let content: PanelContent = __safeDI_content()
		                    return DefaultPanelService(content: content)
		                }
		                let panelService: any PanelService = __safeDI_panelService()
		                return panelService
		            }
		            func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		            }
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_panel() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                func __safeDI_panelService() -> DefaultPanelService {
		                    func __safeDI_content() -> PanelContent {
		                        @Sendable nonisolated func __safeDI_shelfBuilder() -> Shelf {
		                            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                                func __safeDI_shelfService() -> DefaultShelfService {
		                                    func __safeDI_drawer() -> Drawer {
		                                        _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                                            func __safeDI_drawerService() -> DefaultDrawerService {
		                                                func __safeDI_content() -> DrawerContent {
		                                                    func __safeDI_panel() -> Panel {
		                                                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                                    }
		                                                    let panel: Panel = __safeDI_panel()
		                                                    return DrawerContent(panel: panel)
		                                                }
		                                                let content: DrawerContent = __safeDI_content()
		                                                return DefaultDrawerService(content: content)
		                                            }
		                                            let drawerService: any DrawerService = __safeDI_drawerService()
		                                            return drawerService
		                                        }
		                                        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                                            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                                        }
		                                        return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                                    }
		                                    let drawer: Drawer = __safeDI_drawer()
		                                    return DefaultShelfService(drawer: drawer)
		                                }
		                                let shelfService: any ShelfService = __safeDI_shelfService()
		                                return shelfService
		                            }
		                            func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                                .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		                            }
		                            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                        }
		                        let shelfBuilder = SendableInstantiator<Shelf>(__safeDI_shelfBuilder)
		                        return PanelContent(shelfBuilder: shelfBuilder)
		                    }
		                    let content: PanelContent = __safeDI_content()
		                    return DefaultPanelService(content: content)
		                }
		                let panelService: any PanelService = __safeDI_panelService()
		                return panelService
		            }
		            @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		            }
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panel: Panel = __safeDI_panel()
		        func __safeDI_drawer() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawer: Drawer = __safeDI_drawer()
		        self.init(panel: panel, drawer: drawer)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsPlainFunctionsInsideSendableBuilder_whenLoopOfThreeSeamsPassesOneAndRootEntersItTwiceInReverseOrder() async throws {
		// Three seams loop on each other through types of `App` that hold their calls, one in a `@Sendable` builder, and `Root`
		// enters the loop at two of them. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				"public protocol PanelService {}",
				"public protocol DrawerService {}",
				"public protocol ShelfService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawer: Drawer", "@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let content: PanelContent"]),
				seamFixtureType(named: "PanelContent", declarations: ["@Instantiated let shelfBuilder: SendableInstantiator<Shelf>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let content: DrawerContent"]),
				seamFixtureType(named: "DrawerContent", declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let drawer: Drawer"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_content() -> DrawerContent {
		                    func __safeDI_panel() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panel: Panel = __safeDI_panel()
		                    return DrawerContent(panel: panel)
		                }
		                let content: DrawerContent = __safeDI_content()
		                return DefaultDrawerService(content: content)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                func __safeDI_panelService() -> DefaultPanelService {
		                    func __safeDI_content() -> PanelContent {
		                        @Sendable nonisolated func __safeDI_shelfBuilder() -> Shelf {
		                            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                                func __safeDI_shelfService() -> DefaultShelfService {
		                                    func __safeDI_drawer() -> Drawer {
		                                        _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                        return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                                    }
		                                    let drawer: Drawer = __safeDI_drawer()
		                                    return DefaultShelfService(drawer: drawer)
		                                }
		                                let shelfService: any ShelfService = __safeDI_shelfService()
		                                return shelfService
		                            }
		                            func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                                .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		                            }
		                            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                        }
		                        let shelfBuilder = SendableInstantiator<Shelf>(__safeDI_shelfBuilder)
		                        return PanelContent(shelfBuilder: shelfBuilder)
		                    }
		                    let content: PanelContent = __safeDI_content()
		                    return DefaultPanelService(content: content)
		                }
		                let panelService: any PanelService = __safeDI_panelService()
		                return panelService
		            }
		            func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		            }
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawer() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawer: Drawer = __safeDI_drawer()
		        func __safeDI_panel() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                func __safeDI_panelService() -> DefaultPanelService {
		                    func __safeDI_content() -> PanelContent {
		                        @Sendable nonisolated func __safeDI_shelfBuilder() -> Shelf {
		                            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                                func __safeDI_shelfService() -> DefaultShelfService {
		                                    func __safeDI_drawer() -> Drawer {
		                                        _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                                            func __safeDI_drawerService() -> DefaultDrawerService {
		                                                func __safeDI_content() -> DrawerContent {
		                                                    func __safeDI_panel() -> Panel {
		                                                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                                    }
		                                                    let panel: Panel = __safeDI_panel()
		                                                    return DrawerContent(panel: panel)
		                                                }
		                                                let content: DrawerContent = __safeDI_content()
		                                                return DefaultDrawerService(content: content)
		                                            }
		                                            let drawerService: any DrawerService = __safeDI_drawerService()
		                                            return drawerService
		                                        }
		                                        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                                            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                                        }
		                                        return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                                    }
		                                    let drawer: Drawer = __safeDI_drawer()
		                                    return DefaultShelfService(drawer: drawer)
		                                }
		                                let shelfService: any ShelfService = __safeDI_shelfService()
		                                return shelfService
		                            }
		                            func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                                .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		                            }
		                            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                        }
		                        let shelfBuilder = SendableInstantiator<Shelf>(__safeDI_shelfBuilder)
		                        return PanelContent(shelfBuilder: shelfBuilder)
		                    }
		                    let content: PanelContent = __safeDI_content()
		                    return DefaultPanelService(content: content)
		                }
		                let panelService: any PanelService = __safeDI_panelService()
		                return panelService
		            }
		            @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		            }
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panel: Panel = __safeDI_panel()
		        self.init(drawer: drawer, panel: panel)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsPlainFunctionsInsideSendableBuilder_whenItLiesOutsideTheNearestCallsFill() async throws {
		// `Shelf`’s place holds a `@Sendable` builder of `Panel`, whose place builds `Panel` again: the plain functions of the
		// second call lie inside a `@Sendable` function outside the fill that holds it.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol ShelfService {}",
				"public protocol PanelService {}",
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let shelf: Shelf"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
			],
			app: [
				seamFixtureType(named: "ShelfContent", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let content: ShelfContent"]),
				seamFixtureType(named: "PanelContent", declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let contentBuilder: Instantiator<PanelContent>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawer: Drawer"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                func __safeDI_content() -> ShelfContent {
		                    @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                            func __safeDI_panelService() -> DefaultPanelService {
		                                func __safeDI_contentBuilder() -> PanelContent {
		                                    func __safeDI_panel() -> Panel {
		                                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                    }
		                                    let panel: Panel = __safeDI_panel()
		                                    return PanelContent(panel: panel)
		                                }
		                                let contentBuilder = Instantiator<PanelContent>(__safeDI_contentBuilder)
		                                return DefaultPanelService(contentBuilder: contentBuilder)
		                            }
		                            let panelService: any PanelService = __safeDI_panelService()
		                            return panelService
		                        }
		                        func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                        }
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                    return ShelfContent(panelBuilder: panelBuilder)
		                }
		                let content: ShelfContent = __safeDI_content()
		                return DefaultShelfService(content: content)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        func __safeDI_shelfServiceBuilder_Drawer() -> Drawer.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelf: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		        }
		        func __safeDI_drawer() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_E17E40D4125EBFA2.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Drawer())
		        }
		        let drawer: Drawer = __safeDI_drawer()
		        self.init(drawer: drawer)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsPlainFunctionsInsideSendableBuilder_whenItLiesOutsideTheNearestCallsFillInReverseOrder() async throws {
		// `Shelf`’s place holds a `@Sendable` builder of `Panel`, whose place builds `Panel` again: the plain functions of the
		// second call lie inside a `@Sendable` function outside the fill that holds it. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let shelf: Shelf"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				"public protocol PanelService {}",
				"public protocol ShelfService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawer: Drawer"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let contentBuilder: Instantiator<PanelContent>"]),
				seamFixtureType(named: "PanelContent", declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let content: ShelfContent"]),
				seamFixtureType(named: "ShelfContent", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                func __safeDI_content() -> ShelfContent {
		                    @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                            func __safeDI_panelService() -> DefaultPanelService {
		                                func __safeDI_contentBuilder() -> PanelContent {
		                                    func __safeDI_panel() -> Panel {
		                                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                    }
		                                    let panel: Panel = __safeDI_panel()
		                                    return PanelContent(panel: panel)
		                                }
		                                let contentBuilder = Instantiator<PanelContent>(__safeDI_contentBuilder)
		                                return DefaultPanelService(contentBuilder: contentBuilder)
		                            }
		                            let panelService: any PanelService = __safeDI_panelService()
		                            return panelService
		                        }
		                        func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                        }
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                    return ShelfContent(panelBuilder: panelBuilder)
		                }
		                let content: ShelfContent = __safeDI_content()
		                return DefaultShelfService(content: content)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        func __safeDI_shelfServiceBuilder_Drawer() -> Drawer.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelf: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		        }
		        func __safeDI_drawer() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_E17E40D4125EBFA2.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Drawer())
		        }
		        let drawer: Drawer = __safeDI_drawer()
		        self.init(drawer: drawer)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenCallInsideFillReadsValueItsPlaceHandsIt() async throws {
		// `Panel`’s place is handed the `shelfService` beside it, which a call inside the type that fills it reads, and the loop
		// passes a `@Sendable` builder of `Shelf`.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol ShelfService {}",
				"public protocol PanelService {}",
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService", "@Instantiated let panelService: any PanelService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let shelfBuilder: SendableInstantiator<Shelf>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shelf: Shelf"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_057855DC5659A1EE.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService(_ scope_shelfService: any ShelfService) -> any PanelService {
		                        func __safeDI_panelService() -> DefaultPanelService {
		                            @Sendable nonisolated func __safeDI_shelfBuilder() -> Shelf {
		                                _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                            }
		                            let shelfBuilder = SendableInstantiator<Shelf>(__safeDI_shelfBuilder)
		                            return DefaultPanelService(shelfBuilder: shelfBuilder)
		                        }
		                        let panelService: any PanelService = __safeDI_panelService()
		                        return panelService
		                    }
		                    func __safeDI_shelfServiceBuilder_Panel_shelfService() -> any ShelfService {
		                        func __safeDI_shelfService() -> DefaultShelfService {
		                            func __safeDI_panelBuilder() -> Panel {
		                                _ = Panel.__safeDI_Panel_057855DC5659A1EE.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Panel())
		                            }
		                            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                            return DefaultShelfService(panelBuilder: panelBuilder)
		                        }
		                        let shelfService: any ShelfService = __safeDI_shelfService()
		                        return shelfService
		                    }
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { scope_shelfService in __safeDI_panelServiceBuilder_Panel_panelService(scope_shelfService) })
		                    }
		                    func __safeDI_shelfServiceBuilder_Panel() -> Panel.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                        .init(shelfService: { __safeDI_shelfServiceBuilder_Panel_shelfService() })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultShelfService(panelBuilder: panelBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		        }
		        func __safeDI_shelf() -> Shelf {
		            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        self.init(shelf: shelf)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenCallInsideFillReadsValueItsPlaceHandsItInReverseOrder() async throws {
		// `Panel`’s place is handed the `shelfService` beside it, which a call inside the type that fills it reads, and the loop
		// passes a `@Sendable` builder of `Shelf`. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService", "@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				"public protocol PanelService {}",
				"public protocol ShelfService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shelf: Shelf"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let shelfBuilder: SendableInstantiator<Shelf>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1AF87C8FA14C39D2.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                        func __safeDI_panelService() -> DefaultPanelService {
		                            @Sendable nonisolated func __safeDI_shelfBuilder() -> Shelf {
		                                _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                            }
		                            let shelfBuilder = SendableInstantiator<Shelf>(__safeDI_shelfBuilder)
		                            return DefaultPanelService(shelfBuilder: shelfBuilder)
		                        }
		                        let panelService: any PanelService = __safeDI_panelService()
		                        return panelService
		                    }
		                    func __safeDI_shelfServiceBuilder_Panel_shelfService(_ scope_panelService: any PanelService) -> any ShelfService {
		                        func __safeDI_shelfService() -> DefaultShelfService {
		                            func __safeDI_panelBuilder() -> Panel {
		                                _ = Panel.__safeDI_Panel_1AF87C8FA14C39D2.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Panel())
		                            }
		                            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                            return DefaultShelfService(panelBuilder: panelBuilder)
		                        }
		                        let shelfService: any ShelfService = __safeDI_shelfService()
		                        return shelfService
		                    }
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                    }
		                    func __safeDI_shelfServiceBuilder_Panel() -> Panel.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                        .init(shelfService: { scope_panelService in __safeDI_shelfServiceBuilder_Panel_shelfService(scope_panelService) })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultShelfService(panelBuilder: panelBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		        }
		        func __safeDI_shelf() -> Shelf {
		            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        self.init(shelf: shelf)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenNestedPlacesAreHandedValuesBesideThem() async throws {
		// `Drawer`’s and `Shelf`’s places lie beneath types of their own, `DrawerRow`’s beside a second place, and the loop
		// passes a `@Sendable` builder of `Drawer`.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol ShelfService {}",
				"public protocol DrawerService {}",
				seamFixtureType(named: "ShelfRow", declarations: ["@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let row: ShelfRow"]),
				seamFixtureType(named: "DrawerRow", declarations: ["@Instantiated let shelfService: any ShelfService", "@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let row: DrawerRow"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let drawerBuilder: SendableInstantiator<Drawer>"]),
				seamFixtureType(named: "DrawerContent", declarations: ["@Instantiated let shelf: Shelf"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let content: DrawerContent"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shelf: Shelf"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf_ShelfRow_Scope_shelfService() -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_58C72A54B5F00DE4.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultShelfService(drawerBuilder: drawerBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_DrawerRow_Scope_drawerService(_ scope_shelfService: any ShelfService) -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_content() -> DrawerContent {
		                    func __safeDI_shelf() -> Shelf {
		                        _ = Shelf.__safeDI_Shelf_238026BDB81D4053.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                    }
		                    let shelf: Shelf = __safeDI_shelf()
		                    return DrawerContent(shelf: shelf)
		                }
		                let content: DrawerContent = __safeDI_content()
		                return DefaultDrawerService(content: content)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Drawer_DrawerRow_Scope_shelfService() -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_58C72A54B5F00DE4.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultShelfService(drawerBuilder: drawerBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(row: __safeDI_drawerServiceBuilder_Drawer_DrawerRow_Scope())
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_DrawerRow_Scope() -> Drawer.__safeDI_DrawerServiceCarrier_DrawerRow<any DrawerService> {
		            .init(drawerService: { scope_shelfService in __safeDI_drawerServiceBuilder_Drawer_DrawerRow_Scope_drawerService(scope_shelfService) })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Drawer() -> Drawer.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(row: __safeDI_shelfServiceBuilder_Drawer_DrawerRow_Scope())
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Drawer_DrawerRow_Scope() -> Drawer.__safeDI_ShelfServiceCarrier_DrawerRow<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Drawer_DrawerRow_Scope_shelfService() })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(row: __safeDI_shelfServiceBuilder_Shelf_ShelfRow_Scope())
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf_ShelfRow_Scope() -> Shelf.__safeDI_ShelfServiceCarrier_ShelfRow<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_ShelfRow_Scope_shelfService() })
		        }
		        func __safeDI_shelf() -> Shelf {
		            _ = Shelf.__safeDI_Shelf_238026BDB81D4053.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        self.init(shelf: shelf)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenNestedPlacesAreHandedValuesBesideThemInReverseOrder() async throws {
		// `Drawer`’s and `Shelf`’s places lie beneath types of their own, `DrawerRow`’s beside a second place, and the loop
		// passes a `@Sendable` builder of `Drawer`. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let row: DrawerRow"]),
				seamFixtureType(named: "DrawerRow", declarations: ["@Instantiated let drawerService: any DrawerService", "@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let row: ShelfRow"]),
				seamFixtureType(named: "ShelfRow", declarations: ["@Instantiated let shelfService: any ShelfService"]),
				"public protocol DrawerService {}",
				"public protocol ShelfService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shelf: Shelf"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let content: DrawerContent"]),
				seamFixtureType(named: "DrawerContent", declarations: ["@Instantiated let shelf: Shelf"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let drawerBuilder: SendableInstantiator<Drawer>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf_ShelfRow_Scope_shelfService() -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_118C60ADB56EDE62.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultShelfService(drawerBuilder: drawerBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_DrawerRow_Scope_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_content() -> DrawerContent {
		                    func __safeDI_shelf() -> Shelf {
		                        _ = Shelf.__safeDI_Shelf_238026BDB81D4053.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                    }
		                    let shelf: Shelf = __safeDI_shelf()
		                    return DrawerContent(shelf: shelf)
		                }
		                let content: DrawerContent = __safeDI_content()
		                return DefaultDrawerService(content: content)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Drawer_DrawerRow_Scope_shelfService(_ scope_drawerService: any DrawerService) -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_118C60ADB56EDE62.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultShelfService(drawerBuilder: drawerBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(row: __safeDI_drawerServiceBuilder_Drawer_DrawerRow_Scope())
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_DrawerRow_Scope() -> Drawer.__safeDI_DrawerServiceCarrier_DrawerRow<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_DrawerRow_Scope_drawerService() })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Drawer() -> Drawer.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(row: __safeDI_shelfServiceBuilder_Drawer_DrawerRow_Scope())
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Drawer_DrawerRow_Scope() -> Drawer.__safeDI_ShelfServiceCarrier_DrawerRow<any ShelfService> {
		            .init(shelfService: { scope_drawerService in __safeDI_shelfServiceBuilder_Drawer_DrawerRow_Scope_shelfService(scope_drawerService) })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(row: __safeDI_shelfServiceBuilder_Shelf_ShelfRow_Scope())
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf_ShelfRow_Scope() -> Shelf.__safeDI_ShelfServiceCarrier_ShelfRow<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_ShelfRow_Scope_shelfService() })
		        }
		        func __safeDI_shelf() -> Shelf {
		            _ = Shelf.__safeDI_Shelf_238026BDB81D4053.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        self.init(shelf: shelf)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresFunctionsWhereEachRouteReachesThem_whenTwoSendableBuildersReachOneLoopThroughDifferentSeams() async throws {
		// `Root`’s `@Sendable` builders of `Drawer` and `Shelf` both reach the loop of `Panel`, past the functions of different
		// calls: none of them lies above it on both routes.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol PanelService {}",
				"public protocol ShelfService {}",
				"public protocol DrawerService {}",
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawerBuilder: SendableInstantiator<Drawer>", "@Instantiated let shelfBuilder: SendableInstantiator<Shelf>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                func __safeDI_drawerService() -> DefaultDrawerService {
		                    func __safeDI_panel() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panel: Panel = __safeDI_panel()
		                    return DefaultDrawerService(panel: panel)
		                }
		                let drawerService: any DrawerService = __safeDI_drawerService()
		                func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                    func __safeDI_panelService() -> DefaultPanelService {
		                        func __safeDI_panelBuilder() -> Panel {
		                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                        }
		                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                        return DefaultPanelService(panelBuilder: panelBuilder)
		                    }
		                    let panelService: any PanelService = __safeDI_panelService()
		                    return panelService
		                }
		                func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                    .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                }
		                return drawerService
		            }
		            func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		            }
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		        @Sendable nonisolated func __safeDI_shelfBuilder() -> Shelf {
		            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                func __safeDI_shelfService() -> DefaultShelfService {
		                    func __safeDI_panel() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panel: Panel = __safeDI_panel()
		                    return DefaultShelfService(panel: panel)
		                }
		                let shelfService: any ShelfService = __safeDI_shelfService()
		                func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                    func __safeDI_panelService() -> DefaultPanelService {
		                        func __safeDI_panelBuilder() -> Panel {
		                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                        }
		                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                        return DefaultPanelService(panelBuilder: panelBuilder)
		                    }
		                    let panelService: any PanelService = __safeDI_panelService()
		                    return panelService
		                }
		                func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                    .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                }
		                return shelfService
		            }
		            func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		            }
		            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        let shelfBuilder = SendableInstantiator<Shelf>(__safeDI_shelfBuilder)
		        self.init(drawerBuilder: drawerBuilder, shelfBuilder: shelfBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresFunctionsWhereEachRouteReachesThem_whenTwoSendableBuildersReachOneLoopThroughDifferentSeamsInReverseOrder() async throws {
		// `Root`’s `@Sendable` builders of `Drawer` and `Shelf` both reach the loop of `Panel`, past the functions of different
		// calls: none of them lies above it on both routes. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
				"public protocol DrawerService {}",
				"public protocol ShelfService {}",
				"public protocol PanelService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shelfBuilder: SendableInstantiator<Shelf>", "@Instantiated let drawerBuilder: SendableInstantiator<Drawer>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_shelfBuilder() -> Shelf {
		            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                func __safeDI_shelfService() -> DefaultShelfService {
		                    func __safeDI_panel() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panel: Panel = __safeDI_panel()
		                    return DefaultShelfService(panel: panel)
		                }
		                let shelfService: any ShelfService = __safeDI_shelfService()
		                func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                    func __safeDI_panelService() -> DefaultPanelService {
		                        func __safeDI_panelBuilder() -> Panel {
		                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                        }
		                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                        return DefaultPanelService(panelBuilder: panelBuilder)
		                    }
		                    let panelService: any PanelService = __safeDI_panelService()
		                    return panelService
		                }
		                func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                    .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                }
		                return shelfService
		            }
		            func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		            }
		            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        let shelfBuilder = SendableInstantiator<Shelf>(__safeDI_shelfBuilder)
		        @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                func __safeDI_drawerService() -> DefaultDrawerService {
		                    func __safeDI_panel() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panel: Panel = __safeDI_panel()
		                    return DefaultDrawerService(panel: panel)
		                }
		                let drawerService: any DrawerService = __safeDI_drawerService()
		                func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                    func __safeDI_panelService() -> DefaultPanelService {
		                        func __safeDI_panelBuilder() -> Panel {
		                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                        }
		                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                        return DefaultPanelService(panelBuilder: panelBuilder)
		                    }
		                    let panelService: any PanelService = __safeDI_panelService()
		                    return panelService
		                }
		                func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                    .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                }
		                return drawerService
		            }
		            func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		            }
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(shelfBuilder: shelfBuilder, drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenRoutesToOneCallShareSomeOfTheCallsAroundIt() async throws {
		// `Root` enters the loop of `Drawer` and `Panel` at both, so the routes to each call pass some of the same calls and some
		// of their own, one of them in a `@Sendable` builder.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol DrawerService {}",
				"public protocol PanelService {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
				seamFixtureType(named: "PanelContent", declarations: ["@Instantiated let drawer: Drawer", "@Instantiated let panelBuilder: Instantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let content: PanelContent"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawer: Drawer", "@Instantiated let panelBuilder: Instantiator<Panel>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                        func __safeDI_panelService() -> DefaultPanelService {
		                            func __safeDI_content() -> PanelContent {
		                                func __safeDI_drawer() -> Drawer {
		                                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                                }
		                                let drawer: Drawer = __safeDI_drawer()
		                                func __safeDI_panelBuilder() -> Panel {
		                                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                }
		                                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                                return PanelContent(drawer: drawer, panelBuilder: panelBuilder)
		                            }
		                            let content: PanelContent = __safeDI_content()
		                            return DefaultPanelService(content: content)
		                        }
		                        let panelService: any PanelService = __safeDI_panelService()
		                        return panelService
		                    }
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultDrawerService(panelBuilder: panelBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            @Sendable nonisolated func __safeDI_panelService() -> DefaultPanelService {
		                func __safeDI_content() -> PanelContent {
		                    func __safeDI_drawer() -> Drawer {
		                        _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                            func __safeDI_drawerService() -> DefaultDrawerService {
		                                @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                }
		                                let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                                return DefaultDrawerService(panelBuilder: panelBuilder)
		                            }
		                            let drawerService: any DrawerService = __safeDI_drawerService()
		                            return drawerService
		                        }
		                        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                        }
		                        return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                    }
		                    let drawer: Drawer = __safeDI_drawer()
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return PanelContent(drawer: drawer, panelBuilder: panelBuilder)
		                }
		                let content: PanelContent = __safeDI_content()
		                return DefaultPanelService(content: content)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        func __safeDI_drawer() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawer: Drawer = __safeDI_drawer()
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(drawer: drawer, panelBuilder: panelBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenRoutesToOneCallShareSomeOfTheCallsAroundItInReverseOrder() async throws {
		// `Root` enters the loop of `Drawer` and `Panel` at both, so the routes to each call pass some of the same calls and some
		// of their own, one of them in a `@Sendable` builder. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				"public protocol PanelService {}",
				"public protocol DrawerService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let drawer: Drawer"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let content: PanelContent"]),
				seamFixtureType(named: "PanelContent", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let drawer: Drawer"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            @Sendable nonisolated func __safeDI_panelService() -> DefaultPanelService {
		                func __safeDI_content() -> PanelContent {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    func __safeDI_drawer() -> Drawer {
		                        _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                            func __safeDI_drawerService() -> DefaultDrawerService {
		                                @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                }
		                                let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                                return DefaultDrawerService(panelBuilder: panelBuilder)
		                            }
		                            let drawerService: any DrawerService = __safeDI_drawerService()
		                            return drawerService
		                        }
		                        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                        }
		                        return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                    }
		                    let drawer: Drawer = __safeDI_drawer()
		                    return PanelContent(panelBuilder: panelBuilder, drawer: drawer)
		                }
		                let content: PanelContent = __safeDI_content()
		                return DefaultPanelService(content: content)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                        func __safeDI_panelService() -> DefaultPanelService {
		                            func __safeDI_content() -> PanelContent {
		                                func __safeDI_panelBuilder() -> Panel {
		                                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                }
		                                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                                func __safeDI_drawer() -> Drawer {
		                                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                                }
		                                let drawer: Drawer = __safeDI_drawer()
		                                return PanelContent(panelBuilder: panelBuilder, drawer: drawer)
		                            }
		                            let content: PanelContent = __safeDI_content()
		                            return DefaultPanelService(content: content)
		                        }
		                        let panelService: any PanelService = __safeDI_panelService()
		                        return panelService
		                    }
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultDrawerService(panelBuilder: panelBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        func __safeDI_drawer() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawer: Drawer = __safeDI_drawer()
		        self.init(panelBuilder: panelBuilder, drawer: drawer)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresFunctionsWhereEachRouteReachesThem_whenLoopOfTwoSeamsIsEnteredPastSendableBuilderOfOneOfThem() async throws {
		// `Drawer` and `Panel` build each other through `App`’s types, `Drawer` in a `@Sendable` builder, and `Shelf`’s fill enters
		// the loop at both beside `Root`’s own `Panel`.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol DrawerService {}",
				"public protocol ShelfService {}",
				"public protocol PanelService {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>", "@Instantiated let panelBuilder: Instantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let drawerBuilder: SendableInstantiator<Drawer>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shelf: Shelf", "@Instantiated let panel: Panel"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		            func __safeDI_shelfService() -> DefaultShelfService {
		                func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultShelfService(drawerBuilder: drawerBuilder, panelBuilder: panelBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            @Sendable nonisolated func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_panel() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                        func __safeDI_panelService() -> DefaultPanelService {
		                            @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                                _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                            }
		                            let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                            return DefaultPanelService(drawerBuilder: drawerBuilder)
		                        }
		                        let panelService: any PanelService = __safeDI_panelService()
		                        return panelService
		                    }
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panel: Panel = __safeDI_panel()
		                return DefaultDrawerService(panel: panel)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            return __safeDI_fillBody_7ED7A85AF27B48FE()
		        }
		        @Sendable nonisolated func __safeDI_fillBody_7ED7A85AF27B48FE() -> any PanelService {
		            @Sendable nonisolated func __safeDI_panelService() -> DefaultPanelService {
		                @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                        func __safeDI_drawerService() -> DefaultDrawerService {
		                            func __safeDI_panel() -> Panel {
		                                _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                            }
		                            let panel: Panel = __safeDI_panel()
		                            return DefaultDrawerService(panel: panel)
		                        }
		                        let drawerService: any DrawerService = __safeDI_drawerService()
		                        return drawerService
		                    }
		                    func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                        .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                    }
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultPanelService(drawerBuilder: drawerBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		        }
		        func __safeDI_shelf() -> Shelf {
		            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        func __safeDI_panel() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panel: Panel = __safeDI_panel()
		        self.init(shelf: shelf, panel: panel)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesFunctionsOfCallAround_whenCallBeneathSeamOfAppReadsValueItsPlaceHandsIt() async throws {
		// `Shell`, a seam of `App`, builds the loop in its own initializer: `Drawer`’s place of a `PanelService` is handed the
		// `drawerService` beside it, which the call inside the type that fills it reads.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol DrawerService {}",
				"public protocol PanelService {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService", "@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shell: Shell"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_shell() -> Shell {
		            _ = Shell.__safeDI_Shell_CBF29CE484222325.self
		            return Shell()
		        }
		        let shell: Shell = __safeDI_shell()
		        self.init(shell: shell)
		    }
		}

		extension Shell {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public init() {
		        @inline(never) func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            @inline(never) func __safeDI_panelService() -> DefaultPanelService {
		                @inline(never) func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_7FC866C8C6066B4E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultPanelService(drawerBuilder: drawerBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @inline(never) func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            @inline(never) func __safeDI_drawerService() -> DefaultDrawerService {
		                @inline(never) func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_7FC866C8C6066B4E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultDrawerService(drawerBuilder: drawerBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @inline(never) func __safeDI_panelServiceBuilder_Drawer_panelService(_ scope_drawerService: any DrawerService) -> any PanelService {
		            @inline(never) func __safeDI_panelService() -> DefaultPanelService {
		                @inline(never) func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_7FC866C8C6066B4E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultPanelService(drawerBuilder: drawerBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @inline(never) func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        @inline(never) func __safeDI_panelServiceBuilder_Drawer() -> Drawer.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { scope_drawerService in __safeDI_panelServiceBuilder_Drawer_panelService(scope_drawerService) })
		        }
		        @inline(never) func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        @inline(never) func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}

		extension Shell {
		    public enum __safeDI_Shell_CBF29CE484222325 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesFunctionsOfCallAround_whenCallBeneathSeamOfAppReadsValueItsPlaceHandsItInReverseOrder() async throws {
		// `Shell`, a seam of `App`, builds the loop in its own initializer: `Drawer`’s place of a `PanelService` is handed the
		// `drawerService` beside it, which the call inside the type that fills it reads. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService", "@Instantiated let drawerService: any DrawerService"]),
				"public protocol PanelService {}",
				"public protocol DrawerService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shell: Shell"]),
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_shell() -> Shell {
		            _ = Shell.__safeDI_Shell_CBF29CE484222325.self
		            return Shell()
		        }
		        let shell: Shell = __safeDI_shell()
		        self.init(shell: shell)
		    }
		}

		extension Shell {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public init() {
		        @inline(never) func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            @inline(never) func __safeDI_panelService() -> DefaultPanelService {
		                @inline(never) func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_A29DD73635BFA09A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultPanelService(drawerBuilder: drawerBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @inline(never) func __safeDI_drawerServiceBuilder_Drawer_drawerService(_ scope_panelService: any PanelService) -> any DrawerService {
		            @inline(never) func __safeDI_drawerService() -> DefaultDrawerService {
		                @inline(never) func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_A29DD73635BFA09A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultDrawerService(drawerBuilder: drawerBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @inline(never) func __safeDI_panelServiceBuilder_Drawer_panelService() -> any PanelService {
		            @inline(never) func __safeDI_panelService() -> DefaultPanelService {
		                @inline(never) func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_A29DD73635BFA09A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultPanelService(drawerBuilder: drawerBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @inline(never) func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { scope_panelService in __safeDI_drawerServiceBuilder_Drawer_drawerService(scope_panelService) })
		        }
		        @inline(never) func __safeDI_panelServiceBuilder_Drawer() -> Drawer.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Drawer_panelService() })
		        }
		        @inline(never) func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        @inline(never) func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}

		extension Shell {
		    public enum __safeDI_Shell_CBF29CE484222325 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenSendableCallBeneathSeamOfAppReadsValueItsPlaceHandsIt() async throws {
		// `Shell`, a seam of `App`, builds the loop in its own initializer, past a `@Sendable` builder in the type that fills the
		// place whose function is handed a value.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol DrawerService {}",
				"public protocol PanelService {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService", "@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let drawerBuilder: SendableInstantiator<Drawer>"]),
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shell: Shell"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_shell() -> Shell {
		            _ = Shell.__safeDI_Shell_CBF29CE484222325.self
		            return Shell()
		        }
		        let shell: Shell = __safeDI_shell()
		        self.init(shell: shell)
		    }
		}

		extension Shell {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public init() {
		        @inline(never) func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            @inline(never) func __safeDI_panelService() -> DefaultPanelService {
		                @inline(never) @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_7FC866C8C6066B4E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultPanelService(drawerBuilder: drawerBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            @inline(never) func __safeDI_drawerService() -> DefaultDrawerService {
		                @inline(never) func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_7FC866C8C6066B4E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultDrawerService(drawerBuilder: drawerBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_panelServiceBuilder_Drawer_panelService(_ scope_drawerService: any DrawerService) -> any PanelService {
		            @inline(never) func __safeDI_panelService() -> DefaultPanelService {
		                @inline(never) @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_7FC866C8C6066B4E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultPanelService(drawerBuilder: drawerBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_panelServiceBuilder_Drawer() -> Drawer.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { scope_drawerService in __safeDI_panelServiceBuilder_Drawer_panelService(scope_drawerService) })
		        }
		        @inline(never) func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        @inline(never) func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}

		extension Shell {
		    public enum __safeDI_Shell_CBF29CE484222325 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenSendableCallBeneathSeamOfAppReadsValueItsPlaceHandsItInReverseOrder() async throws {
		// `Shell`, a seam of `App`, builds the loop in its own initializer, past a `@Sendable` builder in the type that fills the
		// place whose function is handed a value. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService", "@Instantiated let drawerService: any DrawerService"]),
				"public protocol PanelService {}",
				"public protocol DrawerService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shell: Shell"]),
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let drawerBuilder: SendableInstantiator<Drawer>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_shell() -> Shell {
		            _ = Shell.__safeDI_Shell_CBF29CE484222325.self
		            return Shell()
		        }
		        let shell: Shell = __safeDI_shell()
		        self.init(shell: shell)
		    }
		}

		extension Shell {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public init() {
		        @inline(never) func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            @inline(never) func __safeDI_panelService() -> DefaultPanelService {
		                @inline(never) @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_A29DD73635BFA09A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultPanelService(drawerBuilder: drawerBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService(_ scope_panelService: any PanelService) -> any DrawerService {
		            @inline(never) func __safeDI_drawerService() -> DefaultDrawerService {
		                @inline(never) func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_A29DD73635BFA09A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultDrawerService(drawerBuilder: drawerBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_panelServiceBuilder_Drawer_panelService() -> any PanelService {
		            @inline(never) func __safeDI_panelService() -> DefaultPanelService {
		                @inline(never) @Sendable nonisolated func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_A29DD73635BFA09A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer(), __safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Drawer())
		                }
		                let drawerBuilder = SendableInstantiator<Drawer>(__safeDI_drawerBuilder)
		                return DefaultPanelService(drawerBuilder: drawerBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { scope_panelService in __safeDI_drawerServiceBuilder_Drawer_drawerService(scope_panelService) })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_panelServiceBuilder_Drawer() -> Drawer.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Drawer_panelService() })
		        }
		        @inline(never) func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        @inline(never) func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}

		extension Shell {
		    public enum __safeDI_Shell_CBF29CE484222325 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenTypesOfAppLoopBesideSeamsAndOneIsReachedAgainPastSendableBuilder() async throws {
		// `Row` and `Box` loop without a seam between them, inside a fill of `Panel`; `Row`’s `@Sendable` builder of `Tray` leads
		// back to `Box`, so what the routes to both pass changes after their first callers have handed it down.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol DrawerService {}",
				"public protocol PanelService {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let lidLazy: LazilyInstantiated<Lid>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let rowBuilder: Instantiator<Row>"]),
				seamFixtureType(named: "Box", declarations: ["@Instantiated let rowLazy: LazilyInstantiated<Row>", "@Instantiated let panelLazy: LazilyInstantiated<Panel>"]),
				seamFixtureType(named: "Row", declarations: ["@Instantiated let drawer: Drawer", "@Instantiated let trayBuilder: SendableInstantiator<Tray>", "@Instantiated let boxBuilder: Instantiator<Box>"]),
				seamFixtureType(named: "Tray", declarations: ["@Instantiated let box: Box"]),
				seamFixtureType(named: "Lid", declarations: ["@Instantiated let panelLazy: LazilyInstantiated<Panel>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let lidLazy: LazilyInstantiated<Lid>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            func __safeDI_panelService() -> DefaultPanelService {
		                func __safeDI_rowBuilder() -> Row {
		                    func __safeDI_drawer() -> Drawer {
		                        _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                            func __safeDI_drawerService() -> DefaultDrawerService {
		                                func __safeDI_lidLazy() -> Lid {
		                                    func __safeDI_panelLazy() -> Panel {
		                                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                    }
		                                    let panelLazy = LazilyInstantiated<Panel>(__safeDI_panelLazy)
		                                    return Lid(panelLazy: panelLazy)
		                                }
		                                let lidLazy = LazilyInstantiated<Lid>(__safeDI_lidLazy)
		                                return DefaultDrawerService(lidLazy: lidLazy)
		                            }
		                            let drawerService: any DrawerService = __safeDI_drawerService()
		                            return drawerService
		                        }
		                        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                        }
		                        return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                    }
		                    let drawer: Drawer = __safeDI_drawer()
		                    @Sendable nonisolated func __safeDI_trayBuilder() -> Tray {
		                        let box: Box = __safeDI_box()
		                        return Tray(box: box)
		                    }
		                    @Sendable nonisolated func __safeDI_box() -> Box {
		                        let rowLazy = LazilyInstantiated<Row>(__safeDI_rowLazy)
		                        func __safeDI_panelLazy() -> Panel {
		                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                        }
		                        let panelLazy = LazilyInstantiated<Panel>(__safeDI_panelLazy)
		                        return Box(rowLazy: rowLazy, panelLazy: panelLazy)
		                    }
		                    @Sendable nonisolated func __safeDI_rowLazy() -> Row {
		                        func __safeDI_drawer() -> Drawer {
		                            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                                func __safeDI_drawerService() -> DefaultDrawerService {
		                                    func __safeDI_lidLazy() -> Lid {
		                                        func __safeDI_panelLazy() -> Panel {
		                                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                        }
		                                        let panelLazy = LazilyInstantiated<Panel>(__safeDI_panelLazy)
		                                        return Lid(panelLazy: panelLazy)
		                                    }
		                                    let lidLazy = LazilyInstantiated<Lid>(__safeDI_lidLazy)
		                                    return DefaultDrawerService(lidLazy: lidLazy)
		                                }
		                                let drawerService: any DrawerService = __safeDI_drawerService()
		                                return drawerService
		                            }
		                            func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                                .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                            }
		                            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                        }
		                        let drawer: Drawer = __safeDI_drawer()
		                        let trayBuilder = SendableInstantiator<Tray>(__safeDI_trayBuilder)
		                        let boxBuilder = Instantiator<Box>(__safeDI_box)
		                        return Row(drawer: drawer, trayBuilder: trayBuilder, boxBuilder: boxBuilder)
		                    }
		                    let trayBuilder = SendableInstantiator<Tray>(__safeDI_trayBuilder)
		                    let boxBuilder = Instantiator<Box>(__safeDI_box)
		                    return Row(drawer: drawer, trayBuilder: trayBuilder, boxBuilder: boxBuilder)
		                }
		                let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
		                return DefaultPanelService(rowBuilder: rowBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        func __safeDI_lidLazy() -> Lid {
		            func __safeDI_panelLazy() -> Panel {
		                _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		            }
		            let panelLazy = LazilyInstantiated<Panel>(__safeDI_panelLazy)
		            return Lid(panelLazy: panelLazy)
		        }
		        let lidLazy = LazilyInstantiated<Lid>(__safeDI_lidLazy)
		        self.init(lidLazy: lidLazy)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenTypesOfAppLoopBesideSeamsAndOneIsReachedAgainPastSendableBuilderInReverseOrder() async throws {
		// `Row` and `Box` loop without a seam between them, inside a fill of `Panel`; `Row`’s `@Sendable` builder of `Tray` leads
		// back to `Box`, so what the routes to both pass changes after their first callers have handed it down. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				"public protocol PanelService {}",
				"public protocol DrawerService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let lidLazy: LazilyInstantiated<Lid>"]),
				seamFixtureType(named: "Lid", declarations: ["@Instantiated let panelLazy: LazilyInstantiated<Panel>"]),
				seamFixtureType(named: "Tray", declarations: ["@Instantiated let box: Box"]),
				seamFixtureType(named: "Row", declarations: ["@Instantiated let boxBuilder: Instantiator<Box>", "@Instantiated let trayBuilder: SendableInstantiator<Tray>", "@Instantiated let drawer: Drawer"]),
				seamFixtureType(named: "Box", declarations: ["@Instantiated let panelLazy: LazilyInstantiated<Panel>", "@Instantiated let rowLazy: LazilyInstantiated<Row>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let rowBuilder: Instantiator<Row>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let lidLazy: LazilyInstantiated<Lid>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            func __safeDI_panelService() -> DefaultPanelService {
		                func __safeDI_rowBuilder() -> Row {
		                    @Sendable nonisolated func __safeDI_boxBuilder() -> Box {
		                        func __safeDI_panelLazy() -> Panel {
		                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                        }
		                        let panelLazy = LazilyInstantiated<Panel>(__safeDI_panelLazy)
		                        let rowLazy = LazilyInstantiated<Row>(__safeDI_rowLazy)
		                        return Box(panelLazy: panelLazy, rowLazy: rowLazy)
		                    }
		                    @Sendable nonisolated func __safeDI_rowLazy() -> Row {
		                        let boxBuilder = Instantiator<Box>(__safeDI_boxBuilder)
		                        let trayBuilder = SendableInstantiator<Tray>(__safeDI_trayBuilder)
		                        func __safeDI_drawer() -> Drawer {
		                            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                                func __safeDI_drawerService() -> DefaultDrawerService {
		                                    func __safeDI_lidLazy() -> Lid {
		                                        func __safeDI_panelLazy() -> Panel {
		                                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                        }
		                                        let panelLazy = LazilyInstantiated<Panel>(__safeDI_panelLazy)
		                                        return Lid(panelLazy: panelLazy)
		                                    }
		                                    let lidLazy = LazilyInstantiated<Lid>(__safeDI_lidLazy)
		                                    return DefaultDrawerService(lidLazy: lidLazy)
		                                }
		                                let drawerService: any DrawerService = __safeDI_drawerService()
		                                return drawerService
		                            }
		                            func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                                .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                            }
		                            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                        }
		                        let drawer: Drawer = __safeDI_drawer()
		                        return Row(boxBuilder: boxBuilder, trayBuilder: trayBuilder, drawer: drawer)
		                    }
		                    @Sendable nonisolated func __safeDI_trayBuilder() -> Tray {
		                        let box: Box = __safeDI_boxBuilder()
		                        return Tray(box: box)
		                    }
		                    let boxBuilder = Instantiator<Box>(__safeDI_boxBuilder)
		                    let trayBuilder = SendableInstantiator<Tray>(__safeDI_trayBuilder)
		                    func __safeDI_drawer() -> Drawer {
		                        _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                            func __safeDI_drawerService() -> DefaultDrawerService {
		                                func __safeDI_lidLazy() -> Lid {
		                                    func __safeDI_panelLazy() -> Panel {
		                                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                                    }
		                                    let panelLazy = LazilyInstantiated<Panel>(__safeDI_panelLazy)
		                                    return Lid(panelLazy: panelLazy)
		                                }
		                                let lidLazy = LazilyInstantiated<Lid>(__safeDI_lidLazy)
		                                return DefaultDrawerService(lidLazy: lidLazy)
		                            }
		                            let drawerService: any DrawerService = __safeDI_drawerService()
		                            return drawerService
		                        }
		                        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                        }
		                        return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                    }
		                    let drawer: Drawer = __safeDI_drawer()
		                    return Row(boxBuilder: boxBuilder, trayBuilder: trayBuilder, drawer: drawer)
		                }
		                let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
		                return DefaultPanelService(rowBuilder: rowBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        func __safeDI_lidLazy() -> Lid {
		            func __safeDI_panelLazy() -> Panel {
		                _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		            }
		            let panelLazy = LazilyInstantiated<Panel>(__safeDI_panelLazy)
		            return Lid(panelLazy: panelLazy)
		        }
		        let lidLazy = LazilyInstantiated<Lid>(__safeDI_lidLazy)
		        self.init(lidLazy: lidLazy)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenSeamOfLoopBuildsAnotherInItsOwnSendableBuilder() async throws {
		// `Panel` holds a place of a `ShelfService` and a `@Sendable` builder of `Shelf`, whose own place takes the same service, so
		// one type fills places of both, plain and `@Sendable`, and the loop leads back through `Drawer`.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol DrawerService {}",
				"public protocol PanelService {}",
				"public protocol ShelfService {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService", "@Instantiated let shelfService: any ShelfService", "@Instantiated let shelfBuilder: SendableInstantiator<Shelf>"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				seamFixtureType(named: "ShelfContent", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let contentBuilder: Instantiator<ShelfContent>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService(_ scope_shelfBuilder: SendableInstantiator<Shelf>) -> any PanelService {
		            func __safeDI_panelService() -> DefaultPanelService {
		                func __safeDI_shelfBuilder() -> Shelf {
		                    _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                }
		                let shelfBuilder = Instantiator<Shelf>(__safeDI_shelfBuilder)
		                return DefaultPanelService(shelfBuilder: shelfBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Panel_shelfService(_ scope_shelfBuilder: SendableInstantiator<Shelf>, _ scope_panelService: any PanelService) -> any ShelfService {
		            return __safeDI_fillBody_9DEFF442942BD36B()
		        }
		        @Sendable nonisolated func __safeDI_fillBody_9DEFF442942BD36B() -> any ShelfService {
		            func __safeDI_contentBuilder() -> ShelfContent {
		                func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                        func __safeDI_drawerService() -> DefaultDrawerService {
		                            @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                                _ = Panel.__safeDI_Panel_4C4C5423566BBE5F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Panel(), __safeDI_shelfServiceSendableBuilder: __safeDI_shelfServiceSendableBuilder_Panel())
		                            }
		                            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                            return DefaultDrawerService(panelBuilder: panelBuilder)
		                        }
		                        let drawerService: any DrawerService = __safeDI_drawerService()
		                        return drawerService
		                    }
		                    func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                        .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                    }
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return ShelfContent(drawerBuilder: drawerBuilder)
		            }
		            func __safeDI_shelfService() -> DefaultShelfService {
		                let contentBuilder = Instantiator<ShelfContent>(__safeDI_contentBuilder)
		                return DefaultShelfService(contentBuilder: contentBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf_Shelf_shelfService() -> any ShelfService {
		            return __safeDI_fillBody_9DEFF442942BD36B()
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { scope_shelfBuilder in __safeDI_panelServiceBuilder_Panel_panelService(scope_shelfBuilder) })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Panel() -> Panel.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { scope_shelfBuilder, scope_panelService in __safeDI_shelfServiceBuilder_Panel_shelfService(scope_shelfBuilder, scope_panelService) })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceSendableBuilder_Panel() -> Panel.__safeDI_ShelfServiceSendableCarrier<any ShelfService> {
		            .init(shelfBuilder: { __safeDI_shelfServiceBuilder_Shelf() })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_Shelf_shelfService() })
		        }
		        func __safeDI_panel() -> Panel {
		            _ = Panel.__safeDI_Panel_4C4C5423566BBE5F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Panel(), __safeDI_shelfServiceSendableBuilder: __safeDI_shelfServiceSendableBuilder_Panel())
		        }
		        let panel: Panel = __safeDI_panel()
		        self.init(panel: panel)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksFunctionsSendable_whenSeamOfLoopBuildsAnotherInItsOwnSendableBuilderInReverseOrder() async throws {
		// `Panel` holds a place of a `ShelfService` and a `@Sendable` builder of `Shelf`, whose own place takes the same service, so
		// one type fills places of both, plain and `@Sendable`, and the loop leads back through `Drawer`. Every declaration is in reverse.
		let output = try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let shelfBuilder: SendableInstantiator<Shelf>", "@Instantiated let shelfService: any ShelfService", "@Instantiated let panelService: any PanelService"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"]),
				"public protocol ShelfService {}",
				"public protocol PanelService {}",
				"public protocol DrawerService {}",
			],
			app: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let contentBuilder: Instantiator<ShelfContent>"]),
				seamFixtureType(named: "ShelfContent", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultPanelService", fulfilling: "PanelService", declarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
			],
		), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService(_ scope_shelfBuilder: SendableInstantiator<Shelf>, _ scope_shelfService: any ShelfService) -> any PanelService {
		            func __safeDI_panelService() -> DefaultPanelService {
		                func __safeDI_shelfBuilder() -> Shelf {
		                    _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                }
		                let shelfBuilder = Instantiator<Shelf>(__safeDI_shelfBuilder)
		                return DefaultPanelService(shelfBuilder: shelfBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Panel_shelfService(_ scope_shelfBuilder: SendableInstantiator<Shelf>) -> any ShelfService {
		            return __safeDI_fillBody_0F7C313FE7BD2DAB()
		        }
		        @Sendable nonisolated func __safeDI_fillBody_0F7C313FE7BD2DAB() -> any ShelfService {
		            func __safeDI_contentBuilder() -> ShelfContent {
		                func __safeDI_drawerBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                        func __safeDI_drawerService() -> DefaultDrawerService {
		                            @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		                                _ = Panel.__safeDI_Panel_F7847FB4B30CC183.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Panel(), __safeDI_shelfServiceSendableBuilder: __safeDI_shelfServiceSendableBuilder_Panel())
		                            }
		                            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		                            return DefaultDrawerService(panelBuilder: panelBuilder)
		                        }
		                        let drawerService: any DrawerService = __safeDI_drawerService()
		                        return drawerService
		                    }
		                    func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                        .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                    }
		                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                }
		                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                return ShelfContent(drawerBuilder: drawerBuilder)
		            }
		            func __safeDI_shelfService() -> DefaultShelfService {
		                let contentBuilder = Instantiator<ShelfContent>(__safeDI_contentBuilder)
		                return DefaultShelfService(contentBuilder: contentBuilder)
		            }
		            let shelfService: any ShelfService = __safeDI_shelfService()
		            return shelfService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf_Shelf_shelfService() -> any ShelfService {
		            return __safeDI_fillBody_0F7C313FE7BD2DAB()
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { scope_shelfBuilder, scope_shelfService in __safeDI_panelServiceBuilder_Panel_panelService(scope_shelfBuilder, scope_shelfService) })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Panel() -> Panel.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { scope_shelfBuilder in __safeDI_shelfServiceBuilder_Panel_shelfService(scope_shelfBuilder) })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceSendableBuilder_Panel() -> Panel.__safeDI_ShelfServiceSendableCarrier<any ShelfService> {
		            .init(shelfBuilder: { __safeDI_shelfServiceBuilder_Shelf() })
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_Shelf_shelfService() })
		        }
		        func __safeDI_panel() -> Panel {
		            _ = Panel.__safeDI_Panel_F7847FB4B30CC183.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel(), __safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Panel(), __safeDI_shelfServiceSendableBuilder: __safeDI_shelfServiceSendableBuilder_Panel())
		        }
		        let panel: Panel = __safeDI_panel()
		        self.init(panel: panel)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesCall_whenRouteThroughSendableBuilderPassesNoCallThatDeclaresFunctionItNames() async {
		// `Drawer`’s fill builds `Drawer` again, whose call names that fill, and `Root`’s `@Sendable` builder of `Shelf` reaches
		// the same call through a fill of its own, past no function of `Drawer`’s call.
		let messages = await errorMessages(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol ShelfService {}",
				seamFixtureType(named: "ShelfRow", declarations: ["@Instantiated let shelfService: any ShelfService"]),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let row: ShelfRow"]),
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawer: Drawer", "@Instantiated let shelfBuilder: SendableInstantiator<Shelf>"]),
			],
		))
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: seam-world root tree (kind fillHoldsCall). Please file an issue with this graph."])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesLoop_whenEachRouteToCallPassesCallAnotherRouteLeavesOut(isReversed: Bool) async {
		// Both fills build a seam that takes the other’s service, so each call of the loop is reached past different calls, in
		// whichever order the types declare what they build.
		func inOrder(_ declarations: [String]) -> [String] {
			isReversed ? declarations.reversed() : declarations
		}
		let messages = await errorMessages(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol BookService {}",
				"public protocol LampService {}",
				seamFixtureType(named: "Cabinet", isSeam: true, declarations: inOrder(["@Instantiated let bookService: any BookService", "@Instantiated let lampService: any LampService"])),
				seamFixtureType(named: "Shelf", isSeam: true, declarations: inOrder(["@Instantiated let bookService: any BookService", "@Instantiated let lampService: any LampService"])),
				seamFixtureType(named: "BookStand", isSeam: true, declarations: ["@Instantiated let bookService: any BookService"]),
				seamFixtureType(named: "LampStand", isSeam: true, declarations: ["@Instantiated let lampService: any LampService"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultBookService", fulfilling: "BookService", declarations: inOrder(["@Instantiated let bookStandBuilder: Instantiator<BookStand>", "@Instantiated let lampStandBuilder: Instantiator<LampStand>"])),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultLampService", fulfilling: "LampService", declarations: inOrder(["@Instantiated let lampStandBuilder: Instantiator<LampStand>", "@Instantiated let shelfBuilder: Instantiator<Shelf>"])),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let cabinetBuilder: SendableInstantiator<Cabinet>"]),
			],
		))
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: seam-world root tree (kind fillHoldsCall). Please file an issue with this graph."])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsRoutesOfFilledCallsInWorkThatGrowsNoFasterThanTheLoop_whenLoopWhoseCallsDeclareItsFillsDoubles() async {
		// Two seams take each service, and each service’s type builds both seams of the next, the last those of the first: one loop
		// of every call, each of which declares a fill. The generator refuses it after it has found the routes.
		var work = [Int]()
		for size in [3, 6] {
			let services = 0..<size
			let modules = SafeDIToolSeamBuilderParameterTests.modules(
				feature: services.map { "public protocol Service\($0) {}" } + services.flatMap { service in
					["Shelf", "Panel"].map { seamFixtureType(named: "\($0)\(service)", isSeam: true, declarations: ["@Instantiated let service\(service): any Service\(service)"]) }
				},
				app: services.map { service in
					let next = (service + 1) % size
					return SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService\(service)", fulfilling: "Service\(service)", declarations: ["@Instantiated let shelf\(next)Builder: Instantiator<Shelf\(next)>", "@Instantiated let panel\(next)Builder: Instantiator<Panel\(next)>"])
				} + [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel0Builder: SendableInstantiator<Panel0>"])],
			)
			let workLog = GenerationWorkLog(of: [.findingRoutesOfFilledCalls])
			let messages = await GenerationWork.$observer.withValue(workLog.observer) {
				await errorMessages(of: modules)
			}
			#expect(messages == ["SafeDI cannot yet generate code for `Root`: seam-world root tree (kind fillHoldsCall). Please file an issue with this graph."])
			work.append(workLog.recorded.map(\.elementCount).reduce(0, +))
		}
		#expect(work.allSatisfy { $0 > 0 }, "\(work)")
		#expect(zip(work, work.dropFirst()).allSatisfy { Double($1) <= 2.2 * Double($0) }, "\(work)")
	}

	@Test(arguments: LoopShape.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	fileprivate mutating func generate_findsRoutesOfFilledCallsInWorkThatGrowsNoFasterThanTheGraph_whenOneDimensionDoubles(shape: LoopShape) async throws {
		// Were the functions above each call searched for or copied at each, or every call looked at again for each that changes,
		// the work would grow with the square of the dimension, fourfold where that doubles.
		var work = [Int]()
		var workPerLine = [Double]()
		for size in [8, 16, 32, 64] {
			let workLog = GenerationWorkLog(of: [.findingRoutesOfFilledCalls])
			let output = try await GenerationWork.$observer.withValue(workLog.observer) {
				try await executeSafeDIToolMultiModuleTest(
					modules: shape.modules(size: size),
					integration: .moduleInfo,
					compileVerification: size == 8 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			let workOfSize = workLog.recorded.map(\.elementCount).reduce(0, +)
			work.append(workOfSize)
			let lines = try #require(output.modules["App"]).generatedFiles.values.reduce(0) { $0 + $1.split(separator: "\n").count }
			workPerLine.append(Double(workOfSize) / Double(lines))
		}
		// Twice where a dimension doubles, and a little for the sets of keys, whose height, the logarithm of the keys, grows by
		// one.
		#expect(zip(work, work.dropFirst()).allSatisfy { Double($1) <= 2.2 * Double($0) }, "\(work)")
		// A root's work follows the code written for it: a few passes over the calls it writes.
		#expect(workPerLine.allSatisfy { $0 < 4 }, "\(workPerLine)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The messages of the errors `generate` reports for `App`, without the files and lines they name.
	private mutating func errorMessages(of modules: [ModuleFixture]) async -> [String] {
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
			return []
		} catch {
			return "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
	}
}

/// What doubles in the graphs whose work is counted. In each, types of `App` fill the places of `Feature`’s seams, which
/// build each other and seams above them again, and a `@Sendable` builder lies on a loop.
private enum LoopShape: CaseIterable {
	/// The depth of seams, each in a fill of the one before, where every fill builds the topmost seam again.
	case depthReenteringTopmostSeam
	/// The depth, where every fill builds the seam it fills again.
	case depthReenteringOwnSeam
	/// The depth, where the last fill builds every seam again.
	case depthReenteringEverySeamFromLast
	/// The depth, where every fill builds a seam beside the next whose fill builds the seam before again, so that what the
	/// last fill’s `@Sendable` builder adds climbs the depth one seam at a time.
	case depthOfStairs
	/// The depth of two chains of seams that share none, each of whose fills builds a seam the other’s at its depth does.
	case depthOfTwoRoutesMeetingAtEachDepth
	/// The depth of two such chains, whose last fills build as many seams both.
	case depthOfTwoRoutesMeetingAtTheirEnds
	/// The depth, where every fill builds one type of a loop of as many types of `App`, each of which builds both its
	/// neighbours, before it builds the next seam: each depth enters the loop with one more call above it.
	case depthEnteringLoopBeforeNextSeam
	/// The depth, where every fill builds the next seam before it builds its type of such a loop.
	case depthEnteringLoopAfterNextSeam
	/// The depth, where every fill enters such a loop, whose types build their neighbours with `@Sendable` builders.
	case depthEnteringLoopOfSendableBuilders
	/// The depth, where every fill enters such a loop, each of whose types builds the topmost seam again too, so that the
	/// loop holds every seam.
	case depthEnteringLoopReenteringTopmostSeam
	/// The places of one seam, each of whose fills calls another.
	case places
	/// The roots, each above eight seams.
	case roots
	/// The seams of `App` beneath one root, each above eight seams.
	case seamsOfOwnModule
	/// The builders each fill holds of its seam, beneath eight seams.
	case builders
	/// The loops beneath one root, each with types of `App` whose routes pass less once its `@Sendable` builder is followed.
	case loopsFollowedTwice

	func modules(size: Int) -> [ModuleFixture] {
		var feature = [String]()
		var app = [String]()
		/// Adds a seam of `name` with one place, which a type of `App` that holds `declarations` fills.
		func addSeam(named name: String, declarations: [String]) {
			let label = name.prefix(1).lowercased() + name.dropFirst()
			feature.append("public protocol \(name)Service {}")
			feature.append(seamFixtureType(named: name, isSeam: true, declarations: ["@Instantiated let \(label)Service: any \(name)Service"]))
			app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Default\(name)Service", fulfilling: "\(name)Service", declarations: declarations))
		}
		/// Adds `depth` seams, `Shelf0` and on, each in a fill of the one before.
		func addShelves(depth: Int, declarationsOfFill: (Int) -> [String]) {
			for index in 0..<depth {
				let next = index + 1 < depth ? ["@Instantiated let shelf\(index + 1): Shelf\(index + 1)"] : []
				addSeam(named: "Shelf\(index)", declarations: next + declarationsOfFill(index))
			}
		}
		/// A builder of the shelf at `index`, `@Sendable` in the last fill of `depth`.
		func builder(ofShelf index: Int, inFill fill: Int, depth: Int, number: Int = 0) -> String {
			"@Instantiated let shelf\(index)Builder\(number): \(fill + 1 == depth ? "Sendable" : "")Instantiator<Shelf\(index)>"
		}
		func addRoot(named name: String = "Root", isSeam: Bool = false, declarations: [String]) {
			app.append(seamFixtureType(named: name, isSeam: isSeam, isRoot: !isSeam, declarations: declarations))
		}
		switch self {
		case .depthReenteringTopmostSeam:
			addShelves(depth: size) { [builder(ofShelf: 0, inFill: $0, depth: size)] }
			addRoot(declarations: ["@Instantiated let shelf0: Shelf0"])
		case .depthReenteringOwnSeam:
			addShelves(depth: size) { [builder(ofShelf: $0, inFill: $0, depth: size)] }
			addRoot(declarations: ["@Instantiated let shelf0: Shelf0"])
		case .depthReenteringEverySeamFromLast:
			addShelves(depth: size) { fill in
				fill + 1 < size ? [] : (0..<size).map { builder(ofShelf: $0, inFill: fill, depth: size) }
			}
			addRoot(declarations: ["@Instantiated let shelf0: Shelf0"])
		case .depthOfStairs:
			for index in 1..<size {
				addSeam(named: "Stair\(index)", declarations: [builder(ofShelf: index - 1, inFill: index, depth: size)])
			}
			addShelves(depth: size) { $0 == 0 ? [] : ["@Instantiated let stair\($0): Stair\($0)"] }
			addRoot(declarations: ["@Instantiated let shelf0: Shelf0"])
		case .depthOfTwoRoutesMeetingAtEachDepth, .depthOfTwoRoutesMeetingAtTheirEnds:
			for index in 0..<size {
				let panels = switch self {
				case .depthOfTwoRoutesMeetingAtEachDepth: ["@Instantiated let panel\(index): Panel\(index)"]
				case .depthOfTwoRoutesMeetingAtTheirEnds: index + 1 < size ? [] : (0..<size).map { "@Instantiated let panel\($0): Panel\($0)" }
				case .depthReenteringTopmostSeam, .depthReenteringOwnSeam, .depthReenteringEverySeamFromLast, .depthOfStairs, .depthEnteringLoopBeforeNextSeam, .depthEnteringLoopAfterNextSeam, .depthEnteringLoopOfSendableBuilders, .depthEnteringLoopReenteringTopmostSeam, .places, .roots, .seamsOfOwnModule, .builders, .loopsFollowedTwice: [String]()
				}
				addSeam(named: "Panel\(index)", declarations: ["@Instantiated let panel\(index)Builder: Instantiator<Panel\(index)>"])
				for side in ["Left", "Right"] {
					addSeam(named: "\(side)\(index)", declarations: (index + 1 < size ? ["@Instantiated let \(side.lowercased())\(index + 1): \(side)\(index + 1)"] : []) + panels)
				}
			}
			addRoot(declarations: ["@Instantiated let left0Builder: SendableInstantiator<Left0>", "@Instantiated let right0Builder: SendableInstantiator<Right0>"])
		case .depthEnteringLoopBeforeNextSeam, .depthEnteringLoopAfterNextSeam, .depthEnteringLoopOfSendableBuilders, .depthEnteringLoopReenteringTopmostSeam:
			for index in 0..<size {
				let nextSeam = index + 1 < size ? ["@Instantiated let shelf\(index + 1): Shelf\(index + 1)"] : []
				let rung = ["@Instantiated let rung\(size - 1 - index): Rung\(size - 1 - index)"]
				addSeam(named: "Shelf\(index)", declarations: self == .depthEnteringLoopAfterNextSeam ? nextSeam + rung : rung + nextSeam)
				let builder = self == .depthEnteringLoopOfSendableBuilders ? "SendableInstantiator" : "Instantiator"
				let neighbours = [index + 1, index - 1].filter((0..<size).contains)
				let topmostSeam = self == .depthEnteringLoopReenteringTopmostSeam ? ["@Instantiated let shelf0Builder: Instantiator<Shelf0>"] : []
				let declarationsOfRung = neighbours.map { "@Instantiated let rung\($0)Builder: \(builder)<Rung\($0)>" } + topmostSeam
				app.append(seamFixtureType(named: "Rung\(index)", declarations: declarationsOfRung))
			}
			addRoot(declarations: ["@Instantiated let shelf0Builder: SendableInstantiator<Shelf0>"])
		case .places:
			for index in 0..<size {
				feature.append("public protocol Book\(index) {}")
				app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultBook\(index)", fulfilling: "Book\(index)", declarations: ["@Instantiated let panel: Panel"]))
			}
			addSeam(named: "Panel", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"])
			feature.append(seamFixtureType(named: "Cabinet", isSeam: true, declarations: (0..<size).map { "@Instantiated let book\($0): any Book\($0)" }))
			addRoot(declarations: ["@Instantiated let cabinet: Cabinet"])
		case .roots:
			addShelves(depth: 8) { [builder(ofShelf: $0, inFill: $0, depth: 8)] }
			for index in 0..<size {
				addRoot(named: "Root\(index)", declarations: ["@Instantiated let shelf0: Shelf0"])
			}
		case .seamsOfOwnModule:
			addShelves(depth: 8) { [builder(ofShelf: $0, inFill: $0, depth: 8)] }
			for index in 0..<size {
				addRoot(named: "Case\(index)", isSeam: true, declarations: ["@Instantiated let shelf0: Shelf0"])
			}
			addRoot(declarations: (0..<size).map { "@Instantiated let case\($0): Case\($0)" })
		case .builders:
			addShelves(depth: 8) { fill in
				(0..<size).map { builder(ofShelf: fill, inFill: fill, depth: 8, number: $0) }
			}
			addRoot(declarations: ["@Instantiated let shelf0: Shelf0"])
		case .loopsFollowedTwice:
			for index in 0..<size {
				addSeam(named: "Drawer\(index)", declarations: ["@Instantiated let lid: LazilyInstantiated<Lid\(index)>"])
				addSeam(named: "Panel\(index)", declarations: ["@Instantiated let rowBuilder: Instantiator<Row\(index)>"])
				app += [
					seamFixtureType(named: "Box\(index)", declarations: ["@Instantiated let row: LazilyInstantiated<Row\(index)>", "@Instantiated let panel: LazilyInstantiated<Panel\(index)>"]),
					seamFixtureType(named: "Row\(index)", declarations: ["@Instantiated let drawer: Drawer\(index)", "@Instantiated let trayBuilder: SendableInstantiator<Tray\(index)>", "@Instantiated let boxBuilder: Instantiator<Box\(index)>"]),
					seamFixtureType(named: "Tray\(index)", declarations: ["@Instantiated let box: Box\(index)"]),
					seamFixtureType(named: "Lid\(index)", declarations: ["@Instantiated let panel: LazilyInstantiated<Panel\(index)>"]),
				]
			}
			addRoot(declarations: (0..<size).map { "@Instantiated let lid\($0): LazilyInstantiated<Lid\($0)>" })
		}
		return SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app)
	}
}
