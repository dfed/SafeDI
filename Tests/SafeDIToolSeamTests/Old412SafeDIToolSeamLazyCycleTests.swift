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

/// A lazy cycle that re-enters a seam calls the seam's generated initializer again, passing the nearest declaration of
/// each label the seam receives, as the Manual's `@Received` rule says. Inline, the builder function the cycle closes on
/// takes the labels a scope between it and the cycle-closing scope declares again as parameters, so both builds agree. A
/// call in that function's body of a tier that omits such a parameter drops the value each call of the function passes.
struct Old412SafeDIToolSeamLazyCycleTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: A lazy cycle that re-enters the seam

	// MARK: A lazy cycle inside the seam's tree

	// MARK: A lazy cycle inside a seam with a hole

	// MARK: A label the calls of a lazy cycle's function hold in both lazy wrappers

	// MARK: An onlyIfAvailable alias of a label the function a lazy cycle closes on takes

	// MARK: A lazy cycle around a call of a tier that omits a parameter

	// MARK: A lazy cycle around a call of a public mock, for a label the mock binds nothing for

	// MARK: A function the cycle closes on that calls a seam whose tree receives the seam's builder

	// MARK: A @Sendable call that passes a lazy label, around or inside a fill

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_compilesCallingMocksFillInsideLoop_whenSendableBuilderBuildsPublicMockWhoseFillReceivesLazyLabel() async throws {
		// `Root`'s mock holds the loop of `Hub`, `Reader` and `Opener`, whose `Opener` holds `leaf` lazily; `Reader`, built through a
		// `SendableInstantiator`, builds `Screen`, a public mock of `Feed`, through a `SendableInstantiator`, and `App` fills its hole
		// with `Fill`, which receives `leaf` only if available: the mock's fill captures no `LazilyInstantiated`.
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feed", swiftFileContentByFilePath: ["Feed.swift": """
			import SafeDI

			public protocol HoleProtocol {}

			public struct AnyHole: HoleProtocol {
			    public init(_ value: any HoleProtocol) { self.value = value }
			    public let value: any HoleProtocol
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(holeBuilder: ErasedInstantiator<(), AnyHole>) { self.holeBuilder = holeBuilder }
			    @Instantiated(fulfilledByType: "Fill", erasedToConcreteExistential: true) public let holeBuilder: ErasedInstantiator<(), AnyHole>
			}
			"""]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["App.swift": """
			import Feed
			import SafeDI

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(hub: Hub, hubBuilder: Instantiator<Hub>) { self.hub = hub; self.hubBuilder = hubBuilder }
			    @Instantiated public let hub: Hub
			    @Instantiated public let hubBuilder: Instantiator<Hub>
			}

			@Instantiable
			public final class Hub: Instantiable {
			    public init(readerBuilder: SendableInstantiator<Reader>, providerBuilder: Instantiator<Provider>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder }
			    @Instantiated public let readerBuilder: SendableInstantiator<Reader>
			    @Instantiated public let providerBuilder: Instantiator<Provider>
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(openerBuilder: Instantiator<Opener>, screenBuilder: SendableInstantiator<Screen>) { self.openerBuilder = openerBuilder; self.screenBuilder = screenBuilder }
			    @Instantiated public let openerBuilder: Instantiator<Opener>
			    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
			}

			@Instantiable
			public final class Opener: Instantiable {
			    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
			    @Instantiated public let hub: Hub
			    @Instantiated public let leaf: LazilyInstantiated<Leaf>
			}

			@Instantiable
			public final class Inner: Instantiable {
			    public init(leaf: Leaf?) { self.leaf = leaf }
			    @Received(onlyIfAvailable: true) public let leaf: Leaf?
			}

			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable
			public final class Provider: Instantiable {
			    public init(readerBuilder: SendableInstantiator<Reader>, leaf: Leaf) { self.readerBuilder = readerBuilder; self.leaf = leaf }
			    @Instantiated public let readerBuilder: SendableInstantiator<Reader>
			    @Instantiated public let leaf: Leaf
			}

			@Instantiable
			public final class Fill: Instantiable, HoleProtocol {
			    public init(leaf: Leaf?) { self.leaf = leaf }
			    @Received(onlyIfAvailable: true) public let leaf: Leaf?
			}
			"""], dependencies: ["Feed"]),
		]
		// One integration: the two differ in how a module's facts arrive, which this layout does not depend on.
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let appOutput = try #require(output.modules["App"])
		#expect(appOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            hub: Hub.SafeDIMockConfiguration = .init(),
		            hubBuilder: Hub.SafeDIMockConfiguration = .init(),
		            leaf: Leaf? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hub: hub,
		                hubBuilder: hubBuilder
		            )
		            self.leaf = leaf
		        }

		        var hub: Hub.SafeDIMockConfiguration { __safeDI_storage.hub }
		        var hubBuilder: Hub.SafeDIMockConfiguration { __safeDI_storage.hubBuilder }
		        let leaf: Leaf?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                hub: Hub.SafeDIMockConfiguration,
		                hubBuilder: Hub.SafeDIMockConfiguration
		            ) {
		                self.hub = hub
		                self.hubBuilder = hubBuilder
		            }

		            let hub: Hub.SafeDIMockConfiguration
		            let hubBuilder: Hub.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        fill_AnyHoleSendableBuilder: (@Sendable () -> AnyHole)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let leaf: Leaf? = safeDIOverrides.leaf
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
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
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_hub(__safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>) -> Hub {
		            let readerBuilder = SendableInstantiator<Reader> { __safeDI_readerBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.readerBuilder)) }
		            let providerBuilder = Instantiator<Provider> { __safeDI_providerBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.providerBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(readerBuilder, providerBuilder) } else { Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_readerBuilder(__safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let openerBuilder = Instantiator<Opener> { __safeDI_openerBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.openerBuilder)) }
		            let __safeDI_screenBuilder__safeDIBuilder = __safeDI_entered.configuration.screenBuilder
		            @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		                func __safeDI_fill_AnyHoleBuilder_Screen_holeBuilder() -> ErasedInstantiator<(), AnyHole>.Builder {
		                    func __safeDI_holeBuilder() -> Fill {
		                        Fill(leaf: leaf)
		                    }
		                    return { _ in AnyHole(__safeDI_holeBuilder()) }
		                }
		                func __safeDI_fill_AnyHoleBuilder_Screen() -> Screen.SafeDIMockScope_Fill_AnyHole.__safeDI_Builder<AnyHole> {
		                    .init(holeBuilder: { _ in __safeDI_fill_AnyHoleBuilder_Screen_holeBuilder() })
		                }
		                _ = Screen.__safeDI_Screen_mock_797A35747F8878B3.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return if let safeDIBuilder = __safeDI_screenBuilder__safeDIBuilder { safeDIBuilder({ if let fill_AnyHoleSendableBuilder { fill_AnyHoleSendableBuilder() } else { __safeDI_fill_AnyHoleBuilder_Screen_holeBuilder()(()) } }) } else { Screen.__safeDI_mock(fill_AnyHoleBuilder: fill_AnyHoleSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_fill_AnyHoleBuilder_Screen()) }
		            }
		            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(openerBuilder, screenBuilder) } else { Reader(openerBuilder: openerBuilder, screenBuilder: screenBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_openerBuilder(__safeDI_entered: __safeDI_Entered<Opener.SafeDIMockConfiguration>) -> Opener {
		            let leaf = LazilyInstantiated<Leaf> {
		                __safeDI_leaf(safeDIOverrides: __safeDI_entered.configuration.leaf)
		            }
		            let hub: Hub = __safeDI_hub(__safeDI_entered: __safeDI_entered.entering(0, Hub.SafeDIMockConfiguration(), nearestOfType: true))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hub, leaf) } else { Opener(hub: hub, leaf: leaf) }
		        }
		        @Sendable nonisolated func __safeDI_providerBuilder(__safeDI_entered: __safeDI_Entered<Provider.SafeDIMockConfiguration>) -> Provider {
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            let readerBuilder = SendableInstantiator<Reader> { __safeDI_readerBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.readerBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(readerBuilder, leaf) } else { Provider(readerBuilder: readerBuilder, leaf: leaf) }
		        }
		        @Sendable nonisolated func __safeDI_leaf(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        let hub: Hub = __safeDI_hub(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.hub, nearestOfType: true))
		        let hubBuilder = Instantiator<Hub> { __safeDI_hub(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.hubBuilder)) }
		        return Root(hub: hub, hubBuilder: hubBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Opener {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            leaf: (@Sendable () -> Leaf)? = nil,
		            _ safeDIBuilder: (@Sendable (Hub, LazilyInstantiated<Leaf>) -> Opener)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var leaf: (@Sendable () -> Leaf)? { __safeDI_storage.leaf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Hub, LazilyInstantiated<Leaf>) -> Opener)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                leaf: (@Sendable () -> Leaf)?,
		                safeDIBuilder: (@Sendable (Hub, LazilyInstantiated<Leaf>) -> Opener)?
		            ) {
		                self.leaf = leaf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let leaf: (@Sendable () -> Leaf)?
		            let safeDIBuilder: (@Sendable (Hub, LazilyInstantiated<Leaf>) -> Opener)?
		        }
		    }
		}

		extension Reader {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            openerBuilder: Opener.SafeDIMockConfiguration = .init(),
		            screenBuilder: (@Sendable (@escaping () -> AnyHole) -> Screen)? = nil,
		            _ safeDIBuilder: (@Sendable (Instantiator<Opener>, SendableInstantiator<Screen>) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                openerBuilder: openerBuilder,
		                screenBuilder: screenBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var openerBuilder: Opener.SafeDIMockConfiguration { __safeDI_storage.openerBuilder }
		        var screenBuilder: (@Sendable (@escaping () -> AnyHole) -> Screen)? { __safeDI_storage.screenBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Instantiator<Opener>, SendableInstantiator<Screen>) -> Reader)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                openerBuilder: Opener.SafeDIMockConfiguration,
		                screenBuilder: (@Sendable (@escaping () -> AnyHole) -> Screen)?,
		                safeDIBuilder: (@Sendable (Instantiator<Opener>, SendableInstantiator<Screen>) -> Reader)?
		            ) {
		                self.openerBuilder = openerBuilder
		                self.screenBuilder = screenBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let openerBuilder: Opener.SafeDIMockConfiguration
		            let screenBuilder: (@Sendable (@escaping () -> AnyHole) -> Screen)?
		            let safeDIBuilder: (@Sendable (Instantiator<Opener>, SendableInstantiator<Screen>) -> Reader)?
		        }
		    }
		}

		extension Provider {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            leaf: (@Sendable () -> Leaf)? = nil,
		            readerBuilder: Reader.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<Reader>, Leaf) -> Provider)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                readerBuilder: readerBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var leaf: (@Sendable () -> Leaf)? { __safeDI_storage.leaf }
		        var readerBuilder: Reader.SafeDIMockConfiguration { __safeDI_storage.readerBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<Reader>, Leaf) -> Provider)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                leaf: (@Sendable () -> Leaf)?,
		                readerBuilder: Reader.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (SendableInstantiator<Reader>, Leaf) -> Provider)?
		            ) {
		                self.leaf = leaf
		                self.readerBuilder = readerBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let leaf: (@Sendable () -> Leaf)?
		            let readerBuilder: Reader.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (SendableInstantiator<Reader>, Leaf) -> Provider)?
		        }
		    }
		}

		extension Hub {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            readerBuilder: Reader.SafeDIMockConfiguration = .init(),
		            providerBuilder: Provider.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<Reader>, Instantiator<Provider>) -> Hub)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                readerBuilder: readerBuilder,
		                providerBuilder: providerBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var readerBuilder: Reader.SafeDIMockConfiguration { __safeDI_storage.readerBuilder }
		        var providerBuilder: Provider.SafeDIMockConfiguration { __safeDI_storage.providerBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<Reader>, Instantiator<Provider>) -> Hub)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                readerBuilder: Reader.SafeDIMockConfiguration,
		                providerBuilder: Provider.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (SendableInstantiator<Reader>, Instantiator<Provider>) -> Hub)?
		            ) {
		                self.readerBuilder = readerBuilder
		                self.providerBuilder = providerBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let readerBuilder: Reader.SafeDIMockConfiguration
		            let providerBuilder: Provider.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (SendableInstantiator<Reader>, Instantiator<Provider>) -> Hub)?
		        }
		    }
		}
		#endif

		"""], "Unexpected output \(appOutput.generatedFiles["App.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Feature`'s public seam `Service`, whose `Badge` receives `theme: [3 of Int]` only if available on a `package`
	/// initializer, the only declaration that mentions `[3 of Int]`, a spelling SafeDI cannot read, and `App`, in package
	/// `appPackage`, with `appFiles`. A module in another package can name the type, while SafeDI proves it only `package`.
	private static func tierOmissionModules(appPackage: String, appFiles: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"@Instantiable\npublic struct Badge: Instantiable {\n    package init(theme: [3 of Int]?) {\n        self.theme = theme\n    }\n\n    @Received(onlyIfAvailable: true) let theme: [3 of Int]?\n}",
				seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let badge: Badge"]),
			]),
			ModuleFixture(name: "App", packageName: appPackage, swiftFileContent: appFiles.map { "import Feature\nimport SafeDI\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// `Feature`, in package `Shop`, whose public seam `Service` instantiates `Badge`, which receives
	/// `theme: (any Hub.Space.Theme)?` only if available on its `package` initializer, and `App`, in package `appPackage`,
	/// with `appFiles`. `Hub.Space.Theme` is a `public` protocol in an extension of `Hub.Space`, which `Feature` declares
	/// `@Instantiable` in an extension of another module's `Hub` (`hubTheme(named:declarations:)`): SafeDI proves
	/// `Hub.Space`, and so the protocol, narrower than `public`, while a module in another package can conform to it.
	private static func hubSpaceThemeModules(appPackage: String, appFiles: [String]) -> [ModuleFixture] {
		[
			hubsModule,
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"import Hubs\n\n@Instantiable\npublic struct Badge: Instantiable {\n    package init(theme: (any Hub.Space.Theme)?) {\n        self.theme = theme\n    }\n\n    @Received(onlyIfAvailable: true) let theme: (any Hub.Space.Theme)?\n}",
				seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let badge: Badge"]),
				hubTheme(named: "Space"),
				"import Hubs\n\nextension Hub.Space {\n    public protocol Theme {}\n}",
			], dependencies: ["Hubs"]),
			ModuleFixture(name: "App", packageName: appPackage, swiftFileContent: appFiles.map { "import Feature\nimport Hubs\nimport SafeDI\n\n" + $0 }, dependencies: ["Feature", "Hubs"]),
		]
	}

	/// `App`'s files for `hubSpaceThemeModules` in which `A`, `Mid` and `AppTheme` form a lazy cycle through the tree of
	/// `Mid`'s `theme`.
	private static let cycleBetweenAppFiles = [
		seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
		seamFixtureType(named: "A", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"]),
		seamFixtureType(named: "Mid", declarations: ["@Instantiated let theme: any Hub.Space.Theme"]),
		appTheme(declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
	]

	/// `AppTheme`, with `declarations`, which fulfills `Hub.Space.Theme`.
	private static func appTheme(declarations: [String]) -> String {
		seamFixtureType(named: "AppTheme", declarations: declarations, conformances: ", Hub.Space.Theme")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Hub.Space.Theme.self])\n")
	}

	/// The error a call of `Service`'s `public` tier in a tree of `hubSpaceThemeModules` reports for the `theme` `provider`
	/// forwards, its first declaration.
	private static func hubSpaceThemeTierOmissionError(provider: String, _ fixtures: [String: FixturePaths]) -> String {
		"""
		\(fixtures["App"]!["\(provider).swift"]):12:5: error: `\(provider)` provides `theme: any Hub.Space.Theme`, but the `public` initializer SafeDI generated for `Service` in module `Feature`, the narrowest one module `App` can call, does not take it: `Service` takes `theme` only on its `internal` initializer, so this call would pass `nil` to `Badge`, which the tree would hand `theme` were it built inline. `Hub.Space.Theme` is nested in `Hub.Space`, which is `internal` as far as SafeDI can tell: it is declared inside an extension of `Hub` that spells no access level, which SafeDI counts as `internal`, since it reads `Hub`’s access only from a declaration of `Hub` in the same module that is outside every extension, or inside an extension of a type it reads the same way. If `Hub` can be `public`, spell the extension’s access level (`public extension Hub { … }`, dropping the modifier on `Space` that Swift then reports as redundant; the compiler rejects a level wider than `Hub`’s), or declare `Space` in `Hub`’s body or at top level; mention `Hub.Space` in a `public` initializer, `instantiate(…)` or mock method SafeDI records; or stop providing `theme` on this path.
		\(fixtures["Feature"]!["Badge.swift"]):9:5: note: `Badge` receives `theme: (any Hub.Space.Theme)?` here.
		"""
	}

	/// The error a call of `Service`'s `public` tier in a tree of `tierOmissionModules` reports for the `theme` `provider`
	/// forwards, its first declaration.
	private static func tierOmissionError(provider: String, line: Int = 11, _ fixtures: [String: FixturePaths]) -> String {
		"""
		\(fixtures["App"]!["\(provider).swift"]):\(line):5: error: `\(provider)` provides `theme: [3 of Int]`, but the `public` initializer SafeDI generated for `Service` in module `Feature`, the narrowest one module `App` can call, does not take it: `Service` takes `theme` only on its `package` initializer, so this call would pass `nil` to `Badge`, which the tree would hand `theme` were it built inline. `[3 of Int]` is `package` as far as SafeDI can tell: SafeDI cannot read its spelling, and every initializer, `instantiate(…)` and mock method that mentions it in module `Feature` or on a type that receives it is `package` (`Badge.init(theme:)`); a mention on any other declaration matches it by name alone, so it does not count. Widen `Badge.init(theme:)` to `public`; mention `[3 of Int]` in a `public` initializer, `instantiate(…)` or mock method SafeDI records; or stop providing `theme` on this path.
		\(fixtures["Feature"]!["Badge.swift"]):7:5: note: `Badge` receives `theme: [3 of Int]?` here.
		"""
	}

	/// `Core`'s `Service`, a seam whose hole `routerBuilder` is an `ErasedInstantiator` of `AnyRouting` that `Router` fills.
	private static let routingServiceCore = """
	public protocol Routing {}

	public struct AnyRouting {
	    public init(_ routing: any Routing) {
	        self.routing = routing
	    }

	    public let routing: any Routing
	}

	@Instantiable(generateDependencyTree: true)
	public final class Service: Instantiable {
	    public init(routerBuilder: ErasedInstantiator<(), AnyRouting>) {
	        self.routerBuilder = routerBuilder
	    }

	    @Instantiated(fulfilledByType: "Router", erasedToConcreteExistential: true) let routerBuilder: ErasedInstantiator<(), AnyRouting>
	}
	"""

	/// The path the differential value comparator builds from `output`, the run of `modules`: each module's files as the
	/// harness wrote them, and the files the tool generated for it.
	private static func differentialValuePath(of output: MultiModuleTestOutput, modules: [ModuleFixture]) throws -> DifferentialValuePath {
		try DifferentialValuePath(modules: modules.map { module in
			let sourceDirectory = output.fixtureRoot.appendingPathComponent(module.packageName).appendingPathComponent("Sources").appendingPathComponent(module.name)
			var fixtureFiles = [String: String]()
			for fileName in try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path) where fileName.hasSuffix(".swift") {
				fixtureFiles[fileName] = try String(contentsOf: sourceDirectory.appendingPathComponent(fileName), encoding: .utf8)
			}
			return DifferentialValueModule(
				name: module.name,
				packageName: module.packageName,
				dependencyModuleNames: module.dependencies,
				fixtureFiles: fixtureFiles,
				generatedFiles: output.modules[module.name]?.generatedFiles ?? [:],
			)
		})
	}

	private static let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"])
	private static let t1 = seamFixtureType(named: "T1", isFinalClass: true, declarations: [])
	private static let t3 = seamFixtureType(named: "T3", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let t0Builder: Instantiator<T0>", "@Received let t1Builder: Instantiator<T1>"])
	private static let lazyCycleFixture = [
		root,
		seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"]),
		t1,
		t3,
	]
	private static let hiddenCycleFixture = [
		root,
		seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<Other>", "@Instantiated let t3Builder: Instantiator<T3>"]),
		t1,
		t3,
		seamFixtureType(named: "Other", isFinalClass: true, declarations: []),
	]
	/// `Root` builds `T3`, which builds the seam `T2` and itself again, erased; `T2`'s tree builds `T5`, which receives
	/// `t2Builder`.
	private static let seamReceivingOwnBuilderFixture = [
		seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t3Builder: Instantiator<T3>"]),
		seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t2Builder: Instantiator<T2>", #"@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>"#]),
		seamFixtureType(named: "T2", isSeam: true, isFinalClass: true, declarations: [#"@Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<T2, AnyT5>"#]),
		seamFixtureType(named: "T5", isFinalClass: true, declarations: ["@Forwarded let t2: T2", "@Received let t2Builder: Instantiator<T2>"]),
		"public final class AnyT3 {\n    public init(_ value: T3) { self.value = value }\n    public let value: T3\n}",
		"public final class AnyT5 {\n    public init(_ value: T5) { self.value = value }\n    public let value: T5\n}",
	]

	/// `Root`, which declares `tag` as an `outerWrapper` and builds the seam `Seam`; `Seam` builds `A`, which receives `tag`
	/// and builds `B` through an instantiator, `Sendable` where `isSendable`; `B` declares `tag` again as an `innerWrapper` and
	/// builds `C`, which builds `A` again. `Tag` is stamped, so the values show when each `Tag` is created.
	private static func lazyCycleCallsHoldingBothWrappersFixture(outerWrapper: String, innerWrapper: String, isSendable: Bool) -> [String] {
		let sendable = isSendable ? ", Sendable" : ""
		let instantiator = isSendable ? "SendableInstantiator" : "Instantiator"
		return [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let tag: \(outerWrapper)<Tag>", "@Instantiated let seam: Seam"]),
			seamFixtureType(named: "Seam", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let a: A"], conformances: sendable),
			seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received let tag: Tag", "@Instantiated let bBuilder: \(instantiator)<B>"], conformances: sendable),
			seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let tag: \(innerWrapper)<Tag>", "@Instantiated let c: C"]),
			seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Instantiated let a: A"]),
			"""
			@Instantiable
			public final class Tag: Instantiable, Sendable {
			    public init() {}

			    \(DifferentialValueCreationStamp.property(counterNamed: "Stamp"))
			}

			""" + DifferentialValueCreationStamp.counterDeclaration(named: "Stamp"),
		]
	}

	/// `files` named as `executeSafeDIToolTest` names them, after the type each declares.
	private static func fixtureFiles(_ files: [String]) -> [String: String] {
		var fixtureFiles = [String: String]()
		for file in files {
			let name = file.split(separator: "\n").compactMap { line -> String? in
				guard let classRange = line.range(of: "final class ") else { return nil }
				return String(line[classRange.upperBound...].prefix { $0 != ":" })
			}.first ?? "File"
			fixtureFiles["\(name).swift"] = file
		}
		return fixtureFiles
	}

	/// `Core`, in package `pkg`, with `core` as its file `Service.swift`, and `App`, in package `appPackage`, with `appFiles`.
	private static func publicMockLazyCycleModules(core: String, appPackage: String = "app", appFiles: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: ["Service.swift": core]),
			ModuleFixture(name: "App", packageName: appPackage, swiftFileContent: appFiles.map { "import Core\nimport SafeDI\n\n" + $0 }, dependencies: ["Core"]),
		]
	}

	/// `Core`'s file for a lazy cycle around a call of `Service`'s `public` mock: `Service`'s initializer is `package`, so a module
	/// of another package calls the mock rather than building `Service`'s tree, in which `TokenCache` receives `filter: Filter?`
	/// only if available on a `public` initializer, so the `public` mock takes `filter`. `Filter` is declared `public` in
	/// every clause of a platform-conditioned block, which SafeDI reads as it reads a declaration outside every block.
	private static let coreWhosePublicMockTakesFilter = """
	import SafeDI

	#if canImport(Foundation)
	public struct Filter {
	    public init() {}
	}
	#endif

	@Instantiable
	public struct TokenCache: Instantiable {
	    public init(filter: Filter?) {
	        self.filter = filter
	    }

	    @Received(onlyIfAvailable: true) let filter: Filter?
	}

	@Instantiable(generateMock: .public)
	public struct Service: Instantiable {
	    package init(tokenCache: TokenCache) {
	        self.tokenCache = tokenCache
	    }

	    @Instantiated let tokenCache: TokenCache
	}
	"""

	/// `coreWhosePublicMockTakesFilter` with `TokenCache` receiving `filterBuilder: Instantiator<Filter>?` instead, where `Filter`
	/// conforms to `Instantiable` by hand, so SafeDI builds no `Filter`.
	private static let coreWhosePublicMockTakesFilterBuilder = """
	import SafeDI

	#if canImport(Foundation)
	public struct Filter: Instantiable {
	    public init() {}
	}
	#endif

	@Instantiable
	public struct TokenCache: Instantiable {
	    public init(filterBuilder: Instantiator<Filter>?) {
	        self.filterBuilder = filterBuilder
	    }

	    @Received(onlyIfAvailable: true) let filterBuilder: Instantiator<Filter>?
	}

	@Instantiable(generateMock: .public)
	public struct Service: Instantiable {
	    package init(tokenCache: TokenCache) {
	        self.tokenCache = tokenCache
	    }

	    @Instantiated let tokenCache: TokenCache
	}
	"""

	/// `hubsModule`; `Core`, in package `pkg`, with `coreWhosePublicMockOmitsFilter` as its file `Service.swift`, and
	/// `Hub.Space` and `Hub.Space.FilterProtocol`, a `public` protocol in an extension of `Hub.Space`, which `Core` declares
	/// `@Instantiable` in an extension of another module's `Hub` (`hubTheme(named:declarations:)`): SafeDI proves
	/// `Hub.Space`, and so the protocol, narrower than `public`, while a module in another package can conform to it; and
	/// `App`, in package `appPackage`, with `appFiles`.
	private static func hubSpaceFilterModules(appPackage: String = "app", appFiles: [String]) -> [ModuleFixture] {
		[
			hubsModule,
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: [
				"Service.swift": coreWhosePublicMockOmitsFilter,
				"Space.swift": hubTheme(named: "Space"),
				"FilterProtocol.swift": "import Hubs\n\nextension Hub.Space {\n    public protocol FilterProtocol {}\n}",
			], dependencies: ["Hubs"]),
			ModuleFixture(name: "App", packageName: appPackage, swiftFileContent: appFiles.map { "import Core\nimport Hubs\nimport SafeDI\n\n" + $0 }, dependencies: ["Core", "Hubs"]),
		]
	}

	/// `Core`'s `Service.swift` for `hubSpaceFilterModules`: `coreWhosePublicMockTakesFilter` with `TokenCache` receiving
	/// `filter: (any Hub.Space.FilterProtocol)?` on a `package` initializer, so the `public` mock omits `filter`.
	private static let coreWhosePublicMockOmitsFilter = """
	import Hubs
	import SafeDI

	@Instantiable
	package struct TokenCache: Instantiable {
	    package init(filter: (any Hub.Space.FilterProtocol)?) {
	        self.filter = filter
	    }

	    @Received(onlyIfAvailable: true) let filter: (any Hub.Space.FilterProtocol)?
	}

	@Instantiable(generateMock: .public)
	public struct Service: Instantiable {
	    package init(tokenCache: TokenCache) {
	        self.tokenCache = tokenCache
	    }

	    @Instantiated let tokenCache: TokenCache
	}
	"""

	/// `Screen`, whose mock `generateMock` generates, with `declarations` and then `aBuilder: Instantiator<A>`.
	private static func screen(generateMock: String, declarations: [String] = []) -> String {
		seamFixtureType(named: "Screen", declarations: declarations + ["@Instantiated let aBuilder: Instantiator<A>"])
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: \(generateMock))\n")
	}

	private static let aCallingPublicMock = seamFixtureType(named: "A", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"])
	private static let midForwardingFilter = seamFixtureType(named: "Mid", declarations: ["@Forwarded let filter: Filter", "@Instantiated let aBuilder: Instantiator<A>"])
	private static let midInstantiatingFilter = seamFixtureType(named: "Mid", declarations: ["@Instantiated let filter: any Hub.Space.FilterProtocol"])
	private static let appFilter = seamFixtureType(named: "AppFilter", declarations: ["@Instantiated let aBuilder: Instantiator<A>"], conformances: ", Hub.Space.FilterProtocol")
		.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Hub.Space.FilterProtocol.self])\n")
}
