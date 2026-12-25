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

/// A public mock whose hole host sits in a loop of builders: `HoleHost` instantiates `Instantiator<HoleLoop>`, and
/// `HoleLoop` instantiates `HoleHost` again, whose own `holeLoopBuilder` closes the loop on the first one's builder
/// function. `Screen`'s mock builds the host it promotes for `Panel`'s call, and the host builds its hole before its
/// instantiator, so the inner host's `holeLoopBuilder` is a declaration its hole's builder does not carry. Whether a type
/// above the mock could build it is judged as the tree judges a scope that closes a cycle: by what the call that closes it
/// receives (`SeamPlacesDeclarationDrafter.labelsReceived(byCallClosingCycleAt:building:)`), never by the whole tree of
/// the declaration the outer host's `holeLoopBuilder` shares.
struct SafeDIToolPublicMockHoleHostLoopTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_judgesLoopBuilderBuildableAboveMock_whenCallClosingLoopReceivesNothing(integration: MultiModuleIntegration) async throws {
		let output = try await generatedOutput(of: .loopReceivesNothing, integration: integration)

		#expect(output.modules["App"]?.generatedFiles == Self.appFiles(integration: integration, shape: .loopReceivesNothing))
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_judgesLoopBuilderNotBuildableAboveMock_whenCallClosingLoopPassesCycleParameter(integration: MultiModuleIntegration) async throws {
		let output = try await generatedOutput(of: .loopPassesCycleParameter, integration: integration)

		#expect(output.modules["App"]?.generatedFiles == Self.appFiles(integration: integration, shape: .loopPassesCycleParameter))
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_judgesLoopBuilderNotBuildableAboveMock_whenLoopTypeReceivesValueMockDeclares(integration: MultiModuleIntegration) async throws {
		let output = try await generatedOutput(of: .loopTypeReceivesSession, integration: integration)

		#expect(output.modules["App"]?.generatedFiles == Self.appFiles(integration: integration, shape: .loopTypeReceivesSession))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Generates the modules of `shape`.
	private mutating func generatedOutput(of shape: Shape, integration: MultiModuleIntegration) async throws -> MultiModuleTestOutput {
		var writtenFiles = [URL]()
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(shape: shape), integration: integration, filesToDelete: &writtenFiles)
		filesToDelete += writtenFiles
		return output
	}

	/// What the call that closes the loop receives.
	private enum Shape {
		/// Nothing: `HoleLoop` receives nothing, and the function it closes on takes no parameter.
		case loopReceivesNothing
		/// A cycle parameter: `HoleHost` instantiates `tag`, which `HoleLoop`'s `HoleContext` receives, so the call that
		/// closes the loop passes the inner host's `tag` to the function it closes on.
		case loopPassesCycleParameter
		/// A value the mock declares: `HoleLoop` receives `holeSession`, which `Screen`'s mock builds.
		case loopTypeReceivesSession
	}

	private static func modules(shape: Shape) -> [ModuleFixture] {
		let holeContext = switch shape {
		case .loopReceivesNothing, .loopTypeReceivesSession:
			"""
			@Instantiable
			public final class HoleContext: Instantiable {
			    public init() {}
			}
			"""
		case .loopPassesCycleParameter:
			"""
			@Instantiable
			public final class HoleContext: Instantiable {
			    public init(tag: Tag) {
			        self.tag = tag
			    }

			    @Received let tag: Tag
			}

			@Instantiable
			public final class Tag: Instantiable {
			    public init() {}
			}
			"""
		}
		let holeHost = switch shape {
		case .loopReceivesNothing, .loopTypeReceivesSession:
			"""
			@Instantiable
			public final class HoleHost: Instantiable {
			    public init(holeSession: HoleSession, hole: Hole, holeLoopBuilder: Instantiator<HoleLoop>) {
			        self.holeSession = holeSession
			        self.hole = hole
			        self.holeLoopBuilder = holeLoopBuilder
			    }

			    @Received let holeSession: HoleSession
			    @Instantiated let hole: Hole
			    @Instantiated let holeLoopBuilder: Instantiator<HoleLoop>
			}
			"""
		case .loopPassesCycleParameter:
			"""
			@Instantiable
			public final class HoleHost: Instantiable {
			    public init(holeSession: HoleSession, tag: Tag, hole: Hole, holeLoopBuilder: Instantiator<HoleLoop>) {
			        self.holeSession = holeSession
			        self.tag = tag
			        self.hole = hole
			        self.holeLoopBuilder = holeLoopBuilder
			    }

			    @Received let holeSession: HoleSession
			    @Instantiated let tag: Tag
			    @Instantiated let hole: Hole
			    @Instantiated let holeLoopBuilder: Instantiator<HoleLoop>
			}
			"""
		}
		let holeLoop = switch shape {
		case .loopReceivesNothing, .loopPassesCycleParameter:
			"""
			@Instantiable
			public final class HoleLoop: Instantiable {
			    public init(holeContext: HoleContext, holeHost: HoleHost) {
			        self.holeContext = holeContext
			        self.holeHost = holeHost
			    }

			    @Instantiated let holeContext: HoleContext
			    @Instantiated let holeHost: HoleHost
			}
			"""
		case .loopTypeReceivesSession:
			"""
			@Instantiable
			public final class HoleLoop: Instantiable {
			    public init(holeSession: HoleSession, holeContext: HoleContext, holeHost: HoleHost) {
			        self.holeSession = holeSession
			        self.holeContext = holeContext
			        self.holeHost = holeHost
			    }

			    @Received let holeSession: HoleSession
			    @Instantiated let holeContext: HoleContext
			    @Instantiated let holeHost: HoleHost
			}
			"""
		}
		return [
			ModuleFixture(
				name: "Core",
				packageName: "Core",
				swiftFileContent: [
					"""
					public final class Hole {
					    public init() {}
					}

					public final class HoleSession: Instantiable, Sendable {
					    public init() {}
					}
					""",
					holeContext,
					holeHost,
					holeLoop,
					"""
					@Instantiable
					public final class HoleReceiver: Instantiable {
					    public init(holeHost: HoleHost) {
					        self.holeHost = holeHost
					    }

					    @Received let holeHost: HoleHost
					}
					""",
					"""
					@Instantiable(generateMock: .public)
					public final class Panel: Instantiable {
					    init(holeReceiver: HoleReceiver) {
					        self.holeReceiver = holeReceiver
					    }

					    @Instantiated let holeReceiver: HoleReceiver
					}
					""",
				],
				activeCompilationConditions: ["DEBUG"],
			),
			ModuleFixture(
				name: "App",
				packageName: "App",
				swiftFileContent: [
					"""
					import Core

					@Instantiable(conformsElsewhere: true)
					extension HoleSession {
					    public static func instantiate() -> HoleSession {
					        HoleSession()
					    }
					}
					""",
					"""
					import Core

					@Instantiable(generateMock: .public)
					public final class Screen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Received let panel: Panel
					}
					""",
				],
				dependencies: ["Core"],
				activeCompilationConditions: ["DEBUG"],
			),
		]
	}

	/// What module `App` generates: `Screen`'s mock and the configurations of the types its tree builds, in one file under
	/// `.moduleInfo` and in a file each under `.swiftPackagePlugin`.
	private static func appFiles(integration: MultiModuleIntegration, shape: Shape) -> [String: String] {
		let header = """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Core)
		import Core
		#endif
		"""
		let screenMock = screenMock(shape: shape, panelCallComment: integration.seamCallComment(type: "Panel", declaringModule: "Core"))
		let configurations = configurations(shape: shape)
		switch integration {
		case .moduleInfo:
			return ["App.swift": header + "\n\n" + screenMock + "\n\n" + configurations]
		case .swiftPackagePlugin:
			return [
				"Screen+SafeDIMock.swift": header + "\n\n" + screenMock,
				"SafeDIMockConfiguration.swift": header + "\n\n" + configurations,
			]
		}
	}

	private static func screenMock(shape: Shape, panelCallComment: String) -> String {
		switch shape {
		case .loopReceivesNothing:
			"""
			#if DEBUG
			extension Screen {
			    nonisolated public enum SafeDIMockScope_Hole {
			        nonisolated public struct panel_Values: Sendable {}

			        nonisolated public struct holeHost_Values {
			            public let holeSession: HoleSession
			        }

			        nonisolated public enum HoleHost_Scope {
			            nonisolated public struct hole_Values {}

			            nonisolated public struct holeLoopBuilder_Values {
			                public let hole: Hole
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let hole: (hole_Values) -> __safeDI_Built
			                public let holeLoopBuilder: (holeLoopBuilder_Values) -> SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(hole: @escaping (hole_Values) -> __safeDI_Built, holeLoopBuilder: @escaping (holeLoopBuilder_Values) -> SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.hole = hole
			                    self.holeLoopBuilder = holeLoopBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(hole: { _ in __safeDI_builder() }, holeLoopBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        nonisolated public enum HoleLoop_Scope {
			            nonisolated public struct holeHost_Values {
			                public let holeContext: HoleContext
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let holeHost: (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(holeHost: @escaping (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.holeHost = holeHost
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(holeHost: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let panel: (panel_Values) -> Panel.SafeDIMockScope_Hole.__safeDI_Builder<__safeDI_Built>
			            public let holeHost: (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(panel: @escaping (panel_Values) -> Panel.SafeDIMockScope_Hole.__safeDI_Builder<__safeDI_Built>, holeHost: @escaping (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.panel = panel
			                self.holeHost = holeHost
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(panel: { _ in .init(__safeDI_noScope: __safeDI_builder) }, holeHost: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            holeSession: (() -> HoleSession)? = nil,
			            holeHost: __safeDI_App_HoleHost_MockConfiguration = .init(),
			            panel: Panel.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                holeSession: holeSession,
			                holeHost: holeHost,
			                panel: panel
			            )
			        }

			        public var holeSession: (() -> HoleSession)? { __safeDI_storage.holeSession }
			        public var holeHost: __safeDI_App_HoleHost_MockConfiguration { __safeDI_storage.holeHost }
			        public var panel: Panel.SafeDIOverrides { __safeDI_storage.panel }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                holeSession: (() -> HoleSession)?,
			                holeHost: __safeDI_App_HoleHost_MockConfiguration,
			                panel: Panel.SafeDIOverrides
			            ) {
			                self.holeSession = holeSession
			                self.holeHost = holeHost
			                self.panel = panel
			            }

			            let holeSession: (() -> HoleSession)?
			            let holeHost: __safeDI_App_HoleHost_MockConfiguration
			            let panel: Panel.SafeDIOverrides
			        }
			    }

			    public static func mock(
			        holeBuilder: @escaping () -> Hole,
			        holeHost: HoleHost? = nil,
			        holeSession: HoleSession? = nil,
			        panel: Panel? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        Screen.__safeDI_mock(holeBuilder: .init(__safeDI_noScope: holeBuilder), holeHost: holeHost, holeSession: holeSession, panel: panel, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        holeBuilder __safeDI_holeBuilder: Screen.SafeDIMockScope_Hole.__safeDI_Builder<Hole>,
			        holeHost: HoleHost? = nil,
			        holeSession: HoleSession? = nil,
			        panel: Panel? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        nonisolated final class __safeDI_Made<Configuration> {
			            init(_ make: @escaping () -> Configuration) {
			                self.make = make
			            }
			            var configuration: Configuration {
			                if let kept { return kept }
			                let made = make()
			                kept = made
			                return made
			            }
			            private var kept: Configuration?
			            let make: () -> Configuration
			        }
			        nonisolated struct __safeDI_Configured<Configuration> {
			            let made: __safeDI_Made<Configuration>
			        }
			        nonisolated final class __safeDI_Place {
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
			        nonisolated struct __safeDI_Entered<Configuration> {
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
			            func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
			                let made = __safeDI_Made(handed)
			                return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), above: top))
			            }
			        }
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let holeSession: HoleSession = if let holeSession { holeSession } else if let safeDIBuilder = safeDIOverrides.holeSession { safeDIBuilder() } else { HoleSession.instantiate() }
			        let __safeDI_holeBuilder_holeHost = __safeDI_holeBuilder.holeHost(SafeDIMockScope_Hole.holeHost_Values(holeSession: holeSession))
			        func __safeDI_holeLoopBuilder(__safeDI_holeBuilder_holeLoopBuilder: SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<Hole>, __safeDI_entered: __safeDI_Entered<__safeDI_App_HoleLoop_MockConfiguration>) -> HoleLoop {
			            let holeContext = if let safeDIBuilder = __safeDI_entered.configuration.holeContext { safeDIBuilder() } else { HoleContext() }
			            let __safeDI_holeBuilder_holeHost_ = __safeDI_holeBuilder_holeLoopBuilder.holeHost(SafeDIMockScope_Hole.HoleLoop_Scope.holeHost_Values(holeContext: holeContext))
			            let holeHost: HoleHost = __safeDI_holeHost_(__safeDI_holeBuilder_holeHost_: __safeDI_holeBuilder_holeHost_, __safeDI_holeBuilder_holeLoopBuilder: __safeDI_holeBuilder_holeLoopBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_App_HoleHost_MockConfiguration(), nearestOfType: true))
			            return HoleLoop.__safeDI_init(holeContext: holeContext, holeHost: holeHost, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_holeHost_(__safeDI_holeBuilder_holeHost_: SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<Hole>, __safeDI_holeBuilder_holeLoopBuilder: SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<Hole>, __safeDI_entered: __safeDI_Entered<__safeDI_App_HoleHost_MockConfiguration>) -> HoleHost {
			            let hole: Hole = __safeDI_holeBuilder_holeHost_.hole(SafeDIMockScope_Hole.HoleHost_Scope.hole_Values())
			            let holeLoopBuilder = Instantiator<HoleLoop> { __safeDI_holeLoopBuilder(__safeDI_holeBuilder_holeLoopBuilder: __safeDI_holeBuilder_holeLoopBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.holeLoopBuilder)) }
			            return HoleHost.__safeDI_init(holeSession: holeSession, hole: hole, holeLoopBuilder: holeLoopBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_holeHost(__safeDI_entered: __safeDI_Entered<__safeDI_App_HoleHost_MockConfiguration>) -> HoleHost {
			            let hole: Hole = __safeDI_holeBuilder_holeHost.hole(SafeDIMockScope_Hole.HoleHost_Scope.hole_Values())
			            let __safeDI_holeBuilder_holeLoopBuilder = __safeDI_holeBuilder_holeHost.holeLoopBuilder(SafeDIMockScope_Hole.HoleHost_Scope.holeLoopBuilder_Values(hole: hole))
			            let holeLoopBuilder = Instantiator<HoleLoop> { __safeDI_holeLoopBuilder(__safeDI_holeBuilder_holeLoopBuilder: __safeDI_holeBuilder_holeLoopBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.holeLoopBuilder)) }
			            return HoleHost.__safeDI_init(holeSession: holeSession, hole: hole, holeLoopBuilder: holeLoopBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let holeHost: HoleHost = if let holeHost { holeHost } else { __safeDI_holeHost(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.holeHost)) }
			        _ = Panel.__safeDI_Panel_mock_909B8B1F589A8145.self\(panelCallComment)
			        let panel = if let panel { panel } else { Panel.__safeDI_mock(holeSession: holeSession, holeBuilder: __safeDI_holeBuilder.panel(SafeDIMockScope_Hole.panel_Values()), holeHost: holeHost, safeDIOverrides: safeDIOverrides.panel) }
			        return Screen(panel: panel)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_mock_EE1F0792805C4F43 {}
			}
			#endif
			"""
		case .loopPassesCycleParameter:
			"""
			#if DEBUG
			extension Screen {
			    nonisolated public enum SafeDIMockScope_Hole {
			        nonisolated public struct panel_Values: Sendable {}

			        nonisolated public struct holeHost_Values {
			            public let holeSession: HoleSession
			        }

			        nonisolated public enum HoleHost_Scope {
			            nonisolated public struct hole_Values {
			                public let tag: Tag
			            }

			            nonisolated public struct holeLoopBuilder_Values {
			                public let tag: Tag
			                public let hole: Hole
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let hole: (hole_Values) -> __safeDI_Built
			                public let holeLoopBuilder: (holeLoopBuilder_Values) -> SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(hole: @escaping (hole_Values) -> __safeDI_Built, holeLoopBuilder: @escaping (holeLoopBuilder_Values) -> SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.hole = hole
			                    self.holeLoopBuilder = holeLoopBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(hole: { _ in __safeDI_builder() }, holeLoopBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        nonisolated public enum HoleLoop_Scope {
			            nonisolated public struct holeHost_Values {
			                public let tag: Tag
			                public let holeContext: HoleContext
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let holeHost: (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(holeHost: @escaping (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.holeHost = holeHost
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(holeHost: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let panel: (panel_Values) -> Panel.SafeDIMockScope_Hole.__safeDI_Builder<__safeDI_Built>
			            public let holeHost: (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(panel: @escaping (panel_Values) -> Panel.SafeDIMockScope_Hole.__safeDI_Builder<__safeDI_Built>, holeHost: @escaping (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.panel = panel
			                self.holeHost = holeHost
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(panel: { _ in .init(__safeDI_noScope: __safeDI_builder) }, holeHost: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            holeSession: (() -> HoleSession)? = nil,
			            holeHost: __safeDI_App_HoleHost_MockConfiguration = .init(),
			            panel: Panel.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                holeSession: holeSession,
			                holeHost: holeHost,
			                panel: panel
			            )
			        }

			        public var holeSession: (() -> HoleSession)? { __safeDI_storage.holeSession }
			        public var holeHost: __safeDI_App_HoleHost_MockConfiguration { __safeDI_storage.holeHost }
			        public var panel: Panel.SafeDIOverrides { __safeDI_storage.panel }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                holeSession: (() -> HoleSession)?,
			                holeHost: __safeDI_App_HoleHost_MockConfiguration,
			                panel: Panel.SafeDIOverrides
			            ) {
			                self.holeSession = holeSession
			                self.holeHost = holeHost
			                self.panel = panel
			            }

			            let holeSession: (() -> HoleSession)?
			            let holeHost: __safeDI_App_HoleHost_MockConfiguration
			            let panel: Panel.SafeDIOverrides
			        }
			    }

			    public static func mock(
			        holeBuilder: @escaping () -> Hole,
			        holeHost: HoleHost? = nil,
			        holeSession: HoleSession? = nil,
			        panel: Panel? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        Screen.__safeDI_mock(holeBuilder: .init(__safeDI_noScope: holeBuilder), holeHost: holeHost, holeSession: holeSession, panel: panel, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        holeBuilder __safeDI_holeBuilder: Screen.SafeDIMockScope_Hole.__safeDI_Builder<Hole>,
			        holeHost: HoleHost? = nil,
			        holeSession: HoleSession? = nil,
			        panel: Panel? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        nonisolated final class __safeDI_Made<Configuration> {
			            init(_ make: @escaping () -> Configuration) {
			                self.make = make
			            }
			            var configuration: Configuration {
			                if let kept { return kept }
			                let made = make()
			                kept = made
			                return made
			            }
			            private var kept: Configuration?
			            let make: () -> Configuration
			        }
			        nonisolated struct __safeDI_Configured<Configuration> {
			            let made: __safeDI_Made<Configuration>
			        }
			        nonisolated final class __safeDI_Place {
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
			        nonisolated struct __safeDI_Entered<Configuration> {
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
			            func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
			                let made = __safeDI_Made(handed)
			                return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), above: top))
			            }
			        }
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let holeSession: HoleSession = if let holeSession { holeSession } else if let safeDIBuilder = safeDIOverrides.holeSession { safeDIBuilder() } else { HoleSession.instantiate() }
			        let __safeDI_holeBuilder_holeHost = __safeDI_holeBuilder.holeHost(SafeDIMockScope_Hole.holeHost_Values(holeSession: holeSession))
			        func __safeDI_holeLoopBuilder(tag: Tag, __safeDI_holeBuilder_holeLoopBuilder: SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<Hole>, __safeDI_entered: __safeDI_Entered<__safeDI_App_HoleLoop_MockConfiguration>) -> HoleLoop {
			            let holeContext = if let safeDIBuilder = __safeDI_entered.configuration.holeContext { safeDIBuilder(tag) } else { HoleContext(tag: tag) }
			            let __safeDI_holeBuilder_holeHost_ = __safeDI_holeBuilder_holeLoopBuilder.holeHost(SafeDIMockScope_Hole.HoleLoop_Scope.holeHost_Values(tag: tag, holeContext: holeContext))
			            let holeHost: HoleHost = __safeDI_holeHost_(__safeDI_holeBuilder_holeHost_: __safeDI_holeBuilder_holeHost_, __safeDI_holeBuilder_holeLoopBuilder: __safeDI_holeBuilder_holeLoopBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_App_HoleHost_MockConfiguration(), nearestOfType: true))
			            return HoleLoop.__safeDI_init(holeContext: holeContext, holeHost: holeHost, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_holeHost_(__safeDI_holeBuilder_holeHost_: SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<Hole>, __safeDI_holeBuilder_holeLoopBuilder: SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<Hole>, __safeDI_entered: __safeDI_Entered<__safeDI_App_HoleHost_MockConfiguration>) -> HoleHost {
			            let tag = if let safeDIBuilder = __safeDI_entered.configuration.tag { safeDIBuilder() } else { Tag() }
			            let hole: Hole = __safeDI_holeBuilder_holeHost_.hole(SafeDIMockScope_Hole.HoleHost_Scope.hole_Values(tag: tag))
			            let holeLoopBuilder = Instantiator<HoleLoop> {
			                __safeDI_holeLoopBuilder(tag: tag, __safeDI_holeBuilder_holeLoopBuilder: __safeDI_holeBuilder_holeLoopBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.holeLoopBuilder))
			            }
			            return HoleHost.__safeDI_init(holeSession: holeSession, tag: tag, hole: hole, holeLoopBuilder: holeLoopBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_holeHost(__safeDI_entered: __safeDI_Entered<__safeDI_App_HoleHost_MockConfiguration>) -> HoleHost {
			            let tag = if let safeDIBuilder = __safeDI_entered.configuration.tag { safeDIBuilder() } else { Tag() }
			            let hole: Hole = __safeDI_holeBuilder_holeHost.hole(SafeDIMockScope_Hole.HoleHost_Scope.hole_Values(tag: tag))
			            let __safeDI_holeBuilder_holeLoopBuilder = __safeDI_holeBuilder_holeHost.holeLoopBuilder(SafeDIMockScope_Hole.HoleHost_Scope.holeLoopBuilder_Values(tag: tag, hole: hole))
			            let holeLoopBuilder = Instantiator<HoleLoop> {
			                __safeDI_holeLoopBuilder(tag: tag, __safeDI_holeBuilder_holeLoopBuilder: __safeDI_holeBuilder_holeLoopBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.holeLoopBuilder))
			            }
			            return HoleHost.__safeDI_init(holeSession: holeSession, tag: tag, hole: hole, holeLoopBuilder: holeLoopBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let holeHost: HoleHost = if let holeHost { holeHost } else { __safeDI_holeHost(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.holeHost)) }
			        _ = Panel.__safeDI_Panel_mock_CCA3C1A056A1C884.self\(panelCallComment)
			        let panel = if let panel { panel } else { Panel.__safeDI_mock(holeSession: holeSession, holeBuilder: __safeDI_holeBuilder.panel(SafeDIMockScope_Hole.panel_Values()), holeHost: holeHost, safeDIOverrides: safeDIOverrides.panel) }
			        return Screen(panel: panel)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_mock_E1F218EC390652E3 {}
			}
			#endif
			"""
		case .loopTypeReceivesSession:
			"""
			#if DEBUG
			extension Screen {
			    nonisolated public enum SafeDIMockScope_Hole {
			        nonisolated public struct panel_Values: Sendable {}

			        nonisolated public struct holeHost_Values {
			            public let holeSession: HoleSession
			        }

			        nonisolated public enum HoleHost_Scope {
			            nonisolated public struct hole_Values {}

			            nonisolated public struct holeLoopBuilder_Values {
			                public let hole: Hole
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let hole: (hole_Values) -> __safeDI_Built
			                public let holeLoopBuilder: (holeLoopBuilder_Values) -> SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(hole: @escaping (hole_Values) -> __safeDI_Built, holeLoopBuilder: @escaping (holeLoopBuilder_Values) -> SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.hole = hole
			                    self.holeLoopBuilder = holeLoopBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(hole: { _ in __safeDI_builder() }, holeLoopBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        nonisolated public enum HoleLoop_Scope {
			            nonisolated public struct holeHost_Values {
			                public let holeContext: HoleContext
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let holeHost: (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(holeHost: @escaping (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.holeHost = holeHost
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(holeHost: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let panel: (panel_Values) -> Panel.SafeDIMockScope_Hole.__safeDI_Builder<__safeDI_Built>
			            public let holeHost: (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(panel: @escaping (panel_Values) -> Panel.SafeDIMockScope_Hole.__safeDI_Builder<__safeDI_Built>, holeHost: @escaping (holeHost_Values) -> SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.panel = panel
			                self.holeHost = holeHost
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(panel: { _ in .init(__safeDI_noScope: __safeDI_builder) }, holeHost: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            holeSession: (() -> HoleSession)? = nil,
			            holeHost: __safeDI_App_HoleHost_MockConfiguration = .init(),
			            panel: Panel.SafeDIOverrides = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                holeSession: holeSession,
			                holeHost: holeHost,
			                panel: panel
			            )
			        }

			        public var holeSession: (() -> HoleSession)? { __safeDI_storage.holeSession }
			        public var holeHost: __safeDI_App_HoleHost_MockConfiguration { __safeDI_storage.holeHost }
			        public var panel: Panel.SafeDIOverrides { __safeDI_storage.panel }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                holeSession: (() -> HoleSession)?,
			                holeHost: __safeDI_App_HoleHost_MockConfiguration,
			                panel: Panel.SafeDIOverrides
			            ) {
			                self.holeSession = holeSession
			                self.holeHost = holeHost
			                self.panel = panel
			            }

			            let holeSession: (() -> HoleSession)?
			            let holeHost: __safeDI_App_HoleHost_MockConfiguration
			            let panel: Panel.SafeDIOverrides
			        }
			    }

			    public static func mock(
			        holeBuilder: @escaping () -> Hole,
			        holeHost: HoleHost? = nil,
			        holeSession: HoleSession? = nil,
			        panel: Panel? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        Screen.__safeDI_mock(holeBuilder: .init(__safeDI_noScope: holeBuilder), holeHost: holeHost, holeSession: holeSession, panel: panel, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        holeBuilder __safeDI_holeBuilder: Screen.SafeDIMockScope_Hole.__safeDI_Builder<Hole>,
			        holeHost: HoleHost? = nil,
			        holeSession: HoleSession? = nil,
			        panel: Panel? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        nonisolated final class __safeDI_Made<Configuration> {
			            init(_ make: @escaping () -> Configuration) {
			                self.make = make
			            }
			            var configuration: Configuration {
			                if let kept { return kept }
			                let made = make()
			                kept = made
			                return made
			            }
			            private var kept: Configuration?
			            let make: () -> Configuration
			        }
			        nonisolated struct __safeDI_Configured<Configuration> {
			            let made: __safeDI_Made<Configuration>
			        }
			        nonisolated final class __safeDI_Place {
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
			        nonisolated struct __safeDI_Entered<Configuration> {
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
			            func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
			                let made = __safeDI_Made(handed)
			                return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), above: top))
			            }
			        }
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let holeSession: HoleSession = if let holeSession { holeSession } else if let safeDIBuilder = safeDIOverrides.holeSession { safeDIBuilder() } else { HoleSession.instantiate() }
			        let __safeDI_holeBuilder_holeHost = __safeDI_holeBuilder.holeHost(SafeDIMockScope_Hole.holeHost_Values(holeSession: holeSession))
			        func __safeDI_holeLoopBuilder(__safeDI_holeBuilder_holeLoopBuilder: SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<Hole>, __safeDI_entered: __safeDI_Entered<__safeDI_App_HoleLoop_MockConfiguration>) -> HoleLoop {
			            let holeContext = if let safeDIBuilder = __safeDI_entered.configuration.holeContext { safeDIBuilder() } else { HoleContext() }
			            let __safeDI_holeBuilder_holeHost_ = __safeDI_holeBuilder_holeLoopBuilder.holeHost(SafeDIMockScope_Hole.HoleLoop_Scope.holeHost_Values(holeContext: holeContext))
			            let holeHost: HoleHost = __safeDI_holeHost_(__safeDI_holeBuilder_holeHost_: __safeDI_holeBuilder_holeHost_, __safeDI_holeBuilder_holeLoopBuilder: __safeDI_holeBuilder_holeLoopBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_App_HoleHost_MockConfiguration(), nearestOfType: true))
			            return HoleLoop.__safeDI_init(holeSession: holeSession, holeContext: holeContext, holeHost: holeHost, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_holeHost_(__safeDI_holeBuilder_holeHost_: SafeDIMockScope_Hole.HoleHost_Scope.__safeDI_Builder<Hole>, __safeDI_holeBuilder_holeLoopBuilder: SafeDIMockScope_Hole.HoleLoop_Scope.__safeDI_Builder<Hole>, __safeDI_entered: __safeDI_Entered<__safeDI_App_HoleHost_MockConfiguration>) -> HoleHost {
			            let hole: Hole = __safeDI_holeBuilder_holeHost_.hole(SafeDIMockScope_Hole.HoleHost_Scope.hole_Values())
			            let holeLoopBuilder = Instantiator<HoleLoop> { __safeDI_holeLoopBuilder(__safeDI_holeBuilder_holeLoopBuilder: __safeDI_holeBuilder_holeLoopBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.holeLoopBuilder)) }
			            return HoleHost.__safeDI_init(holeSession: holeSession, hole: hole, holeLoopBuilder: holeLoopBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        func __safeDI_holeHost(__safeDI_entered: __safeDI_Entered<__safeDI_App_HoleHost_MockConfiguration>) -> HoleHost {
			            let hole: Hole = __safeDI_holeBuilder_holeHost.hole(SafeDIMockScope_Hole.HoleHost_Scope.hole_Values())
			            let __safeDI_holeBuilder_holeLoopBuilder = __safeDI_holeBuilder_holeHost.holeLoopBuilder(SafeDIMockScope_Hole.HoleHost_Scope.holeLoopBuilder_Values(hole: hole))
			            let holeLoopBuilder = Instantiator<HoleLoop> { __safeDI_holeLoopBuilder(__safeDI_holeBuilder_holeLoopBuilder: __safeDI_holeBuilder_holeLoopBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.holeLoopBuilder)) }
			            return HoleHost.__safeDI_init(holeSession: holeSession, hole: hole, holeLoopBuilder: holeLoopBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
			        }
			        let holeHost: HoleHost = if let holeHost { holeHost } else { __safeDI_holeHost(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.holeHost)) }
			        _ = Panel.__safeDI_Panel_mock_909B8B1F589A8145.self\(panelCallComment)
			        let panel = if let panel { panel } else { Panel.__safeDI_mock(holeSession: holeSession, holeBuilder: __safeDI_holeBuilder.panel(SafeDIMockScope_Hole.panel_Values()), holeHost: holeHost, safeDIOverrides: safeDIOverrides.panel) }
			        return Screen(panel: panel)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_mock_EE1F0792805C4F43 {}
			}
			#endif
			"""
		}
	}

	private static func configurations(shape: Shape) -> String {
		switch shape {
		case .loopReceivesNothing:
			"""
			#if DEBUG
			/// Configuration for how `HoleLoop` is constructed within the public mock trees of module `App`.
			nonisolated public struct __safeDI_App_HoleLoop_MockConfiguration {
			    public init(
			        holeContext: (() -> HoleContext)? = nil,
			        _ safeDIBuilder: ((HoleContext, HoleHost) -> HoleLoop)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            holeContext: holeContext,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var holeContext: (() -> HoleContext)? { __safeDI_storage.holeContext }
			    /// Overrides how `HoleLoop` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((HoleContext, HoleHost) -> HoleLoop)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            holeContext: (() -> HoleContext)?,
			            safeDIBuilder: ((HoleContext, HoleHost) -> HoleLoop)?
			        ) {
			            self.holeContext = holeContext
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let holeContext: (() -> HoleContext)?
			        let safeDIBuilder: ((HoleContext, HoleHost) -> HoleLoop)?
			    }
			}

			extension HoleLoop {
			    static func __safeDI_init(holeContext: HoleContext, holeHost: HoleHost, safeDIBuilder: ((HoleContext, HoleHost) -> HoleLoop)?) -> HoleLoop {
			        if let safeDIBuilder { safeDIBuilder(holeContext, holeHost) } else { HoleLoop(holeContext: holeContext, holeHost: holeHost) }
			    }
			}

			/// Configuration for how `HoleHost` is constructed within the public mock trees of module `App`.
			nonisolated public struct __safeDI_App_HoleHost_MockConfiguration {
			    public init(
			        holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration = .init(),
			        _ safeDIBuilder: ((HoleSession, Hole, Instantiator<HoleLoop>) -> HoleHost)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            holeLoopBuilder: holeLoopBuilder,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration { __safeDI_storage.holeLoopBuilder }
			    /// Overrides how `HoleHost` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((HoleSession, Hole, Instantiator<HoleLoop>) -> HoleHost)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration,
			            safeDIBuilder: ((HoleSession, Hole, Instantiator<HoleLoop>) -> HoleHost)?
			        ) {
			            self.holeLoopBuilder = holeLoopBuilder
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration
			        let safeDIBuilder: ((HoleSession, Hole, Instantiator<HoleLoop>) -> HoleHost)?
			    }
			}

			extension HoleHost {
			    static func __safeDI_init(holeSession: HoleSession, hole: Hole, holeLoopBuilder: Instantiator<HoleLoop>, safeDIBuilder: ((HoleSession, Hole, Instantiator<HoleLoop>) -> HoleHost)?) -> HoleHost {
			        if let safeDIBuilder { safeDIBuilder(holeSession, hole, holeLoopBuilder) } else { HoleHost(holeSession: holeSession, hole: hole, holeLoopBuilder: holeLoopBuilder) }
			    }
			}
			#endif

			"""
		case .loopPassesCycleParameter:
			"""
			#if DEBUG
			/// Configuration for how `HoleLoop` is constructed within the public mock trees of module `App`.
			nonisolated public struct __safeDI_App_HoleLoop_MockConfiguration {
			    public init(
			        holeContext: ((Tag) -> HoleContext)? = nil,
			        _ safeDIBuilder: ((HoleContext, HoleHost) -> HoleLoop)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            holeContext: holeContext,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var holeContext: ((Tag) -> HoleContext)? { __safeDI_storage.holeContext }
			    /// Overrides how `HoleLoop` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((HoleContext, HoleHost) -> HoleLoop)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            holeContext: ((Tag) -> HoleContext)?,
			            safeDIBuilder: ((HoleContext, HoleHost) -> HoleLoop)?
			        ) {
			            self.holeContext = holeContext
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let holeContext: ((Tag) -> HoleContext)?
			        let safeDIBuilder: ((HoleContext, HoleHost) -> HoleLoop)?
			    }
			}

			extension HoleLoop {
			    static func __safeDI_init(holeContext: HoleContext, holeHost: HoleHost, safeDIBuilder: ((HoleContext, HoleHost) -> HoleLoop)?) -> HoleLoop {
			        if let safeDIBuilder { safeDIBuilder(holeContext, holeHost) } else { HoleLoop(holeContext: holeContext, holeHost: holeHost) }
			    }
			}

			/// Configuration for how `HoleHost` is constructed within the public mock trees of module `App`.
			nonisolated public struct __safeDI_App_HoleHost_MockConfiguration {
			    public init(
			        tag: (() -> Tag)? = nil,
			        holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration = .init(),
			        _ safeDIBuilder: ((HoleSession, Tag, Hole, Instantiator<HoleLoop>) -> HoleHost)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            tag: tag,
			            holeLoopBuilder: holeLoopBuilder,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var tag: (() -> Tag)? { __safeDI_storage.tag }
			    public var holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration { __safeDI_storage.holeLoopBuilder }
			    /// Overrides how `HoleHost` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((HoleSession, Tag, Hole, Instantiator<HoleLoop>) -> HoleHost)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            tag: (() -> Tag)?,
			            holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration,
			            safeDIBuilder: ((HoleSession, Tag, Hole, Instantiator<HoleLoop>) -> HoleHost)?
			        ) {
			            self.tag = tag
			            self.holeLoopBuilder = holeLoopBuilder
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let tag: (() -> Tag)?
			        let holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration
			        let safeDIBuilder: ((HoleSession, Tag, Hole, Instantiator<HoleLoop>) -> HoleHost)?
			    }
			}

			extension HoleHost {
			    static func __safeDI_init(holeSession: HoleSession, tag: Tag, hole: Hole, holeLoopBuilder: Instantiator<HoleLoop>, safeDIBuilder: ((HoleSession, Tag, Hole, Instantiator<HoleLoop>) -> HoleHost)?) -> HoleHost {
			        if let safeDIBuilder { safeDIBuilder(holeSession, tag, hole, holeLoopBuilder) } else { HoleHost(holeSession: holeSession, tag: tag, hole: hole, holeLoopBuilder: holeLoopBuilder) }
			    }
			}
			#endif

			"""
		case .loopTypeReceivesSession:
			"""
			#if DEBUG
			/// Configuration for how `HoleLoop` is constructed within the public mock trees of module `App`.
			nonisolated public struct __safeDI_App_HoleLoop_MockConfiguration {
			    public init(
			        holeContext: (() -> HoleContext)? = nil,
			        _ safeDIBuilder: ((HoleSession, HoleContext, HoleHost) -> HoleLoop)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            holeContext: holeContext,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var holeContext: (() -> HoleContext)? { __safeDI_storage.holeContext }
			    /// Overrides how `HoleLoop` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((HoleSession, HoleContext, HoleHost) -> HoleLoop)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            holeContext: (() -> HoleContext)?,
			            safeDIBuilder: ((HoleSession, HoleContext, HoleHost) -> HoleLoop)?
			        ) {
			            self.holeContext = holeContext
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let holeContext: (() -> HoleContext)?
			        let safeDIBuilder: ((HoleSession, HoleContext, HoleHost) -> HoleLoop)?
			    }
			}

			extension HoleLoop {
			    static func __safeDI_init(holeSession: HoleSession, holeContext: HoleContext, holeHost: HoleHost, safeDIBuilder: ((HoleSession, HoleContext, HoleHost) -> HoleLoop)?) -> HoleLoop {
			        if let safeDIBuilder { safeDIBuilder(holeSession, holeContext, holeHost) } else { HoleLoop(holeSession: holeSession, holeContext: holeContext, holeHost: holeHost) }
			    }
			}

			/// Configuration for how `HoleHost` is constructed within the public mock trees of module `App`.
			nonisolated public struct __safeDI_App_HoleHost_MockConfiguration {
			    public init(
			        holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration = .init(),
			        _ safeDIBuilder: ((HoleSession, Hole, Instantiator<HoleLoop>) -> HoleHost)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            holeLoopBuilder: holeLoopBuilder,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration { __safeDI_storage.holeLoopBuilder }
			    /// Overrides how `HoleHost` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((HoleSession, Hole, Instantiator<HoleLoop>) -> HoleHost)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration,
			            safeDIBuilder: ((HoleSession, Hole, Instantiator<HoleLoop>) -> HoleHost)?
			        ) {
			            self.holeLoopBuilder = holeLoopBuilder
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let holeLoopBuilder: __safeDI_App_HoleLoop_MockConfiguration
			        let safeDIBuilder: ((HoleSession, Hole, Instantiator<HoleLoop>) -> HoleHost)?
			    }
			}

			extension HoleHost {
			    static func __safeDI_init(holeSession: HoleSession, hole: Hole, holeLoopBuilder: Instantiator<HoleLoop>, safeDIBuilder: ((HoleSession, Hole, Instantiator<HoleLoop>) -> HoleHost)?) -> HoleHost {
			        if let safeDIBuilder { safeDIBuilder(holeSession, hole, holeLoopBuilder) } else { HoleHost(holeSession: holeSession, hole: hole, holeLoopBuilder: holeLoopBuilder) }
			    }
			}
			#endif

			"""
		}
	}
}
