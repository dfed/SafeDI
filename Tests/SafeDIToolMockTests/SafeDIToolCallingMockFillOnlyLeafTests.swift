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

/// A calling mock's fill of a hole of another module's public mock builds a leaf that the root builds too only in a body
/// the fill's tree alone writes, where no override reaches it: the leaf's function is handed a configuration made afresh,
/// which holds the defaults production's call takes (`NodeRecords.configurationMadeAfresh(_:handedAsPlacesEntered:)`).
///
/// `Feature` declares `Panel`, a public mock whose `apiBuilder` is an erased instantiator of `any Api` filled by `LiveApi`,
/// which `App` declares, and `Gauge`, a second public mock with the same hole, which `LiveApi` builds again through a
/// builder, so the mock's worlds close a cycle through the hole.
struct SafeDIToolCallingMockFillOnlyLeafTests: ~Copyable {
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

	/// `LiveApi` holds `part: Instantiator<Part>`, whose configuration is an optional closure, `nil` where unset. The fill's
	/// body hands the leaf's function `nil`, where the layout before spelled `(() -> Part)?()`, which does not compile.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsLeafNilConfiguration_whenFillOnlyLeafTakesOptionalOverrideClosure() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(liveApi: Self.liveApiHoldingPartBuilder, appTypes: [Self.part]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)? = nil,
		            gauge: Gauge.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                gauge: gauge
		            )
		        }

		        var panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)? { __safeDI_storage.panel }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)?,
		                gauge: Gauge.SafeDIMockConfiguration
		            ) {
		                self.panel = panel
		                self.gauge = gauge
		            }

		            let panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)?
		            let gauge: Gauge.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        liveApi_ApiBuilder: ErasedInstantiator<Int, any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_panel() -> Panel {
		            func __safeDI_liveApi_ApiBuilder_Panel_apiBuilder() -> ErasedInstantiator<Int, any Api>.Builder {
		                func __safeDI_apiBuilder(id: Int) -> LiveApi {
		                    func __safeDI_part(safeDIOverrides: (() -> Part)?) -> Part {
		                        Part()
		                    }
		                    let part = Instantiator<Part> {
		                        __safeDI_part(safeDIOverrides: nil)
		                    }
		                    return LiveApi(id: id, part: part)
		                }
		                return { forwarded in __safeDI_apiBuilder(id: forwarded) }
		            }
		            func __safeDI_liveApi_ApiBuilder_Panel() -> Panel.SafeDIMockScope_LiveApi_Api.__safeDI_Builder<any Api> {
		                .init(apiBuilder: { _ in __safeDI_liveApi_ApiBuilder_Panel_apiBuilder() })
		            }
		            _ = Panel.__safeDI_Panel_mock_AE12EB7DBD30D7D2.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder(liveApi_ApiBuilder ?? __safeDI_liveApi_ApiBuilder_Panel_apiBuilder()) } else { Panel.__safeDI_mock(liveApi_ApiBuilder: liveApi_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_liveApi_ApiBuilder_Panel()) }
		        }
		        let panel: Panel = __safeDI_panel()
		        func __safeDI_apiBuilder(id: Int, safeDIOverrides: LiveApi.SafeDIMockConfiguration) -> any Api {
		            if let liveApi_ApiBuilder, safeDIOverrides.safeDIBuilder == nil { return liveApi_ApiBuilder(id) }
		            let part = Instantiator<Part> {
		                __safeDI_part(safeDIOverrides: safeDIOverrides.part)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, part) } else { LiveApi(id: id, part: part) }
		        }
		        func __safeDI_part(safeDIOverrides: (() -> Part)?) -> Part {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Part() }
		        }
		        func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            let apiBuilder = ErasedInstantiator<Int, any Api> {
		                __safeDI_apiBuilder(id: $0, safeDIOverrides: safeDIOverrides.apiBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(apiBuilder) } else { Gauge(apiBuilder: apiBuilder) }
		        }
		        let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		        return Root(panel: panel, gauge: gauge)
		    }
		}
		#endif

		#if DEBUG
		extension LiveApi {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            part: (() -> Part)? = nil,
		            _ safeDIBuilder: ((Int, Instantiator<Part>) -> LiveApi)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: (() -> Part)? { __safeDI_storage.part }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int, Instantiator<Part>) -> LiveApi)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: (() -> Part)?,
		                safeDIBuilder: ((Int, Instantiator<Part>) -> LiveApi)?
		            ) {
		                self.part = part
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: (() -> Part)?
		            let safeDIBuilder: ((Int, Instantiator<Part>) -> LiveApi)?
		        }
		    }
		}

		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            apiBuilder: LiveApi.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                apiBuilder: apiBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var apiBuilder: LiveApi.SafeDIMockConfiguration { __safeDI_storage.apiBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                apiBuilder: LiveApi.SafeDIMockConfiguration,
		                safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)?
		            ) {
		                self.apiBuilder = apiBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let apiBuilder: LiveApi.SafeDIMockConfiguration
		            let safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)?
		        }
		    }
		}
		#endif

		"""])
	}

	/// `LiveApi`'s `dep: Dep` takes a parameter with a default value, so its function on the mock's cycle takes the places
	/// entered of its configuration. The fill's body hands the leaf places entered made afresh around an empty configuration,
	/// where the layout before spelled the places entered with no configuration, which does not compile.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsLeafPlacesEnteredMadeAfresh_whenFillOnlyLeafTakesPlacesEntered() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(liveApi: Self.liveApiHoldingDependencyWithDefault, appTypes: [Self.dependencyWithDefault]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)? = nil,
		            gauge: Gauge.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                gauge: gauge
		            )
		        }

		        var panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)? { __safeDI_storage.panel }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)?,
		                gauge: Gauge.SafeDIMockConfiguration
		            ) {
		                self.panel = panel
		                self.gauge = gauge
		            }

		            let panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)?
		            let gauge: Gauge.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        liveApi_ApiBuilder: ErasedInstantiator<Int, any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_panel() -> Panel {
		            func __safeDI_liveApi_ApiBuilder_Panel_apiBuilder() -> ErasedInstantiator<Int, any Api>.Builder {
		                func __safeDI_apiBuilder(id: Int, __safeDI_entered: __safeDI_Entered<LiveApi.SafeDIMockConfiguration>) -> LiveApi {
		                    func __safeDI_dep(__safeDI_entered: __safeDI_Entered<Dep.SafeDIMockConfiguration>) -> Dep {
		                        return Dep(tag: __safeDI_entered.configuration.tag)
		                    }
		                    let dep: Dep = __safeDI_dep(__safeDI_entered: __safeDI_Entered<Dep.SafeDIMockConfiguration>(configuration: Dep.SafeDIMockConfiguration()))
		                    let gaugeBuilder = Instantiator<Gauge> { __safeDI_gaugeBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Gauge.SafeDIMockConfiguration(), nearestOfType: true)) }
		                    return LiveApi(id: id, dep: dep, gaugeBuilder: gaugeBuilder)
		                }
		                func __safeDI_gaugeBuilder(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		                    let apiBuilder = ErasedInstantiator<Int, any Api> {
		                        __safeDI_apiBuilder(id: $0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? LiveApi.SafeDIMockConfiguration() : __safeDI_entered.configuration.apiBuilder))
		                    }
		                    return if __safeDI_entered.isLeftOut { Gauge(apiBuilder: apiBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(apiBuilder) } else { Gauge(apiBuilder: apiBuilder) }
		                }
		                return { forwarded in __safeDI_apiBuilder(id: forwarded, __safeDI_entered: __safeDI_entered.leavingOut.entering(0, LiveApi.SafeDIMockConfiguration())) }
		            }
		            func __safeDI_liveApi_ApiBuilder_Panel() -> Panel.SafeDIMockScope_LiveApi_Api.__safeDI_Builder<any Api> {
		                .init(apiBuilder: { _ in __safeDI_liveApi_ApiBuilder_Panel_apiBuilder() })
		            }
		            _ = Panel.__safeDI_Panel_mock_AE12EB7DBD30D7D2.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder(liveApi_ApiBuilder ?? __safeDI_liveApi_ApiBuilder_Panel_apiBuilder()) } else { Panel.__safeDI_mock(liveApi_ApiBuilder: liveApi_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_liveApi_ApiBuilder_Panel()) }
		        }
		        let panel: Panel = __safeDI_panel()
		        func __safeDI_apiBuilder(id: Int, __safeDI_entered: __safeDI_Entered<LiveApi.SafeDIMockConfiguration>) -> any Api {
		            if let liveApi_ApiBuilder, __safeDI_entered.configuration.safeDIBuilder == nil { return liveApi_ApiBuilder(id) }
		            let dep: Dep = __safeDI_dep(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Dep.SafeDIMockConfiguration() : __safeDI_entered.configuration.dep))
		            let gaugeBuilder = Instantiator<Gauge> { __safeDI_gaugeBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Gauge.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if __safeDI_entered.isLeftOut { LiveApi(id: id, dep: dep, gaugeBuilder: gaugeBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(id, dep, gaugeBuilder) } else { LiveApi(id: id, dep: dep, gaugeBuilder: gaugeBuilder) }
		        }
		        func __safeDI_gaugeBuilder(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            let apiBuilder = ErasedInstantiator<Int, any Api> { __safeDI_apiBuilder(id: $0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? LiveApi.SafeDIMockConfiguration() : __safeDI_entered.configuration.apiBuilder)) }
		            return if __safeDI_entered.isLeftOut { Gauge(apiBuilder: apiBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(apiBuilder) } else { Gauge(apiBuilder: apiBuilder) }
		        }
		        func __safeDI_dep(__safeDI_entered: __safeDI_Entered<Dep.SafeDIMockConfiguration>) -> Dep {
		            return if __safeDI_entered.isLeftOut { Dep() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.tag) } else { Dep(tag: __safeDI_entered.configuration.tag) }
		        }
		        func __safeDI_gauge(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            let apiBuilder = ErasedInstantiator<Int, any Api> { __safeDI_apiBuilder(id: $0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.apiBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(apiBuilder) } else { Gauge(apiBuilder: apiBuilder) }
		        }
		        let gauge: Gauge = __safeDI_gauge(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.gauge))
		        return Root(panel: panel, gauge: gauge)
		    }
		}
		#endif

		#if DEBUG
		extension Dep {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            tag: Int = 7,
		            _ safeDIBuilder: ((Int) -> Dep)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                tag: tag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var tag: Int { __safeDI_storage.tag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Dep)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                tag: Int,
		                safeDIBuilder: ((Int) -> Dep)?
		            ) {
		                self.tag = tag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let tag: Int
		            let safeDIBuilder: ((Int) -> Dep)?
		        }
		    }
		}

		extension LiveApi {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            dep: Dep.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Int, Dep, Instantiator<Gauge>) -> LiveApi)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                dep: dep,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var dep: Dep.SafeDIMockConfiguration { __safeDI_storage.dep }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int, Dep, Instantiator<Gauge>) -> LiveApi)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                dep: Dep.SafeDIMockConfiguration,
		                safeDIBuilder: ((Int, Dep, Instantiator<Gauge>) -> LiveApi)?
		            ) {
		                self.dep = dep
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let dep: Dep.SafeDIMockConfiguration
		            let safeDIBuilder: ((Int, Dep, Instantiator<Gauge>) -> LiveApi)?
		        }
		    }
		}

		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            apiBuilder: LiveApi.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                apiBuilder: apiBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var apiBuilder: LiveApi.SafeDIMockConfiguration { __safeDI_storage.apiBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                apiBuilder: LiveApi.SafeDIMockConfiguration,
		                safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)?
		            ) {
		                self.apiBuilder = apiBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let apiBuilder: LiveApi.SafeDIMockConfiguration
		            let safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)?
		        }
		    }
		}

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
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        self.isLeftOut = isLeftOut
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
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		    }
		}
		#endif

		"""])
	}

	/// `Root`'s `mock()` takes `liveApi_ApiBuilder` for the places of `Api` its tree builds inline, which `Gauge`'s instantiator
	/// calls in place of `LiveApi`. The function of that place tries the builder before it builds `LiveApi`'s `dep`, so that a
	/// passed builder builds no `Dep`, as 2.4.5 tries it where it makes the instantiator, where the layout before built `dep`
	/// and then returned the builder's value.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsNoChildOfInlinePlace_whenMockIsPassedBuilderForPlace() async throws {
		let modules = Self.modules(liveApi: Self.liveApiHoldingDependencyWithDefault, appTypes: [Self.countedDependency, Self.stubApi])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)? = nil,
		            gauge: Gauge.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                gauge: gauge
		            )
		        }

		        var panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)? { __safeDI_storage.panel }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)?,
		                gauge: Gauge.SafeDIMockConfiguration
		            ) {
		                self.panel = panel
		                self.gauge = gauge
		            }

		            let panel: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> Panel)?
		            let gauge: Gauge.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        liveApi_ApiBuilder: ErasedInstantiator<Int, any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_panel() -> Panel {
		            func __safeDI_liveApi_ApiBuilder_Panel_apiBuilder() -> ErasedInstantiator<Int, any Api>.Builder {
		                func __safeDI_apiBuilder(id: Int, __safeDI_entered: __safeDI_Entered<LiveApi.SafeDIMockConfiguration>) -> LiveApi {
		                    func __safeDI_dep(__safeDI_entered: __safeDI_Entered<Dep.SafeDIMockConfiguration>) -> Dep {
		                        return Dep(tag: __safeDI_entered.configuration.tag)
		                    }
		                    let dep: Dep = __safeDI_dep(__safeDI_entered: __safeDI_Entered<Dep.SafeDIMockConfiguration>(configuration: Dep.SafeDIMockConfiguration()))
		                    let gaugeBuilder = Instantiator<Gauge> { __safeDI_gaugeBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Gauge.SafeDIMockConfiguration(), nearestOfType: true)) }
		                    return LiveApi(id: id, dep: dep, gaugeBuilder: gaugeBuilder)
		                }
		                func __safeDI_gaugeBuilder(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		                    let apiBuilder = ErasedInstantiator<Int, any Api> {
		                        __safeDI_apiBuilder(id: $0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? LiveApi.SafeDIMockConfiguration() : __safeDI_entered.configuration.apiBuilder))
		                    }
		                    return if __safeDI_entered.isLeftOut { Gauge(apiBuilder: apiBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(apiBuilder) } else { Gauge(apiBuilder: apiBuilder) }
		                }
		                return { forwarded in __safeDI_apiBuilder(id: forwarded, __safeDI_entered: __safeDI_entered.leavingOut.entering(0, LiveApi.SafeDIMockConfiguration())) }
		            }
		            func __safeDI_liveApi_ApiBuilder_Panel() -> Panel.SafeDIMockScope_LiveApi_Api.__safeDI_Builder<any Api> {
		                .init(apiBuilder: { _ in __safeDI_liveApi_ApiBuilder_Panel_apiBuilder() })
		            }
		            _ = Panel.__safeDI_Panel_mock_AE12EB7DBD30D7D2.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder(liveApi_ApiBuilder ?? __safeDI_liveApi_ApiBuilder_Panel_apiBuilder()) } else { Panel.__safeDI_mock(liveApi_ApiBuilder: liveApi_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_liveApi_ApiBuilder_Panel()) }
		        }
		        let panel: Panel = __safeDI_panel()
		        func __safeDI_apiBuilder(id: Int, __safeDI_entered: __safeDI_Entered<LiveApi.SafeDIMockConfiguration>) -> any Api {
		            if let liveApi_ApiBuilder, __safeDI_entered.configuration.safeDIBuilder == nil { return liveApi_ApiBuilder(id) }
		            let dep: Dep = __safeDI_dep(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Dep.SafeDIMockConfiguration() : __safeDI_entered.configuration.dep))
		            let gaugeBuilder = Instantiator<Gauge> { __safeDI_gaugeBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Gauge.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if __safeDI_entered.isLeftOut { LiveApi(id: id, dep: dep, gaugeBuilder: gaugeBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(id, dep, gaugeBuilder) } else { LiveApi(id: id, dep: dep, gaugeBuilder: gaugeBuilder) }
		        }
		        func __safeDI_gaugeBuilder(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            let apiBuilder = ErasedInstantiator<Int, any Api> { __safeDI_apiBuilder(id: $0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? LiveApi.SafeDIMockConfiguration() : __safeDI_entered.configuration.apiBuilder)) }
		            return if __safeDI_entered.isLeftOut { Gauge(apiBuilder: apiBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(apiBuilder) } else { Gauge(apiBuilder: apiBuilder) }
		        }
		        func __safeDI_dep(__safeDI_entered: __safeDI_Entered<Dep.SafeDIMockConfiguration>) -> Dep {
		            return if __safeDI_entered.isLeftOut { Dep() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.tag) } else { Dep(tag: __safeDI_entered.configuration.tag) }
		        }
		        func __safeDI_gauge(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            let apiBuilder = ErasedInstantiator<Int, any Api> { __safeDI_apiBuilder(id: $0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.apiBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(apiBuilder) } else { Gauge(apiBuilder: apiBuilder) }
		        }
		        let gauge: Gauge = __safeDI_gauge(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.gauge))
		        return Root(panel: panel, gauge: gauge)
		    }
		}
		#endif

		#if DEBUG
		extension Dep {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            tag: Int = 7,
		            _ safeDIBuilder: ((Int) -> Dep)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                tag: tag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var tag: Int { __safeDI_storage.tag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Dep)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                tag: Int,
		                safeDIBuilder: ((Int) -> Dep)?
		            ) {
		                self.tag = tag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let tag: Int
		            let safeDIBuilder: ((Int) -> Dep)?
		        }
		    }
		}

		extension LiveApi {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            dep: Dep.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Int, Dep, Instantiator<Gauge>) -> LiveApi)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                dep: dep,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var dep: Dep.SafeDIMockConfiguration { __safeDI_storage.dep }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int, Dep, Instantiator<Gauge>) -> LiveApi)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                dep: Dep.SafeDIMockConfiguration,
		                safeDIBuilder: ((Int, Dep, Instantiator<Gauge>) -> LiveApi)?
		            ) {
		                self.dep = dep
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let dep: Dep.SafeDIMockConfiguration
		            let safeDIBuilder: ((Int, Dep, Instantiator<Gauge>) -> LiveApi)?
		        }
		    }
		}

		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            apiBuilder: LiveApi.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                apiBuilder: apiBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var apiBuilder: LiveApi.SafeDIMockConfiguration { __safeDI_storage.apiBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                apiBuilder: LiveApi.SafeDIMockConfiguration,
		                safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)?
		            ) {
		                self.apiBuilder = apiBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let apiBuilder: LiveApi.SafeDIMockConfiguration
		            let safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> Gauge)?
		        }
		    }
		}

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
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        self.isLeftOut = isLeftOut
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
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		    }
		}
		#endif

		"""])
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: [DifferentialValueProbe("{ let root = Root.mock(liveApi_ApiBuilder: { _ in StubApi() }); let made = Dep.made; _ = root.gauge.apiBuilder.instantiate(1); return Dep.made - made }()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe { let root = Root.mock(liveApi_ApiBuilder: { _ in StubApi() }); let made = Dep.made; _ = root.gauge.apiBuilder.instantiate(1); return Dep.made - made }()
		Int 0

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let liveApiHoldingPartBuilder = """
	@Instantiable(fulfillingAdditionalTypes: [Api.self]) public final class LiveApi: Instantiable, Api {
		public init(id: Int, part: Instantiator<Part>) { self.id = id; self.part = part }
		@Forwarded let id: Int
		@Instantiated let part: Instantiator<Part>
	}
	"""

	private static let part = """
	@Instantiable public final class Part: Instantiable { public init() {} }
	"""

	private static let liveApiHoldingDependencyWithDefault = """
	@Instantiable(fulfillingAdditionalTypes: [Api.self]) public final class LiveApi: Instantiable, Api {
		public init(id: Int, dep: Dep, gaugeBuilder: Instantiator<Gauge>) { self.id = id; self.dep = dep; self.gaugeBuilder = gaugeBuilder }
		@Forwarded let id: Int
		@Instantiated let dep: Dep
		@Instantiated let gaugeBuilder: Instantiator<Gauge>
	}
	"""

	private static let dependencyWithDefault = """
	@Instantiable public final class Dep: Instantiable {
		public init(tag: Int = 7) { self.tag = tag }
		let tag: Int
	}
	"""

	private static let countedDependency = """
	@Instantiable public final class Dep: Instantiable {
		public init(tag: Int = 7) { self.tag = tag; Self.made += 1 }
		let tag: Int
		nonisolated(unsafe) static var made = 0
	}
	"""

	private static let stubApi = """
	final class StubApi: Api {}
	"""

	private static func modules(liveApi: String, appTypes: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				"""
				@Instantiable(generateMock: .public) public final class Panel: Instantiable {
					init(apiBuilder: ErasedInstantiator<Int, any Api>) { self.apiBuilder = apiBuilder }
					@Instantiated(fulfilledByType: "LiveApi") public let apiBuilder: ErasedInstantiator<Int, any Api>
				}
				""",
				"""
				@Instantiable(generateMock: .public) public final class Gauge: Instantiable {
					public init(apiBuilder: ErasedInstantiator<Int, any Api>) { self.apiBuilder = apiBuilder }
					@Instantiated(fulfilledByType: "LiveApi") public let apiBuilder: ErasedInstantiator<Int, any Api>
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ([
				liveApi,
				"""
				@Instantiable(generateMock: true) public final class Root: Instantiable {
					public init(panel: Panel, gauge: Gauge) { self.panel = panel; self.gauge = gauge }
					@Instantiated let panel: Panel
					@Instantiated let gauge: Gauge
				}
				""",
			] + appTypes).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}
}
