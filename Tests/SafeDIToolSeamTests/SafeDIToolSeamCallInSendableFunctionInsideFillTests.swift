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
			appModule(drawerServiceDeclarations: ["@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"], panelServiceDeclarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"], declaresShelfService: true),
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
			appModule(drawerServiceDeclarations: ["@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"], panelServiceDeclarations: ["@Instantiated let shelfSendableBuilder: SendableInstantiator<Shelf>"], declaresShelfService: true),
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
			appModule(drawerServiceDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"], panelServiceDeclarations: [], declaresShelfService: false),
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

	// MARK: Private

	private var filesToDelete: [URL]

	/// Three seams, each with one hole of a service of its own.
	private var threeSeamFeature: ModuleFixture {
		ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public protocol DrawerService: Sendable {}",
			"public protocol PanelService: Sendable {}",
			"public protocol ShelfService: Sendable {}",
			seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"], conformances: ", @unchecked Sendable"),
			seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"], conformances: ", @unchecked Sendable"),
			seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let shelfService: any ShelfService"], conformances: ", @unchecked Sendable"),
		])
	}

	/// The module that fills the seams' holes: a root that holds an `Instantiator<Drawer>`, and a service fulfilling each
	/// hole, with `drawerServiceDeclarations` and `panelServiceDeclarations`.
	private func appModule(drawerServiceDeclarations: [String], panelServiceDeclarations: [String], declaresShelfService: Bool) -> ModuleFixture {
		ModuleFixture(name: "App", packageName: "Other", swiftFileContent: ([
			service(named: "DefaultDrawerService", fulfilling: "DrawerService", declarations: drawerServiceDeclarations),
			service(named: "DefaultPanelService", fulfilling: "PanelService", declarations: panelServiceDeclarations),
		] + (declaresShelfService ? [service(named: "DefaultShelfService", fulfilling: "ShelfService", declarations: [])] : []) + [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"]),
		]).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"])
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
