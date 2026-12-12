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

/// A seam call a plain fill's tree builds inside a `Sendable` wrapper's builder function: the function lies between the
/// call and the body of the fill that holds it, so each function of the call that function names is `@Sendable` or
/// declared inside it, never a plain function of the fill's body, which a `@Sendable` function cannot capture.
struct SafeDIToolSeamCallInSendableFunctionInsideFillTests: ~Copyable {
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
	mutating func generate_declaresCallsFillAndDispatcherInsideSendableBuilder_whenPlainFillHoldsSendableInstantiatorOfSeamWhoseFillHoldsInstantiator() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			threeSeamFeature,
			appModule(drawerServiceDeclarations: ["@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"], panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"], shelfServiceDeclarations: []),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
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
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                return DefaultDrawerService(panelSendableBuilder: panelSendableBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: {
		                let shelfService: any ShelfService = DefaultShelfService()
		                return shelfService
		            })
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresCallsFillAndDispatcherInsideSendableBuilder_whenPlainFillHoldsSendableInstantiatorOfSeamWhoseFillHoldsSendableInstantiator() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			threeSeamFeature,
			appModule(drawerServiceDeclarations: ["@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"], panelServiceDeclarations: ["@Instantiated let shelfSendableBuilder: SendableInstantiator<Shelf>"], shelfServiceDeclarations: []),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                        func __safeDI_panelService() -> DefaultPanelService {
		                            @Sendable nonisolated func __safeDI_shelfSendableBuilder() -> Shelf {
		                                _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                            }
		                            let shelfSendableBuilder = SendableInstantiator<Shelf>(__safeDI_shelfSendableBuilder)
		                            return DefaultPanelService(shelfSendableBuilder: shelfSendableBuilder)
		                        }
		                        let panelService: any PanelService = __safeDI_panelService()
		                        return panelService
		                    }
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                return DefaultDrawerService(panelSendableBuilder: panelSendableBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: {
		                let shelfService: any ShelfService = DefaultShelfService()
		                return shelfService
		            })
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresDispatcherSendableOnce_whenPlainFillBuildsSeamPlainlyAndInSendableInstantiator() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol DrawerService: Sendable {}",
				"public protocol PanelService: Sendable {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"], conformances: ", @unchecked Sendable"),
			]),
			appModule(drawerServiceDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"], panelServiceDeclarations: []),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                return DefaultDrawerService(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: {
		                let panelService: any PanelService = DefaultPanelService()
		                return panelService
		            })
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresDispatcherSendableOnce_whenPlainFillBuildsSeamInSendableInstantiatorAndThenPlainly() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			threeSeamFeature,
			appModule(drawerServiceDeclarations: ["@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>", "@Instantiated let panelBuilder: Instantiator<Panel>"], panelServiceDeclarations: []),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultDrawerService(panelSendableBuilder: panelSendableBuilder, panelBuilder: panelBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: {
		                let panelService: any PanelService = DefaultPanelService()
		                return panelService
		            })
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresEachCallsFillsInsideSendableBuilder_whenSendableInstantiatorInPlainFillLeadsThroughTwoMoreSeams() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			seamFeature(seams: ["Drawer", "Panel", "Shelf", "Tray"]),
			appModule(drawerServiceDeclarations: ["@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"], panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"], shelfServiceDeclarations: ["@Instantiated let trayBuilder: Instantiator<Tray>"], trayServiceDeclarations: []),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                        func __safeDI_panelService() -> DefaultPanelService {
		                            func __safeDI_shelfBuilder() -> Shelf {
		                                _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                                    func __safeDI_shelfService() -> DefaultShelfService {
		                                        func __safeDI_trayBuilder() -> Tray {
		                                            _ = Tray.__safeDI_Tray_943692F2452BFCB5.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                            return Tray(__safeDI_trayServiceBuilder: __safeDI_trayServiceBuilder_Tray())
		                                        }
		                                        let trayBuilder = Instantiator<Tray>(__safeDI_trayBuilder)
		                                        return DefaultShelfService(trayBuilder: trayBuilder)
		                                    }
		                                    let shelfService: any ShelfService = __safeDI_shelfService()
		                                    return shelfService
		                                }
		                                func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                                    .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		                                }
		                                return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                            }
		                            let shelfBuilder = Instantiator<Shelf>(__safeDI_shelfBuilder)
		                            return DefaultPanelService(shelfBuilder: shelfBuilder)
		                        }
		                        let panelService: any PanelService = __safeDI_panelService()
		                        return panelService
		                    }
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                return DefaultDrawerService(panelSendableBuilder: panelSendableBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_trayServiceBuilder_Tray() -> Tray.__safeDI_TrayServiceCarrier<any TrayService> {
		            .init(trayService: {
		                let trayService: any TrayService = DefaultTrayService()
		                return trayService
		            })
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresCallsFillsWhereSpelled_whenPlainFillBuildsTypeHoldingCallByValueAndThenInSendableInstantiator() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			threeSeamFeature,
			appModule(drawerServiceDeclarations: ["@Instantiated let mid: Mid", "@Instantiated let midBuilder: SendableInstantiator<Mid>"], panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"], shelfServiceDeclarations: [], types: [(name: "Mid", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"])]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_mid() -> Mid {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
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
		                        func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                        }
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return Mid(panelBuilder: panelBuilder)
		                }
		                let mid: Mid = __safeDI_mid()
		                @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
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
		                        func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                        }
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return Mid(panelBuilder: panelBuilder)
		                }
		                let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
		                return DefaultDrawerService(mid: mid, midBuilder: midBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: {
		                let shelfService: any ShelfService = DefaultShelfService()
		                return shelfService
		            })
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresCallsFillsWhereSpelled_whenPlainFillBuildsTypeHoldingCallInSendableInstantiatorAndThenByValue() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			threeSeamFeature,
			appModule(drawerServiceDeclarations: ["@Instantiated let midBuilder: SendableInstantiator<Mid>", "@Instantiated let mid: Mid"], panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"], shelfServiceDeclarations: [], types: [(name: "Mid", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"])]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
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
		                        func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                        }
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return Mid(panelBuilder: panelBuilder)
		                }
		                let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
		                func __safeDI_mid() -> Mid {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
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
		                        func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                        }
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return Mid(panelBuilder: panelBuilder)
		                }
		                let mid: Mid = __safeDI_mid()
		                return DefaultDrawerService(midBuilder: midBuilder, mid: mid)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: {
		                let shelfService: any ShelfService = DefaultShelfService()
		                return shelfService
		            })
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresCallsFillsWhereSpelled_whenTypeHoldingCallIsBuiltByPlainParentAndByParentInSendableInstantiator() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			threeSeamFeature,
			appModule(drawerServiceDeclarations: ["@Instantiated let aaBuilder: Instantiator<Aa>", "@Instantiated let bbBuilder: SendableInstantiator<Bb>"], panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"], shelfServiceDeclarations: [], types: [
				(name: "Aa", declarations: ["@Instantiated let mid: Mid"]),
				(name: "Bb", declarations: ["@Instantiated let mid: Mid"]),
				(name: "Mid", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
			]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_aaBuilder() -> Aa {
		                    func __safeDI_mid() -> Mid {
		                        func __safeDI_panelBuilder() -> Panel {
		                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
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
		                            func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                                .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                            }
		                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                        }
		                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                        return Mid(panelBuilder: panelBuilder)
		                    }
		                    let mid: Mid = __safeDI_mid()
		                    return Aa(mid: mid)
		                }
		                let aaBuilder = Instantiator<Aa>(__safeDI_aaBuilder)
		                @Sendable nonisolated func __safeDI_bbBuilder() -> Bb {
		                    func __safeDI_mid() -> Mid {
		                        func __safeDI_panelBuilder() -> Panel {
		                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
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
		                            func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                                .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                            }
		                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                        }
		                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                        return Mid(panelBuilder: panelBuilder)
		                    }
		                    let mid: Mid = __safeDI_mid()
		                    return Bb(mid: mid)
		                }
		                let bbBuilder = SendableInstantiator<Bb>(__safeDI_bbBuilder)
		                return DefaultDrawerService(aaBuilder: aaBuilder, bbBuilder: bbBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: {
		                let shelfService: any ShelfService = DefaultShelfService()
		                return shelfService
		            })
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresCallsFillsWhereSpelled_whenFillMadeSendableByCallInAnotherFillHoldsPlainCall() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			seamFeature(seams: ["Drawer", "Panel"]),
			appModule(rootDeclarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>", "@Instantiated let panelBuilder: Instantiator<Panel>"], drawerServiceDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"], panelServiceDeclarations: ["@Instantiated let drawerSendableBuilder: SendableInstantiator<Drawer>"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            @Sendable nonisolated func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                        func __safeDI_panelService() -> DefaultPanelService {
		                            @Sendable nonisolated func __safeDI_drawerSendableBuilder() -> Drawer {
		                                _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                            }
		                            let drawerSendableBuilder = SendableInstantiator<Drawer>(__safeDI_drawerSendableBuilder)
		                            return DefaultPanelService(drawerSendableBuilder: drawerSendableBuilder)
		                        }
		                        let panelService: any PanelService = __safeDI_panelService()
		                        return panelService
		                    }
		                    func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                        .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                    }
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultDrawerService(panelBuilder: panelBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            func __safeDI_panelService() -> DefaultPanelService {
		                @Sendable nonisolated func __safeDI_drawerSendableBuilder() -> Drawer {
		                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                        func __safeDI_drawerService() -> DefaultDrawerService {
		                            func __safeDI_panelBuilder() -> Panel {
		                                _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                            }
		                            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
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
		                let drawerSendableBuilder = SendableInstantiator<Drawer>(__safeDI_drawerSendableBuilder)
		                return DefaultPanelService(drawerSendableBuilder: drawerSendableBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            return panelService
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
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
		        self.init(drawerBuilder: drawerBuilder, panelBuilder: panelBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresDispatcherSendable_whenCallIsSpelledInFillMadeSendableByInstantiatorInsideItBuildingItsSeamAgain() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			threeSeamFeature,
			appModule(rootDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"], drawerServiceDeclarations: [], panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated let midBuilder: SendableInstantiator<Mid>"], shelfServiceDeclarations: [], types: [(name: "Mid", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"])]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: {
		                let shelfService: any ShelfService = DefaultShelfService()
		                return shelfService
		            })
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                func __safeDI_panelService() -> DefaultPanelService {
		                    func __safeDI_shelfBuilder() -> Shelf {
		                        _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                    }
		                    let shelfBuilder = Instantiator<Shelf>(__safeDI_shelfBuilder)
		                    @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
		                        func __safeDI_panelBuilder() -> Panel {
		                            _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                        }
		                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                        return Mid(panelBuilder: panelBuilder)
		                    }
		                    let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
		                    return DefaultPanelService(shelfBuilder: shelfBuilder, midBuilder: midBuilder)
		                }
		                let panelService: any PanelService = __safeDI_panelService()
		                return panelService
		            }
		            @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		            }
		            return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresEachCallsFunctionsWhereTheyCompile_whenCallInFillMadeSendableByReentryLeadsToAnotherSeam() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			seamFeature(seams: ["Drawer", "Panel", "Shelf", "Tray"]),
			appModule(rootDeclarations: ["@Instantiated let midBuilder: Instantiator<Mid>"], drawerServiceDeclarations: [], panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated let midBuilder: SendableInstantiator<Mid>"], shelfServiceDeclarations: ["@Instantiated let trayBuilder: Instantiator<Tray>"], trayServiceDeclarations: [], types: [(name: "Mid", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"])]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_trayServiceBuilder_Tray() -> Tray.__safeDI_TrayServiceCarrier<any TrayService> {
		            .init(trayService: {
		                let trayService: any TrayService = DefaultTrayService()
		                return trayService
		            })
		        }
		        func __safeDI_midBuilder() -> Mid {
		            func __safeDI_panelBuilder() -> Panel {
		                _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		                    func __safeDI_panelService() -> DefaultPanelService {
		                        func __safeDI_shelfBuilder() -> Shelf {
		                            _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                                func __safeDI_shelfService() -> DefaultShelfService {
		                                    func __safeDI_trayBuilder() -> Tray {
		                                        _ = Tray.__safeDI_Tray_943692F2452BFCB5.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                        return Tray(__safeDI_trayServiceBuilder: __safeDI_trayServiceBuilder_Tray())
		                                    }
		                                    let trayBuilder = Instantiator<Tray>(__safeDI_trayBuilder)
		                                    return DefaultShelfService(trayBuilder: trayBuilder)
		                                }
		                                let shelfService: any ShelfService = __safeDI_shelfService()
		                                return shelfService
		                            }
		                            func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                                .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		                            }
		                            return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                        }
		                        let shelfBuilder = Instantiator<Shelf>(__safeDI_shelfBuilder)
		                        @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
		                            func __safeDI_panelBuilder() -> Panel {
		                                _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                            }
		                            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                            return Mid(panelBuilder: panelBuilder)
		                        }
		                        let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
		                        return DefaultPanelService(shelfBuilder: shelfBuilder, midBuilder: midBuilder)
		                    }
		                    let panelService: any PanelService = __safeDI_panelService()
		                    return panelService
		                }
		                @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                    .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                }
		                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		            }
		            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		            return Mid(panelBuilder: panelBuilder)
		        }
		        let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		        self.init(midBuilder: midBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresCallsFunctionsWhereTheyCompile_whenCycleClosesThroughFillInsideSendableInstantiator() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			threeSeamFeature,
			appModule(rootDeclarations: ["@Instantiated let outerBuilder: Instantiator<Outer>"], drawerServiceDeclarations: ["@Instantiated let midBuilder: Instantiator<Mid>"], panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"], shelfServiceDeclarations: [], types: [
				(name: "Outer", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
				(name: "Mid", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let outerBuilder: SendableInstantiator<Outer>"]),
			]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: {
		                let shelfService: any ShelfService = DefaultShelfService()
		                return shelfService
		            })
		        }
		        func __safeDI_outerBuilder() -> Outer {
		            func __safeDI_drawerBuilder() -> Drawer {
		                _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                    func __safeDI_drawerService() -> DefaultDrawerService {
		                        func __safeDI_midBuilder() -> Mid {
		                            func __safeDI_panelBuilder() -> Panel {
		                                _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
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
		                                func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                                    .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		                                }
		                                return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                            }
		                            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                            @Sendable nonisolated func __safeDI_outerBuilder() -> Outer {
		                                func __safeDI_drawerBuilder() -> Drawer {
		                                    _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                    return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                                }
		                                let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		                                return Outer(drawerBuilder: drawerBuilder)
		                            }
		                            let outerBuilder = SendableInstantiator<Outer>(__safeDI_outerBuilder)
		                            return Mid(panelBuilder: panelBuilder, outerBuilder: outerBuilder)
		                        }
		                        let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		                        return DefaultDrawerService(midBuilder: midBuilder)
		                    }
		                    let drawerService: any DrawerService = __safeDI_drawerService()
		                    return drawerService
		                }
		                @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		                    .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		                }
		                return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		            }
		            let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		            return Outer(drawerBuilder: drawerBuilder)
		        }
		        let outerBuilder = Instantiator<Outer>(__safeDI_outerBuilder)
		        self.init(outerBuilder: outerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsCallsFunctionsAfterFillBody_whenOutermostFillIsSendableByReferenceAndCallIsInItsOwnFunction() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			threeSeamFeature,
			appModule(drawerServiceDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let midBuilder: SendableInstantiator<Mid>"], panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"], shelfServiceDeclarations: [], types: [(name: "Mid", declarations: ["@Instantiated let innerDrawerBuilder: Instantiator<Drawer>"])]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
		                    func __safeDI_innerDrawerBuilder() -> Drawer {
		                        _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		                    }
		                    let innerDrawerBuilder = Instantiator<Drawer>(__safeDI_innerDrawerBuilder)
		                    return Mid(innerDrawerBuilder: innerDrawerBuilder)
		                }
		                let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
		                return DefaultDrawerService(panelBuilder: panelBuilder, midBuilder: midBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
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
		            func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		                .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		            }
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		            .init(shelfService: {
		                let shelfService: any ShelfService = DefaultShelfService()
		                return shelfService
		            })
		        }
		        @Sendable nonisolated func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsNestedCallsFillsAfterOutermostFillsBody_whenFillMadeSendableByReferenceSitsBeneathAnotherFill() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			seamFeature(seams: ["Drawer", "Panel", "Shelf", "Tray"]),
			appModule(
				drawerServiceDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"],
				panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated let midBuilder: SendableInstantiator<Mid>"],
				shelfServiceDeclarations: ["@Instantiated let trayBuilder: Instantiator<Tray>"],
				trayServiceDeclarations: [],
				types: [("Mid", ["@Instantiated let innerPanelBuilder: Instantiator<Panel>"])],
			),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		            func __safeDI_drawerService() -> DefaultDrawerService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultDrawerService(panelBuilder: panelBuilder)
		            }
		            let drawerService: any DrawerService = __safeDI_drawerService()
		            return drawerService
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel_panelService() -> any PanelService {
		            func __safeDI_panelService() -> DefaultPanelService {
		                func __safeDI_shelfBuilder() -> Shelf {
		                    _ = Shelf.__safeDI_Shelf_1A0F9EE69BD83BA7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Shelf(__safeDI_shelfServiceBuilder: __safeDI_shelfServiceBuilder_Shelf())
		                }
		                let shelfBuilder = Instantiator<Shelf>(__safeDI_shelfBuilder)
		                @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
		                    func __safeDI_innerPanelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let innerPanelBuilder = Instantiator<Panel>(__safeDI_innerPanelBuilder)
		                    return Mid(innerPanelBuilder: innerPanelBuilder)
		                }
		                let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
		                return DefaultPanelService(shelfBuilder: shelfBuilder, midBuilder: midBuilder)
		            }
		            let panelService: any PanelService = __safeDI_panelService()
		            func __safeDI_shelfServiceBuilder_Shelf_shelfService() -> any ShelfService {
		                func __safeDI_shelfService() -> DefaultShelfService {
		                    func __safeDI_trayBuilder() -> Tray {
		                        _ = Tray.__safeDI_Tray_943692F2452BFCB5.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Tray(__safeDI_trayServiceBuilder: __safeDI_trayServiceBuilder_Tray())
		                    }
		                    let trayBuilder = Instantiator<Tray>(__safeDI_trayBuilder)
		                    return DefaultShelfService(trayBuilder: trayBuilder)
		                }
		                let shelfService: any ShelfService = __safeDI_shelfService()
		                return shelfService
		            }
		            func __safeDI_shelfServiceBuilder_Shelf() -> Shelf.__safeDI_ShelfServiceCarrier<any ShelfService> {
		                .init(shelfService: { __safeDI_shelfServiceBuilder_Shelf_shelfService() })
		            }
		            return panelService
		        }
		        @Sendable nonisolated func __safeDI_trayServiceBuilder_Tray() -> Tray.__safeDI_TrayServiceCarrier<any TrayService> {
		            .init(trayService: {
		                let trayService: any TrayService = DefaultTrayService()
		                return trayService
		            })
		        }
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: { __safeDI_panelServiceBuilder_Panel_panelService() })
		        }
		        func __safeDI_drawerServiceBuilder_Drawer() -> Drawer.__safeDI_DrawerServiceCarrier<any DrawerService> {
		            .init(drawerService: { __safeDI_drawerServiceBuilder_Drawer_drawerService() })
		        }
		        func __safeDI_drawerBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Drawer(__safeDI_drawerServiceBuilder: __safeDI_drawerServiceBuilder_Drawer())
		        }
		        let drawerBuilder = Instantiator<Drawer>(__safeDI_drawerBuilder)
		        self.init(drawerBuilder: drawerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresEachSeamsFillOnce_whenFillsBeneathFillMadeSendableByReferenceHoldTwoCallsEach() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: referenceDepthModules(depth: 5), integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_l0ServiceBuilder_L0_l0Service() -> any L0Service {
		            func __safeDI_l0Service() -> DefaultL0Service {
		                func __safeDI_l1Builder() -> L1 {
		                    _ = L1.__safeDI_L1_6EB2858DD2D02BFC.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return L1(__safeDI_l1ServiceBuilder: __safeDI_l1ServiceBuilder_L1())
		                }
		                let l1Builder = Instantiator<L1>(__safeDI_l1Builder)
		                return DefaultL0Service(l1Builder: l1Builder)
		            }
		            let l0Service: any L0Service = __safeDI_l0Service()
		            return l0Service
		        }
		        @Sendable nonisolated func __safeDI_l1ServiceBuilder_L1_l1Service() -> any L1Service {
		            func __safeDI_l1Service() -> DefaultL1Service {
		                func __safeDI_aL2Builder() -> L2 {
		                    _ = L2.__safeDI_L2_8D09170BE294E43F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return L2(__safeDI_l2ServiceBuilder: __safeDI_l2ServiceBuilder_L2())
		                }
		                let aL2Builder = Instantiator<L2>(__safeDI_aL2Builder)
		                func __safeDI_bL2Builder() -> L2 {
		                    _ = L2.__safeDI_L2_8D09170BE294E43F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return L2(__safeDI_l2ServiceBuilder: __safeDI_l2ServiceBuilder_L2())
		                }
		                let bL2Builder = Instantiator<L2>(__safeDI_bL2Builder)
		                @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
		                    func __safeDI_innerL1Builder() -> L1 {
		                        _ = L1.__safeDI_L1_6EB2858DD2D02BFC.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return L1(__safeDI_l1ServiceBuilder: __safeDI_l1ServiceBuilder_L1())
		                    }
		                    let innerL1Builder = Instantiator<L1>(__safeDI_innerL1Builder)
		                    return Mid(innerL1Builder: innerL1Builder)
		                }
		                let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
		                return DefaultL1Service(aL2Builder: aL2Builder, bL2Builder: bL2Builder, midBuilder: midBuilder)
		            }
		            let l1Service: any L1Service = __safeDI_l1Service()
		            func __safeDI_l2ServiceBuilder_L2_l2Service() -> any L2Service {
		                func __safeDI_l2Service() -> DefaultL2Service {
		                    func __safeDI_aL3Builder() -> L3 {
		                        _ = L3.__safeDI_L3_25A810EC3FB5E7AA.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return L3(__safeDI_l3ServiceBuilder: __safeDI_l3ServiceBuilder_L3())
		                    }
		                    let aL3Builder = Instantiator<L3>(__safeDI_aL3Builder)
		                    func __safeDI_bL3Builder() -> L3 {
		                        _ = L3.__safeDI_L3_25A810EC3FB5E7AA.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return L3(__safeDI_l3ServiceBuilder: __safeDI_l3ServiceBuilder_L3())
		                    }
		                    let bL3Builder = Instantiator<L3>(__safeDI_bL3Builder)
		                    return DefaultL2Service(aL3Builder: aL3Builder, bL3Builder: bL3Builder)
		                }
		                let l2Service: any L2Service = __safeDI_l2Service()
		                func __safeDI_l3ServiceBuilder_L3_l3Service() -> any L3Service {
		                    func __safeDI_l3Service() -> DefaultL3Service {
		                        func __safeDI_aL4Builder() -> L4 {
		                            _ = L4.__safeDI_L4_7E6E723EF50290CD.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return L4(__safeDI_l4ServiceBuilder: __safeDI_l4ServiceBuilder_L4())
		                        }
		                        let aL4Builder = Instantiator<L4>(__safeDI_aL4Builder)
		                        func __safeDI_bL4Builder() -> L4 {
		                            _ = L4.__safeDI_L4_7E6E723EF50290CD.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return L4(__safeDI_l4ServiceBuilder: __safeDI_l4ServiceBuilder_L4())
		                        }
		                        let bL4Builder = Instantiator<L4>(__safeDI_bL4Builder)
		                        return DefaultL3Service(aL4Builder: aL4Builder, bL4Builder: bL4Builder)
		                    }
		                    let l3Service: any L3Service = __safeDI_l3Service()
		                    func __safeDI_l4ServiceBuilder_L4_l4Service() -> any L4Service {
		                        func __safeDI_l4Service() -> DefaultL4Service {
		                            func __safeDI_aL5Builder() -> L5 {
		                                _ = L5.__safeDI_L5_211623046C113F40.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return L5(__safeDI_l5ServiceBuilder: __safeDI_l5ServiceBuilder_L5())
		                            }
		                            let aL5Builder = Instantiator<L5>(__safeDI_aL5Builder)
		                            func __safeDI_bL5Builder() -> L5 {
		                                _ = L5.__safeDI_L5_211623046C113F40.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                                return L5(__safeDI_l5ServiceBuilder: __safeDI_l5ServiceBuilder_L5())
		                            }
		                            let bL5Builder = Instantiator<L5>(__safeDI_bL5Builder)
		                            return DefaultL4Service(aL5Builder: aL5Builder, bL5Builder: bL5Builder)
		                        }
		                        let l4Service: any L4Service = __safeDI_l4Service()
		                        return l4Service
		                    }
		                    func __safeDI_l4ServiceBuilder_L4() -> L4.__safeDI_L4ServiceCarrier<any L4Service> {
		                        .init(l4Service: { __safeDI_l4ServiceBuilder_L4_l4Service() })
		                    }
		                    return l3Service
		                }
		                func __safeDI_l3ServiceBuilder_L3() -> L3.__safeDI_L3ServiceCarrier<any L3Service> {
		                    .init(l3Service: { __safeDI_l3ServiceBuilder_L3_l3Service() })
		                }
		                return l2Service
		            }
		            func __safeDI_l2ServiceBuilder_L2() -> L2.__safeDI_L2ServiceCarrier<any L2Service> {
		                .init(l2Service: { __safeDI_l2ServiceBuilder_L2_l2Service() })
		            }
		            return l1Service
		        }
		        @Sendable nonisolated func __safeDI_l5ServiceBuilder_L5() -> L5.__safeDI_L5ServiceCarrier<any L5Service> {
		            .init(l5Service: {
		                let l5Service: any L5Service = DefaultL5Service()
		                return l5Service
		            })
		        }
		        @Sendable nonisolated func __safeDI_l1ServiceBuilder_L1() -> L1.__safeDI_L1ServiceCarrier<any L1Service> {
		            .init(l1Service: { __safeDI_l1ServiceBuilder_L1_l1Service() })
		        }
		        func __safeDI_l0ServiceBuilder_L0() -> L0.__safeDI_L0ServiceCarrier<any L0Service> {
		            .init(l0Service: { __safeDI_l0ServiceBuilder_L0_l0Service() })
		        }
		        func __safeDI_l0Builder() -> L0 {
		            _ = L0.__safeDI_L0_274757E63F8E5589.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return L0(__safeDI_l0ServiceBuilder: __safeDI_l0ServiceBuilder_L0())
		        }
		        let l0Builder = Instantiator<L0>(__safeDI_l0Builder)
		        self.init(l0Builder: l0Builder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_growsGeneratedLinesLinearlyInLayers_whenFillsBeneathFillMadeSendableByReferenceHoldTwoCallsEach() async throws {
		var lineCounts = [Int]()
		var fillDeclarationCounts = [[Int]]()
		for depth in [4, 8] {
			let output = try await executeSafeDIToolMultiModuleTest(modules: referenceDepthModules(depth: depth), integration: .moduleInfo, filesToDelete: &filesToDelete)
			let generated = try #require(output.modules["App"]?.generatedFiles["App.swift"])
			lineCounts.append(generated.split(separator: "\n", omittingEmptySubsequences: false).count)
			fillDeclarationCounts.append((0..<depth).map { generated.components(separatedBy: "func __safeDI_l\($0)ServiceBuilder_L\($0)_l\($0)Service(").count - 1 })
		}
		// Each layer adds the same lines, and each seam's fill is declared once at every depth (the last seam's fill builds
		// nothing, so it has no function of its own): a copy per spelling would double the lines with each layer.
		#expect(lineCounts == [108, 188])
		#expect(fillDeclarationCounts == [[Int](repeating: 1, count: 4), [Int](repeating: 1, count: 8)])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Three seams, each with one hole of a service of its own.
	private var threeSeamFeature: ModuleFixture {
		seamFeature(seams: ["Drawer", "Panel", "Shelf"])
	}

	/// A seam named for each of `seams`, each with one hole of a service of its own, `<Seam>Service`.
	private func seamFeature(seams: [String]) -> ModuleFixture {
		ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: seams.map { "public protocol \($0)Service: Sendable {}" } + seams.map { seam in
			seamFixtureType(named: seam, isSeam: true, declarations: ["@Instantiated let \(seam.prefix(1).lowercased() + seam.dropFirst())Service: any \(seam)Service"], conformances: ", @unchecked Sendable")
		})
	}

	/// The module that fills the seams' holes: a root with `rootDeclarations`, a service fulfilling each hole, with
	/// `drawerServiceDeclarations` and `panelServiceDeclarations`, one fulfilling `ShelfService` and `TrayService` where their
	/// declarations are given, and a plain type for each of `types`, named with its declarations.
	private func appModule(
		rootDeclarations: [String] = ["@Instantiated let drawerBuilder: Instantiator<Drawer>"],
		drawerServiceDeclarations: [String],
		panelServiceDeclarations: [String],
		shelfServiceDeclarations: [String]? = nil,
		trayServiceDeclarations: [String]? = nil,
		types: [(name: String, declarations: [String])] = [],
	) -> ModuleFixture {
		var files = [
			service(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: drawerServiceDeclarations),
			service(named: "DefaultPanelService", fulfilling: "PanelService", declarations: panelServiceDeclarations),
		]
		if let shelfServiceDeclarations {
			files.append(service(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: shelfServiceDeclarations))
		}
		if let trayServiceDeclarations {
			files.append(service(named: "DefaultTrayService", fulfilling: "TrayService", declarations: trayServiceDeclarations))
		}
		for type in types {
			files.append(seamFixtureType(named: type.name, declarations: type.declarations, conformances: ", @unchecked Sendable"))
		}
		files.append(seamFixtureType(named: "Root", isRoot: true, declarations: rootDeclarations))
		return ModuleFixture(name: "App", packageName: "Other", swiftFileContent: files.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"])
	}

	/// Seams `L0` through `L<depth>`, each with a hole `L<i>Service`; a root that builds `L0`; `L0`'s fill builds `L1`,
	/// `L1`'s fill builds `L2` twice and `Mid` in a `SendableInstantiator`, and `Mid` builds `L1` again, so `L1`'s fill is
	/// `@Sendable` by reference; each further fill builds the next seam twice, and the last fill builds nothing.
	private func referenceDepthModules(depth: Int) -> [ModuleFixture] {
		let services = (0...depth).map { layer -> (protocolName: String, declarations: [String]) in
			let next = "L\(layer + 1)"
			let declarations: [String] = switch layer {
			case 0:
				["@Instantiated let l1Builder: Instantiator<L1>"]
			case 1:
				["@Instantiated let aL2Builder: Instantiator<L2>", "@Instantiated let bL2Builder: Instantiator<L2>", "@Instantiated let midBuilder: SendableInstantiator<Mid>"]
			case depth:
				[]
			default:
				["@Instantiated let a\(next)Builder: Instantiator<\(next)>", "@Instantiated let b\(next)Builder: Instantiator<\(next)>"]
			}
			return ("L\(layer)Service", declarations)
		}
		return [
			seamFeature(seams: (0...depth).map { "L\($0)" }),
			fillingModule(services: services, types: [("Mid", ["@Instantiated let innerL1Builder: Instantiator<L1>"])], rootDeclarations: ["@Instantiated let l0Builder: Instantiator<L0>"]),
		]
	}

	/// The module that fills the seams' holes: a service `Default<protocolName>` fulfilling each of `services`, with its
	/// declarations, a plain type for each of `types`, and a root with `rootDeclarations`.
	private func fillingModule(services: [(protocolName: String, declarations: [String])], types: [(name: String, declarations: [String])], rootDeclarations: [String]) -> ModuleFixture {
		var files = services.map { service(named: "Default\($0.protocolName)", fulfilling: $0.protocolName, declarations: $0.declarations) }
		for type in types {
			files.append(seamFixtureType(named: type.name, declarations: type.declarations, conformances: ", @unchecked Sendable"))
		}
		files.append(seamFixtureType(named: "Root", isRoot: true, declarations: rootDeclarations))
		return ModuleFixture(name: "App", packageName: "Other", swiftFileContent: files.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"])
	}

	private func service(named name: String, fulfilling protocolName: String, declarations: [String]) -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", @unchecked Sendable, \(protocolName)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(protocolName).self])\n")
	}

	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}
}
