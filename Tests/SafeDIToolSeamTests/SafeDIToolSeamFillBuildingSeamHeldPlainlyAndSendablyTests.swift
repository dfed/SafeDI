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

/// A root that holds one seam in an `Instantiator` and in a `SendableInstantiator`, whose fill builds a type that holds the
/// seam again in an `Instantiator` of the root’s label, so the call inside the fill closes a cycle on the root’s plain
/// call. Each call fills the seam’s place with a function of its own family: the `@Sendable` call’s fill declares its own
/// builder of the seam, since no `@Sendable` function can capture the root’s plain one, and the plain call’s fill calls the
/// root’s plain builder by name, unless the fill is itself a `@Sendable` function (its tree holds a `SendableInstantiator`),
/// where it builds the plain call again in its place too.
struct SafeDIToolSeamFillBuildingSeamHeldPlainlyAndSendablyTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEachCallInItsOwnFamily_whenRootHoldsSeamPlainlyAndSendablyAndFillBuildsItAgain(sendableBuilderFirst: Bool) async throws {
		let rootDeclarations = ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"]
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service: Sendable {}",
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: any Service"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				seamFixtureType(named: "DefaultService", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"], conformances: ", @unchecked Sendable, Service")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
				seamFixtureType(named: "Root", isRoot: true, declarations: sendableBuilderFirst ? rootDeclarations.reversed() : rootDeclarations),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + (sendableBuilderFirst ? Self.expectedAppWhenSendableBuilderIsFirst : Self.expectedApp)])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlainCallAgainInPlace_whenFillHoldsSeamPlainlyAndSendably(sendableBuilderFirst: Bool) async throws {
		let declarations = ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"]
		let output = try await generate(rootDeclarations: sendableBuilderFirst ? declarations.reversed() : declarations, serviceDeclarations: declarations)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + (sendableBuilderFirst ? Self.expectedAppWhenFillHoldsBothAndSendableBuilderIsFirst : Self.expectedAppWhenFillHoldsBoth)])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlainCallAgainInPlace_whenRootHoldsSeamPlainlyAndFillHoldsItPlainlyAndSendably(sendableBuilderFirst: Bool) async throws {
		let declarations = ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"]
		let output = try await generate(rootDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"], serviceDeclarations: sendableBuilderFirst ? declarations.reversed() : declarations)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + (sendableBuilderFirst ? Self.expectedAppWhenRootHoldsPlainAndFillsSendableBuilderIsFirst : Self.expectedAppWhenRootHoldsPlainAndFillHoldsBoth)])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlainCallAgainInPlace_whenFillBuildsSeamPlainlyInsideSendableInstantiator(sendableBuilderFirst: Bool) async throws {
		let declarations = ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"]
		let output = try await generate(rootDeclarations: sendableBuilderFirst ? declarations.reversed() : declarations, serviceDeclarations: ["@Instantiated let innerBuilder: SendableInstantiator<Inner>"], otherTypes: [Self.inner])
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + (sendableBuilderFirst ? Self.expectedAppWhenFillNestsAndSendableBuilderIsFirst : Self.expectedAppWhenFillNests)])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlainCallAgainInPlace_whenRootHoldsSeamPlainlyAndFillBuildsItInsideSendableInstantiator() async throws {
		let output = try await generate(rootDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"], serviceDeclarations: ["@Instantiated let innerBuilder: SendableInstantiator<Inner>"], otherTypes: [Self.inner])
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + Self.expectedAppWhenRootHoldsPlainAndFillNests])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlainCallsAgainInPlace_whenTwoPlainCallsShareFillHoldingSeamPlainlyAndSendably() async throws {
		let output = try await generate(
			rootDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let secondPanelBuilder: Instantiator<Panel>"],
			serviceDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"],
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + Self.expectedAppWhenTwoPlainCallsShareFillHoldingBoth])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlainCallsAgainInPlace_whenTwoPlainCallsShareFillBuildingSeamInsideSendableInstantiator() async throws {
		let output = try await generate(
			rootDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let secondPanelBuilder: Instantiator<Panel>"],
			serviceDeclarations: ["@Instantiated let innerBuilder: SendableInstantiator<Inner>"],
			otherTypes: [Self.inner],
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + Self.expectedAppWhenTwoPlainCallsShareFillNesting])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlainCallsAgainInPlace_whenAnotherTypeHoldsSeamPlainlyAndFillHoldsItPlainlyAndSendably() async throws {
		let output = try await generate(
			rootDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>", "@Instantiated let other: Other"],
			serviceDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"],
			otherTypes: [seamFixtureType(named: "Other", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"], conformances: ", @unchecked Sendable")],
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + Self.expectedAppWhenAnotherTypeHoldsSeamAndFillHoldsBoth])
	}

	/// Two seams whose fills each build the other: the root holds both plainly, `Drawer`’s fill holds `Panel` plainly and in a
	/// `SendableInstantiator`, and `Panel`’s fill holds `Drawer`. Each call inside the other’s `@Sendable` fill would declare
	/// plain fills and dispatchers that a `@Sendable` function captures, so the root is refused rather than generated in code
	/// that does not compile.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRoot_whenEachSeamsFillBuildsTheOtherAndOneFillHoldsItPlainlyAndSendably(declaredInReverse: Bool) async {
		let drawerServiceDeclarations = ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"]
		let rootDeclarations = ["@Instantiated let drawerBuilder: Instantiator<Drawer>", "@Instantiated let panelBuilder: Instantiator<Panel>"]
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol DrawerService: Sendable {}",
				"public protocol PanelService: Sendable {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				seamFixtureType(named: "DefaultDrawerService", declarations: declaredInReverse ? drawerServiceDeclarations.reversed() : drawerServiceDeclarations, conformances: ", @unchecked Sendable, DrawerService")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [DrawerService.self])\n"),
				seamFixtureType(named: "DefaultPanelService", declarations: ["@Instantiated let drawerBuilder: Instantiator<Drawer>"], conformances: ", @unchecked Sendable, PanelService")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [PanelService.self])\n"),
				seamFixtureType(named: "Root", isRoot: true, declarations: declaredInReverse ? rootDeclarations.reversed() : rootDeclarations),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		var filesToDelete = [URL]()
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Root.swift"]):3:1: error: SafeDI cannot yet generate code for `Root`: seam-world root tree (kind fill). Please file an issue with this graph.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		self.filesToDelete += filesToDelete
	}

	/// A `Sendable` wrapper the root holds builds a type that holds the seam in a `SendableInstantiator`, so the seam’s call is
	/// built in a `@Sendable` function of its own inside another. Its one fill builds nothing and is inlined in its
	/// dispatcher, which the root declares `@Sendable` at its top: the call’s function names no plain function, so the root is
	/// generated, not refused.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSendableCallNamingSendableDispatcher_whenSendableWrapperHoldsTypeHoldingSeamInSendableInstantiator() async throws {
		let output = try await generate(
			rootDeclarations: ["@Instantiated let wrapperBuilder: SendableInstantiator<Wrapper>"],
			serviceDeclarations: [],
			otherTypes: [seamFixtureType(named: "Wrapper", declarations: ["@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"], conformances: ", @unchecked Sendable")],
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + Self.expectedAppWhenSendableWrapperHoldsTypeHoldingSeamSendably])
	}

	/// As above, but the fill builds the seam again in an `Instantiator`, so it is a plain function a `@Sendable` dispatcher
	/// calls. No fill encloses the call, so the root keeps the fill and its dispatcher where the call put them, inside the
	/// call’s `@Sendable` function, and the root is generated, not refused.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsPlainFillInsideSendableCall_whenSendableWrapperHoldsTypeHoldingSeamInSendableInstantiatorAndFillBuildsItAgain() async throws {
		let output = try await generate(
			rootDeclarations: ["@Instantiated let wrapperBuilder: SendableInstantiator<Wrapper>"],
			serviceDeclarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"],
			otherTypes: [seamFixtureType(named: "Wrapper", declarations: ["@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"], conformances: ", @unchecked Sendable")],
		)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + Self.expectedAppWhenSendableWrapperHoldsTypeHoldingSeamSendablyAndFillBuildsItAgain])
	}

	/// The root holds the seam `Drawer` in a `SendableInstantiator`, and `Drawer`’s fill holds the seam `Panel` in one, whose
	/// fill builds nothing. `Panel`’s call is built in a `@Sendable` function of its own inside `Drawer`’s, and names only the
	/// `@Sendable` dispatcher the root declares at its top, which holds the plain fill inlined, so the root is generated.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSendableCallNamingSendableDispatcher_whenSendablyHeldSeamsFillHoldsOtherSeamInSendableInstantiator() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol DrawerService: Sendable {}",
				"public protocol PanelService: Sendable {}",
				seamFixtureType(named: "Drawer", isSeam: true, declarations: ["@Instantiated let drawerService: any DrawerService"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let panelService: any PanelService"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				seamFixtureType(named: "DefaultDrawerService", declarations: ["@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"], conformances: ", @unchecked Sendable, DrawerService")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [DrawerService.self])\n"),
				seamFixtureType(named: "DefaultPanelService", declarations: [], conformances: ", @unchecked Sendable, PanelService")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [PanelService.self])\n"),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let drawerSendableBuilder: SendableInstantiator<Drawer>"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + Self.expectedAppWhenSendablyHeldSeamsFillHoldsOtherSeamSendably])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The root declares the `@Sendable` dispatcher, with the fill inlined, at its top, and the call inside `Wrapper`’s
	/// `@Sendable` builder function names it.
	private static let expectedAppWhenSendableWrapperHoldsTypeHoldingSeamSendably =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: {
		                let service: any Service = DefaultService()
		                return service
		            })
		        }
		        @Sendable nonisolated func __safeDI_wrapperBuilder() -> Wrapper {
		            @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		            }
		            let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		            return Wrapper(panelSendableBuilder: panelSendableBuilder)
		        }
		        let wrapperBuilder = SendableInstantiator<Wrapper>(__safeDI_wrapperBuilder)
		        self.init(wrapperBuilder: wrapperBuilder)
		    }
		}
		"""

	/// The call keeps its plain fill and dispatcher in its own `@Sendable` function.
	private static let expectedAppWhenSendableWrapperHoldsTypeHoldingSeamSendablyAndFillBuildsItAgain =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_wrapperBuilder() -> Wrapper {
		            @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_serviceBuilder_Panel_service() -> any Service {
		                    func __safeDI_service() -> DefaultService {
		                        func __safeDI_panelBuilder() -> Panel {
		                            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                        }
		                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                        return DefaultService(panelBuilder: panelBuilder)
		                    }
		                    let service: any Service = __safeDI_service()
		                    return service
		                }
		                func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                    .init(service: { __safeDI_serviceBuilder_Panel_service() })
		                }
		                return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		            }
		            let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		            return Wrapper(panelSendableBuilder: panelSendableBuilder)
		        }
		        let wrapperBuilder = SendableInstantiator<Wrapper>(__safeDI_wrapperBuilder)
		        self.init(wrapperBuilder: wrapperBuilder)
		    }
		}
		"""

	/// The root declares `Panel`’s `@Sendable` dispatcher, with the fill inlined, at its top, and `Panel`’s call inside
	/// `Drawer`’s fill names it from its `@Sendable` builder function.
	private static let expectedAppWhenSendablyHeldSeamsFillHoldsOtherSeamSendably =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_panelServiceBuilder_Panel() -> Panel.__safeDI_PanelServiceCarrier<any PanelService> {
		            .init(panelService: {
		                let panelService: any PanelService = DefaultPanelService()
		                return panelService
		            })
		        }
		        @Sendable nonisolated func __safeDI_drawerSendableBuilder() -> Drawer {
		            _ = Drawer.__safeDI_Drawer_341A67947A9EB162.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_drawerServiceBuilder_Drawer_drawerService() -> any DrawerService {
		                func __safeDI_drawerService() -> DefaultDrawerService {
		                    @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_1F4DECEFEF17A695.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_panelServiceBuilder: __safeDI_panelServiceBuilder_Panel())
		                    }
		                    let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                    return DefaultDrawerService(panelSendableBuilder: panelSendableBuilder)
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
		        self.init(drawerSendableBuilder: drawerSendableBuilder)
		    }
		}
		"""

	/// A type of the fill’s tree that holds the seam again in an `Instantiator`, which the fill builds in a
	/// `SendableInstantiator`.
	private static let inner = seamFixtureType(named: "Inner", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"], conformances: ", @unchecked Sendable")

	/// Generates the seam `Panel`, whose place `service: any Service` the app fills with `DefaultService`, declaring
	/// `serviceDeclarations`, under a root declaring `rootDeclarations`, beside `otherTypes`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generate(rootDeclarations: [String], serviceDeclarations: [String], otherTypes: [String] = []) async throws -> MultiModuleTestOutput {
		var appTypes = [
			seamFixtureType(named: "DefaultService", declarations: serviceDeclarations, conformances: ", @unchecked Sendable, Service")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
		]
		appTypes += otherTypes
		appTypes.append(seamFixtureType(named: "Root", isRoot: true, declarations: rootDeclarations))
		return try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service: Sendable {}",
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: any Service"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: appTypes.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	/// The plain call’s fill holds the call that builds `Panel` again, which closes on the root’s plain builder function by
	/// name; the `@Sendable` call’s fill declares a builder function of its own, which closes on itself.
	private static let expectedApp =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_serviceBuilder_Panel_service() -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return DefaultService(panelBuilder: panelBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                .init(service: { __safeDI_serviceBuilder_Panel_service() })
		            }
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_serviceBuilder_Panel_service() -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return DefaultService(panelBuilder: panelBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                .init(service: { __safeDI_serviceBuilder_Panel_service() })
		            }
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		        self.init(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder)
		    }
		}
		"""

	/// The `@Sendable` call is built first, so each call’s fill declares its own builder function of `Panel`.
	private static let expectedAppWhenSendableBuilderIsFirst =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_serviceBuilder_Panel_service() -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return DefaultService(panelBuilder: panelBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                .init(service: { __safeDI_serviceBuilder_Panel_service() })
		            }
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_serviceBuilder_Panel_service() -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return DefaultService(panelBuilder: panelBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                .init(service: { __safeDI_serviceBuilder_Panel_service() })
		            }
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelSendableBuilder: panelSendableBuilder, panelBuilder: panelBuilder)
		    }
		}
		"""

	/// The fill holds the seam plainly and in a `SendableInstantiator`, so it is a `@Sendable` function: each call builds the
	/// plain call again in its place, naming the root’s dispatcher, never the root’s plain builder.
	private static let expectedAppWhenFillHoldsBoth =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel_service() -> any Service {
		            return __safeDI_fillBody_D1B87BCFCE6E454C()
		        }
		        @Sendable nonisolated func __safeDI_fillBody_D1B87BCFCE6E454C() -> any Service {
		            @Sendable nonisolated func __safeDI_service() -> DefaultService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                return DefaultService(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Panel_service() })
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		        self.init(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder)
		    }
		}
		"""

	/// The `@Sendable` call is built first; the fill builds the plain call again in its place, as with the plain call first.
	private static let expectedAppWhenFillHoldsBothAndSendableBuilderIsFirst =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel_service() -> any Service {
		            return __safeDI_fillBody_34A7938DB046C266()
		        }
		        @Sendable nonisolated func __safeDI_fillBody_34A7938DB046C266() -> any Service {
		            func __safeDI_service() -> DefaultService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                return DefaultService(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Panel_service() })
		        }
		        @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelSendableBuilder: panelSendableBuilder, panelBuilder: panelBuilder)
		    }
		}
		"""

	/// The root holds the seam plainly only; its `@Sendable` fill builds the plain call again in its place.
	private static let expectedAppWhenRootHoldsPlainAndFillHoldsBoth =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel_service() -> any Service {
		            func __safeDI_service() -> DefaultService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                return DefaultService(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Panel_service() })
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}
		"""

	/// As above, with the fill’s `SendableInstantiator` declared first.
	private static let expectedAppWhenRootHoldsPlainAndFillsSendableBuilderIsFirst =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel_service() -> any Service {
		            func __safeDI_service() -> DefaultService {
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                return DefaultService(panelSendableBuilder: panelSendableBuilder, panelBuilder: panelBuilder)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Panel_service() })
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}
		"""

	/// The fill builds a type holding the seam plainly inside a `SendableInstantiator`, which builds the plain call again in
	/// its place.
	private static let expectedAppWhenFillNests =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel_service() -> any Service {
		            return __safeDI_fillBody_01D98E1BCABEC8B6()
		        }
		        @Sendable nonisolated func __safeDI_fillBody_01D98E1BCABEC8B6() -> any Service {
		            func __safeDI_service() -> DefaultService {
		                @Sendable nonisolated func __safeDI_innerBuilder() -> Inner {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return Inner(panelBuilder: panelBuilder)
		                }
		                let innerBuilder = SendableInstantiator<Inner>(__safeDI_innerBuilder)
		                return DefaultService(innerBuilder: innerBuilder)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Panel_service() })
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		        self.init(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder)
		    }
		}
		"""

	/// As above, with the root’s `@Sendable` call built first.
	private static let expectedAppWhenFillNestsAndSendableBuilderIsFirst =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel_service() -> any Service {
		            return __safeDI_fillBody_2FC75CAA3FEE5550()
		        }
		        @Sendable nonisolated func __safeDI_fillBody_2FC75CAA3FEE5550() -> any Service {
		            @Sendable nonisolated func __safeDI_innerBuilder() -> Inner {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                return Inner(panelBuilder: panelBuilder)
		            }
		            @Sendable nonisolated func __safeDI_service() -> DefaultService {
		                let innerBuilder = SendableInstantiator<Inner>(__safeDI_innerBuilder)
		                return DefaultService(innerBuilder: innerBuilder)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Panel_service() })
		        }
		        @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelSendableBuilder: panelSendableBuilder, panelBuilder: panelBuilder)
		    }
		}
		"""

	/// The root holds the seam plainly only, and the fill builds it again inside a `SendableInstantiator`.
	private static let expectedAppWhenRootHoldsPlainAndFillNests =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel_service() -> any Service {
		            func __safeDI_service() -> DefaultService {
		                @Sendable nonisolated func __safeDI_innerBuilder() -> Inner {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return Inner(panelBuilder: panelBuilder)
		                }
		                let innerBuilder = SendableInstantiator<Inner>(__safeDI_innerBuilder)
		                return DefaultService(innerBuilder: innerBuilder)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Panel_service() })
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}
		"""

	/// Two plain calls share one `@Sendable` fill, which builds the plain call again in its place.
	private static let expectedAppWhenTwoPlainCallsShareFillHoldingBoth =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel_service() -> any Service {
		            return __safeDI_fillBody_34A7938DB046C266()
		        }
		        @Sendable nonisolated func __safeDI_fillBody_34A7938DB046C266() -> any Service {
		            func __safeDI_service() -> DefaultService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                return DefaultService(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Panel_service() })
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        func __safeDI_secondPanelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let secondPanelBuilder = Instantiator<Panel>(__safeDI_secondPanelBuilder)
		        self.init(panelBuilder: panelBuilder, secondPanelBuilder: secondPanelBuilder)
		    }
		}
		"""

	/// Two plain calls share one fill, which builds the plain call again inside a `SendableInstantiator`.
	private static let expectedAppWhenTwoPlainCallsShareFillNesting =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel_service() -> any Service {
		            return __safeDI_fillBody_01D98E1BCABEC8B6()
		        }
		        @Sendable nonisolated func __safeDI_fillBody_01D98E1BCABEC8B6() -> any Service {
		            func __safeDI_service() -> DefaultService {
		                @Sendable nonisolated func __safeDI_innerBuilder() -> Inner {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return Inner(panelBuilder: panelBuilder)
		                }
		                let innerBuilder = SendableInstantiator<Inner>(__safeDI_innerBuilder)
		                return DefaultService(innerBuilder: innerBuilder)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Panel_service() })
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        func __safeDI_secondPanelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let secondPanelBuilder = Instantiator<Panel>(__safeDI_secondPanelBuilder)
		        self.init(panelBuilder: panelBuilder, secondPanelBuilder: secondPanelBuilder)
		    }
		}
		"""

	/// A third type holds the seam plainly too: the fill all three calls share is declared once at the root, and builds the
	/// plain call again in its place, naming the dispatcher declared beside it.
	private static let expectedAppWhenAnotherTypeHoldsSeamAndFillHoldsBoth =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel_service() -> any Service {
		            return __safeDI_fillBody_D1B87BCFCE6E454C()
		        }
		        @Sendable nonisolated func __safeDI_fillBody_D1B87BCFCE6E454C() -> any Service {
		            @Sendable nonisolated func __safeDI_service() -> DefaultService {
		                func __safeDI_panelBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		                    _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                }
		                let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		                return DefaultService(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder)
		            }
		            let service: any Service = __safeDI_service()
		            return service
		        }
		        @Sendable nonisolated func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_serviceBuilder_Panel_service() })
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		        func __safeDI_other() -> Other {
		            func __safeDI_panelBuilder() -> Panel {
		                _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		            }
		            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		            return Other(panelBuilder: panelBuilder)
		        }
		        let other: Other = __safeDI_other()
		        self.init(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder, other: other)
		    }
		}
		"""

	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}
}
