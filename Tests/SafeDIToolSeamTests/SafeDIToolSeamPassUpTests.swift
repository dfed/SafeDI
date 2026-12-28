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

/// A seam that calls another seam whose holes it cannot fill takes builder structs for them: a whole builder handed on, a
/// fill that carries the called seam's struct, and a seam whose tree builds it again.
struct SafeDIToolSeamPassUpTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: A place passed up through a seam that binds the value its fill reads

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsPassedUpBuilderOnceForItsParent_whenTangleOfCyclesReachesCallOnMorePathsThanWorldCounts() async throws {
		try await expectOutput(
			of: Self.passedUpThroughTangleModules(),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Service
				#endif

				extension Root {
				    public convenience init() {
				        let service = Service()
				        func __safeDI_trackerBuilder() -> __safeDI_Feature_Hub.__safeDI_TrackerCarrier<__safeDI_Feature_Hub.__safeDI_TrackerBuilt> {
				            .init(tracker: { values_service in LiveTracker(service: values_service) }, thirdBuilder: { values_service, values_tracker in __safeDI_thirdBuilder(service: values_service) }, secondBuilder: { values_service, values_tracker, values_thirdBuilder in __safeDI_secondBuilder(service: values_service) })
				        }
				        func __safeDI_thirdBuilder(service: Service) -> __safeDI_Feature_Hub.__safeDI_TrackerCarrier_Third<__safeDI_Feature_Hub.__safeDI_TrackerBuilt> {
				            .init(tracker: { LiveTracker(service: service) }, firstBuilder: { values_tracker in __safeDI_firstBuilder(service: service) })
				        }
				        func __safeDI_firstBuilder(service: Service) -> __safeDI_Feature_Hub.__safeDI_TrackerCarrier_First<__safeDI_Feature_Hub.__safeDI_TrackerBuilt> {
				            .init(tracker: { LiveTracker(service: service) }, lastBuilder: { values_tracker in __safeDI_lastBuilder(service: service) }, secondBuilder: { values_tracker, values_lastBuilder in __safeDI_secondBuilder(service: service) })
				        }
				        func __safeDI_secondBuilder(service: Service) -> __safeDI_Feature_Hub.__safeDI_TrackerCarrier_Second<__safeDI_Feature_Hub.__safeDI_TrackerBuilt> {
				            .init(tracker: { LiveTracker(service: service) }, fourthBuilder: { values_tracker in __safeDI_fourthBuilder(service: service) })
				        }
				        func __safeDI_fourthBuilder(service: Service) -> __safeDI_Feature_Hub.__safeDI_TrackerCarrier_Fourth<__safeDI_Feature_Hub.__safeDI_TrackerBuilt> {
				            .init(tracker: { LiveTracker(service: service) }, thirdBuilder: { values_tracker in __safeDI_thirdBuilder(service: service) })
				        }
				        func __safeDI_lastBuilder(service: Service) -> __safeDI_Feature_Hub.__safeDI_TrackerCarrier_Last<__safeDI_Feature_Hub.__safeDI_TrackerBuilt> {
				            .init(tracker: { values_leafBuilder in LiveTracker(service: service) }, leafBuilder: __safeDI_leafBuilder())
				        }
				        func __safeDI_leafBuilder() -> __safeDI_Feature_Leaf.__safeDI_TrackerCarrier<__safeDI_Feature_Leaf.__safeDI_TrackerBuilt> {
				            .init(tracker: { values_service in LiveTracker(service: values_service) })
				        }
				        func __safeDI_hub() -> Hub {
				            _ = Hub.__safeDI_Hub_04A36F7C7BCB4DB8.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Hub(__safeDI_service: service, __safeDI_trackerBuilder: __safeDI_trackerBuilder())
				        }
				        let hub: Hub = __safeDI_hub()
				        self.init(service: service, hub: hub)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Hub {
				    public typealias __safeDI_TrackerBuilt = any Tracker

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_TrackerCarrier<__safeDI_Built> {
				        public let tracker: (Service) -> __safeDI_Built
				        public let thirdBuilder: (Service, any Tracker) -> __safeDI_TrackerCarrier_Third<__safeDI_Built>
				        public let secondBuilder: (Service, any Tracker, Instantiator<Third>) -> __safeDI_TrackerCarrier_Second<__safeDI_Built>

				        public init(tracker: @escaping (Service) -> __safeDI_Built, thirdBuilder: @escaping (Service, any Tracker) -> __safeDI_TrackerCarrier_Third<__safeDI_Built>, secondBuilder: @escaping (Service, any Tracker, Instantiator<Third>) -> __safeDI_TrackerCarrier_Second<__safeDI_Built>) {
				            self.tracker = tracker
				            self.thirdBuilder = thirdBuilder
				            self.secondBuilder = secondBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_TrackerCarrier_Third<__safeDI_Built> {
				        public let tracker: () -> __safeDI_Built
				        public let firstBuilder: (any Tracker) -> __safeDI_TrackerCarrier_First<__safeDI_Built>

				        public init(tracker: @escaping () -> __safeDI_Built, firstBuilder: @escaping (any Tracker) -> __safeDI_TrackerCarrier_First<__safeDI_Built>) {
				            self.tracker = tracker
				            self.firstBuilder = firstBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_TrackerCarrier_Second<__safeDI_Built> {
				        public let tracker: () -> __safeDI_Built
				        public let fourthBuilder: (any Tracker) -> __safeDI_TrackerCarrier_Fourth<__safeDI_Built>

				        public init(tracker: @escaping () -> __safeDI_Built, fourthBuilder: @escaping (any Tracker) -> __safeDI_TrackerCarrier_Fourth<__safeDI_Built>) {
				            self.tracker = tracker
				            self.fourthBuilder = fourthBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_TrackerCarrier_First<__safeDI_Built> {
				        public let tracker: () -> __safeDI_Built
				        public let lastBuilder: (any Tracker) -> __safeDI_TrackerCarrier_Last<__safeDI_Built>
				        public let secondBuilder: (any Tracker, Instantiator<Last>) -> __safeDI_TrackerCarrier_Second<__safeDI_Built>

				        public init(tracker: @escaping () -> __safeDI_Built, lastBuilder: @escaping (any Tracker) -> __safeDI_TrackerCarrier_Last<__safeDI_Built>, secondBuilder: @escaping (any Tracker, Instantiator<Last>) -> __safeDI_TrackerCarrier_Second<__safeDI_Built>) {
				            self.tracker = tracker
				            self.lastBuilder = lastBuilder
				            self.secondBuilder = secondBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_TrackerCarrier_Fourth<__safeDI_Built> {
				        public let tracker: () -> __safeDI_Built
				        public let thirdBuilder: (any Tracker) -> __safeDI_TrackerCarrier_Third<__safeDI_Built>

				        public init(tracker: @escaping () -> __safeDI_Built, thirdBuilder: @escaping (any Tracker) -> __safeDI_TrackerCarrier_Third<__safeDI_Built>) {
				            self.tracker = tracker
				            self.thirdBuilder = thirdBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_TrackerCarrier_Last<__safeDI_Built> {
				        public let tracker: (Instantiator<Leaf>) -> __safeDI_Built
				        public let leafBuilder: __safeDI_Feature_Leaf.__safeDI_TrackerCarrier<__safeDI_Built>

				        public init(tracker: @escaping (Instantiator<Leaf>) -> __safeDI_Built, leafBuilder: __safeDI_Feature_Leaf.__safeDI_TrackerCarrier<__safeDI_Built>) {
				            self.tracker = tracker
				            self.leafBuilder = leafBuilder
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_service service: Service, __safeDI_trackerBuilder: __safeDI_TrackerCarrier<__safeDI_TrackerBuilt>) {
				        let tracker: any Tracker = __safeDI_trackerBuilder.tracker(service)
				        @inline(never) func __safeDI_thirdBuilder(up: __safeDI_TrackerCarrier_Third<any Tracker>) -> Third {
				            let tracker: any Tracker = up.tracker()
				            let up_firstBuilder = up.firstBuilder(tracker)
				            let firstBuilder = Instantiator<First> {
				                __safeDI_firstBuilder(up: up_firstBuilder)
				            }
				            return Third(tracker: tracker, service: service, firstBuilder: firstBuilder)
				        }
				        @inline(never) func __safeDI_firstBuilder(up: __safeDI_TrackerCarrier_First<any Tracker>) -> First {
				            let tracker: any Tracker = up.tracker()
				            let up_lastBuilder = up.lastBuilder(tracker)
				            let lastBuilder = Instantiator<Last> {
				                __safeDI_lastBuilder(up: up_lastBuilder)
				            }
				            let up_secondBuilder = up.secondBuilder(tracker, lastBuilder)
				            let secondBuilder = Instantiator<Second> {
				                __safeDI_secondBuilder(up: up_secondBuilder)
				            }
				            return First(tracker: tracker, service: service, lastBuilder: lastBuilder, secondBuilder: secondBuilder)
				        }
				        @inline(never) func __safeDI_secondBuilder(up: __safeDI_TrackerCarrier_Second<any Tracker>) -> Second {
				            let tracker: any Tracker = up.tracker()
				            let up_fourthBuilder = up.fourthBuilder(tracker)
				            let fourthBuilder = Instantiator<Fourth> {
				                __safeDI_fourthBuilder(up: up_fourthBuilder)
				            }
				            return Second(tracker: tracker, service: service, fourthBuilder: fourthBuilder)
				        }
				        @inline(never) func __safeDI_fourthBuilder(up: __safeDI_TrackerCarrier_Fourth<any Tracker>) -> Fourth {
				            let tracker: any Tracker = up.tracker()
				            let up_thirdBuilder = up.thirdBuilder(tracker)
				            let thirdBuilder = Instantiator<Third> {
				                __safeDI_thirdBuilder(up: up_thirdBuilder)
				            }
				            return Fourth(tracker: tracker, service: service, thirdBuilder: thirdBuilder)
				        }
				        @inline(never) func __safeDI_lastBuilder(up: __safeDI_TrackerCarrier_Last<any Tracker>) -> Last {
				            let up_leafBuilder = up.leafBuilder
				            let leafBuilder = Instantiator<Leaf> {
				                __safeDI_leafBuilder(up: up_leafBuilder)
				            }
				            let tracker: any Tracker = up.tracker(leafBuilder)
				            return Last(tracker: tracker, service: service, leafBuilder: leafBuilder)
				        }
				        @inline(never) func __safeDI_leafBuilder(up: __safeDI_Feature_Leaf.__safeDI_TrackerCarrier<any Tracker>) -> Leaf {
				            _ = Leaf.__safeDI_Leaf_09D44E4EF52E1EBF.self
				            return Leaf(__safeDI_service: service, __safeDI_trackerBuilder: up)
				        }
				        let __safeDI_trackerBuilder_thirdBuilder = __safeDI_trackerBuilder.thirdBuilder(service, tracker)
				        let thirdBuilder = Instantiator<Third> {
				            __safeDI_thirdBuilder(up: __safeDI_trackerBuilder_thirdBuilder)
				        }
				        let __safeDI_trackerBuilder_secondBuilder = __safeDI_trackerBuilder.secondBuilder(service, tracker, thirdBuilder)
				        let secondBuilder = Instantiator<Second> {
				            __safeDI_secondBuilder(up: __safeDI_trackerBuilder_secondBuilder)
				        }
				        self.init(tracker: tracker, service: service, thirdBuilder: thirdBuilder, secondBuilder: secondBuilder)
				    }
				}

				public typealias __safeDI_Feature_Hub = Hub

				extension Hub {
				    public enum __safeDI_Hub_04A36F7C7BCB4DB8 {}
				}

				extension Leaf {
				    public typealias __safeDI_TrackerBuilt = any Tracker

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_TrackerCarrier<__safeDI_Built> {
				        public let tracker: (Service) -> __safeDI_Built

				        public init(tracker: @escaping (Service) -> __safeDI_Built) {
				            self.tracker = tracker
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_service service: Service, __safeDI_trackerBuilder: __safeDI_TrackerCarrier<__safeDI_TrackerBuilt>) {
				        let tracker: any Tracker = __safeDI_trackerBuilder.tracker(service)
				        self.init(tracker: tracker, service: service)
				    }
				}

				public typealias __safeDI_Feature_Leaf = Leaf

				extension Leaf {
				    public enum __safeDI_Leaf_09D44E4EF52E1EBF {}
				}
				"""],
			],
			inline: Self.passedUpThroughTangleModules(liveTrackerInFeature: true),
			probes: [
				DifferentialValueProbe("Root().hub.secondBuilder.instantiate().fourthBuilder.instantiate().thirdBuilder.instantiate().firstBuilder.instantiate().lastBuilder.instantiate().leafBuilder.instantiate().tracker"),
				DifferentialValueProbe("{ let root = Root(); return (root.hub.thirdBuilder.instantiate().firstBuilder.instantiate().lastBuilder.instantiate().leafBuilder.instantiate().tracker as! LiveTracker).service === root.service }()"),
			],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_compiles_whenRootDeclaresNoValueThePassedUpPlacesFillReads() async throws {
		try await expectOutput(
			of: Self.passedUpLoggerModules(rootDeclarations: ["@Instantiated public let outer: Outer"]),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Logger
				#endif

				extension Root {
				    public convenience init() {
				        func __safeDI_apiBuilder() -> __safeDI_Feature_Outer.__safeDI_ApiCarrier<__safeDI_Feature_Outer.__safeDI_ApiBuilt> {
				            .init(inner: __safeDI_inner())
				        }
				        func __safeDI_inner() -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(detail: { values_logger in __safeDI_detail(logger: values_logger) })
				        }
				        func __safeDI_detail(logger: LazilyInstantiated<Logger>) -> __safeDI_Feature_Inner.__safeDI_ApiCarrier_Detail<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { LiveApi(logger: logger.instance) })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_334999E8DAB184F7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let detail: (LazilyInstantiated<Logger>) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>

				        public init(detail: @escaping (LazilyInstantiated<Logger>) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>) {
				            self.detail = detail
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_Detail<__safeDI_Built> {
				        public let api: () -> __safeDI_Built

				        public init(api: @escaping () -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_logger: @autoclosure @escaping () -> Logger, __safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
				        @inline(never) func __safeDI_detail(up: __safeDI_ApiCarrier_Detail<any Api>) -> Detail {
				            let api: any Api = up.api()
				            return Detail(logger: logger.instance, api: api)
				        }
				        let detail: Detail = __safeDI_detail(up: __safeDI_apiBuilder.detail(logger))
				        self.init(detail: detail)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_A787746832C659F0 {}
				}

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.inner = inner
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = Logger()
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ApiCarrier<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_A787746832C659F0.self
				            return Inner(__safeDI_logger: logger, __safeDI_apiBuilder: up)
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_apiBuilder.inner)
				        self.init(logger: logger, inner: inner)
				    }
				}

				public typealias __safeDI_Feature_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_334999E8DAB184F7 {}
				}
				"""],
			],
			inline: Self.passedUpLoggerModules(rootDeclarations: ["@Instantiated public let outer: Outer"], liveApiInFeature: true),
			probes: [
				DifferentialValueProbe("Root().outer.inner.detail.api"),
				DifferentialValueProbe("{ let root = Root(); return (root.outer.inner.detail.api as! LiveApi).logger === root.outer.logger }()"),
			],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsWithPassingUpSeamsValue_whenRootDeclaresValueOfTheSameLabel() async throws {
		let rootDeclarations = ["@Instantiated public let logger: Logger", "@Instantiated public let outer: Outer"]
		try await expectOutput(
			of: Self.passedUpLoggerModules(rootDeclarations: rootDeclarations),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Logger
				#endif

				extension Root {
				    public convenience init() {
				        let logger = Logger()
				        func __safeDI_apiBuilder() -> __safeDI_Feature_Outer.__safeDI_ApiCarrier<__safeDI_Feature_Outer.__safeDI_ApiBuilt> {
				            .init(inner: __safeDI_inner())
				        }
				        func __safeDI_inner() -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(detail: { values_logger in __safeDI_detail(logger: values_logger) })
				        }
				        func __safeDI_detail(logger: LazilyInstantiated<Logger>) -> __safeDI_Feature_Inner.__safeDI_ApiCarrier_Detail<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { LiveApi(logger: logger.instance) })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_334999E8DAB184F7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(logger: logger, outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let detail: (LazilyInstantiated<Logger>) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>

				        public init(detail: @escaping (LazilyInstantiated<Logger>) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>) {
				            self.detail = detail
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_Detail<__safeDI_Built> {
				        public let api: () -> __safeDI_Built

				        public init(api: @escaping () -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_logger: @autoclosure @escaping () -> Logger, __safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
				        @inline(never) func __safeDI_detail(up: __safeDI_ApiCarrier_Detail<any Api>) -> Detail {
				            let api: any Api = up.api()
				            return Detail(logger: logger.instance, api: api)
				        }
				        let detail: Detail = __safeDI_detail(up: __safeDI_apiBuilder.detail(logger))
				        self.init(detail: detail)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_A787746832C659F0 {}
				}

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.inner = inner
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = Logger()
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ApiCarrier<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_A787746832C659F0.self
				            return Inner(__safeDI_logger: logger, __safeDI_apiBuilder: up)
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_apiBuilder.inner)
				        self.init(logger: logger, inner: inner)
				    }
				}

				public typealias __safeDI_Feature_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_334999E8DAB184F7 {}
				}
				"""],
			],
			inline: Self.passedUpLoggerModules(rootDeclarations: rootDeclarations, liveApiInFeature: true),
			probes: [
				DifferentialValueProbe("{ let root = Root(); return (root.outer.inner.detail.api as! LiveApi).logger === root.outer.logger }()"),
			],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsWithNearestPassingUpSeamsValues_whenTwoSeamsPassThePlaceUp() async throws {
		try await expectOutput(
			of: Self.twoLevelPassUpModules(),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Logger
				import class Feature.Tag
				#endif

				extension Root {
				    public convenience init() {
				        let logger = Logger()
				        let tag = Tag()
				        func __safeDI_apiBuilder() -> __safeDI_Feature_Outer.__safeDI_ApiCarrier<__safeDI_Feature_Outer.__safeDI_ApiBuilt> {
				            .init(middle: __safeDI_middle())
				        }
				        func __safeDI_middle() -> __safeDI_Feature_Middle.__safeDI_ApiCarrier<__safeDI_Feature_Middle.__safeDI_ApiBuilt> {
				            .init(inner: __safeDI_inner())
				        }
				        func __safeDI_inner() -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(detailBuilder: { values_logger, values_tag in __safeDI_detailBuilder(logger: values_logger, tag: values_tag) })
				        }
				        func __safeDI_detailBuilder(logger: LazilyInstantiated<Logger>, tag: LazilyInstantiated<Tag?>) -> __safeDI_Feature_Inner.__safeDI_ApiCarrier_Detail<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { LiveApi(logger: logger.instance, tag: tag.instance) })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_F31B0E4228C1597F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(logger: logger, tag: tag, outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let detailBuilder: (LazilyInstantiated<Logger>, LazilyInstantiated<Tag?>) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>

				        public init(detailBuilder: @escaping (LazilyInstantiated<Logger>, LazilyInstantiated<Tag?>) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>) {
				            self.detailBuilder = detailBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_Detail<__safeDI_Built> {
				        public let api: () -> __safeDI_Built

				        public init(api: @escaping () -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_logger: @autoclosure @escaping () -> Logger, __safeDI_tag: @autoclosure @escaping () -> Tag?, __safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
				        let tag = LazilyInstantiated<Tag?>(__safeDI_tag)
				        @inline(never) func __safeDI_detailBuilder(up: __safeDI_ApiCarrier_Detail<any Api>) -> Detail {
				            let api: any Api = up.api()
				            return Detail(logger: logger.instance, tag: tag.instance, api: api)
				        }
				        let __safeDI_apiBuilder_detailBuilder = __safeDI_apiBuilder.detailBuilder(logger, tag)
				        let detailBuilder = Instantiator<Detail> {
				            __safeDI_detailBuilder(up: __safeDI_apiBuilder_detailBuilder)
				        }
				        self.init(detailBuilder: detailBuilder)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_0A154B51BC26C0CC {}
				}

				extension Middle {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.inner = inner
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_logger: @autoclosure @escaping () -> Logger, __safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
				        let tag = Tag()
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ApiCarrier<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_0A154B51BC26C0CC.self
				            return Inner(__safeDI_logger: logger.instance, __safeDI_tag: tag, __safeDI_apiBuilder: up)
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_apiBuilder.inner)
				        self.init(tag: tag, inner: inner)
				    }
				}

				public typealias __safeDI_Feature_Middle = Middle

				extension Middle {
				    public enum __safeDI_Middle_A3A5659060C2908C {}
				}

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let middle: __safeDI_Feature_Middle.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(middle: __safeDI_Feature_Middle.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.middle = middle
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = Logger()
				        @inline(never) func __safeDI_middle(up: __safeDI_Feature_Middle.__safeDI_ApiCarrier<any Api>) -> Middle {
				            _ = Middle.__safeDI_Middle_A3A5659060C2908C.self
				            return Middle(__safeDI_logger: logger, __safeDI_apiBuilder: up)
				        }
				        let middle: Middle = __safeDI_middle(up: __safeDI_apiBuilder.middle)
				        self.init(logger: logger, middle: middle)
				    }
				}

				public typealias __safeDI_Feature_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_F31B0E4228C1597F {}
				}
				"""],
			],
			inline: Self.twoLevelPassUpModules(liveApiInFeature: true),
			probes: [
				DifferentialValueProbe("{ let root = Root(); let detail = root.outer.middle.inner.detailBuilder.instantiate(); let api = detail.api as! LiveApi; return [api.logger === root.outer.logger, api.tag === root.outer.middle.tag, detail.tag === root.outer.middle.tag] }()"),
			],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_createsPassingUpSeamsLazyValuesWhereFillReadsThem_whenTwoSeamsPassThePlaceUpFromLazyDeclarations() async throws {
		// The fill binds both memos, the optional one included, and reads each instance where it builds `LiveApi`, so neither
		// value is created before `detailBuilder` builds `Detail`, as inline.
		try await expectOutput(
			of: Self.twoLevelPassUpModules(lazyOrigins: true),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Logger
				import class Feature.Tag
				#endif

				extension Root {
				    public convenience init() {
				        let logger = Logger()
				        let tag = Tag()
				        func __safeDI_apiBuilder() -> __safeDI_Feature_Outer.__safeDI_ApiCarrier<__safeDI_Feature_Outer.__safeDI_ApiBuilt> {
				            .init(middle: __safeDI_middle())
				        }
				        func __safeDI_middle() -> __safeDI_Feature_Middle.__safeDI_ApiCarrier<__safeDI_Feature_Middle.__safeDI_ApiBuilt> {
				            .init(inner: __safeDI_inner())
				        }
				        func __safeDI_inner() -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(detailBuilder: { values_logger, values_tag in __safeDI_detailBuilder(logger: values_logger, tag: values_tag) })
				        }
				        func __safeDI_detailBuilder(logger: LazilyInstantiated<Logger>, tag: LazilyInstantiated<Tag?>) -> __safeDI_Feature_Inner.__safeDI_ApiCarrier_Detail<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { LiveApi(logger: logger.instance, tag: tag.instance) })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_F31B0E4228C1597F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(logger: logger, tag: tag, outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let detailBuilder: (LazilyInstantiated<Logger>, LazilyInstantiated<Tag?>) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>

				        public init(detailBuilder: @escaping (LazilyInstantiated<Logger>, LazilyInstantiated<Tag?>) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>) {
				            self.detailBuilder = detailBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_Detail<__safeDI_Built> {
				        public let api: () -> __safeDI_Built

				        public init(api: @escaping () -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_logger: @autoclosure @escaping () -> Logger, __safeDI_tag: @autoclosure @escaping () -> Tag?, __safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
				        let tag = LazilyInstantiated<Tag?>(__safeDI_tag)
				        @inline(never) func __safeDI_detailBuilder(up: __safeDI_ApiCarrier_Detail<any Api>) -> Detail {
				            let api: any Api = up.api()
				            return Detail(logger: logger.instance, tag: tag.instance, api: api)
				        }
				        let __safeDI_apiBuilder_detailBuilder = __safeDI_apiBuilder.detailBuilder(logger, tag)
				        let detailBuilder = Instantiator<Detail> {
				            __safeDI_detailBuilder(up: __safeDI_apiBuilder_detailBuilder)
				        }
				        self.init(detailBuilder: detailBuilder)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_0A154B51BC26C0CC {}
				}

				extension Middle {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.inner = inner
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_logger: @autoclosure @escaping () -> Logger, __safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
				        @inline(never) func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        let tag = LazilyInstantiated<Tag>(__safeDI_tag)
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ApiCarrier<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_0A154B51BC26C0CC.self
				            return Inner(__safeDI_logger: logger.instance, __safeDI_tag: tag.instance, __safeDI_apiBuilder: up)
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_apiBuilder.inner)
				        self.init(tag: tag, inner: inner)
				    }
				}

				public typealias __safeDI_Feature_Middle = Middle

				extension Middle {
				    public enum __safeDI_Middle_A3A5659060C2908C {}
				}

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let middle: __safeDI_Feature_Middle.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(middle: __safeDI_Feature_Middle.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.middle = middle
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        @inline(never) func __safeDI_logger() -> Logger {
				            Logger()
				        }
				        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
				        @inline(never) func __safeDI_middle(up: __safeDI_Feature_Middle.__safeDI_ApiCarrier<any Api>) -> Middle {
				            _ = Middle.__safeDI_Middle_A3A5659060C2908C.self
				            return Middle(__safeDI_logger: logger.instance, __safeDI_apiBuilder: up)
				        }
				        let middle: Middle = __safeDI_middle(up: __safeDI_apiBuilder.middle)
				        self.init(logger: logger, middle: middle)
				    }
				}

				public typealias __safeDI_Feature_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_F31B0E4228C1597F {}
				}
				"""],
			],
			inline: Self.twoLevelPassUpModules(liveApiInFeature: true, lazyOrigins: true),
			probes: [
				DifferentialValueProbe("{ let root = Root(); let before = Stamp.next(); let detail = root.outer.middle.inner.detailBuilder.instantiate(); let api = detail.api as! LiveApi; return [before, api.logger.differentialValueCreationStamp, api.tag?.differentialValueCreationStamp ?? 0, detail.logger.differentialValueCreationStamp, detail.tag?.differentialValueCreationStamp ?? 0] }()"),
				DifferentialValueProbe("{ let root = Root(); let detail = root.outer.middle.inner.detailBuilder.instantiate(); let api = detail.api as! LiveApi; return [api.logger === root.outer.logger.instance, api.tag === root.outer.middle.tag.instance, detail.tag === root.outer.middle.tag.instance] }()"),
				DifferentialValueProbe("Root()"),
			],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsWithPassingUpSeamsValue_whenPlaceInsideFillOfCalledSeamsHoleReadsIt() async throws {
		try await expectOutput(
			of: Self.passedUpPlaceInsideFillModules(),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Logger
				#endif
				#if canImport(Session)
				import Session
				#endif

				nonisolated func __safeDI_level_Nest_3144553F76683BB1<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Session_Nest.__safeDI_ServiceCarrier<__safeDI_Built> {
				    .init(service: { __safeDI_placeBuilder() })
				}

				extension Root {
				    public convenience init() {
				        let logger = Logger()
				        func __safeDI_apiBuilder() -> __safeDI_Feature_Outer.__safeDI_ApiCarrier<__safeDI_Feature_Outer.__safeDI_ApiBuilt> {
				            .init(inner: __safeDI_inner())
				        }
				        func __safeDI_inner() -> __safeDI_Feature_Inner.SafeDIScope_Api.__safeDI_Builder<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(nest_serviceBuilder: { values in __safeDI_level_Nest_3144553F76683BB1(__safeDI_placeBuilder: { [values___safeDI_logger = values.__safeDI_logger] in __safeDI_nest_serviceBuilder(logger: values___safeDI_logger) }) })
				        }
				        func __safeDI_nest_serviceBuilder(logger: LazilyInstantiated<Logger>) -> __safeDI_Feature_Inner.SafeDIScope_Api.NestImpl_Scope.__safeDI_Builder<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { _ in LiveApi(logger: logger.instance) })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_D3729F9DB5C5AFBA.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(logger: logger, outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				#if canImport(Session)
				import Session
				#endif

				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    nonisolated public enum SafeDIScope_Api {
				        nonisolated public struct nest_serviceBuilder_Values {
				            public var logger: Logger { __safeDI_logger.instance }
				            public let detail: Detail
				            public let __safeDI_logger: LazilyInstantiated<Logger>

				            init(logger: LazilyInstantiated<Logger>, detail: Detail) {
				                __safeDI_logger = logger
				                self.detail = detail
				            }
				        }

				        nonisolated public enum NestImpl_Scope {
				            nonisolated public struct api_Values {}

				            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				                public let api: (api_Values) -> __safeDI_Built

				                public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                    self.api = api
				                }
				            }
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let nest_serviceBuilder: (nest_serviceBuilder_Values) -> __safeDI_Session_Nest.__safeDI_ServiceCarrier<SafeDIScope_Api.NestImpl_Scope.__safeDI_Builder<__safeDI_Built>>

				            public init(nest_serviceBuilder: @escaping (nest_serviceBuilder_Values) -> __safeDI_Session_Nest.__safeDI_ServiceCarrier<SafeDIScope_Api.NestImpl_Scope.__safeDI_Builder<__safeDI_Built>>) {
				                self.nest_serviceBuilder = nest_serviceBuilder
				            }
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_logger: @autoclosure @escaping () -> Logger, __safeDI_apiBuilder: SafeDIScope_Api.__safeDI_Builder<__safeDI_ApiBuilt>) {
				        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
				        let detail = Detail(logger: logger.instance)
				        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Session_Nest.__safeDI_ServiceCarrier<SafeDIScope_Api.NestImpl_Scope.__safeDI_Builder<any Api>>) -> __safeDI_Session_Nest.__safeDI_ServiceCarrier<__safeDI_Session_Nest.__safeDI_ServiceBuilt> {
				            .init(service: { __safeDI_service(up: up.service()) })
				        }
				        @inline(never) func __safeDI_service(up: SafeDIScope_Api.NestImpl_Scope.__safeDI_Builder<any Api>) -> NestImpl {
				            let api: any Api = up.api(SafeDIScope_Api.NestImpl_Scope.api_Values())
				            return NestImpl(api: api)
				        }
				        @inline(never) func __safeDI_nest(up: __safeDI_Session_Nest.__safeDI_ServiceCarrier<SafeDIScope_Api.NestImpl_Scope.__safeDI_Builder<any Api>>) -> Nest {
				            _ = Nest.__safeDI_Nest_798DEDE6CA20D0EB.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Nest(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
				        }
				        let nest: Nest = __safeDI_nest(up: __safeDI_apiBuilder.nest_serviceBuilder(SafeDIScope_Api.nest_serviceBuilder_Values(logger: logger, detail: detail)))
				        self.init(detail: detail, nest: nest)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_97CBE63D6BAF6B81 {}
				}

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let inner: __safeDI_Feature_Inner.SafeDIScope_Api.__safeDI_Builder<__safeDI_Built>

				        public init(inner: __safeDI_Feature_Inner.SafeDIScope_Api.__safeDI_Builder<__safeDI_Built>) {
				            self.inner = inner
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = Logger()
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.SafeDIScope_Api.__safeDI_Builder<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_97CBE63D6BAF6B81.self
				            return Inner(__safeDI_logger: logger, __safeDI_apiBuilder: up)
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_apiBuilder.inner)
				        self.init(logger: logger, inner: inner)
				    }
				}

				public typealias __safeDI_Feature_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_D3729F9DB5C5AFBA {}
				}
				"""],
				"Session": ["Session.swift": """
				extension Nest {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let service: () -> __safeDI_Built

				        public init(service: @escaping () -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let service: any Service = __safeDI_serviceBuilder.service()
				        self.init(service: service)
				    }
				}

				public typealias __safeDI_Session_Nest = Nest

				extension Nest {
				    public enum __safeDI_Nest_798DEDE6CA20D0EB {}
				}
				"""],
			],
			inline: Self.passedUpPlaceInsideFillModules(liveApiInFeature: true),
			// `Logger` is stamped, so the comparison sees when each logger is created as well as which one is read.
			probes: [DifferentialValueProbe("Root()")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_createsPassingUpSeamsLazyValueWhereFillReadsIt_whenReaderIsBeneathInstantiatorInsideFill() async throws {
		try await expectOutput(
			of: Self.passedUpLazyLoggerModules(),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Logger
				#endif

				extension Root {
				    public convenience init() {
				        func __safeDI_apiBuilder() -> __safeDI_Feature_Outer.__safeDI_ApiCarrier<__safeDI_Feature_Outer.__safeDI_ApiBuilt> {
				            .init(inner: __safeDI_inner())
				        }
				        func __safeDI_inner() -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(detail: { values_logger in __safeDI_detail(logger: values_logger) })
				        }
				        func __safeDI_detail(logger: LazilyInstantiated<Logger>) -> __safeDI_Feature_Inner.__safeDI_ApiCarrier_Detail<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { values_readerBuilder in __safeDI_api(logger: logger) })
				        }
				        func __safeDI_api(logger: LazilyInstantiated<Logger>) -> LiveApi {
				            let jobBuilder = Instantiator<Job> {
				                __safeDI_jobBuilder(logger: logger)
				            }
				            return LiveApi(jobBuilder: jobBuilder)
				        }
				        func __safeDI_jobBuilder(logger: LazilyInstantiated<Logger>) -> Job {
				            Job(logger: logger.instance)
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_596630904AB994DF.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let detail: (LazilyInstantiated<Logger>) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>

				        public init(detail: @escaping (LazilyInstantiated<Logger>) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>) {
				            self.detail = detail
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_Detail<__safeDI_Built> {
				        public let api: (Instantiator<Reader>) -> __safeDI_Built

				        public init(api: @escaping (Instantiator<Reader>) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_logger: @autoclosure @escaping () -> Logger, __safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
				        @inline(never) func __safeDI_readerBuilder() -> Reader {
				            Reader(logger: logger.instance)
				        }
				        @inline(never) func __safeDI_detail(up: __safeDI_ApiCarrier_Detail<any Api>) -> Detail {
				            let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
				            let api: any Api = up.api(readerBuilder)
				            return Detail(api: api, readerBuilder: readerBuilder)
				        }
				        let detail: Detail = __safeDI_detail(up: __safeDI_apiBuilder.detail(logger))
				        self.init(detail: detail)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_0E42011CE0D78A8C {}
				}

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.inner = inner
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        @inline(never) func __safeDI_logger() -> Logger {
				            Logger()
				        }
				        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ApiCarrier<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_0E42011CE0D78A8C.self
				            return Inner(__safeDI_logger: logger.instance, __safeDI_apiBuilder: up)
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_apiBuilder.inner)
				        self.init(logger: logger, inner: inner)
				    }
				}

				public typealias __safeDI_Feature_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_596630904AB994DF {}
				}
				"""],
			],
			inline: Self.passedUpLazyLoggerModules(liveApiInFeature: true),
			// `Logger` is stamped, so the comparison sees when the logger is created as well as which one is read.
			probes: [DifferentialValueProbe("Root()")],
		)
	}

	// MARK: A whole builder handed on

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsInnerSeamsBuilderOn_whenSeamPassesEveryPlaceUp() async throws {
		try await expectOutput(
			of: Self.handedOnModules(outerDeclaration: "@Instantiated public let inner: Inner"),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				#endif
				#if canImport(Middle)
				import Middle
				#endif

				extension Root {
				    public init() {
				        func __safeDI_apiBuilder() -> __safeDI_Middle_Outer.__safeDI_ApiCarrier<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(inner: __safeDI_inner())
				        }
				        func __safeDI_inner() -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { LiveApi() })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_BED03DDA7301F4EB.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: () -> __safeDI_Built

				        public init(api: @escaping () -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let api: any Api = __safeDI_apiBuilder.api()
				        self.init(api: api)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_41C26D1D60F916DF {}
				}
				"""],
				"Middle": ["Middle.swift": """
				#if canImport(Feature)
				import Feature
				#endif

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.inner = inner
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ApiCarrier<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_41C26D1D60F916DF.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_apiBuilder: up)
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_apiBuilder.inner)
				        self.init(inner: inner)
				    }
				}

				public typealias __safeDI_Middle_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_BED03DDA7301F4EB {}
				}
				"""],
			],
			inline: Self.handedOnModules(outerDeclaration: "@Instantiated public let inner: Inner", liveApiInFeature: true),
			probes: [DifferentialValueProbe("Root().outer.inner.api")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsInnerSeamsBuilderOnAlongEachPath_whenTwoTypesOfSeamBuildTheTypeThatCallsInnerSeam() async throws {
		try await expectOutput(
			of: Self.sharedCallerModules(),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				#endif
				#if canImport(Middle)
				import Middle
				#endif

				extension Root {
				    public init() {
				        func __safeDI_apiBuilder() -> __safeDI_Middle_Outer.__safeDI_ApiCarrier<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(first: __safeDI_first(), second: { values_first in __safeDI_second() })
				        }
				        func __safeDI_first() -> __safeDI_Middle_Outer.__safeDI_ApiCarrier_First<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(shared: __safeDI_shared())
				        }
				        func __safeDI_shared() -> __safeDI_Middle_Outer.__safeDI_ApiCarrier_Shared<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(inner: __safeDI_inner())
				        }
				        func __safeDI_inner() -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { LiveApi() })
				        }
				        func __safeDI_second() -> __safeDI_Middle_Outer.__safeDI_ApiCarrier_Second<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(shared: __safeDI_shared())
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_FFFFEE986A210224.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: () -> __safeDI_Built

				        public init(api: @escaping () -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let api: any Api = __safeDI_apiBuilder.api()
				        self.init(api: api)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_41C26D1D60F916DF {}
				}
				"""],
				"Middle": ["Middle.swift": """
				#if canImport(Feature)
				import Feature
				#endif

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let first: __safeDI_ApiCarrier_First<__safeDI_Built>
				        public let second: (First) -> __safeDI_ApiCarrier_Second<__safeDI_Built>

				        public init(first: __safeDI_ApiCarrier_First<__safeDI_Built>, second: @escaping (First) -> __safeDI_ApiCarrier_Second<__safeDI_Built>) {
				            self.first = first
				            self.second = second
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_First<__safeDI_Built> {
				        public let shared: __safeDI_ApiCarrier_Shared<__safeDI_Built>

				        public init(shared: __safeDI_ApiCarrier_Shared<__safeDI_Built>) {
				            self.shared = shared
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_Second<__safeDI_Built> {
				        public let shared: __safeDI_ApiCarrier_Shared<__safeDI_Built>

				        public init(shared: __safeDI_ApiCarrier_Shared<__safeDI_Built>) {
				            self.shared = shared
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_Shared<__safeDI_Built> {
				        public let inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.inner = inner
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        @inline(never) func __safeDI_shared(up: __safeDI_ApiCarrier_Shared<any Api>) -> Shared {
				            let inner: Inner = __safeDI_inner(up: up.inner)
				            return Shared(inner: inner)
				        }
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ApiCarrier<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_41C26D1D60F916DF.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_apiBuilder: up)
				        }
				        @inline(never) func __safeDI_first(up: __safeDI_ApiCarrier_First<any Api>) -> First {
				            let shared: Shared = __safeDI_shared(up: up.shared)
				            return First(shared: shared)
				        }
				        let first: First = __safeDI_first(up: __safeDI_apiBuilder.first)
				        @inline(never) func __safeDI_second(up: __safeDI_ApiCarrier_Second<any Api>) -> Second {
				            let shared: Shared = __safeDI_shared(up: up.shared)
				            return Second(shared: shared)
				        }
				        let second: Second = __safeDI_second(up: __safeDI_apiBuilder.second(first))
				        self.init(first: first, second: second)
				    }
				}

				public typealias __safeDI_Middle_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_FFFFEE986A210224 {}
				}
				"""],
			],
			inline: Self.sharedCallerModules(liveApiInFeature: true),
			probes: [DifferentialValueProbe("Root().outer.first.shared.inner.api"), DifferentialValueProbe("Root().outer.second.shared.inner.api")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsInnerSeamsBuilderOnFromEachPath_whenCallPassingPlaceUpIsReachedAlongTwoPaths() async throws {
		// `Outer` builds `A` and `B`, each of which builds `C`, whose `inner: Inner` hands `Inner`’s builder up to `Outer`: one
		// declaration’s call, reached along two paths, which node records hold as one node for both.
		try await expectOutput(
			of: Self.twoPathModules(),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				#endif
				#if canImport(Middle)
				import Middle
				#endif

				extension Root {
				    public init() {
				        func __safeDI_apiBuilder() -> __safeDI_Middle_Outer.__safeDI_ApiCarrier<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(a: __safeDI_a(), b: { values_a in __safeDI_b() })
				        }
				        func __safeDI_a() -> __safeDI_Middle_Outer.__safeDI_ApiCarrier_A<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(c: __safeDI_c())
				        }
				        func __safeDI_c() -> __safeDI_Middle_Outer.__safeDI_ApiCarrier_C<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(inner: __safeDI_inner())
				        }
				        func __safeDI_inner() -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { LiveApi() })
				        }
				        func __safeDI_b() -> __safeDI_Middle_Outer.__safeDI_ApiCarrier_B<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(c: __safeDI_c())
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_B6028AA700629039.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: () -> __safeDI_Built

				        public init(api: @escaping () -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let api: any Api = __safeDI_apiBuilder.api()
				        self.init(api: api)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_41C26D1D60F916DF {}
				}
				"""],
				"Middle": ["Middle.swift": """
				#if canImport(Feature)
				import Feature
				#endif

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let a: __safeDI_ApiCarrier_A<__safeDI_Built>
				        public let b: (A) -> __safeDI_ApiCarrier_B<__safeDI_Built>

				        public init(a: __safeDI_ApiCarrier_A<__safeDI_Built>, b: @escaping (A) -> __safeDI_ApiCarrier_B<__safeDI_Built>) {
				            self.a = a
				            self.b = b
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_A<__safeDI_Built> {
				        public let c: __safeDI_ApiCarrier_C<__safeDI_Built>

				        public init(c: __safeDI_ApiCarrier_C<__safeDI_Built>) {
				            self.c = c
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_B<__safeDI_Built> {
				        public let c: __safeDI_ApiCarrier_C<__safeDI_Built>

				        public init(c: __safeDI_ApiCarrier_C<__safeDI_Built>) {
				            self.c = c
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_C<__safeDI_Built> {
				        public let inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.inner = inner
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        @inline(never) func __safeDI_c(up: __safeDI_ApiCarrier_C<any Api>) -> C {
				            let inner: Inner = __safeDI_inner(up: up.inner)
				            return C(inner: inner)
				        }
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ApiCarrier<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_41C26D1D60F916DF.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_apiBuilder: up)
				        }
				        @inline(never) func __safeDI_a(up: __safeDI_ApiCarrier_A<any Api>) -> A {
				            let c: C = __safeDI_c(up: up.c)
				            return A(c: c)
				        }
				        let a: A = __safeDI_a(up: __safeDI_apiBuilder.a)
				        @inline(never) func __safeDI_b(up: __safeDI_ApiCarrier_B<any Api>) -> B {
				            let c: C = __safeDI_c(up: up.c)
				            return B(c: c)
				        }
				        let b: B = __safeDI_b(up: __safeDI_apiBuilder.b(a))
				        self.init(a: a, b: b)
				    }
				}

				public typealias __safeDI_Middle_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_B6028AA700629039 {}
				}
				"""],
			],
			inline: Self.twoPathModules(liveApiInFeature: true),
			probes: [DifferentialValueProbe("Root().outer.a.c.inner.api"), DifferentialValueProbe("Root().outer.b.c.inner.api")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsInnerSeamsSendableBuilderOn_whenSeamHoldsInnerSeamInSendableInstantiator() async throws {
		try await expectOutput(
			of: Self.handedOnModules(outerDeclaration: "@Instantiated public let innerBuilder: SendableInstantiator<Inner>", isSendable: true),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				#endif
				#if canImport(Middle)
				import Middle
				#endif

				extension Root {
				    public init() {
				        @Sendable nonisolated func __safeDI_apiSendableBuilder() -> __safeDI_Middle_Outer.__safeDI_ApiSendableCarrier<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(innerBuilder: { __safeDI_innerBuilder() })
				        }
				        @Sendable nonisolated func __safeDI_innerBuilder() -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { LiveApi() })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_3DAAD0B15EB1B508.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_apiSendableBuilder: __safeDI_apiSendableBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: () -> __safeDI_Built

				        public init(api: @escaping () -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let api: any Api = __safeDI_apiBuilder.api()
				        self.init(api: api)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_41C26D1D60F916DF {}
				}
				"""],
				"Middle": ["Middle.swift": """
				#if canImport(Feature)
				import Feature
				#endif

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiSendableCarrier<__safeDI_Built>: Sendable {
				        public let innerBuilder: @Sendable () -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(innerBuilder: @escaping @Sendable () -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.innerBuilder = innerBuilder
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiSendableBuilder: __safeDI_ApiSendableCarrier<__safeDI_ApiBuilt>) {
				        @inline(never) @Sendable nonisolated func __safeDI_innerBuilder(up: __safeDI_Feature_Inner.__safeDI_ApiCarrier<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_41C26D1D60F916DF.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_apiBuilder: up)
				        }
				        let innerBuilder = SendableInstantiator<Inner> {
				            __safeDI_innerBuilder(up: __safeDI_apiSendableBuilder.innerBuilder())
				        }
				        self.init(innerBuilder: innerBuilder)
				    }
				}

				public typealias __safeDI_Middle_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_3DAAD0B15EB1B508 {}
				}
				"""],
			],
			inline: Self.handedOnModules(outerDeclaration: "@Instantiated public let innerBuilder: SendableInstantiator<Inner>", isSendable: true, liveApiInFeature: true),
			probes: [DifferentialValueProbe("Root().outer.innerBuilder.instantiate().api")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsInnerSeamsBuilderOnTwice_whenTwoSeamsPassEveryPlaceUp() async throws {
		try await expectOutput(
			of: Self.handedOnModules(outerDeclaration: "@Instantiated public let inner: Inner", top: true),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				#endif
				#if canImport(Middle)
				import Middle
				#endif

				extension Root {
				    public init() {
				        func __safeDI_apiBuilder() -> __safeDI_Middle_Top.__safeDI_ApiCarrier<__safeDI_Middle_Top.__safeDI_ApiBuilt> {
				            .init(outer: __safeDI_outer())
				        }
				        func __safeDI_outer() -> __safeDI_Middle_Outer.__safeDI_ApiCarrier<__safeDI_Middle_Outer.__safeDI_ApiBuilt> {
				            .init(inner: __safeDI_inner())
				        }
				        func __safeDI_inner() -> __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Feature_Inner.__safeDI_ApiBuilt> {
				            .init(api: { LiveApi() })
				        }
				        func __safeDI_top() -> Top {
				            _ = Top.__safeDI_Top_30457C7A3385D6DB.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Top(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let top: Top = __safeDI_top()
				        self.init(top: top)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: () -> __safeDI_Built

				        public init(api: @escaping () -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        let api: any Api = __safeDI_apiBuilder.api()
				        self.init(api: api)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_41C26D1D60F916DF {}
				}
				"""],
				"Middle": ["Middle.swift": """
				#if canImport(Feature)
				import Feature
				#endif

				extension Outer {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(inner: __safeDI_Feature_Inner.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.inner = inner
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ApiCarrier<any Api>) -> Inner {
				            _ = Inner.__safeDI_Inner_41C26D1D60F916DF.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_apiBuilder: up)
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_apiBuilder.inner)
				        self.init(inner: inner)
				    }
				}

				public typealias __safeDI_Middle_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_BED03DDA7301F4EB {}
				}

				extension Top {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let outer: __safeDI_Middle_Outer.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(outer: __safeDI_Middle_Outer.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.outer = outer
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        @inline(never) func __safeDI_outer(up: __safeDI_Middle_Outer.__safeDI_ApiCarrier<any Api>) -> Outer {
				            _ = Outer.__safeDI_Outer_BED03DDA7301F4EB.self
				            return Outer(__safeDI_apiBuilder: up)
				        }
				        let outer: Outer = __safeDI_outer(up: __safeDI_apiBuilder.outer)
				        self.init(outer: outer)
				    }
				}

				public typealias __safeDI_Middle_Top = Top

				extension Top {
				    public enum __safeDI_Top_30457C7A3385D6DB {}
				}
				"""],
			],
			inline: Self.handedOnModules(outerDeclaration: "@Instantiated public let inner: Inner", top: true, liveApiInFeature: true),
			probes: [DifferentialValueProbe("Root().top.outer.inner.api")],
		)
	}

	// MARK: A seam built again

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_servesReenteringCallWithRootLevel_whenSeamsTreeBuildsSeamAgainThroughInstantiator() async throws {
		try await expectOutput(
			of: Self.reenteringModules(),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				#endif

				extension Root {
				    public convenience init() {
				        func __safeDI_apiBuilder() -> __safeDI_Feature_Home.__safeDI_ApiCarrier<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
				            .init(api: { values_screenBuilder in LiveApi() }, screenBuilder: { __safeDI_screenBuilder() })
				        }
				        func __safeDI_screenBuilder() -> __safeDI_Feature_Home.__safeDI_ApiCarrier_Screen<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
				            .init(homeBuilder: { __safeDI_apiBuilder() })
				        }
				        func __safeDI_home() -> Home {
				            _ = Home.__safeDI_Home_6F48405E060C16E3.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Home(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let home: Home = __safeDI_home()
				        self.init(home: home)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Home {
				    public typealias __safeDI_ApiBuilt = any Api

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (Instantiator<Screen>) -> __safeDI_Built
				        public let screenBuilder: () -> __safeDI_ApiCarrier_Screen<__safeDI_Built>

				        public init(api: @escaping (Instantiator<Screen>) -> __safeDI_Built, screenBuilder: @escaping () -> __safeDI_ApiCarrier_Screen<__safeDI_Built>) {
				            self.api = api
				            self.screenBuilder = screenBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_Screen<__safeDI_Built> {
				        public let homeBuilder: () -> __safeDI_Feature_Home.__safeDI_ApiCarrier<__safeDI_Built>

				        public init(homeBuilder: @escaping () -> __safeDI_Feature_Home.__safeDI_ApiCarrier<__safeDI_Built>) {
				            self.homeBuilder = homeBuilder
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
				        @inline(never) func __safeDI_homeBuilder(up: __safeDI_ApiCarrier<any Api>) -> Home {
				            _ = Home.__safeDI_Home_6F48405E060C16E3.self
				            return Home(__safeDI_apiBuilder: up)
				        }
				        @inline(never) func __safeDI_screenBuilder(up: __safeDI_ApiCarrier_Screen<any Api>) -> Screen {
				            let homeBuilder = Instantiator<Home> {
				                __safeDI_homeBuilder(up: up.homeBuilder())
				            }
				            return Screen(homeBuilder: homeBuilder)
				        }
				        let __safeDI_apiBuilder_screenBuilder = __safeDI_apiBuilder.screenBuilder
				        let screenBuilder = Instantiator<Screen> {
				            __safeDI_screenBuilder(up: __safeDI_apiBuilder_screenBuilder())
				        }
				        let api: any Api = __safeDI_apiBuilder.api(screenBuilder)
				        self.init(api: api, screenBuilder: screenBuilder)
				    }
				}

				public typealias __safeDI_Feature_Home = Home

				extension Home {
				    public enum __safeDI_Home_6F48405E060C16E3 {}
				}
				"""],
			],
			inline: Self.reenteringModules(liveApiInFeature: true),
			probes: [DifferentialValueProbe("Root().home.screenBuilder.instantiate().homeBuilder.instantiate().screenBuilder.instantiate().homeBuilder.instantiate().api")],
		)
	}

	// MARK: A fill that carries an inner seam's struct

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_carriesInnerSeamsStruct_whenFillOfInnerSeamsHoleHoldsPlace() async throws {
		try await expectOutput(
			of: Self.carriedModules(),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Tag
				#endif
				#if canImport(Middle)
				import Middle
				#endif

				nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
				    .init(service: { __safeDI_placeBuilder() })
				}

				extension Root {
				    public convenience init() {
				        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
				            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { [values_tag = values.tag] in __safeDI_inner_serviceBuilder(tag: values_tag) }) })
				        }
				        func __safeDI_inner_serviceBuilder(tag: Tag) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
				            .init(gadget: { values in LiveGadget(tag: tag, logger: values.logger) })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_EEABCDCA5EBD0A25.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let service: () -> __safeDI_Built

				        public init(service: @escaping () -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let service: any Service = __safeDI_serviceBuilder.service()
				        self.init(service: service)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_99BD917DA5EDFC3D {}
				}
				"""],
				"Middle": ["Middle.swift": """
				#if canImport(Feature)
				import Feature
				#endif

				extension Outer {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    nonisolated public enum SafeDIScope_Gadget {
				        nonisolated public struct inner_serviceBuilder_Values {
				            public let tag: Tag
				        }

				        nonisolated public enum DefaultService_Scope {
				            nonisolated public struct gadget_Values {
				                public let logger: Logger
				            }

				            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				                public let gadget: (gadget_Values) -> __safeDI_Built

				                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
				                    self.gadget = gadget
				                }
				            }
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

				            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
				                self.inner_serviceBuilder = inner_serviceBuilder
				            }
				        }
				    }

				    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<__safeDI_GadgetBuilt>) {
				        let tag = Tag()
				        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Feature_Inner.__safeDI_ServiceBuilt> {
				            .init(service: { __safeDI_service(up: up.service()) })
				        }
				        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
				            let logger = Logger()
				            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values(logger: logger))
				            return DefaultService(logger: logger, gadget: gadget)
				        }
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
				            _ = Inner.__safeDI_Inner_99BD917DA5EDFC3D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(tag: tag)))
				        self.init(tag: tag, inner: inner)
				    }
				}

				public typealias __safeDI_Middle_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_EEABCDCA5EBD0A25 {}
				}
				"""],
			],
			inline: Self.carriedModules(fulfillersInFeature: true),
			probes: [DifferentialValueProbe("{ let outer = Root().outer; let service = outer.inner.service as! DefaultService; let gadget = service.gadget as! LiveGadget; return [gadget.tag === outer.tag, gadget.logger === service.logger] }()")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keysFillHoldingPlaceByFamily_whenFillOfInnerSeamIsHandedInsideSendableInstantiator() async throws {
		// `Outer`'s tree calls `Inner` in `innerBuilder`'s `@Sendable` function and hands it `DefaultService` as a fill, which
		// holds `Outer`'s place `gadget`: the call holds no hole along its own edges, but the fill reads the case from the
		// `@Sendable` carrier, so the per-type facts key the fill `@Sendable` and mark it built inside that function.
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		try await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: Self.carriedModules(isSendable: true), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var reports = [TypeFactsReport]()
		for await report in stream where report.root == "Outer" && !report.forMockGeneration {
			reports.append(report)
		}
		let report = try #require(reports.last)

		let fill = try #require(report.nodes.firstIndex { $0.description.hasPrefix("DefaultService as service") }, "\(report.world)")
		let variants = report.variantNodes.indices.filter { report.variantNodes[$0] == fill }
		#expect(variants.map { report.variantFamilies[$0] } == ["sendable"], "\(report.world)")
		#expect(variants.map { report.variantBuildsInSendableFunction[$0] } == [true], "\(report.world)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_carriesInnerSeamsSendableStruct_whenFillOfInnerSeamHeldInSendableInstantiatorHoldsPlace() async throws {
		try await expectOutput(
			of: Self.carriedModules(isSendable: true),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				#endif
				#if canImport(Middle)
				import Middle
				#endif

				nonisolated func __safeDI_level_Inner_A2ED8F51875BFDD6<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
				    .init(service: { __safeDI_placeBuilder() })
				}

				extension Root {
				    public convenience init() {
				        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Middle_Outer.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
				            .init(innerBuilder_serviceBuilder: { _ in __safeDI_level_Inner_A2ED8F51875BFDD6(__safeDI_placeBuilder: { __safeDI_innerBuilder_serviceBuilder() }) })
				        }
				        @Sendable nonisolated func __safeDI_innerBuilder_serviceBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
				            .init(gadget: { values in LiveGadget(logger: values.logger) })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_2EC1B83F167BADED.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let service: () -> __safeDI_Built

				        public init(service: @escaping () -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let service: any Service = __safeDI_serviceBuilder.service()
				        self.init(service: service)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_99BD917DA5EDFC3D {}
				}
				"""],
				"Middle": ["Middle.swift": """
				#if canImport(Feature)
				import Feature
				#endif

				extension Outer {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    nonisolated public enum SafeDIScope_Gadget {
				        nonisolated public enum DefaultService_Scope {
				            nonisolated public struct gadget_Values {
				                public let logger: Logger
				            }

				            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				                public let gadget: (gadget_Values) -> __safeDI_Built

				                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
				                    self.gadget = gadget
				                }
				            }
				        }
				    }

				    nonisolated public enum SafeDISendableScope_Gadget {
				        nonisolated public struct innerBuilder_serviceBuilder_Values: Sendable {}

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
				            public let innerBuilder_serviceBuilder: @Sendable (innerBuilder_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

				            public init(innerBuilder_serviceBuilder: @escaping @Sendable (innerBuilder_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
				                self.innerBuilder_serviceBuilder = innerBuilder_serviceBuilder
				            }
				        }
				    }

				    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<__safeDI_GadgetBuilt>) {
				        let tag = Tag()
				        @inline(never) @Sendable nonisolated func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Feature_Inner.__safeDI_ServiceBuilt> {
				            .init(service: { __safeDI_service(up: up.service()) })
				        }
				        @inline(never) @Sendable nonisolated func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
				            let logger = Logger()
				            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values(logger: logger))
				            return DefaultService(logger: logger, gadget: gadget)
				        }
				        @inline(never) @Sendable nonisolated func __safeDI_innerBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
				            _ = Inner.__safeDI_Inner_99BD917DA5EDFC3D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
				        }
				        let innerBuilder = SendableInstantiator<Inner> {
				            __safeDI_innerBuilder(up: __safeDI_gadgetSendableBuilder.innerBuilder_serviceBuilder(SafeDISendableScope_Gadget.innerBuilder_serviceBuilder_Values()))
				        }
				        self.init(tag: tag, innerBuilder: innerBuilder)
				    }
				}

				public typealias __safeDI_Middle_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_2EC1B83F167BADED {}
				}
				"""],
			],
			inline: Self.carriedModules(isSendable: true, fulfillersInFeature: true),
			probes: [DifferentialValueProbe("{ let outer = Root().outer; let service = outer.innerBuilder.instantiate().service as! DefaultService; let gadget = service.gadget as! LiveGadget; return gadget.logger === service.logger }()")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_carriesInnerSeamsStructThreeSeamsDeep_whenFillOfPassedUpHoleHoldsPlace() async throws {
		try await expectOutput(
			of: Self.deepModules(),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Logger
				import class Feature.Tag
				#endif
				#if canImport(Middle)
				import Middle
				#endif

				nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Logger) -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
				    .init(innermost: __safeDI_level_Innermost_CBCCA378C2D67FFC(__safeDI_placeBuilder: { logger in __safeDI_placeBuilder(logger) }))
				}

				nonisolated func __safeDI_level_Innermost_CBCCA378C2D67FFC<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Logger) -> __safeDI_Built) -> __safeDI_Feature_Innermost.__safeDI_ServiceCarrier<__safeDI_Built> {
				    .init(detailBuilder: { values_logger in __safeDI_level_Innermost_22BAFDB385622FA0(__safeDI_placeBuilder: { __safeDI_placeBuilder(values_logger) }) })
				}

				nonisolated func __safeDI_level_Innermost_22BAFDB385622FA0<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Innermost.__safeDI_ServiceCarrier_Detail<__safeDI_Built> {
				    .init(service: { __safeDI_placeBuilder() })
				}

				extension Root {
				    public convenience init() {
				        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
				            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { [values_tag = values.tag] logger in __safeDI_inner_serviceBuilder(tag: values_tag, logger: logger) }) })
				        }
				        func __safeDI_inner_serviceBuilder(tag: Tag, logger: Logger) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
				            .init(gadget: { _ in LiveGadget(tag: tag, logger: logger) })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_1058A0A102D4F575.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let innermost: __safeDI_Feature_Innermost.__safeDI_ServiceCarrier<__safeDI_Built>

				        public init(innermost: __safeDI_Feature_Innermost.__safeDI_ServiceCarrier<__safeDI_Built>) {
				            self.innermost = innermost
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let navigator = Navigator()
				        @inline(never) func __safeDI_innermost(up: __safeDI_Feature_Innermost.__safeDI_ServiceCarrier<any Service>) -> Innermost {
				            _ = Innermost.__safeDI_Innermost_E286A5310BB7EA4E.self
				            return Innermost(__safeDI_serviceBuilder: up)
				        }
				        let innermost: Innermost = __safeDI_innermost(up: __safeDI_serviceBuilder.innermost)
				        self.init(navigator: navigator, innermost: innermost)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_6B37CE7AAF7A1362 {}
				}

				extension Innermost {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let detailBuilder: (Logger) -> __safeDI_ServiceCarrier_Detail<__safeDI_Built>

				        public init(detailBuilder: @escaping (Logger) -> __safeDI_ServiceCarrier_Detail<__safeDI_Built>) {
				            self.detailBuilder = detailBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier_Detail<__safeDI_Built> {
				        public let service: () -> __safeDI_Built

				        public init(service: @escaping () -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let logger = Logger()
				        @inline(never) func __safeDI_detailBuilder(up: __safeDI_ServiceCarrier_Detail<any Service>) -> Detail {
				            let service: any Service = up.service()
				            return Detail(service: service)
				        }
				        let __safeDI_serviceBuilder_detailBuilder = __safeDI_serviceBuilder.detailBuilder(logger)
				        let detailBuilder = Instantiator<Detail> {
				            __safeDI_detailBuilder(up: __safeDI_serviceBuilder_detailBuilder)
				        }
				        self.init(logger: logger, detailBuilder: detailBuilder)
				    }
				}

				public typealias __safeDI_Feature_Innermost = Innermost

				extension Innermost {
				    public enum __safeDI_Innermost_E286A5310BB7EA4E {}
				}
				"""],
				"Middle": ["Middle.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Logger
				#endif

				extension Outer {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    nonisolated public enum SafeDIScope_Gadget {
				        nonisolated public struct inner_serviceBuilder_Values {
				            public let tag: Tag
				        }

				        nonisolated public enum DefaultService_Scope {
				            nonisolated public struct gadget_Values {}

				            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				                public let gadget: (gadget_Values) -> __safeDI_Built

				                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
				                    self.gadget = gadget
				                }
				            }
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

				            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
				                self.inner_serviceBuilder = inner_serviceBuilder
				            }
				        }
				    }

				    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<__safeDI_GadgetBuilt>) {
				        let tag = Tag()
				        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Feature_Inner.__safeDI_ServiceBuilt> {
				            .init(innermost: __safeDI_innermost(up: up.innermost))
				        }
				        @inline(never) func __safeDI_innermost(up: __safeDI_Feature_Innermost.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Innermost.__safeDI_ServiceCarrier<__safeDI_Feature_Innermost.__safeDI_ServiceBuilt> {
				            .init(detailBuilder: { values_logger in __safeDI_detailBuilder(logger: values_logger, up: up.detailBuilder(values_logger)) })
				        }
				        @inline(never) func __safeDI_detailBuilder(logger: Logger, up: __safeDI_Feature_Innermost.__safeDI_ServiceCarrier_Detail<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Innermost.__safeDI_ServiceCarrier_Detail<__safeDI_Feature_Innermost.__safeDI_ServiceBuilt> {
				            .init(service: { __safeDI_service(logger: logger, up: up.service()) })
				        }
				        @inline(never) func __safeDI_service(logger: Logger, up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
				            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
				            return DefaultService(logger: logger, gadget: gadget)
				        }
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
				            _ = Inner.__safeDI_Inner_6B37CE7AAF7A1362.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(tag: tag)))
				        self.init(tag: tag, inner: inner)
				    }
				}

				public typealias __safeDI_Middle_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_1058A0A102D4F575 {}
				}
				"""],
			],
			inline: Self.deepModules(fulfillersInFeature: true),
			probes: [DifferentialValueProbe("{ let outer = Root().outer; let innermost = outer.inner.innermost; let first = innermost.detailBuilder.instantiate(); let second = innermost.detailBuilder.instantiate(); let service = first.service as! DefaultService; let gadget = service.gadget as! LiveGadget; return [service.logger === innermost.logger, gadget.tag === outer.tag, gadget.logger === innermost.logger, first.service !== second.service] }()")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_carriesInnerSeamsStructPerHoleType_whenFillOfInnerSeamsHoleHoldsPlacesOfTwoHoleTypes() async throws {
		try await expectOutput(
			of: Self.carriedModules(holdsWidget: true),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Tag
				#endif
				#if canImport(Middle)
				import Middle
				#endif

				nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
				    .init(service: { __safeDI_placeBuilder() })
				}

				extension Root {
				    public convenience init() {
				        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
				            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { [values_tag = values.tag] in __safeDI_inner_serviceBuilder(tag: values_tag) }) })
				        }
				        func __safeDI_inner_serviceBuilder(tag: Tag) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
				            .init(gadget: { values in LiveGadget(tag: tag, logger: values.logger) })
				        }
				        func __safeDI_widgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Widget.__safeDI_Builder<any Widget> {
				            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { [values_tag = values.tag] in __safeDI_inner_serviceBuilder_(tag: values_tag) }) })
				        }
				        func __safeDI_inner_serviceBuilder_(tag: Tag) -> __safeDI_Middle_Outer.SafeDIScope_Widget.DefaultService_Scope.__safeDI_Builder<any Widget> {
				            .init(widget: { values in LiveWidget(tag: tag, logger: values.logger) })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_F67A34659D4062C5.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder(), __safeDI_widgetBuilder: __safeDI_widgetBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let service: () -> __safeDI_Built

				        public init(service: @escaping () -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let service: any Service = __safeDI_serviceBuilder.service()
				        self.init(service: service)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_99BD917DA5EDFC3D {}
				}
				"""],
				"Middle": ["Middle.swift": """
				#if canImport(Feature)
				import Feature
				#endif

				extension Outer {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    public typealias __safeDI_WidgetBuilt = any Widget

				    nonisolated public enum SafeDIScope_Gadget {
				        nonisolated public struct inner_serviceBuilder_Values {
				            public let tag: Tag
				        }

				        nonisolated public enum DefaultService_Scope {
				            nonisolated public struct gadget_Values {
				                public let logger: Logger
				            }

				            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				                public let gadget: (gadget_Values) -> __safeDI_Built

				                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
				                    self.gadget = gadget
				                }
				            }
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

				            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
				                self.inner_serviceBuilder = inner_serviceBuilder
				            }
				        }
				    }

				    // SafeDI counts `Gadget` and `Widget` as `public`: no module it reads declares them narrower. If one is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    nonisolated public enum SafeDIScope_Widget {
				        nonisolated public struct inner_serviceBuilder_Values {
				            public let tag: Tag
				        }

				        nonisolated public enum DefaultService_Scope {
				            nonisolated public struct widget_Values {
				                public let logger: Logger
				                public let gadget: any Gadget
				            }

				            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				                public let widget: (widget_Values) -> __safeDI_Built

				                public init(widget: @escaping (widget_Values) -> __safeDI_Built) {
				                    self.widget = widget
				                }
				            }
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Widget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

				            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Widget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
				                self.inner_serviceBuilder = inner_serviceBuilder
				            }
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<__safeDI_GadgetBuilt>, __safeDI_widgetBuilder: SafeDIScope_Widget.__safeDI_Builder<__safeDI_WidgetBuilt>) {
				        let tag = Tag()
				        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Widget.DefaultService_Scope.__safeDI_Builder<any Widget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Feature_Inner.__safeDI_ServiceBuilt> {
				            .init(service: { __safeDI_service(up: up.service(), up_above: up_above.service()) })
				        }
				        @inline(never) func __safeDI_service(up: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>, up_above: SafeDIScope_Widget.DefaultService_Scope.__safeDI_Builder<any Widget>) -> DefaultService {
				            let logger = Logger()
				            let gadget: any Gadget = up.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values(logger: logger))
				            let widget: any Widget = up_above.widget(SafeDIScope_Widget.DefaultService_Scope.widget_Values(logger: logger, gadget: gadget))
				            return DefaultService(logger: logger, gadget: gadget, widget: widget)
				        }
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>, up_above: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Widget.DefaultService_Scope.__safeDI_Builder<any Widget>>) -> Inner {
				            _ = Inner.__safeDI_Inner_99BD917DA5EDFC3D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up, up_above: up_above))
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(tag: tag)), up_above: __safeDI_widgetBuilder.inner_serviceBuilder(SafeDIScope_Widget.inner_serviceBuilder_Values(tag: tag)))
				        self.init(tag: tag, inner: inner)
				    }
				}

				public typealias __safeDI_Middle_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_F67A34659D4062C5 {}
				}
				"""],
			],
			inline: Self.carriedModules(fulfillersInFeature: true, holdsWidget: true),
			probes: [DifferentialValueProbe("{ let outer = Root().outer; let service = outer.inner.service as! DefaultService; let gadget = service.gadget as! LiveGadget; let widget = service.widget as! LiveWidget; return [gadget.tag === outer.tag, gadget.logger === service.logger, widget.tag === outer.tag, widget.logger === service.logger] }()")],
		)
	}

	// MARK: A fill whose fulfiller is a seam that passes its own hole up

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFulfillingSeamItsStruct_whenFillsFulfillerIsSeamWithHoleTheFillingModuleCannotFill() async throws {
		try await expectOutput(
			of: Self.fulfillingSeamModules(),
			[
				"App": ["App.swift": """
				#if canImport(Mid)
				import Mid
				#endif
				#if canImport(Up)
				import Up
				#endif

				nonisolated func __safeDI_level_Inner_15C9D3C747A6DB0E<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
				    .init(service: { __safeDI_placeBuilder() })
				}

				extension Root {
				    public convenience init() {
				        func __safeDI_gadgetBuilder() -> __safeDI_Mid_Feature.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
				            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_15C9D3C747A6DB0E(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
				        }
				        func __safeDI_inner_serviceBuilder() -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<any Gadget> {
				            .init(gadget: { LiveGadget() })
				        }
				        func __safeDI_feature() -> Feature {
				            _ = Feature.__safeDI_Feature_A4111B92CE60BA82.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Feature(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
				        }
				        let feature: Feature = __safeDI_feature()
				        self.init(feature: feature)
				    }
				}
				"""],
				"Mid": ["Mid.swift": """
				#if canImport(Up)
				import Up
				#endif

				extension Feature {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    nonisolated public enum SafeDIScope_Gadget {
				        nonisolated public struct inner_serviceBuilder_Values {}

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<__safeDI_Built>>

				            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<__safeDI_Built>>) {
				                self.inner_serviceBuilder = inner_serviceBuilder
				            }
				        }
				    }

				    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<__safeDI_GadgetBuilt>) {
				        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<any Gadget>>) -> __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Up_Inner.__safeDI_ServiceBuilt> {
				            .init(service: { __safeDI_service(up: up.service()) })
				        }
				        @inline(never) func __safeDI_service(up: __safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<any Gadget>) -> GadgetSeam {
				            _ = GadgetSeam.__safeDI_GadgetSeam_09F393EA155A8685.self
				            return GadgetSeam(__safeDI_gadgetBuilder: up)
				        }
				        @inline(never) func __safeDI_inner(up: __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<any Gadget>>) -> Inner {
				            _ = Inner.__safeDI_Inner_99BD917DA5EDFC3D.self // If this line does not compile, compile the code SafeDI generates for module Up into Up: under Bazel, add Up’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()))
				        self.init(inner: inner)
				    }
				}

				public typealias __safeDI_Mid_Feature = Feature

				extension Feature {
				    public enum __safeDI_Feature_A4111B92CE60BA82 {}
				}

				extension GadgetSeam {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_GadgetCarrier<__safeDI_Built> {
				        public let gadget: () -> __safeDI_Built

				        public init(gadget: @escaping () -> __safeDI_Built) {
				            self.gadget = gadget
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetBuilder: __safeDI_GadgetCarrier<__safeDI_GadgetBuilt>) {
				        let gadget: any Gadget = __safeDI_gadgetBuilder.gadget()
				        self.init(gadget: gadget)
				    }
				}

				public typealias __safeDI_Mid_GadgetSeam = GadgetSeam

				extension GadgetSeam {
				    public enum __safeDI_GadgetSeam_09F393EA155A8685 {}
				}
				"""],
				"Up": ["Up.swift": """
				extension Inner {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let service: () -> __safeDI_Built

				        public init(service: @escaping () -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let service: any Service = __safeDI_serviceBuilder.service()
				        self.init(service: service)
				    }
				}

				public typealias __safeDI_Up_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_99BD917DA5EDFC3D {}
				}
				"""],
			],
			inline: Self.fulfillingSeamModules(liveGadgetInMid: true),
			probes: [DifferentialValueProbe("{ let feature = Root().feature; let service = feature.inner.service as! GadgetSeam; return service.gadget is LiveGadget }()")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFulfillingSeamItsStructBesideItsFill_whenFulfillingSeamAlsoHasHoleTheFillingModuleFills() async throws {
		try await expectOutput(
			of: Self.fulfillingSeamWithWidgetModules(),
			[
				"App": ["App.swift": """
				#if canImport(Gear)
				import Gear
				#endif
				#if canImport(Mid)
				import Mid
				#endif
				#if canImport(Up)
				import Up
				#endif

				nonisolated func __safeDI_level_Inner_15C9D3C747A6DB0E<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
				    .init(service: { __safeDI_placeBuilder() })
				}

				extension Root {
				    public convenience init() {
				        func __safeDI_gadgetBuilder() -> __safeDI_Mid_Feature.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
				            .init(inner_serviceBuilder: { _ in __safeDI_level_Inner_15C9D3C747A6DB0E(__safeDI_placeBuilder: { __safeDI_inner_serviceBuilder() }) })
				        }
				        func __safeDI_inner_serviceBuilder() -> __safeDI_Gear_GadgetSeam.__safeDI_GadgetCarrier<any Gadget> {
				            .init(gadget: { LiveGadget() })
				        }
				        func __safeDI_feature() -> Feature {
				            _ = Feature.__safeDI_Feature_A4111B92CE60BA82.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Feature(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
				        }
				        let feature: Feature = __safeDI_feature()
				        self.init(feature: feature)
				    }
				}
				"""],
				"Gear": ["Gear.swift": """
				#if canImport(Up)
				import Up
				#endif

				extension GadgetSeam {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    public typealias __safeDI_WidgetBuilt = any Widget

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_GadgetCarrier<__safeDI_Built> {
				        public let gadget: () -> __safeDI_Built

				        public init(gadget: @escaping () -> __safeDI_Built) {
				            self.gadget = gadget
				        }
				    }

				    // SafeDI counts `Gadget` and `Widget` as `public`: no module it reads declares them narrower. If one is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_WidgetCarrier<__safeDI_Built> {
				        public let widget: (any Gadget) -> __safeDI_Built

				        public init(widget: @escaping (any Gadget) -> __safeDI_Built) {
				            self.widget = widget
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetBuilder: __safeDI_GadgetCarrier<__safeDI_GadgetBuilt>, __safeDI_widgetBuilder: __safeDI_WidgetCarrier<__safeDI_WidgetBuilt>) {
				        let gadget: any Gadget = __safeDI_gadgetBuilder.gadget()
				        let widget: any Widget = __safeDI_widgetBuilder.widget(gadget)
				        self.init(gadget: gadget, widget: widget)
				    }
				}

				public typealias __safeDI_Gear_GadgetSeam = GadgetSeam

				extension GadgetSeam {
				    public enum __safeDI_GadgetSeam_53039CC9C100544C {}
				}
				"""],
				"Mid": ["Mid.swift": """
				#if canImport(Gear)
				import Gear
				#endif
				#if canImport(Up)
				import Up
				#endif

				extension Feature {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    nonisolated public enum SafeDIScope_Gadget {
				        nonisolated public struct inner_serviceBuilder_Values {}

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Gear_GadgetSeam.__safeDI_GadgetCarrier<__safeDI_Built>>

				            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Gear_GadgetSeam.__safeDI_GadgetCarrier<__safeDI_Built>>) {
				                self.inner_serviceBuilder = inner_serviceBuilder
				            }
				        }
				    }

				    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<__safeDI_GadgetBuilt>) {
				        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Gear_GadgetSeam.__safeDI_GadgetCarrier<any Gadget>>) -> __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Up_Inner.__safeDI_ServiceBuilt> {
				            .init(service: { __safeDI_service(up: up.service()) })
				        }
				        @inline(never) func __safeDI_service(up: __safeDI_Gear_GadgetSeam.__safeDI_GadgetCarrier<any Gadget>) -> GadgetSeam {
				            _ = GadgetSeam.__safeDI_GadgetSeam_53039CC9C100544C.self // If this line does not compile, compile the code SafeDI generates for module Gear into Gear: under Bazel, add Gear’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return GadgetSeam(__safeDI_gadgetBuilder: up, __safeDI_widgetBuilder: __safeDI_widgetBuilder())
				        }
				        @inline(never) func __safeDI_widgetBuilder() -> __safeDI_Gear_GadgetSeam.__safeDI_WidgetCarrier<any Widget> {
				            .init(widget: { values_gadget in LiveWidget() })
				        }
				        @inline(never) func __safeDI_inner(up: __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Gear_GadgetSeam.__safeDI_GadgetCarrier<any Gadget>>) -> Inner {
				            _ = Inner.__safeDI_Inner_99BD917DA5EDFC3D.self // If this line does not compile, compile the code SafeDI generates for module Up into Up: under Bazel, add Up’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values()))
				        self.init(inner: inner)
				    }
				}

				public typealias __safeDI_Mid_Feature = Feature

				extension Feature {
				    public enum __safeDI_Feature_A4111B92CE60BA82 {}
				}
				"""],
				"Up": ["Up.swift": """
				extension Inner {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let service: () -> __safeDI_Built

				        public init(service: @escaping () -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let service: any Service = __safeDI_serviceBuilder.service()
				        self.init(service: service)
				    }
				}

				public typealias __safeDI_Up_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_99BD917DA5EDFC3D {}
				}
				"""],
			],
			inline: Self.fulfillingSeamWithWidgetModules(fulfillersInGear: true),
			probes: [DifferentialValueProbe("{ let feature = Root().feature; let service = feature.inner.service as! GadgetSeam; return service.gadget is LiveGadget && service.widget is LiveWidget }()")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFulfillingSeamItsSendableStruct_whenFulfillingSeamsHoleIsHeldInSendableWrapper() async throws {
		try await expectOutput(
			of: Self.fulfillingSeamModules(gadgetPlace: "sendableWrapper"),
			[
				"App": ["App.swift": """
				#if canImport(Mid)
				import Mid
				#endif
				#if canImport(Up)
				import Up
				#endif

				extension Root {
				    public convenience init() {
				        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Mid_Feature.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
				            .init(inner_serviceBuilder_Sendable: { _ in __safeDI_inner_serviceBuilder_Sendable() })
				        }
				        @Sendable nonisolated func __safeDI_inner_serviceBuilder_Sendable() -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<any Gadget> {
				            .init(gadget: { __safeDI_gadget() })
				        }
				        @Sendable nonisolated func __safeDI_gadget() -> LiveGadget {
				            LiveGadget()
				        }
				        func __safeDI_feature() -> Feature {
				            _ = Feature.__safeDI_Feature_5C1A0D75D74A217D.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Feature(__safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
				        }
				        let feature: Feature = __safeDI_feature()
				        self.init(feature: feature)
				    }
				}
				"""],
				"Mid": ["Mid.swift": """
				#if canImport(Up)
				import Up
				#endif

				extension Feature {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    nonisolated public enum SafeDISendableScope_Gadget {
				        nonisolated public struct inner_serviceBuilder_Sendable_Values: Sendable {}

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
				            public let inner_serviceBuilder_Sendable: @Sendable (inner_serviceBuilder_Sendable_Values) -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<__safeDI_Built>

				            public init(inner_serviceBuilder_Sendable: @escaping @Sendable (inner_serviceBuilder_Sendable_Values) -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<__safeDI_Built>) {
				                self.inner_serviceBuilder_Sendable = inner_serviceBuilder_Sendable
				            }
				        }
				    }

				    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<__safeDI_GadgetBuilt>) {
				        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<any Gadget>) -> __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Up_Inner.__safeDI_ServiceBuilt> {
				            .init(service: { __safeDI_service(up: up) })
				        }
				        @inline(never) func __safeDI_service(up: __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<any Gadget>) -> GadgetSeam {
				            _ = GadgetSeam.__safeDI_GadgetSeam_A69ACCD78B556826.self
				            return GadgetSeam(__safeDI_gadgetSendableBuilder: up)
				        }
				        @inline(never) func __safeDI_inner(up: __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<any Gadget>) -> Inner {
				            _ = Inner.__safeDI_Inner_99BD917DA5EDFC3D.self // If this line does not compile, compile the code SafeDI generates for module Up into Up: under Bazel, add Up’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetSendableBuilder.inner_serviceBuilder_Sendable(SafeDISendableScope_Gadget.inner_serviceBuilder_Sendable_Values()))
				        self.init(inner: inner)
				    }
				}

				public typealias __safeDI_Mid_Feature = Feature

				extension Feature {
				    public enum __safeDI_Feature_5C1A0D75D74A217D {}
				}

				extension GadgetSeam {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_GadgetSendableCarrier<__safeDI_Built>: Sendable {
				        public let gadget: @Sendable () -> __safeDI_Built

				        public init(gadget: @escaping @Sendable () -> __safeDI_Built) {
				            self.gadget = gadget
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetSendableBuilder: __safeDI_GadgetSendableCarrier<__safeDI_GadgetBuilt>) {
				        let gadget = SendableLazilyInstantiated<any Gadget> { __safeDI_gadgetSendableBuilder.gadget() }
				        self.init(gadget: gadget)
				    }
				}

				public typealias __safeDI_Mid_GadgetSeam = GadgetSeam

				extension GadgetSeam {
				    public enum __safeDI_GadgetSeam_A69ACCD78B556826 {}
				}
				"""],
				"Up": ["Up.swift": """
				extension Inner {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let service: () -> __safeDI_Built

				        public init(service: @escaping () -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let service: any Service = __safeDI_serviceBuilder.service()
				        self.init(service: service)
				    }
				}

				public typealias __safeDI_Up_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_99BD917DA5EDFC3D {}
				}
				"""],
			],
			inline: Self.fulfillingSeamModules(liveGadgetInMid: true, gadgetPlace: "sendableWrapper"),
			probes: [DifferentialValueProbe("Root()")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFulfillingSeamItsStruct_whenFulfillingSeamIsBuiltInSendableFill() async throws {
		try await expectOutput(
			of: Self.fulfillingSeamModules(gadgetPlace: "sendableFill"),
			[
				"App": ["App.swift": """
				#if canImport(Mid)
				import Mid
				#endif
				#if canImport(Up)
				import Up
				#endif

				extension Root {
				    public convenience init() {
				        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Mid_Feature.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
				            .init(inner_serviceSendableBuilder: { _ in __safeDI_inner_serviceSendableBuilder() })
				        }
				        @Sendable nonisolated func __safeDI_inner_serviceSendableBuilder() -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<any Gadget> {
				            .init(gadget: { LiveGadget() })
				        }
				        func __safeDI_feature() -> Feature {
				            _ = Feature.__safeDI_Feature_1C1E099801D33DF1.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Feature(__safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
				        }
				        let feature: Feature = __safeDI_feature()
				        self.init(feature: feature)
				    }
				}
				"""],
				"Mid": ["Mid.swift": """
				#if canImport(Up)
				import Up
				#endif

				extension Feature {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    nonisolated public enum SafeDISendableScope_Gadget {
				        nonisolated public struct inner_serviceSendableBuilder_Values: Sendable {}

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
				            public let inner_serviceSendableBuilder: @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<__safeDI_Built>

				            public init(inner_serviceSendableBuilder: @escaping @Sendable (inner_serviceSendableBuilder_Values) -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<__safeDI_Built>) {
				                self.inner_serviceSendableBuilder = inner_serviceSendableBuilder
				            }
				        }
				    }

				    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<__safeDI_GadgetBuilt>) {
				        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: @escaping @Sendable () -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<any Gadget>) -> __safeDI_Up_Inner.__safeDI_ServiceSendableCarrier<__safeDI_Up_Inner.__safeDI_ServiceBuilt> {
				            .init(service: { __safeDI_service(up: up()) })
				        }
				        @inline(never) @Sendable nonisolated func __safeDI_service(up: __safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<any Gadget>) -> GadgetSeam {
				            _ = GadgetSeam.__safeDI_GadgetSeam_09F393EA155A8685.self
				            return GadgetSeam(__safeDI_gadgetBuilder: up)
				        }
				        @inline(never) func __safeDI_inner(up: @escaping @Sendable () -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier<any Gadget>) -> Inner {
				            _ = Inner.__safeDI_Inner_A122B03294DB720B.self // If this line does not compile, compile the code SafeDI generates for module Up into Up: under Bazel, add Up’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up))
				        }
				        let inner: Inner = __safeDI_inner(up: { __safeDI_gadgetSendableBuilder.inner_serviceSendableBuilder(SafeDISendableScope_Gadget.inner_serviceSendableBuilder_Values()) })
				        self.init(inner: inner)
				    }
				}

				public typealias __safeDI_Mid_Feature = Feature

				extension Feature {
				    public enum __safeDI_Feature_1C1E099801D33DF1 {}
				}

				extension GadgetSeam {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_GadgetCarrier<__safeDI_Built> {
				        public let gadget: () -> __safeDI_Built

				        public init(gadget: @escaping () -> __safeDI_Built) {
				            self.gadget = gadget
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetBuilder: __safeDI_GadgetCarrier<__safeDI_GadgetBuilt>) {
				        let gadget: any Gadget = __safeDI_gadgetBuilder.gadget()
				        self.init(gadget: gadget)
				    }
				}

				public typealias __safeDI_Mid_GadgetSeam = GadgetSeam

				extension GadgetSeam {
				    public enum __safeDI_GadgetSeam_09F393EA155A8685 {}
				}
				"""],
				"Up": ["Up.swift": """
				extension Inner {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceSendableCarrier<__safeDI_Built>: Sendable {
				        public let service: @Sendable () -> __safeDI_Built

				        public init(service: @escaping @Sendable () -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceSendableBuilder: __safeDI_ServiceSendableCarrier<__safeDI_ServiceBuilt>) {
				        let service = SendableLazilyInstantiated<any Service> { __safeDI_serviceSendableBuilder.service() }
				        self.init(service: service)
				    }
				}

				public typealias __safeDI_Up_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_A122B03294DB720B {}
				}
				"""],
			],
			inline: Self.fulfillingSeamModules(liveGadgetInMid: true, gadgetPlace: "sendableFill"),
			probes: [DifferentialValueProbe("Root()")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesCarriedStructApartFromLevelsValue_whenInnerSeamsLevelHoldsValueLabeledUp() async throws {
		// `Inner` binds `up` before `screenBuilder`, and the fill of `Screen`'s `service`, which `Outer` makes, reads it and
		// holds `Outer`'s place `gadget`. The level function for `Screen_Scope` on the carried route takes `Inner`'s `up`
		// beside the struct of its level, which takes another name: two parameters named `up` do not compile.
		try await expectOutput(
			of: Self.upLabelModules(liveGadgetInMiddle: false),
			[
				"App": ["App.swift": """
				#if canImport(Feature)
				import Feature
				#endif
				#if canImport(Middle)
				import Middle
				import class Middle.Tag
				#endif

				nonisolated func __safeDI_level_Inner_F8BF125C0F9F708D<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Built> {
				    .init(screenBuilder: { values_up in __safeDI_level_Inner_854002DF73AFAA3C(__safeDI_placeBuilder: { __safeDI_placeBuilder() }) }, service: { values_up, values_screenBuilder in __safeDI_placeBuilder() })
				}

				nonisolated func __safeDI_level_Inner_854002DF73AFAA3C<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Built> {
				    .init(service: { values_id in __safeDI_placeBuilder() })
				}

				extension Root {
				    public init() {
				        func __safeDI_gadgetBuilder() -> __safeDI_Middle_Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
				            .init(inner_serviceBuilder: { values in __safeDI_level_Inner_F8BF125C0F9F708D(__safeDI_placeBuilder: { [values_tag = values.tag] in __safeDI_inner_serviceBuilder(tag: values_tag) }) })
				        }
				        func __safeDI_inner_serviceBuilder(tag: Tag) -> __safeDI_Middle_Outer.SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget> {
				            .init(gadget: { _ in LiveGadget(tag: tag) })
				        }
				        func __safeDI_outer() -> Outer {
				            _ = Outer.__safeDI_Outer_44DBB836D87B51F4.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder())
				        }
				        let outer: Outer = __safeDI_outer()
				        self.init(outer: outer)
				    }
				}
				"""],
				"Middle": ["Middle.swift": """
				#if canImport(Feature)
				import Feature
				import class Feature.Up
				#endif

				extension Outer {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    nonisolated public enum SafeDIScope_Gadget {
				        nonisolated public struct inner_serviceBuilder_Values {
				            public let tag: Tag
				        }

				        nonisolated public enum DefaultService_Scope {
				            nonisolated public struct gadget_Values {}

				            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				                public let gadget: (gadget_Values) -> __safeDI_Built

				                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
				                    self.gadget = gadget
				                }
				            }
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

				            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
				                self.inner_serviceBuilder = inner_serviceBuilder
				            }
				        }
				    }

				    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_gadgetBuilder: SafeDIScope_Gadget.__safeDI_Builder<__safeDI_GadgetBuilt>) {
				        let tag = Tag()
				        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier<__safeDI_Feature_Inner.__safeDI_ServiceBuilt> {
				            .init(screenBuilder: { values_up in __safeDI_screenBuilder(up: values_up, up_above: up.screenBuilder(values_up)) }, service: { values_up, values_screenBuilder in __safeDI_service(up: values_up, up_above: up.service(values_up, values_screenBuilder)) })
				        }
				        @inline(never) func __safeDI_screenBuilder(up: Up, up_above: __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> __safeDI_Feature_Inner.__safeDI_ServiceCarrier_Screen<__safeDI_Feature_Inner.__safeDI_ServiceBuilt> {
				            .init(service: { values_id in __safeDI_service(up: up, up_above: up_above.service(values_id)) })
				        }
				        @inline(never) func __safeDI_service(up: Up, up_above: SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>) -> DefaultService {
				            let gadget: any Gadget = up_above.gadget(SafeDIScope_Gadget.DefaultService_Scope.gadget_Values())
				            return DefaultService(up: up, gadget: gadget)
				        }
				        @inline(never) func __safeDI_inner(up: __safeDI_Feature_Inner.__safeDI_ServiceCarrier<SafeDIScope_Gadget.DefaultService_Scope.__safeDI_Builder<any Gadget>>) -> Inner {
				            _ = Inner.__safeDI_Inner_9DCB9CF5F4F9B43F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIScope_Gadget.inner_serviceBuilder_Values(tag: tag)))
				        self.init(tag: tag, inner: inner)
				    }
				}

				public typealias __safeDI_Middle_Outer = Outer

				extension Outer {
				    public enum __safeDI_Outer_44DBB836D87B51F4 {}
				}
				"""],
				"Feature": ["Feature.swift": """
				extension Inner {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let screenBuilder: (Up) -> __safeDI_ServiceCarrier_Screen<__safeDI_Built>
				        public let service: (Up, Instantiator<Screen>) -> __safeDI_Built

				        public init(screenBuilder: @escaping (Up) -> __safeDI_ServiceCarrier_Screen<__safeDI_Built>, service: @escaping (Up, Instantiator<Screen>) -> __safeDI_Built) {
				            self.screenBuilder = screenBuilder
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier_Screen<__safeDI_Built> {
				        public let service: (Int) -> __safeDI_Built

				        public init(service: @escaping (Int) -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let up = Up()
				        @inline(never) func __safeDI_screenBuilder(id: Int, up: __safeDI_ServiceCarrier_Screen<any Service>) -> Screen {
				            let service: any Service = up.service(id)
				            return Screen(id: id, service: service)
				        }
				        let __safeDI_serviceBuilder_screenBuilder = __safeDI_serviceBuilder.screenBuilder(up)
				        let screenBuilder = Instantiator<Screen> {
				            __safeDI_screenBuilder(id: $0, up: __safeDI_serviceBuilder_screenBuilder)
				        }
				        let service: any Service = __safeDI_serviceBuilder.service(up, screenBuilder)
				        self.init(up: up, screenBuilder: screenBuilder, service: service)
				    }
				}

				public typealias __safeDI_Feature_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_9DCB9CF5F4F9B43F {}
				}
				"""],
			],
			inline: Self.upLabelModules(liveGadgetInMiddle: true),
			probes: [DifferentialValueProbe("Root()")],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFulfillingSeamItsSendableStruct_whenFulfillingSeamsHoleIsBeneathSendableBuilder() async throws {
		try await expectOutput(
			of: Self.fulfillingSeamModules(gadgetPlace: "sendableBuilder"),
			[
				"App": ["App.swift": """
				#if canImport(Mid)
				import Mid
				#endif
				#if canImport(Up)
				import Up
				#endif

				extension Root {
				    public convenience init() {
				        @Sendable nonisolated func __safeDI_gadgetSendableBuilder() -> __safeDI_Mid_Feature.SafeDISendableScope_Gadget.__safeDI_Builder<any Gadget> {
				            .init(inner_serviceBuilder_Sendable: { _ in __safeDI_inner_serviceBuilder_Sendable() })
				        }
				        @Sendable nonisolated func __safeDI_inner_serviceBuilder_Sendable() -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<any Gadget> {
				            .init(holderBuilder: { __safeDI_holderBuilder() })
				        }
				        @Sendable nonisolated func __safeDI_holderBuilder() -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetCarrier_GadgetHolder<any Gadget> {
				            .init(gadget: { LiveGadget() })
				        }
				        func __safeDI_feature() -> Feature {
				            _ = Feature.__safeDI_Feature_48D1BBC130E19C16.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Feature(__safeDI_gadgetSendableBuilder: __safeDI_gadgetSendableBuilder())
				        }
				        let feature: Feature = __safeDI_feature()
				        self.init(feature: feature)
				    }
				}
				"""],
				"Mid": ["Mid.swift": """
				#if canImport(Up)
				import Up
				#endif

				extension Feature {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    nonisolated public enum SafeDISendableScope_Gadget {
				        nonisolated public struct inner_serviceBuilder_Sendable_Values: Sendable {}

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
				            public let inner_serviceBuilder_Sendable: @Sendable (inner_serviceBuilder_Sendable_Values) -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<__safeDI_Built>

				            public init(inner_serviceBuilder_Sendable: @escaping @Sendable (inner_serviceBuilder_Sendable_Values) -> __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<__safeDI_Built>) {
				                self.inner_serviceBuilder_Sendable = inner_serviceBuilder_Sendable
				            }
				        }
				    }

				    // SafeDI counts `Gadget` as `public`: no module it reads declares it narrower. If `Gadget` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetSendableBuilder: SafeDISendableScope_Gadget.__safeDI_Builder<__safeDI_GadgetBuilt>) {
				        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<any Gadget>) -> __safeDI_Up_Inner.__safeDI_ServiceCarrier<__safeDI_Up_Inner.__safeDI_ServiceBuilt> {
				            .init(service: { __safeDI_service(up: up) })
				        }
				        @inline(never) func __safeDI_service(up: __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<any Gadget>) -> GadgetSeam {
				            _ = GadgetSeam.__safeDI_GadgetSeam_DE6E94D5EE83F41C.self
				            return GadgetSeam(__safeDI_gadgetSendableBuilder: up)
				        }
				        @inline(never) func __safeDI_inner(up: __safeDI_Mid_GadgetSeam.__safeDI_GadgetSendableCarrier<any Gadget>) -> Inner {
				            _ = Inner.__safeDI_Inner_99BD917DA5EDFC3D.self // If this line does not compile, compile the code SafeDI generates for module Up into Up: under Bazel, add Up’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Inner(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
				        }
				        let inner: Inner = __safeDI_inner(up: __safeDI_gadgetSendableBuilder.inner_serviceBuilder_Sendable(SafeDISendableScope_Gadget.inner_serviceBuilder_Sendable_Values()))
				        self.init(inner: inner)
				    }
				}

				public typealias __safeDI_Mid_Feature = Feature

				extension Feature {
				    public enum __safeDI_Feature_48D1BBC130E19C16 {}
				}

				extension GadgetSeam {
				    public typealias __safeDI_GadgetBuilt = any Gadget

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_GadgetCarrier_GadgetHolder<__safeDI_Built> {
				        public let gadget: () -> __safeDI_Built

				        public init(gadget: @escaping () -> __safeDI_Built) {
				            self.gadget = gadget
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_GadgetSendableCarrier<__safeDI_Built>: Sendable {
				        public let holderBuilder: @Sendable () -> __safeDI_GadgetCarrier_GadgetHolder<__safeDI_Built>

				        public init(holderBuilder: @escaping @Sendable () -> __safeDI_GadgetCarrier_GadgetHolder<__safeDI_Built>) {
				            self.holderBuilder = holderBuilder
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_gadgetSendableBuilder: __safeDI_GadgetSendableCarrier<__safeDI_GadgetBuilt>) {
				        @inline(never) @Sendable nonisolated func __safeDI_holderBuilder(up: __safeDI_GadgetCarrier_GadgetHolder<any Gadget>) -> GadgetHolder {
				            let gadget: any Gadget = up.gadget()
				            return GadgetHolder(gadget: gadget)
				        }
				        let holderBuilder = SendableInstantiator<GadgetHolder> {
				            __safeDI_holderBuilder(up: __safeDI_gadgetSendableBuilder.holderBuilder())
				        }
				        self.init(holderBuilder: holderBuilder)
				    }
				}

				public typealias __safeDI_Mid_GadgetSeam = GadgetSeam

				extension GadgetSeam {
				    public enum __safeDI_GadgetSeam_DE6E94D5EE83F41C {}
				}
				"""],
				"Up": ["Up.swift": """
				extension Inner {
				    public typealias __safeDI_ServiceBuilt = any Service

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
				        public let service: () -> __safeDI_Built

				        public init(service: @escaping () -> __safeDI_Built) {
				            self.service = service
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
				        let service: any Service = __safeDI_serviceBuilder.service()
				        self.init(service: service)
				    }
				}

				public typealias __safeDI_Up_Inner = Inner

				extension Inner {
				    public enum __safeDI_Inner_99BD917DA5EDFC3D {}
				}
				"""],
			],
			inline: Self.fulfillingSeamModules(liveGadgetInMid: true, gadgetPlace: "sendableBuilder"),
			probes: [DifferentialValueProbe("Root()")],
		)
	}

	// MARK: Fixtures

	/// `Inner { service: any Service }` in `Up`; in `Mid`, `Feature { inner: Inner }` and `GadgetSeam: Service { gadget: any Gadget }`,
	/// both seams; only `App` fills `Gadget`.
	/// `Feature`'s seam `Inner`, which binds `up`, then `screenBuilder`, whose `Screen` forwards `id` and holds
	/// `service: any Service`, then `service`; `Middle`'s seam `Outer`, which calls `Inner` and fills `Service` with
	/// `DefaultService`, which reads `up` and holds `gadget: any Gadget`, which `App` fills with `LiveGadget`, or `Middle`
	/// where `liveGadgetInMiddle`.
	private static func upLabelModules(liveGadgetInMiddle: Bool) -> [ModuleFixture] {
		let liveGadget = SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let tag: Tag"])
		let feature = [
			"public protocol Service {}\npublic protocol Gadget {}",
			seamFixtureType(named: "Up", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Screen", declarations: ["@Forwarded public let id: Int", "@Instantiated public let service: any Service"]),
			seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let up: Up", "@Instantiated public let screenBuilder: Instantiator<Screen>", "@Instantiated public let service: any Service"]),
		]
		var middle = [
			seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Received public let up: Up", "@Instantiated public let gadget: any Gadget"]),
			seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"]),
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"])]
		if liveGadgetInMiddle {
			middle.append(liveGadget)
		} else {
			app.insert(liveGadget, at: 0)
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// `gadgetPlace` is `nil` for `GadgetSeam`'s plain place `gadget`, `"sendableWrapper"` for `gadget` held in a
	/// `SendableLazilyInstantiated`, `"sendableBuilder"` for `gadget` on `GadgetHolder`, which `GadgetSeam` builds through
	/// a `SendableInstantiator`, and `"sendableFill"` for the plain place with `Inner` holding `service` in a
	/// `SendableLazilyInstantiated`, so the fill that builds `GadgetSeam` is `@Sendable`.
	private static func fulfillingSeamModules(liveGadgetInMid: Bool = false, gadgetPlace: String? = nil) -> [ModuleFixture] {
		let sendable = gadgetPlace == nil ? "" : ", Sendable"
		let liveGadget = """
		@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
		public final class LiveGadget: Instantiable, Gadget {
		    public init() {}
		}
		"""
		let up = [
			"public protocol Service: AnyObject\(sendable) {}",
			"public protocol Gadget: AnyObject\(sendable) {}",
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: [gadgetPlace == "sendableFill" ? "@Instantiated public let service: SendableLazilyInstantiated<any Service>" : "@Instantiated public let service: any Service"]),
		]
		let gadgetSeam = switch gadgetPlace {
		case "sendableWrapper":
			"""
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Service.self])
			public final class GadgetSeam: Instantiable, Service {
			    public init(gadget: SendableLazilyInstantiated<any Gadget>) { self.gadget = gadget }
			    @Instantiated public let gadget: SendableLazilyInstantiated<any Gadget>
			}
			"""
		case "sendableBuilder":
			"""
			@Instantiable
			public final class GadgetHolder: Instantiable, Sendable {
			    public init(gadget: any Gadget) { self.gadget = gadget }
			    @Instantiated public let gadget: any Gadget
			}

			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Service.self])
			public final class GadgetSeam: Instantiable, Service {
			    public init(holderBuilder: SendableInstantiator<GadgetHolder>) { self.holderBuilder = holderBuilder }
			    @Instantiated public let holderBuilder: SendableInstantiator<GadgetHolder>
			}
			"""
		default:
			"""
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Service.self])
			public final class GadgetSeam: Instantiable, Service {
			    public init(gadget: any Gadget) { self.gadget = gadget }
			    @Instantiated public let gadget: any Gadget
			}
			"""
		}
		var mid = [
			seamFixtureType(named: "Feature", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let inner: Inner"]),
			gadgetSeam,
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let feature: Feature"])]
		if liveGadgetInMid {
			mid.append(liveGadget)
		} else {
			app.insert(liveGadget, at: 0)
		}
		return [
			ModuleFixture(name: "Up", packageName: "Shop", swiftFileContent: up),
			ModuleFixture(name: "Mid", packageName: "Shop", swiftFileContent: mid.map { "import Up\n\n" + $0 }, dependencies: ["Up"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Mid\nimport Up\n\n" + $0 }, dependencies: ["Up", "Mid"]),
		]
	}

	/// `fulfillingSeamModules()` with `GadgetSeam` in `Gear`, a module between `Up` and `Mid`, where it also instantiates
	/// `widget: any Widget`: `Mid`, which fills `Inner`'s `service` with `GadgetSeam`, fills `widget` with `LiveWidget` and
	/// passes `gadget` up to `App`, which fills it with `LiveGadget`. With `fulfillersInGear`, both fulfillers are in `Gear`,
	/// where `GadgetSeam` builds them.
	private static func fulfillingSeamWithWidgetModules(fulfillersInGear: Bool = false) -> [ModuleFixture] {
		let liveGadget = """
		@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
		public final class LiveGadget: Instantiable, Gadget {
		    public init() {}
		}
		"""
		let liveWidget = """
		@Instantiable(fulfillingAdditionalTypes: [Widget.self])
		public final class LiveWidget: Instantiable, Widget {
		    public init() {}
		}
		"""
		let up = [
			"public protocol Service: AnyObject {}",
			"public protocol Gadget: AnyObject {}",
			"public protocol Widget: AnyObject {}",
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let service: any Service"]),
		]
		var gear = [
			"""
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Service.self])
			public final class GadgetSeam: Instantiable, Service {
			    public init(gadget: any Gadget, widget: any Widget) {
			        self.gadget = gadget
			        self.widget = widget
			    }

			    @Instantiated public let gadget: any Gadget
			    @Instantiated public let widget: any Widget
			}
			""",
		]
		var mid = [seamFixtureType(named: "Feature", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let inner: Inner"])]
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let feature: Feature"])]
		if fulfillersInGear {
			gear += [liveGadget, liveWidget]
		} else {
			mid.insert(liveWidget, at: 0)
			app.insert(liveGadget, at: 0)
		}
		return [
			ModuleFixture(name: "Up", packageName: "Shop", swiftFileContent: up),
			ModuleFixture(name: "Gear", packageName: "Shop", swiftFileContent: gear.map { "import Up\n\n" + $0 }, dependencies: ["Up"]),
			ModuleFixture(name: "Mid", packageName: "Shop", swiftFileContent: mid.map { "import Gear\nimport Up\n\n" + $0 }, dependencies: ["Up", "Gear"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Gear\nimport Mid\nimport Up\n\n" + $0 }, dependencies: ["Up", "Gear", "Mid"]),
		]
	}

	/// `Hub`, a seam, opens `First` and `Second`, which reach each other through a tangle of cycles (`Second` opens `Fourth`,
	/// which opens `Third`, which opens `First`; `First` opens `Last` and `Second`), each instantiating `tracker: any Tracker`, which `Feature`
	/// does not fulfill; `Last` opens `Leaf`, a seam whose hole `Last` passes up. The tree reaches `Last` on more paths
	/// than the world's routes count, each reading `Leaf`'s builder through the same parent. `App` fills `tracker` with
	/// `LiveTracker`, which receives `service`.
	private static func passedUpThroughTangleModules(liveTrackerInFeature: Bool = false) -> [ModuleFixture] {
		let liveTracker = """
		@Instantiable(fulfillingAdditionalTypes: [(any Tracker).self])
		public final class LiveTracker: Instantiable, Tracker {
		    public init(service: Service) { self.service = service }
		    @Received public let service: Service
		}
		"""
		let screen = { (name: String, isSeam: Bool, builders: [String]) in
			seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: ["@Instantiated public let tracker: any Tracker", "@Received public let service: Service"] + builders.map { "@Instantiated public let \($0.prefix(1).lowercased() + $0.dropFirst())Builder: Instantiator<\($0)>" })
		}
		var feature = [
			"public protocol Tracker: AnyObject {}",
			seamFixtureType(named: "Service", isFinalClass: true, declarations: []),
			screen("Leaf", true, []),
			screen("Hub", true, ["Third", "Second"]),
			screen("Second", false, ["Fourth"]),
			screen("Third", false, ["First"]),
			screen("First", false, ["Last", "Second"]),
			screen("Fourth", false, ["Third"]),
			screen("Last", false, ["Leaf"]),
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let service: Service", "@Instantiated public let hub: Hub"])]
		if liveTrackerInFeature {
			feature.append(liveTracker)
		} else {
			app.insert(liveTracker, at: 0)
		}
		return Self.modules(feature: feature, app: app)
	}

	/// `Inner` builds `Detail`, which receives `logger` and instantiates `api: any Api`; `Outer` instantiates `logger` and calls
	/// `Inner`, passing the hole up; `App` fills it with `LiveApi`, which receives `logger`.
	private static func passedUpLoggerModules(rootDeclarations: [String], liveApiInFeature: Bool = false) -> [ModuleFixture] {
		let liveApi = """
		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class LiveApi: Instantiable, Api {
		    public init(logger: Logger) { self.logger = logger }
		    @Received public let logger: Logger
		}
		"""
		var feature = [
			"public protocol Api: AnyObject {}",
			"""
			@Instantiable
			public final class Logger: Instantiable { public init() {} }
			""",
			"""
			@Instantiable
			public final class Detail: Instantiable {
			    public init(logger: Logger, api: any Api) { self.logger = logger; self.api = api }
			    @Received public let logger: Logger
			    @Instantiated public let api: any Api
			}
			""",
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let detail: Detail"]),
			seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let inner: Inner"]),
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: rootDeclarations)]
		if liveApiInFeature {
			feature.append(liveApi)
		} else {
			app.insert(liveApi, at: 0)
		}
		return Self.modules(feature: feature, app: app)
	}

	/// `Outer` declares `logger` lazily and calls `Inner`, whose `Detail` instantiates `api: any Api` before it receives
	/// `logger` through an instantiator, so `Inner` takes it as a parameter; `App` fills `api` with a `LiveApi` whose `Job`,
	/// built through `jobBuilder`, receives `logger`. `Logger` is stamped with the order it is created in.
	private static func passedUpLazyLoggerModules(liveApiInFeature: Bool = false) -> [ModuleFixture] {
		let liveApi = [
			"""
			@Instantiable
			public final class Job: Instantiable {
			    public init(logger: Logger) { self.logger = logger }
			    @Received public let logger: Logger
			}
			""",
			"""
			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class LiveApi: Instantiable, Api {
			    public init(jobBuilder: Instantiator<Job>) { self.jobBuilder = jobBuilder }
			    @Instantiated public let jobBuilder: Instantiator<Job>
			}
			""",
		]
		var feature = [
			"public protocol Api: AnyObject {}\n\n" + DifferentialValueCreationStamp.counterDeclaration(named: "Stamp"),
			"""
			@Instantiable
			public final class Logger: Instantiable {
			    \(DifferentialValueCreationStamp.property(counterNamed: "Stamp"))

			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(logger: Logger) { self.logger = logger }
			    @Received public let logger: Logger
			}
			""",
			"""
			@Instantiable
			public final class Detail: Instantiable {
			    public init(api: any Api, readerBuilder: Instantiator<Reader>) { self.api = api; self.readerBuilder = readerBuilder }
			    @Instantiated public let api: any Api
			    @Instantiated public let readerBuilder: Instantiator<Reader>
			}
			""",
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let detail: Detail"]),
			seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let logger: LazilyInstantiated<Logger>", "@Instantiated public let inner: Inner"]),
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let outer: Outer"])]
		if liveApiInFeature {
			feature += liveApi
		} else {
			app.insert(contentsOf: liveApi, at: 0)
		}
		return Self.modules(feature: feature, app: app)
	}

	/// `Outer` (a seam) declares `logger` and calls `Inner` (a seam), whose `Detail` receives it, so `Inner` takes it as a
	/// parameter, and whose call of `Nest`, a seam of `Session`, fills `Nest`'s hole with `NestImpl`, whose `api: any Api` only
	/// `App` fills, with a `LiveApi` that receives `logger`. `App`'s root declares a `logger` of its own.
	private static func passedUpPlaceInsideFillModules(liveApiInFeature: Bool = false) -> [ModuleFixture] {
		let liveApi = """
		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class LiveApi: Instantiable, Api {
		    public init(logger: Logger) { self.logger = logger }
		    @Received public let logger: Logger
		}
		"""
		let session = [
			"public protocol Service: AnyObject {}",
			seamFixtureType(named: "Nest", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let service: any Service"]),
		]
		var feature = [
			"public protocol Api: AnyObject {}\n\n" + DifferentialValueCreationStamp.counterDeclaration(named: "Stamp"),
			"""
			@Instantiable
			public final class Logger: Instantiable {
			    \(DifferentialValueCreationStamp.property(counterNamed: "Stamp"))

			    public init() {}
			}
			""",
			seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received public let logger: Logger"]),
			"""
			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class NestImpl: Instantiable, Service {
			    public init(api: any Api) { self.api = api }
			    @Instantiated public let api: any Api
			}
			""",
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let detail: Detail", "@Instantiated public let nest: Nest"]),
			seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let inner: Inner"]),
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let outer: Outer"])]
		if liveApiInFeature {
			feature.append(liveApi)
		} else {
			app.insert(liveApi, at: 0)
		}
		return [
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature.map { "import Session\n\n" + $0 }, dependencies: ["Session"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Session\n\n" + $0 }, dependencies: ["Session", "Feature"]),
		]
	}

	/// `Outer` instantiates `logger` and calls `Middle`, which instantiates `tag` and calls `Inner`, whose `Detail` receives
	/// both, `tag` only if available, and instantiates `api: any Api`, which only `App` fills, with a `LiveApi` that receives
	/// both the same way. Where `lazyOrigins`, `Outer` and `Middle` declare them lazily, and `Logger` and `Tag` are stamped
	/// with the order they are created in.
	private static func twoLevelPassUpModules(liveApiInFeature: Bool = false, lazyOrigins: Bool = false) -> [ModuleFixture] {
		let liveApi = """
		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class LiveApi: Instantiable, Api {
		    public init(logger: Logger, tag: Tag?) { self.logger = logger; self.tag = tag }
		    @Received public let logger: Logger
		    @Received(onlyIfAvailable: true) public let tag: Tag?
		}
		"""
		let stamp = lazyOrigins ? "\n    \(DifferentialValueCreationStamp.property(counterNamed: "Stamp"))\n\n    " : " "
		var feature = [
			lazyOrigins ? "public protocol Api: AnyObject {}\n\n" + DifferentialValueCreationStamp.counterDeclaration(named: "Stamp") : "public protocol Api: AnyObject {}",
			"""
			@Instantiable
			public final class Logger: Instantiable {\(stamp)public init() {}\(lazyOrigins ? "\n" : " ")}
			""",
			"""
			@Instantiable
			public final class Tag: Instantiable {\(stamp)public init() {}\(lazyOrigins ? "\n" : " ")}
			""",
			"""
			@Instantiable
			public final class Detail: Instantiable {
			    public init(logger: Logger, tag: Tag?, api: any Api) { self.logger = logger; self.tag = tag; self.api = api }
			    @Received public let logger: Logger
			    @Received(onlyIfAvailable: true) public let tag: Tag?
			    @Instantiated public let api: any Api
			}
			""",
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			seamFixtureType(named: "Middle", isSeam: true, isFinalClass: true, declarations: [lazyOrigins ? "@Instantiated public let tag: LazilyInstantiated<Tag>" : "@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"]),
			seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: [lazyOrigins ? "@Instantiated public let logger: LazilyInstantiated<Logger>" : "@Instantiated public let logger: Logger", "@Instantiated public let middle: Middle"]),
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let tag: Tag", "@Instantiated public let outer: Outer"])]
		if liveApiInFeature {
			feature.append(liveApi)
		} else {
			app.insert(liveApi, at: 0)
		}
		return Self.modules(feature: feature, app: app)
	}

	/// `Inner { api: any Api }` in `Feature`, called by `Outer` in `Middle` through `outerDeclaration` (and by `Top`, which calls
	/// `Outer`, where `top` says so); only `App` fills `Api`.
	private static func handedOnModules(outerDeclaration: String, isSendable: Bool = false, top: Bool = false, liveApiInFeature: Bool = false) -> [ModuleFixture] {
		let api = isSendable ? "public protocol Api: Sendable {}" : "public protocol Api {}"
		let liveApi = """
		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public struct LiveApi: Instantiable, Api {
		    public init() {}
		}
		"""
		var feature = [api, seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let api: any Api"])]
		var middle = [seamFixtureType(named: "Outer", isSeam: true, declarations: [outerDeclaration])]
		if top {
			middle.append(seamFixtureType(named: "Top", isSeam: true, declarations: ["@Instantiated public let outer: Outer"]))
		}
		var app = [seamFixtureType(named: "Root", isRoot: true, declarations: [top ? "@Instantiated public let top: Top" : "@Instantiated public let outer: Outer"])]
		if liveApiInFeature {
			feature.append(liveApi)
		} else {
			app.insert(liveApi, at: 0)
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// `Inner { api: any Api }` in `Feature`; in `Middle`, `Outer { first: First; second: Second }`, a seam, whose `First`
	/// and `Second` each build `shared: Shared`, which builds `inner: Inner`; only `App` fills `Api`, unless
	/// `liveApiInFeature`.
	private static func sharedCallerModules(liveApiInFeature: Bool = false) -> [ModuleFixture] {
		let liveApi = """
		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public struct LiveApi: Instantiable, Api {
		    public init() {}
		}
		"""
		var feature = ["public protocol Api {}", seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let api: any Api"])]
		let middle = [
			seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
			seamFixtureType(named: "First", declarations: ["@Instantiated public let shared: Shared"]),
			seamFixtureType(named: "Second", declarations: ["@Instantiated public let shared: Shared"]),
			seamFixtureType(named: "Shared", declarations: ["@Instantiated public let inner: Inner"]),
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"])]
		if liveApiInFeature {
			feature.append(liveApi)
		} else {
			app.insert(liveApi, at: 0)
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// `Inner { api: any Api }` in `Feature`; in `Middle`, `Outer { a: A; b: B }`, where `A` and `B` each build `C`, which
	/// builds `inner: Inner`; only `App` fills `Api` unless `liveApiInFeature`.
	private static func twoPathModules(liveApiInFeature: Bool = false) -> [ModuleFixture] {
		let liveApi = """
		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public struct LiveApi: Instantiable, Api {
		    public init() {}
		}
		"""
		var feature = ["public protocol Api {}", seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let api: any Api"])]
		let middle = [
			seamFixtureType(named: "C", declarations: ["@Instantiated public let inner: Inner"]),
			seamFixtureType(named: "A", declarations: ["@Instantiated public let c: C"]),
			seamFixtureType(named: "B", declarations: ["@Instantiated public let c: C"]),
			seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let a: A", "@Instantiated public let b: B"]),
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"])]
		if liveApiInFeature {
			feature.append(liveApi)
		} else {
			app.insert(liveApi, at: 0)
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// `Home { api: any Api; screenBuilder: Instantiator<Screen> }`, a seam, whose `Screen` builds `Home` again through
	/// `homeBuilder: Instantiator<Home>`; only `App` fills `Api`.
	private static func reenteringModules(liveApiInFeature: Bool = false) -> [ModuleFixture] {
		let liveApi = """
		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class LiveApi: Instantiable, Api {
		    public init() {}
		}
		"""
		var feature = [
			"public protocol Api: AnyObject {}",
			seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let api: any Api", "@Instantiated public let screenBuilder: Instantiator<Screen>"]),
			seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated public let homeBuilder: Instantiator<Home>"]),
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let home: Home"])]
		if liveApiInFeature {
			feature.append(liveApi)
		} else {
			app.insert(liveApi, at: 0)
		}
		return Self.modules(feature: feature, app: app)
	}

	/// `Inner { service: any Service }` in `Feature`; in `Middle`, `Outer { tag; inner: Inner }` and `DefaultService`, which
	/// receives `logger`, instantiates its own `logger` before, and holds `gadget: any Gadget`, which only `App` fills, with a
	/// `LiveGadget` that receives `tag` and `logger`.
	private static func carriedModules(isSendable: Bool = false, fulfillersInFeature: Bool = false, holdsWidget: Bool = false) -> [ModuleFixture] {
		let sendable = isSendable ? ", Sendable" : ""
		let defaultService = holdsWidget ? """
		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Instantiable, Service {
		    public init(logger: Logger, gadget: any Gadget, widget: any Widget) { self.logger = logger; self.gadget = gadget; self.widget = widget }
		    @Instantiated public let logger: Logger
		    @Instantiated public let gadget: any Gadget
		    @Instantiated public let widget: any Widget
		}
		""" : """
		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Instantiable, Service {
		    public init(logger: Logger, gadget: any Gadget) { self.logger = logger; self.gadget = gadget }
		    @Instantiated public let logger: Logger
		    @Instantiated public let gadget: any Gadget
		}
		"""
		let liveWidget = """
		@Instantiable(fulfillingAdditionalTypes: [Widget.self])
		public final class LiveWidget: Instantiable, Widget {
		    public init(tag: Tag, logger: Logger) { self.tag = tag; self.logger = logger }
		    @Received public let tag: Tag
		    @Received public let logger: Logger
		}
		"""
		// Inside the `@Sendable` function that builds `Inner`, a fill reads only what that function binds.
		let liveGadget = isSendable ? """
		@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
		public final class LiveGadget: Instantiable, Gadget {
		    public init(logger: Logger) { self.logger = logger }
		    @Received public let logger: Logger
		}
		""" : """
		@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
		public final class LiveGadget: Instantiable, Gadget {
		    public init(tag: Tag, logger: Logger) { self.tag = tag; self.logger = logger }
		    @Received public let tag: Tag
		    @Received public let logger: Logger
		}
		"""
		var feature = [
			"public protocol Service: AnyObject\(sendable) {}",
			"public protocol Gadget: AnyObject\(sendable) {}",
			"""
			@Instantiable
			public final class Logger: Instantiable\(sendable) { public init() {} }
			""",
			"""
			@Instantiable
			public final class Tag: Instantiable\(sendable) { public init() {} }
			""",
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let service: any Service"], conformances: sendable),
		]
		if holdsWidget {
			feature.insert("public protocol Widget: AnyObject\(sendable) {}", at: 2)
		}
		var middle = [seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let tag: Tag", isSendable ? "@Instantiated public let innerBuilder: SendableInstantiator<Inner>" : "@Instantiated public let inner: Inner"])]
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let outer: Outer"])]
		let liveFulfillers = holdsWidget ? [liveGadget, liveWidget] : [liveGadget]
		if fulfillersInFeature {
			feature += [defaultService] + liveFulfillers
		} else {
			middle.insert(defaultService, at: 0)
			app.insert(contentsOf: liveFulfillers, at: 0)
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	/// Three seams deep: `Inner { navigator; innermost: Innermost }` and `Innermost { logger; detailBuilder: Instantiator<Detail> }`
	/// in `Feature`, `Detail { service: any Service }`; in `Middle`, `Outer { tag; inner: Inner }` and `DefaultService`, which
	/// receives `logger` and holds `gadget: any Gadget`, which only `App` fills, with a `LiveGadget` that receives `tag` and
	/// `logger`.
	private static func deepModules(fulfillersInFeature: Bool = false) -> [ModuleFixture] {
		let defaultService = """
		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Instantiable, Service {
		    public init(logger: Logger, gadget: any Gadget) { self.logger = logger; self.gadget = gadget }
		    @Received public let logger: Logger
		    @Instantiated public let gadget: any Gadget
		}
		"""
		let liveGadget = """
		@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
		public final class LiveGadget: Instantiable, Gadget {
		    public init(tag: Tag, logger: Logger) { self.tag = tag; self.logger = logger }
		    @Received public let tag: Tag
		    @Received public let logger: Logger
		}
		"""
		var feature = [
			"public protocol Service: AnyObject {}",
			"public protocol Gadget: AnyObject {}",
			"""
			@Instantiable
			public final class Navigator: Instantiable { public init() {} }
			""",
			"""
			@Instantiable
			public final class Logger: Instantiable { public init() {} }
			""",
			"""
			@Instantiable
			public final class Tag: Instantiable { public init() {} }
			""",
			seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated public let service: any Service"]),
			seamFixtureType(named: "Innermost", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let navigator: Navigator", "@Instantiated public let innermost: Innermost"]),
		]
		var middle = [seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"])]
		var app = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let outer: Outer"])]
		if fulfillersInFeature {
			feature += [defaultService, liveGadget]
		} else {
			middle.insert(defaultService, at: 0)
			app.insert(liveGadget, at: 0)
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}

	private static func modules(feature: [String], app: [String]) -> [ModuleFixture] {
		SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app)
	}

	/// Expects each module's generated files to equal `expected`, every module to compile, and the values `probes` describe to
	/// equal those of `inline`, the same graph with every fulfiller where the seams can build it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectOutput(
		of modules: [ModuleFixture],
		_ expected: [String: [String: String]],
		inline: [ModuleFixture],
		probes: [DifferentialValueProbe],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		try await expectOutput(of: modules, { _ in expected }, inline: inline, probes: probes, sourceLocation: sourceLocation)
	}

	/// As above, with the expected files of each module given the run's output, for a literal that names a fixture's path.
	private mutating func expectOutput(
		of modules: [ModuleFixture],
		_ expectedGivenOutput: (MultiModuleTestOutput) throws -> [String: [String: String]],
		inline: [ModuleFixture],
		probes: [DifferentialValueProbe],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		for (moduleName, files) in try expectedGivenOutput(output) {
			#expect(output.modules[moduleName]?.generatedFiles == files.mapValues { generatedFileHeader + $0 }, sourceLocation: sourceLocation)
		}
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation, sourceLocation: sourceLocation)
		#expect(compilation.modules.map(\.exitCode) == output.moduleNames.map { _ in 0 }, sourceLocation: sourceLocation)
		for module in compilation.modules where module.exitCode != 0 {
			Issue.record(Comment(rawValue: module.standardError), sourceLocation: sourceLocation)
		}
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inline, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inline),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// `Inner`, in `Base`, holds the place `api`; `Middle`, in `Mid`, calls `Inner` and passes the place up; `Outer`, in `App`,
	/// calls `Middle` and passes it up again. `App` lists only `Mid`: its view carries `Base`'s seam signatures, or, where
	/// views refer to modules, as Bazel's do, the run is told of `Base`'s own file. Either way `Outer` takes the builder of
	/// `api` that `Inner` holds.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesPlaceOfSeamTwoModulesBeneath_whenRunIsHandedOnlyTheMiddleModulesFile(viewsReferToModules: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: [
					"public protocol Api: AnyObject {}",
					"""
					@Instantiable
					public final class Detail: Instantiable {
					    public init(api: any Api) { self.api = api }
					    @Instantiated public let api: any Api
					}
					""",
					seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"]),
				]),
				ModuleFixture(name: "Mid", packageName: "Shop", swiftFileContent: [
					"import Base\n\n" + seamFixtureType(named: "Middle", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let inner: Inner"]),
				], dependencies: ["Base"]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"import Mid\n\n" + seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let middle: Middle"]),
				], dependencies: ["Mid"]),
			],
			integration: .moduleInfo,
			modulesBeneath: viewsReferToModules ? { $0 } : nil,
			viewsReferToModules: viewsReferToModules,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(Mid)
		import Mid
		#endif

		extension Outer {
		    public typealias __safeDI_ApiBuilt = any Api

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let middle: __safeDI_Mid_Middle.__safeDI_ApiCarrier<__safeDI_Built>

		        public init(middle: __safeDI_Mid_Middle.__safeDI_ApiCarrier<__safeDI_Built>) {
		            self.middle = middle
		        }
		    }

		    // SafeDI counts `Api` as `public`: no module it reads declares it narrower. If `Api` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
		        @inline(never) func __safeDI_middle(up: __safeDI_Mid_Middle.__safeDI_ApiCarrier<any Api>) -> Middle {
		            _ = Middle.__safeDI_Middle_28D5FFE7A9EFA484.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Middle(__safeDI_apiBuilder: up)
		        }
		        let middle: Middle = __safeDI_middle(up: __safeDI_apiBuilder.middle)
		        self.init(middle: middle)
		    }
		}

		public typealias __safeDI_App_Outer = Outer

		extension Outer {
		    public enum __safeDI_Outer_06E5DAFD17485ECE {}
		}
		"""])
	}

	private var filesToDelete: [URL]
}
