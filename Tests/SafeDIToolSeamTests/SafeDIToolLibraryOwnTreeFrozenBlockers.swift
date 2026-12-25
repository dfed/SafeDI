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

/// Frozen apps of the closing run with a library type whose generated initializer once didn’t compile or was refused, by seed, written as
/// `libraryOwnTreeFrozenApps` are.
let libraryOwnTreeFrozenBlockers: [String: [FrozenAppModule]] = [
	"200605": [
		FrozenAppModule(name: "ClosingProbe", packageName: "probe", runsSafeDI: false, dependencies: [], files: ["ClosingProbe.swift": closingProbeSource]),
		FrozenAppModule(name: "Billing", packageName: "kit", runsSafeDI: true, dependencies: ["ClosingProbe"], files: ["HazelToken.swift": #"""
		import SafeDI
		import ClosingProbe

		public struct HazelToken: Probed, Sendable {
		    public init() {}
		    public let probe = Probe("HazelToken")
		}
		"""#, "IndigoPanel.swift": #"""
		import ClosingProbe
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [NimbusProviding.self])
		public final class IndigoPanel: NimbusProviding, Instantiable, Probed {
		    public init(indigoPanelBuilder: SendableInstantiator<IndigoPanel>, wharfTrackerBuilder: SendableErasedInstantiator<(identifier: [String], title: Bool), WharfTracker>, wharfProvidingBuilder: ErasedInstantiator<(), any WharfProviding>) {
		        self.indigoPanelBuilder = indigoPanelBuilder
		        self.wharfTrackerBuilder = wharfTrackerBuilder
		        self.wharfProvidingBuilder = wharfProvidingBuilder
		        self.probe = Probe("IndigoPanel", [.builder("indigoPanelBuilder", { indigoPanelBuilder.instantiate() }), .builder("wharfTrackerBuilder", { wharfTrackerBuilder.instantiate((identifier: [Recorder.text("identifier")], title: Recorder.flag("title"))) }), .builder("wharfProvidingBuilder", { wharfProvidingBuilder.instantiate() })])
		    }
		    @Received let indigoPanelBuilder: SendableInstantiator<IndigoPanel>
		    @Received let wharfTrackerBuilder: SendableErasedInstantiator<(identifier: [String], title: Bool), WharfTracker>
		    @Instantiated(fulfilledByType: "ZincService") let wharfProvidingBuilder: ErasedInstantiator<(), any WharfProviding>
		    public let probe: Probe
		    private var visits = 0
		}
		"""#, "WharfProviding.swift": #"""
		import ClosingProbe
		import SafeDI

		public protocol WharfProviding: Sendable {}
		"""#, "NimbusProviding.swift": #"""
		import SafeDI
		import ClosingProbe

		public protocol NimbusProviding {}
		"""#, "AcornEngine.swift": #"""
		import SafeDI
		import ClosingProbe

		@MeadowActor
		@Instantiable
		public final class AcornEngine: Instantiable, Probed {
		    public init(ratio: Double = 0.5) {
		        self.ratio = ratio
		        self.probe = Probe("AcornEngine", [.value("ratio", ratio)])
		    }
		    private let ratio: Double
		    public nonisolated let probe: Probe
		}
		"""#, "BasaltDetecting.swift": #"""
		import ClosingProbe
		import SafeDI

		public protocol BasaltDetecting: Sendable {}
		"""#, "MeadowActor.swift": #"""
		import ClosingProbe
		import SafeDI

		@globalActor
		public actor MeadowActor {
		    public static let shared = MeadowActor()
		}
		"""#, "WharfTracker.swift": #"""
		import SafeDI
		import ClosingProbe

		@Instantiable(generateDependencyTree: true)
		public final class WharfTracker: Instantiable, Probed {
		    @Forwarded let title: Bool
		    @Instantiated(onlyIfAvailable: true) let basaltDetecting: (any BasaltDetecting)?
		    @Forwarded let identifier: [String]
		    @Received let wharfTrackerBuilder: SendableErasedInstantiator<(identifier: [String], title: Bool), WharfTracker>
		    @Received let indigoPanelBuilder: SendableInstantiator<IndigoPanel>
		    public init(title: Bool, basaltDetecting: (any BasaltDetecting)?, identifier: [String], wharfTrackerBuilder: SendableErasedInstantiator<(identifier: [String], title: Bool), WharfTracker>, indigoPanelBuilder: SendableInstantiator<IndigoPanel>) {
		        self.title = title
		        self.basaltDetecting = basaltDetecting
		        self.identifier = identifier
		        self.wharfTrackerBuilder = wharfTrackerBuilder
		        self.indigoPanelBuilder = indigoPanelBuilder
		        self.probe = Probe("WharfTracker", [.value("title", title), .value("basaltDetecting", basaltDetecting), .value("identifier", identifier), .builder("wharfTrackerBuilder", { wharfTrackerBuilder.instantiate((identifier: [Recorder.text("identifier")], title: Recorder.flag("title"))) }), .builder("indigoPanelBuilder", { indigoPanelBuilder.instantiate() })])
		    }
		    public let probe: Probe
		    private var visits = 0
		}
		"""#]),
		FrozenAppModule(name: "Sharing", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Billing"], files: ["FlintApi.swift": #"""
		import SafeDI
		import Billing
		import ClosingProbe

		package protocol FlintApi: Sendable {}

		package enum JadeSpace {
		    @Instantiable
		    package actor NectarCache: Instantiable, Probed {
		        @Instantiated let prairieClientBuilder: SendableInstantiator<PrairieClient>
		        package init(prairieClientBuilder: SendableInstantiator<PrairieClient>, onFinish: @escaping @Sendable () -> Void = {}, style: JadeSpace.NectarCache.Style = JadeSpace.NectarCache.Style.plain) {
		            self.prairieClientBuilder = prairieClientBuilder
		            self.onFinish = onFinish
		            self.style = style
		            self.probe = Probe("NectarCache", [.builder("prairieClientBuilder", { prairieClientBuilder.instantiate(Recorder.sample("hazelToken") { HazelToken() }) }), .closure("onFinish", { onFinish(); return "called" }), .value("style", style)])
		        }
		        private let onFinish: @Sendable () -> Void
		        private let style: JadeSpace.NectarCache.Style
		        package nonisolated let probe: Probe
		        package enum Style: Sendable {
		            case plain, loud
		        }
		    }
		}

		package protocol Rippleing {}
		"""#, "Views/EchoApi.swift": #"""
		import SafeDI
		import ClosingProbe
		import Billing

		package protocol EchoApi: Sendable, AnyObject {}

		package protocol ThistleVending {}

		@MeadowActor
		@Instantiable(fulfillingAdditionalTypes: [EchoApi.self, WharfProviding.self])
		package final class ZincService: Instantiable, EchoApi, WharfProviding, Probed {
		    @Instantiated(fulfilledByType: "WharfTracker") let wharfTrackerBuilder: SendableErasedInstantiator<(identifier: [String], title: Bool), WharfTracker>
		    @Instantiated let indigoPanelBuilder: SendableInstantiator<IndigoPanel>
		    package nonisolated init(wharfTrackerBuilder: SendableErasedInstantiator<(identifier: [String], title: Bool), WharfTracker>, indigoPanelBuilder: SendableInstantiator<IndigoPanel>) {
		        self.wharfTrackerBuilder = wharfTrackerBuilder
		        self.indigoPanelBuilder = indigoPanelBuilder
		        self.probe = Probe("ZincService", [.builder("wharfTrackerBuilder", { wharfTrackerBuilder.instantiate((identifier: [Recorder.text("identifier")], title: Recorder.flag("title"))) }), .builder("indigoPanelBuilder", { indigoPanelBuilder.instantiate() })])
		    }
		    package nonisolated let probe: Probe
		}
		"""#, "Views/PrairieClient.swift": #"""
		import SafeDI
		import ClosingProbe
		import Billing

		@Instantiable(fulfillingAdditionalTypes: [Rippleing.self])
		package final class PrairieClient: Instantiable, Rippleing, Probed {
		    package init(sageQueueBuilder: SendableInstantiator<SaffronSpace.SageQueue>, prairieClientBuilder: SendableInstantiator<PrairieClient>, hazelToken: HazelToken, flintApi: any FlintApi, style: PrairieClient.Style = .plain) {
		        self.sageQueueBuilder = sageQueueBuilder
		        self.prairieClientBuilder = prairieClientBuilder
		        self.hazelToken = hazelToken
		        self.flintApi = flintApi
		        self.style = style
		        self.probe = Probe("PrairieClient", [.builder("sageQueueBuilder", { sageQueueBuilder.instantiate() }), .builder("prairieClientBuilder", { prairieClientBuilder.instantiate(Recorder.sample("hazelToken") { HazelToken() }) }), .value("hazelToken", hazelToken), .value("flintApi", flintApi), .value("style", style)])
		    }
		    @Received let sageQueueBuilder: SendableInstantiator<SaffronSpace.SageQueue>
		    @Received let prairieClientBuilder: SendableInstantiator<PrairieClient>
		    @Forwarded let hazelToken: HazelToken
		    @Received let flintApi: any FlintApi
		    private let style: PrairieClient.Style
		    package let probe: Probe
		    package enum Style: Sendable {
		        case plain, loud
		    }
		    private var visits = 0
		}

		package enum SaffronSpace {
		    @Instantiable
		    package struct SageQueue: Instantiable, Probed {
		        package init(sageQueueBuilder: SendableInstantiator<SaffronSpace.SageQueue>?) {
		            self.sageQueueBuilder = sageQueueBuilder
		            self.probe = Probe("SageQueue", [.builder("sageQueueBuilder", sageQueueBuilder.map { builder in { builder.instantiate() } })])
		        }
		        @Received(onlyIfAvailable: true) private let sageQueueBuilder: SendableInstantiator<SaffronSpace.SageQueue>?
		        package let probe: Probe
		    }
		}
		"""#]),
		FrozenAppModule(name: "Netting", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Billing", "Sharing"], files: ["Models/CedarSorter.swift": #"""
		import SafeDI
		import Billing
		import ClosingProbe
		import Sharing

		@Instantiable
		package struct CedarSorter: Instantiable, Probed {
		    @Received private let vesperFeedBuilder: SendableInstantiator<VesperFeed>
		    package init(vesperFeedBuilder: SendableInstantiator<VesperFeed>) {
		        self.vesperFeedBuilder = vesperFeedBuilder
		        self.probe = Probe("CedarSorter", [.builder("vesperFeedBuilder", { vesperFeedBuilder.instantiate() })])
		    }
		    package let probe: Probe
		}

		@Instantiable
		package final class ZincReader: Instantiable, Probed, Sendable {
		    package init(yarrowLedgerBuilder: SendableErasedInstantiator<(), any ThistleVending>, vesperFeedBuilder: SendableInstantiator<VesperFeed>) {
		        self.yarrowLedgerBuilder = yarrowLedgerBuilder
		        self.vesperFeedBuilder = vesperFeedBuilder
		        self.probe = Probe("ZincReader", [.builder("yarrowLedgerBuilder", { yarrowLedgerBuilder.instantiate() }), .builder("vesperFeedBuilder", { vesperFeedBuilder.instantiate() })])
		    }
		    @Instantiated(fulfilledByType: "YarrowLedger") private let yarrowLedgerBuilder: SendableErasedInstantiator<(), any ThistleVending>
		    @Received let vesperFeedBuilder: SendableInstantiator<VesperFeed>
		    package let probe: Probe
		}

		package protocol SaffronApi: AnyObject {}

		@Instantiable
		package actor DriftReader: Instantiable, Probed {
		    package init(emberHandler: @escaping EmberHandler, echoReader: EchoReader, isOpen: Int) {
		        self.emberHandler = emberHandler
		        self.echoReader = echoReader
		        self.isOpen = isOpen
		        self.probe = Probe("DriftReader", [.closure("emberHandler", { emberHandler() }), .value("echoReader", echoReader), .value("isOpen", isOpen)])
		    }
		    @Forwarded let emberHandler: EmberHandler
		    @Received private let echoReader: EchoReader
		    @Forwarded private let isOpen: Int
		    package nonisolated let probe: Probe
		}
		"""#, "Models/TypesExtra.swift": #"""
		import SafeDI
		import Sharing
		import ClosingProbe
		import Billing

		@Instantiable(fulfillingAdditionalTypes: [SaffronApi.self])
		package final class RavenWriter: Instantiable, SaffronApi, Probed {
		    @Instantiated private let nectarCacheBuilder: Instantiator<JadeSpace.NectarCache>
		    package init(nectarCacheBuilder: Instantiator<JadeSpace.NectarCache>) {
		        self.nectarCacheBuilder = nectarCacheBuilder
		        self.probe = Probe("RavenWriter", [.builder("nectarCacheBuilder", { nectarCacheBuilder.instantiate() })])
		    }
		    package let probe: Probe
		    private var visits = 0
		}

		package struct VesperFeed: Probed, Sendable {
		    package init(_ probe: Probe) {
		        self.probe = probe
		    }

		    package let probe: Probe
		}

		@Instantiable
		extension VesperFeed: Instantiable {
		    package static func instantiate(vesperFeedBuilder: SendableInstantiator<VesperFeed>) -> VesperFeed {
		        VesperFeed(Probe("VesperFeed", [.builder("vesperFeedBuilder", { vesperFeedBuilder.instantiate() })]))
		    }
		}
		"""#, "Types.swift": #"""
		import Billing
		import Sharing
		import ClosingProbe
		import SafeDI

		package final class EchoReader: Probed, Sendable {
		    package init(_ probe: Probe) {
		        self.probe = probe
		    }

		    package let probe: Probe
		}

		@Instantiable
		extension EchoReader: Instantiable {
		    package static func instantiate() -> EchoReader {
		        EchoReader(Probe("EchoReader", []))
		    }
		}

		package typealias EmberHandler = @Sendable () -> Int

		@MeadowActor
		@Instantiable(generateDependencyTree: true)
		package struct WillowMonitor: Instantiable, Probed {
		    package init(thistleVending: ThistleVending, hint: String? = nil) {
		        self.thistleVending = thistleVending
		        self.hint = hint
		        self.probe = Probe("WillowMonitor", [.value("thistleVending", thistleVending), .value("hint", hint)])
		    }
		    @Received let thistleVending: ThistleVending
		    private let hint: String?
		    package nonisolated let probe: Probe
		}
		"""#]),
		FrozenAppModule(name: "App", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Billing", "Sharing", "Netting"], files: ["Types.swift": #"""
		import SafeDI
		import Netting
		import Sharing
		import Billing
		import ClosingProbe

		protocol CedarVending {}

		@Instantiable
		final class VesperService: Instantiable, Probed {
		    @Instantiated let sageQueue: SaffronSpace.SageQueue
		    @Received let echoReader: EchoReader
		    @Instantiated(fulfilledByType: "JuniperLoader", erasedToConcreteExistential: true) let anyCedarVending: AnyCedarVending
		    @Received(onlyIfAvailable: true) private let vesperService: VesperService?
		    @Instantiated(fulfilledByType: "DriftReader") let driftReaderBuilder: ErasedInstantiator<(emberHandler: EmberHandler, isOpen: Int), DriftReader>
		    init(sageQueue: SaffronSpace.SageQueue, echoReader: EchoReader, anyCedarVending: AnyCedarVending, vesperService: VesperService?, driftReaderBuilder: ErasedInstantiator<(emberHandler: EmberHandler, isOpen: Int), DriftReader>) {
		        self.sageQueue = sageQueue
		        self.echoReader = echoReader
		        self.anyCedarVending = anyCedarVending
		        self.vesperService = vesperService
		        self.driftReaderBuilder = driftReaderBuilder
		        self.probe = Probe("VesperService", [.value("sageQueue", sageQueue), .value("echoReader", echoReader), .value("anyCedarVending", anyCedarVending), .value("vesperService", vesperService), .builder("driftReaderBuilder", { driftReaderBuilder.instantiate((emberHandler: { [number = Recorder.number("emberHandler")] in number }, isOpen: Recorder.number("isOpen"))) })])
		    }
		    let probe: Probe
		    private var visits = 0
		}

		@Instantiable
		final class YarrowLedger: Instantiable, ThistleVending, Probed, Sendable {
		    @Instantiated let ravenWriterBuilder: SendableInstantiator<RavenWriter>
		    @Instantiated let hazelLedger: HazelLedger
		    @Instantiated let sageQueueBuilder: SendableInstantiator<SaffronSpace.SageQueue>
		    @Received(fulfilledByDependencyNamed: "hazelLedger", ofType: HazelLedger.self) let flintApi: any FlintApi
		    init(ravenWriterBuilder: SendableInstantiator<RavenWriter>, hazelLedger: HazelLedger, sageQueueBuilder: SendableInstantiator<SaffronSpace.SageQueue>, flintApi: any FlintApi) {
		        self.ravenWriterBuilder = ravenWriterBuilder
		        self.hazelLedger = hazelLedger
		        self.sageQueueBuilder = sageQueueBuilder
		        self.flintApi = flintApi
		        self.probe = Probe("YarrowLedger", [.builder("ravenWriterBuilder", { ravenWriterBuilder.instantiate() }), .value("hazelLedger", hazelLedger), .builder("sageQueueBuilder", { sageQueueBuilder.instantiate() }), .value("flintApi", flintApi)])
		    }
		    let probe: Probe
		}

		final class JuniperLoader: Probed {
		    init(_ probe: Probe) {
		        self.probe = probe
		    }

		    let probe: Probe
		}

		@Instantiable
		extension JuniperLoader: Instantiable, CedarVending {
		    static func instantiate(sageQueue: SaffronSpace.SageQueue) -> JuniperLoader {
		        JuniperLoader(Probe("JuniperLoader", [.value("sageQueue", sageQueue)]))
		    }
		}

		@MeadowActor
		@Instantiable(isRoot: true)
		struct TimberMain: Instantiable, Probed {
		    init(birchManager: LazilyInstantiated<BirchManager>, willowMonitor: WillowMonitor, thistleVending: any ThistleVending, acornEngine: LazilyInstantiated<AcornEngine>, vesperFeedBuilder: SendableInstantiator<VesperFeed>, umberRouterBuilder: Instantiator<UmberRouter>) {
		        self.birchManager = birchManager
		        self.willowMonitor = willowMonitor
		        self.thistleVending = thistleVending
		        self.acornEngine = acornEngine
		        self.vesperFeedBuilder = vesperFeedBuilder
		        self.umberRouterBuilder = umberRouterBuilder
		        self.probe = Probe("TimberMain", [.lazy("birchManager", { birchManager.instance }), .value("willowMonitor", willowMonitor), .value("thistleVending", thistleVending), .lazy("acornEngine", { acornEngine.instance }), .builder("vesperFeedBuilder", { vesperFeedBuilder.instantiate() }), .builder("umberRouterBuilder", { umberRouterBuilder.instantiate() })])
		    }
		    @Instantiated let birchManager: LazilyInstantiated<BirchManager>
		    @Instantiated let willowMonitor: WillowMonitor
		    @Instantiated(fulfilledByType: "UplandClient") let thistleVending: any ThistleVending
		    @Instantiated private let acornEngine: LazilyInstantiated<AcornEngine>
		    @Instantiated let vesperFeedBuilder: SendableInstantiator<VesperFeed>
		    @Instantiated private let umberRouterBuilder: Instantiator<UmberRouter>
		    nonisolated let probe: Probe
		}

		@MeadowActor
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [ThistleVending.self])
		final class UplandClient: ThistleVending, Instantiable, Probed {
		    init(vesperService: VesperService, wharfIndexBuilder: ErasedInstantiator<(), WharfIndex>, echoReader: LazilyInstantiated<EchoReader>) {
		        self.vesperService = vesperService
		        self.wharfIndexBuilder = wharfIndexBuilder
		        self.echoReader = echoReader
		        self.probe = Probe("UplandClient", [.value("vesperService", vesperService), .builder("wharfIndexBuilder", { wharfIndexBuilder.instantiate() }), .lazy("echoReader", { echoReader.instance })])
		    }
		    @Instantiated private let vesperService: VesperService
		    @Instantiated(fulfilledByType: "WharfIndex") private let wharfIndexBuilder: ErasedInstantiator<(), WharfIndex>
		    @Instantiated let echoReader: LazilyInstantiated<EchoReader>
		    nonisolated let probe: Probe
		}

		@Instantiable
		struct UmberRouter: Instantiable, Probed, Sendable {
		    @Received let vesperFeedBuilder: SendableInstantiator<VesperFeed>
		    @Instantiated private let yarrowLedger: SendableLazilyInstantiated<YarrowLedger>
		    @Instantiated private let cedarSorterBuilder: SendableInstantiator<CedarSorter>
		    init(vesperFeedBuilder: SendableInstantiator<VesperFeed>, yarrowLedger: SendableLazilyInstantiated<YarrowLedger>, cedarSorterBuilder: SendableInstantiator<CedarSorter>, hint: String? = nil) {
		        self.vesperFeedBuilder = vesperFeedBuilder
		        self.yarrowLedger = yarrowLedger
		        self.cedarSorterBuilder = cedarSorterBuilder
		        self.hint = hint
		        self.probe = Probe("UmberRouter", [.builder("vesperFeedBuilder", { vesperFeedBuilder.instantiate() }), .lazy("yarrowLedger", { yarrowLedger.instance }), .builder("cedarSorterBuilder", { cedarSorterBuilder.instantiate() }), .value("hint", hint)])
		    }
		    private let hint: String?
		    let probe: Probe
		}

		@MeadowActor
		@Instantiable
		final class WharfIndex: Instantiable, Probed {
		    @Received let echoReader: EchoReader
		    @Instantiated(onlyIfAvailable: true) private let echoApi: (any EchoApi)?
		    init(echoReader: EchoReader, echoApi: (any EchoApi)?, hint: String? = nil) {
		        self.echoReader = echoReader
		        self.echoApi = echoApi
		        self.hint = hint
		        self.probe = Probe("WharfIndex", [.value("echoReader", echoReader), .value("echoApi", echoApi), .value("hint", hint)])
		    }
		    private let hint: String?
		    nonisolated let probe: Probe
		}

		final class BirchManager: Probed {
		    init(_ probe: Probe) {
		        self.probe = probe
		    }

		    let probe: Probe
		}

		@Instantiable
		extension BirchManager: Instantiable {
		    static func instantiate(acornEngine: AcornEngine, umberRouterBuilder: Instantiator<UmberRouter>) -> BirchManager {
		        BirchManager(Probe("BirchManager", [.value("acornEngine", acornEngine), .builder("umberRouterBuilder", { umberRouterBuilder.instantiate() })]))
		    }
		}

		struct AnyCedarVending: Probed {
		    init(_ value: any CedarVending) {
		        self.value = value
		    }

		    let value: any CedarVending

		    var probe: Probe {
		        (value as! any Probed).probe
		    }
		}

		@MeadowActor
		@Instantiable(fulfillingAdditionalTypes: [(any FlintApi).self])
		final class HazelLedger: FlintApi, Instantiable, Probed {
		    nonisolated init(flintApi: (any FlintApi)?, yarrowLedger: SendableLazilyInstantiated<YarrowLedger>?, zincReader: ZincReader, vesperFeedBuilder: SendableInstantiator<VesperFeed>) {
		        self.flintApi = flintApi
		        self.yarrowLedger = yarrowLedger
		        self.zincReader = zincReader
		        self.vesperFeedBuilder = vesperFeedBuilder
		        self.probe = Probe("HazelLedger", [.value("flintApi", flintApi), .lazy("yarrowLedger", yarrowLedger.map { lazy in { lazy.instance } }), .value("zincReader", zincReader), .builder("vesperFeedBuilder", { vesperFeedBuilder.instantiate() })])
		    }
		    @Received(onlyIfAvailable: true) let flintApi: (any FlintApi)?
		    @Received(onlyIfAvailable: true) let yarrowLedger: SendableLazilyInstantiated<YarrowLedger>?
		    @Instantiated private let zincReader: ZincReader
		    @Received let vesperFeedBuilder: SendableInstantiator<VesperFeed>
		    nonisolated let probe: Probe
		}
		"""#]),
	],
	"101071": [
		FrozenAppModule(name: "ClosingProbe", packageName: "probe", runsSafeDI: false, dependencies: [], files: ["ClosingProbe.swift": closingProbeSource]),
		FrozenAppModule(name: "Sharing", packageName: "kit", runsSafeDI: true, dependencies: ["ClosingProbe"], files: ["GraniteUser.swift": #"""
		public import ClosingProbe
		public import SafeDI

		public struct GraniteUser: Probed, Sendable {
		    public init() {}
		    public let probe = Probe("GraniteUser")
		}

		public enum OpalSpace {
		    @Instantiable
		    public final class JadeReader: Instantiable, Probed {
		        public init(jadeReaderBuilder: SendableInstantiator<OpalSpace.JadeReader>) {
		            self.jadeReaderBuilder = jadeReaderBuilder
		            self.probe = Probe("JadeReader", [.builder("jadeReaderBuilder", { jadeReaderBuilder.instantiate() })])
		        }
		        @Received let jadeReaderBuilder: SendableInstantiator<OpalSpace.JadeReader>
		        public let probe: Probe
		        private var visits = 0
		    }
		}

		public protocol GlacierProviding: Sendable {}

		@Instantiable(fulfillingAdditionalTypes: [WillowApi.self, (any IrisVending).self, AlderBase.self])
		public final class JadeMixer: AlderBase, Instantiable, WillowApi, IrisVending, Probed {
		    @Received let jadeMixerBuilder: SendableInstantiator<JadeMixer>
		    @Forwarded let meadowOrder: MeadowOrder
		    @Forwarded let graniteUser: GraniteUser
		    public init(jadeMixerBuilder: SendableInstantiator<JadeMixer>, meadowOrder: MeadowOrder, graniteUser: GraniteUser, retries: Int = 3) {
		        self.jadeMixerBuilder = jadeMixerBuilder
		        self.meadowOrder = meadowOrder
		        self.graniteUser = graniteUser
		        self.retries = retries
		        self.probe = Probe("JadeMixer", [.builder("jadeMixerBuilder", { jadeMixerBuilder.instantiate((graniteUser: Recorder.sample("graniteUser") { GraniteUser() }, meadowOrder: Recorder.sample("meadowOrder") { MeadowOrder() })) }), .value("meadowOrder", meadowOrder), .value("graniteUser", graniteUser), .value("retries", retries)])
		        super.init()
		    }
		    private let retries: Int
		    public let probe: Probe
		    private var visits = 0
		}

		public protocol WillowApi: AnyObject {}

		@Instantiable
		public struct VelvetLoader: Instantiable, Probed {
		    @Received let willowVelvetLoaderBuilder: SendableInstantiator<VelvetLoader>
		    @Received let saffroningBuilder: SendableErasedInstantiator<(), any Saffroning>
		    @Received(onlyIfAvailable: true) let nectarApi: (any NectarApi)?
		    @Instantiated(fulfilledByType: "VelvetLoader") let velvetLoaderBuilder: ErasedInstantiator<(), VelvetLoader>
		    @Received let names: @Sendable () -> String
		    @Received(fulfilledByDependencyNamed: "umberTracker", ofType: UmberTracker.self) let glacierProviding: any GlacierProviding
		    #if DEBUG
		    @Instantiated let umberTracker: UmberTracker
		    public init(willowVelvetLoaderBuilder: SendableInstantiator<VelvetLoader>, saffroningBuilder: SendableErasedInstantiator<(), any Saffroning>, nectarApi: (any NectarApi)?, velvetLoaderBuilder: ErasedInstantiator<(), VelvetLoader>, names: @escaping @Sendable () -> String, umberTracker: UmberTracker, glacierProviding: any GlacierProviding) {
		        self.willowVelvetLoaderBuilder = willowVelvetLoaderBuilder
		        self.saffroningBuilder = saffroningBuilder
		        self.nectarApi = nectarApi
		        self.velvetLoaderBuilder = velvetLoaderBuilder
		        self.names = names
		        self.umberTracker = umberTracker
		        self.glacierProviding = glacierProviding
		        self.probe = Probe("VelvetLoader", [.builder("willowVelvetLoaderBuilder", { willowVelvetLoaderBuilder.instantiate() }), .builder("saffroningBuilder", { saffroningBuilder.instantiate() }), .value("nectarApi", nectarApi), .builder("velvetLoaderBuilder", { velvetLoaderBuilder.instantiate() }), .closure("names", { names() }), .value("umberTracker", umberTracker), .value("glacierProviding", glacierProviding)])
		    }
		    #else
		    public init(willowVelvetLoaderBuilder: SendableInstantiator<VelvetLoader>, saffroningBuilder: SendableErasedInstantiator<(), any Saffroning>, nectarApi: (any NectarApi)?, velvetLoaderBuilder: ErasedInstantiator<(), VelvetLoader>, names: @escaping @Sendable () -> String, glacierProviding: any GlacierProviding) {
		        self.willowVelvetLoaderBuilder = willowVelvetLoaderBuilder
		        self.saffroningBuilder = saffroningBuilder
		        self.nectarApi = nectarApi
		        self.velvetLoaderBuilder = velvetLoaderBuilder
		        self.names = names
		        self.glacierProviding = glacierProviding
		        self.probe = Probe("VelvetLoader", [.builder("willowVelvetLoaderBuilder", { willowVelvetLoaderBuilder.instantiate() }), .builder("saffroningBuilder", { saffroningBuilder.instantiate() }), .value("nectarApi", nectarApi), .builder("velvetLoaderBuilder", { velvetLoaderBuilder.instantiate() }), .closure("names", { names() }), .value("glacierProviding", glacierProviding)])
		    }
		    #endif
		    public let probe: Probe
		}

		@Instantiable
		public actor IrisManager: Instantiable, Acorning, Probed {
		    @Instantiated private let jadeMixerBuilder: SendableInstantiator<JadeMixer>
		    public init(jadeMixerBuilder: SendableInstantiator<JadeMixer>) {
		        self.jadeMixerBuilder = jadeMixerBuilder
		        self.probe = Probe("IrisManager", [.builder("jadeMixerBuilder", { jadeMixerBuilder.instantiate((graniteUser: Recorder.sample("graniteUser") { GraniteUser() }, meadowOrder: Recorder.sample("meadowOrder") { MeadowOrder() })) })])
		    }
		    public nonisolated let probe: Probe
		    public static func sample(jadeMixerBuilder: SendableInstantiator<JadeMixer>) -> IrisManager {
		        IrisManager(jadeMixerBuilder: jadeMixerBuilder)
		    }
		}

		public protocol NectarApi: Sendable {}

		public struct MeadowOrder: Probed, Sendable {
		    public init() {}
		    public let probe = Probe("MeadowOrder")
		}

		public protocol IrisVending: WillowApi, AnyObject {}

		public protocol Saffroning: Sendable {}

		public protocol MeadowProviding {}

		public protocol Linening: NectarApi, Sendable {}

		open class AlderBase {
		    public init() {}
		}

		public protocol CobaltApi: Sendable {}

		public protocol Acorning: Sendable {}

		@Instantiable(generateMock: .internal)
		public final class MeadowFeed: Instantiable, Probed, Sendable {
		    public init(umberTracker: SendableLazilyInstantiated<UmberTracker>, meadowFeed: MeadowFeed?, ravenGlacierProviding: any GlacierProviding) {
		        self.umberTracker = umberTracker
		        self.meadowFeed = meadowFeed
		        self.ravenGlacierProviding = ravenGlacierProviding
		        self.probe = Probe("MeadowFeed", [.lazy("umberTracker", { umberTracker.instance }), .value("meadowFeed", meadowFeed), .value("ravenGlacierProviding", ravenGlacierProviding)])
		    }
		    @Instantiated let umberTracker: SendableLazilyInstantiated<UmberTracker>
		    @Received(onlyIfAvailable: true) private let meadowFeed: MeadowFeed?
		    @Received(fulfilledByDependencyNamed: "umberTracker", ofType: UmberTracker.self) let ravenGlacierProviding: any GlacierProviding
		    public let probe: Probe
		}

		#if DEBUG
		@Instantiable(fulfillingAdditionalTypes: [GlacierProviding.self])
		public actor UmberTracker: Instantiable, GlacierProviding, Probed {
		    @Received(onlyIfAvailable: true) private let willowVelvetLoaderBuilder: SendableInstantiator<VelvetLoader>?
		    public init(willowVelvetLoaderBuilder: SendableInstantiator<VelvetLoader>?) {
		        self.willowVelvetLoaderBuilder = willowVelvetLoaderBuilder
		        self.probe = Probe("UmberTracker", [.builder("willowVelvetLoaderBuilder", willowVelvetLoaderBuilder.map { builder in { builder.instantiate() } })])
		    }
		    public nonisolated let probe: Probe
		}
		#else
		@Instantiable(fulfillingAdditionalTypes: [GlacierProviding.self])
		public final class UmberTrackerRelease: Instantiable, Probed, GlacierProviding, Sendable {
		    public init() {}
		    public let probe = Probe("UmberTrackerRelease")
		}
		#endif

		public protocol Echoing {}

		public struct AnyEchoing: Probed {
		    public init(_ value: any Echoing) {
		        self.value = value
		    }

		    public let value: any Echoing

		    public var probe: Probe {
		        (value as! any Probed).probe
		    }
		}
		"""#]),
		FrozenAppModule(name: "Mapping", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Sharing"], files: ["AnyNimbusApi.swift": #"""
		public import SafeDI
		public import Sharing
		public import ClosingProbe

		public struct AnyNimbusApi: Probed, Sendable {
		    public init(_ value: any NimbusApi) {
		        self.value = value
		    }

		    public let value: any NimbusApi

		    public var probe: Probe {
		        (value as! any Probed).probe
		    }
		}
		"""#, "AnyWharfHarborVending.swift": #"""
		public import Sharing
		public import ClosingProbe
		public import SafeDI

		public struct AnyWharfHarborVending: Probed {
		    public init(_ value: any WharfHarborVending) {
		        self.value = value
		    }

		    public let value: any WharfHarborVending

		    public var probe: Probe {
		        (value as! any Probed).probe
		    }
		}
		"""#, "BasaltDetecting.swift": #"""
		public import SafeDI
		public import Sharing
		public import ClosingProbe

		public protocol BasaltDetecting: Sendable {}
		"""#, "BirchProviding.swift": #"""
		public import Sharing
		public import ClosingProbe
		public import SafeDI

		public protocol BirchProviding: Sendable {}
		"""#, "BirchStore.swift": #"""
		public import ClosingProbe
		public import SafeDI
		public import Sharing

		@Instantiable
		public final class BirchStore: Instantiable, Probed {
		    package init(zincMeadowProviding: (any MeadowProviding)?, nimbusApi: (any NimbusApi)?, quillKestrelService: LazilyInstantiated<QuillKestrelService>, thistleVaultBuilder: ErasedInstantiator<(), any NimbusApi>) {
		        self.zincMeadowProviding = zincMeadowProviding
		        self.nimbusApi = nimbusApi
		        self.quillKestrelService = quillKestrelService
		        self.thistleVaultBuilder = thistleVaultBuilder
		        self.probe = Probe("BirchStore", [.value("zincMeadowProviding", zincMeadowProviding), .value("nimbusApi", nimbusApi), .lazy("quillKestrelService", { quillKestrelService.instance }), .builder("thistleVaultBuilder", { thistleVaultBuilder.instantiate() })])
		    }
		    @Instantiated(fulfilledByType: "NimbusScreen", onlyIfAvailable: true) let zincMeadowProviding: (any MeadowProviding)?
		    @Received(onlyIfAvailable: true) private let nimbusApi: (any NimbusApi)?
		    @Instantiated let quillKestrelService: LazilyInstantiated<QuillKestrelService>
		    @Instantiated(fulfilledByType: "ThistleVault") let thistleVaultBuilder: ErasedInstantiator<(), any NimbusApi>
		    public let probe: Probe
		    private var visits = 0
		    package static func sample(zincMeadowProviding: (any MeadowProviding)?, nimbusApi: (any NimbusApi)?, quillKestrelService: LazilyInstantiated<QuillKestrelService>, thistleVaultBuilder: ErasedInstantiator<(), any NimbusApi>) -> BirchStore {
		        BirchStore(zincMeadowProviding: zincMeadowProviding, nimbusApi: nimbusApi, quillKestrelService: quillKestrelService, thistleVaultBuilder: thistleVaultBuilder)
		    }
		}
		"""#, "FlintOrder.swift": #"""
		public import Sharing
		public import SafeDI
		public import ClosingProbe

		public struct FlintOrder: Probed, Sendable {
		    public init() {}
		    public let probe = Probe("FlintOrder")
		}
		"""#, "HarborDetecting.swift": #"""
		public import SafeDI
		public import Sharing
		public import ClosingProbe

		public protocol HarborDetecting: Sendable {}
		"""#, "LanternProviding.swift": #"""
		public import Sharing
		public import SafeDI
		public import ClosingProbe

		public protocol LanternProviding {}
		"""#, "Models/JuniperRouter.swift": #"""
		public import Sharing
		public import ClosingProbe
		public import SafeDI

		@Instantiable
		public final class JuniperRouter: Instantiable, Probed, Sendable {
		    @Instantiated(onlyIfAvailable: true) private let basaltDetecting: (any BasaltDetecting)?
		    @Received let juniperRouterBuilder: SendableInstantiator<JuniperRouter>
		    package init(basaltDetecting: (any BasaltDetecting)?, juniperRouterBuilder: SendableInstantiator<JuniperRouter>, limit: @autoclosure () -> Int = 7) {
		        self.basaltDetecting = basaltDetecting
		        self.juniperRouterBuilder = juniperRouterBuilder
		        self.limit = limit()
		        self.probe = Probe("JuniperRouter", [.value("basaltDetecting", basaltDetecting), .builder("juniperRouterBuilder", { juniperRouterBuilder.instantiate() }), .value("limit", self.limit)])
		    }
		    private let limit: Int
		    public let probe: Probe
		}
		"""#, "Models/KestrelRouter.swift": #"""
		public import ClosingProbe
		public import SafeDI
		public import Sharing

		@Instantiable(fulfillingAdditionalTypes: [(any GraniteVending).self])
		public final class KestrelRouter: GraniteVending, Instantiable, Probed, Sendable {
		    public init(acorning: (any Acorning)?, jadeReaderBuilder: SendableInstantiator<OpalSpace.JadeReader>, nectarApi: (any NectarApi)?, caption: String = "plain") {
		        self.acorning = acorning
		        self.jadeReaderBuilder = jadeReaderBuilder
		        self.nectarApi = nectarApi
		        self.caption = caption
		        self.probe = Probe("KestrelRouter", [.value("acorning", acorning), .builder("jadeReaderBuilder", { jadeReaderBuilder.instantiate() }), .value("nectarApi", nectarApi), .value("caption", caption)])
		    }
		    @Received(onlyIfAvailable: true) private let acorning: (any Acorning)?
		    @Instantiated private let jadeReaderBuilder: SendableInstantiator<OpalSpace.JadeReader>
		    @Received(onlyIfAvailable: true) let nectarApi: (any NectarApi)?
		    private let caption: String
		    public let probe: Probe
		}
		"""#, "Models/NimbusApi.swift": #"""
		public import SafeDI
		public import ClosingProbe
		public import Sharing

		public protocol NimbusApi: Sendable, AnyObject {}
		"""#, "Models/TypesExtraExtra.swift": #"""
		public import SafeDI
		public import Sharing
		public import ClosingProbe

		@Instantiable(generateDependencyTree: true)
		public final class RavenSorter: Instantiable, Probed, Sendable {
		    @Forwarded let note: String
		    @Forwarded let flintOrder: FlintOrder?
		    @Forwarded let counts2: [String]
		    package init(note: String, flintOrder: FlintOrder?, counts2: [String]) {
		        self.note = note
		        self.flintOrder = flintOrder
		        self.counts2 = counts2
		        self.probe = Probe("RavenSorter", [.value("note", note), .value("flintOrder", flintOrder), .value("counts2", counts2)])
		    }
		    public let probe: Probe
		    func platform() -> String {
		        #if os(Linux)
		        "linux"
		        #else
		        "other"
		        #endif
		    }
		    package static func mock(note: String, flintOrder: FlintOrder? = nil, counts2: [String]) -> RavenSorter {
		        RavenSorter(note: note, flintOrder: flintOrder, counts2: counts2)
		    }
		}
		"""#, "NimbusYarrowQueue.swift": #"""
		public import SafeDI
		public import Sharing
		public import ClosingProbe

		@Instantiable
		public final class NimbusYarrowQueue: Instantiable, Probed {
		    public init(anyEchoing: LazilyInstantiated<AnyEchoing>, kestrelRouterBuilder: Instantiator<KestrelRouter>, rippleSessionBuilder: Instantiator<HarborSpace.RippleSession>) {
		        self.anyEchoing = anyEchoing
		        self.kestrelRouterBuilder = kestrelRouterBuilder
		        self.rippleSessionBuilder = rippleSessionBuilder
		        self.probe = Probe("NimbusYarrowQueue", [.lazy("anyEchoing", { anyEchoing.instance }), .builder("kestrelRouterBuilder", { kestrelRouterBuilder.instantiate() }), .builder("rippleSessionBuilder", { rippleSessionBuilder.instantiate({ [text = Recorder.text("names")] in text }) })])
		    }
		    @Instantiated(fulfilledByType: "WillowManager", erasedToConcreteExistential: true) private let anyEchoing: LazilyInstantiated<AnyEchoing>
		    @Instantiated let kestrelRouterBuilder: Instantiator<KestrelRouter>
		    @Received let rippleSessionBuilder: Instantiator<HarborSpace.RippleSession>
		    public let probe: Probe
		    private var visits = 0
		}
		"""#, "PrairieBoxInstantiable.swift": #"""
		public import SafeDI
		public import ClosingProbe
		public import Sharing

		@Instantiable
		extension PrairieBox: Instantiable {
		    public static func instantiate(hint: String? = nil) -> PrairieBox<String> {
		        PrairieBox<String>("", Probe("UmberPlanner", [.value("hint", hint)]))
		    }
		}
		"""#, "RippleSession.swift": #"""
		public import Sharing
		public import SafeDI
		public import ClosingProbe

		public enum HarborSpace {
		    @Instantiable(fulfillingAdditionalTypes: [AlderApi.self])
		    public struct RippleSession: Instantiable, AlderApi, Probed, Sendable {
		        @Forwarded let names: @Sendable () -> String
		        @Received(onlyIfAvailable: true) let nectarApi: (any NectarApi)?
		        @Instantiated(fulfilledByType: "AcornLoader") private let saffroningBuilder: SendableErasedInstantiator<(), any Saffroning>
		        @Instantiated let kestrelRouter: KestrelRouter
		        @Received(fulfilledByDependencyNamed: "kestrelRouter", ofType: KestrelRouter.self) let graniteVending: any GraniteVending
		        public init(names: @escaping @Sendable () -> String, nectarApi: (any NectarApi)?, saffroningBuilder: SendableErasedInstantiator<(), any Saffroning>, kestrelRouter: KestrelRouter, graniteVending: any GraniteVending, onFinish: @escaping @Sendable () -> Void = {}) {
		            self.names = names
		            self.nectarApi = nectarApi
		            self.saffroningBuilder = saffroningBuilder
		            self.kestrelRouter = kestrelRouter
		            self.graniteVending = graniteVending
		            self.onFinish = onFinish
		            self.probe = Probe("RippleSession", [.closure("names", { names() }), .value("nectarApi", nectarApi), .builder("saffroningBuilder", { saffroningBuilder.instantiate() }), .value("kestrelRouter", kestrelRouter), .value("graniteVending", graniteVending), .closure("onFinish", { onFinish(); return "called" })])
		        }
		        private let onFinish: @Sendable () -> Void
		        public let probe: Probe
		    }
		}
		"""#, "SafeDIConfiguration.swift": #"""
		public import SafeDI

		#SafeDIConfiguration(additionalMocksToGenerate: ["VelvetLoader"])
		"""#, "Types.swift": #"""
		public import Sharing
		public import SafeDI
		public import ClosingProbe

		package protocol AlderApi: Sendable {}
		"""#, "TypesExtra.swift": #"""
		public import Sharing
		public import SafeDI
		public import ClosingProbe

		@Instantiable(generateDependencyTree: true)
		public final class PebbleCoordinator: Instantiable, Probed, Sendable {
		    public init(harborDetecting: (any HarborDetecting)?, ravenSorterBuilder: SendableInstantiator<RavenSorter>) {
		        self.harborDetecting = harborDetecting
		        self.ravenSorterBuilder = ravenSorterBuilder
		        self.probe = Probe("PebbleCoordinator", [.value("harborDetecting", harborDetecting), .builder("ravenSorterBuilder", { ravenSorterBuilder.instantiate((counts2: [Recorder.text("counts2")], flintOrder: Recorder.sample("flintOrder") { FlintOrder() }, note: Recorder.text("note"))) })])
		    }
		    @Instantiated(onlyIfAvailable: true) private let harborDetecting: (any HarborDetecting)?
		    @Instantiated private let ravenSorterBuilder: SendableInstantiator<RavenSorter>
		    public let probe: Probe
		}
		"""#, "Views/AnyLanternProviding.swift": #"""
		public import SafeDI
		public import Sharing
		public import ClosingProbe

		public struct AnyLanternProviding: Probed {
		    public init(_ value: any LanternProviding) {
		        self.value = value
		    }

		    public let value: any LanternProviding

		    public var probe: Probe {
		        (value as! any Probed).probe
		    }
		}
		"""#, "Views/GraniteVending.swift": #"""
		public import Sharing
		public import SafeDI
		public import ClosingProbe

		public protocol GraniteVending: Sendable {}
		"""#, "Views/IrisMonitor.swift": #"""
		public import ClosingProbe
		public import SafeDI
		public import Sharing

		@Instantiable(generateDependencyTree: true)
		public final class IrisMonitor: Instantiable, Probed {
		    package init(cobaltApiBuilder: ErasedInstantiator<@Sendable () -> String, any CobaltApi>, birchStore: LazilyInstantiated<BirchStore>, birchStoreBuilder: SendableInstantiator<BirchStore>?, meadowProviding: LazilyInstantiated<any MeadowProviding>, timberTracker: LazilyInstantiated<any BirchProviding>, anyNimbusApi: AnyNimbusApi) {
		        self.cobaltApiBuilder = cobaltApiBuilder
		        self.birchStore = birchStore
		        self.birchStoreBuilder = birchStoreBuilder
		        self.meadowProviding = meadowProviding
		        self.timberTracker = timberTracker
		        self.anyNimbusApi = anyNimbusApi
		        self.probe = Probe("IrisMonitor", [.builder("cobaltApiBuilder", { cobaltApiBuilder.instantiate({ [text = Recorder.text("velvetIsOpen")] in text }) }), .lazy("birchStore", { birchStore.instance }), .builder("birchStoreBuilder", birchStoreBuilder.map { builder in { builder.instantiate() } }), .lazy("meadowProviding", { meadowProviding.instance }), .lazy("timberTracker", { timberTracker.instance }), .value("anyNimbusApi", anyNimbusApi)])
		    }
		    @Instantiated(fulfilledByType: "NimbusPlanner") let cobaltApiBuilder: ErasedInstantiator<@Sendable () -> String, any CobaltApi>
		    @Instantiated let birchStore: LazilyInstantiated<BirchStore>
		    @Received(onlyIfAvailable: true) private let birchStoreBuilder: SendableInstantiator<BirchStore>?
		    @Instantiated(fulfilledByType: "NimbusScreen") let meadowProviding: LazilyInstantiated<any MeadowProviding>
		    @Instantiated(fulfilledByType: "TimberTracker") let timberTracker: LazilyInstantiated<any BirchProviding>
		    @Instantiated(fulfilledByType: "ZincCache", erasedToConcreteExistential: true) let anyNimbusApi: AnyNimbusApi
		    public let probe: Probe
		    private var visits = 0
		    func platform() -> String {
		        #if os(Linux)
		        "linux"
		        #else
		        "other"
		        #endif
		    }
		}
		"""#, "Views/MeadowIndex.swift": #"""
		public import SafeDI
		public import ClosingProbe
		public import Sharing

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any NectarApi).self])
		public struct MeadowIndex: Instantiable, NectarApi, Linening, Probed, Sendable {
		    @Instantiated let fernPebbleCoordinatorBuilder: SendableInstantiator<PebbleCoordinator>
		    @Instantiated private let irisMonitorBuilder: SendableInstantiator<IrisMonitor>
		    public init(fernPebbleCoordinatorBuilder: SendableInstantiator<PebbleCoordinator>, irisMonitorBuilder: SendableInstantiator<IrisMonitor>, ratio: Double = 0.5) {
		        self.fernPebbleCoordinatorBuilder = fernPebbleCoordinatorBuilder
		        self.irisMonitorBuilder = irisMonitorBuilder
		        self.ratio = ratio
		        self.probe = Probe("MeadowIndex", [.builder("fernPebbleCoordinatorBuilder", { fernPebbleCoordinatorBuilder.instantiate() }), .builder("irisMonitorBuilder", { irisMonitorBuilder.instantiate() }), .value("ratio", ratio)])
		    }
		    private let ratio: Double
		    public let probe: Probe
		}
		"""#, "Views/PrairieBox.swift": #"""
		public import ClosingProbe
		public import SafeDI
		public import Sharing

		public final class PrairieBox<T>: Probed {
		    public init(_ value: T, _ probe: Probe) {
		        self.value = value
		        self.probe = probe
		    }

		    public var value: T
		    public let probe: Probe
		}
		"""#, "Views/QuillKestrelService.swift": #"""
		public import SafeDI
		public import Sharing
		public import ClosingProbe

		@Instantiable
		public final class QuillKestrelService: Instantiable, Probed, Sendable {
		    public init(kestrelIrisMonitorBuilder: SendableErasedInstantiator<(), IrisMonitor>, anyWharfHarborVendingBuilder: SendableErasedInstantiator<(), AnyWharfHarborVending>, birchProvidingBuilder: SendableErasedInstantiator<(), any BirchProviding>, onFinish: @escaping @Sendable () -> Void = {}) {
		        self.kestrelIrisMonitorBuilder = kestrelIrisMonitorBuilder
		        self.anyWharfHarborVendingBuilder = anyWharfHarborVendingBuilder
		        self.birchProvidingBuilder = birchProvidingBuilder
		        self.onFinish = onFinish
		        self.probe = Probe("QuillKestrelService", [.builder("kestrelIrisMonitorBuilder", { kestrelIrisMonitorBuilder.instantiate() }), .builder("anyWharfHarborVendingBuilder", { anyWharfHarborVendingBuilder.instantiate() }), .builder("birchProvidingBuilder", { birchProvidingBuilder.instantiate() }), .closure("onFinish", { onFinish(); return "called" })])
		    }
		    @Instantiated(fulfilledByType: "IrisMonitor") let kestrelIrisMonitorBuilder: SendableErasedInstantiator<(), IrisMonitor>
		    @Instantiated(fulfilledByType: "JadeEngine", erasedToConcreteExistential: true) let anyWharfHarborVendingBuilder: SendableErasedInstantiator<(), AnyWharfHarborVending>
		    @Instantiated(fulfilledByType: "TimberTracker") let birchProvidingBuilder: SendableErasedInstantiator<(), any BirchProviding>
		    private let onFinish: @Sendable () -> Void
		    public let probe: Probe
		}
		"""#, "WharfHarborVending.swift": #"""
		public import Sharing
		public import ClosingProbe
		public import SafeDI

		public protocol WharfHarborVending {}
		"""#]),
		FrozenAppModule(name: "App", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Sharing", "Mapping"], files: ["BirchPlanner.swift": #"""
		public import ClosingProbe
		public import Mapping
		public import SafeDI
		public import Sharing

		@Instantiable
		public final class BirchPlanner: Instantiable, Probed {
		    @Instantiated let prairieTrackerBuilder: Instantiator<PrairieTracker>
		    @Instantiated let meadowFeed: MeadowFeed
		    @Forwarded private let glacierNimbusOrder: NimbusOrder
		    @Instantiated let birchBadgeBuilder: Instantiator<BirchBadge>
		    public init(prairieTrackerBuilder: Instantiator<PrairieTracker>, meadowFeed: MeadowFeed, glacierNimbusOrder: NimbusOrder, birchBadgeBuilder: Instantiator<BirchBadge>) {
		        self.prairieTrackerBuilder = prairieTrackerBuilder
		        self.meadowFeed = meadowFeed
		        self.glacierNimbusOrder = glacierNimbusOrder
		        self.birchBadgeBuilder = birchBadgeBuilder
		        self.probe = Probe("BirchPlanner", [.builder("prairieTrackerBuilder", { prairieTrackerBuilder.instantiate((counts: Recorder.flag("counts"), identifier: Recorder.text("identifier"))) }), .value("meadowFeed", meadowFeed), .value("glacierNimbusOrder", glacierNimbusOrder), .builder("birchBadgeBuilder", { birchBadgeBuilder.instantiate((identifier: Recorder.text("identifier"), isOpen: Recorder.number("isOpen"), nimbusOrder: Recorder.sample("nimbusOrder") { NimbusOrder() })) })])
		    }
		    public let probe: Probe
		    private var visits = 0
		}
		"""#, "JadeEngine.swift": #"""
		public import Sharing
		public import SafeDI
		public import Mapping
		public import ClosingProbe

		@Instantiable(fulfillingAdditionalTypes: [WharfHarborVending.self])
		public final class JadeEngine: WharfHarborVending, Instantiable, Probed {
		    @Instantiated private let umberPlanner: PrairieBox<String>
		    public init(umberPlanner: PrairieBox<String>, hint: String? = nil) {
		        self.umberPlanner = umberPlanner
		        self.hint = hint
		        self.probe = Probe("JadeEngine", [.value("umberPlanner", umberPlanner), .value("hint", hint)])
		    }
		    private let hint: String?
		    public let probe: Probe
		    private var visits = 0
		}
		"""#, "Models/AcornLoader.swift": #"""
		public import ClosingProbe
		public import Sharing
		public import SafeDI
		public import Mapping

		@Instantiable(fulfillingAdditionalTypes: [(any Saffroning).self])
		public final class AcornLoader: Saffroning, Instantiable, Probed, Sendable {
		    public init(graniteVending: GraniteVending, kestrelRouter: KestrelRouter, names: @escaping @Sendable () -> String, willowVelvetLoaderBuilder: SendableInstantiator<VelvetLoader>) {
		        self.graniteVending = graniteVending
		        self.kestrelRouter = kestrelRouter
		        self.names = names
		        self.willowVelvetLoaderBuilder = willowVelvetLoaderBuilder
		        self.probe = Probe("AcornLoader", [.value("graniteVending", graniteVending), .value("kestrelRouter", kestrelRouter), .closure("names", { names() }), .builder("willowVelvetLoaderBuilder", { willowVelvetLoaderBuilder.instantiate() })])
		    }
		    @Received private let graniteVending: GraniteVending
		    @Received let kestrelRouter: KestrelRouter
		    @Received let names: @Sendable () -> String
		    @Instantiated let willowVelvetLoaderBuilder: SendableInstantiator<VelvetLoader>
		    public let probe: Probe
		}
		"""#, "Models/AcornProviding.swift": #"""
		public import SafeDI
		public import Sharing
		public import ClosingProbe
		public import Mapping

		protocol AcornProviding: Sendable {}
		"""#, "Models/BirchBadge.swift": #"""
		public import Sharing
		public import SafeDI
		public import Mapping
		public import ClosingProbe

		@Instantiable(generateDependencyTree: true)
		public final class BirchBadge: Instantiable, Probed {
		    @Forwarded let identifier: String
		    @Forwarded let isOpen: Int
		    @Forwarded private let nimbusOrder: NimbusOrder
		    public init(identifier: String, isOpen: Int, nimbusOrder: NimbusOrder) {
		        self.identifier = identifier
		        self.isOpen = isOpen
		        self.nimbusOrder = nimbusOrder
		        self.probe = Probe("BirchBadge", [.value("identifier", identifier), .value("isOpen", isOpen), .value("nimbusOrder", nimbusOrder)])
		    }
		    public let probe: Probe
		    private var visits = 0
		}
		"""#, "Models/MeadowBoxInstantiable.swift": #"""
		public import ClosingProbe
		public import SafeDI
		public import Mapping
		public import Sharing

		@Instantiable
		extension MeadowBox: Instantiable {
		    static func instantiate() -> MeadowBox<[Int]> {
		        MeadowBox<[Int]>([], Probe("HarborCoordinator", []))
		    }
		}
		"""#, "NimbusOrder.swift": #"""
		public import SafeDI
		public import ClosingProbe
		public import Sharing
		public import Mapping

		public struct NimbusOrder: Probed, Sendable {
		    public init() {}
		    public let probe = Probe("NimbusOrder")
		}

		#if DEBUG
		@Instantiable(mockOnly: true)
		extension NimbusOrder {
		    public static func mock() -> NimbusOrder {
		        NimbusOrder()
		    }
		}
		#endif
		"""#, "NimbusPlanner.swift": #"""
		public import Sharing
		public import SafeDI
		public import ClosingProbe
		public import Mapping

		@Instantiable(fulfillingAdditionalTypes: [(any CobaltApi).self])
		public final class NimbusPlanner: Instantiable, CobaltApi, Probed, Sendable {
		    public init(velvetIsOpen: @escaping @Sendable () -> String, retries: Int = 3) {
		        self.velvetIsOpen = velvetIsOpen
		        self.retries = retries
		        self.probe = Probe("NimbusPlanner", [.closure("velvetIsOpen", { velvetIsOpen() }), .value("retries", retries)])
		    }
		    @Forwarded let velvetIsOpen: @Sendable () -> String
		    private let retries: Int
		    public let probe: Probe
		}
		"""#, "NimbusScreen.swift": #"""
		public import Sharing
		public import ClosingProbe
		public import Mapping
		public import SafeDI

		@Instantiable(generateDependencyTree: true)
		public final class NimbusScreen: Instantiable, MeadowProviding, Probed {
		    public init(nimbusApi: (any NimbusApi)?) {
		        self.nimbusApi = nimbusApi
		        self.probe = Probe("NimbusScreen", [.value("nimbusApi", nimbusApi)])
		    }
		    @Received(onlyIfAvailable: true) private let nimbusApi: (any NimbusApi)?
		    public let probe: Probe
		    private var visits = 0
		}
		"""#, "OpalHandler.swift": #"""
		public import ClosingProbe
		public import Sharing
		public import SafeDI
		public import Mapping

		public typealias OpalHandler = @Sendable () -> Int
		"""#, "PebbleGateway.swift": #"""
		public import SafeDI
		public import ClosingProbe
		public import Mapping
		public import Sharing

		@Instantiable(fulfillingAdditionalTypes: [(any LanternProviding).self])
		public final class PebbleGateway: Instantiable, LanternProviding, Probed {
		    @Instantiated let irisMonitorBuilder: Instantiator<IrisMonitor>
		    @Forwarded private let graniteUser: GraniteUser
		    @Received private let counts: Bool
		    @Received let anyLanternProvidingBuilder: SendableErasedInstantiator<(graniteUser: GraniteUser, nimbusOrder: NimbusOrder, opalHandler: OpalHandler), AnyLanternProviding>
		    @Forwarded let opalHandler: OpalHandler
		    @Received let identifier: String
		    @Received let meadowFeed: MeadowFeed
		    @Received let glacierNimbusOrder: NimbusOrder
		    @Forwarded private let nimbusOrder: NimbusOrder
		    public init(irisMonitorBuilder: Instantiator<IrisMonitor>, graniteUser: GraniteUser, counts: Bool, anyLanternProvidingBuilder: SendableErasedInstantiator<(graniteUser: GraniteUser, nimbusOrder: NimbusOrder, opalHandler: OpalHandler), AnyLanternProviding>, opalHandler: @escaping OpalHandler, identifier: String, meadowFeed: MeadowFeed, glacierNimbusOrder: NimbusOrder, nimbusOrder: NimbusOrder) {
		        self.irisMonitorBuilder = irisMonitorBuilder
		        self.graniteUser = graniteUser
		        self.counts = counts
		        self.anyLanternProvidingBuilder = anyLanternProvidingBuilder
		        self.opalHandler = opalHandler
		        self.identifier = identifier
		        self.meadowFeed = meadowFeed
		        self.glacierNimbusOrder = glacierNimbusOrder
		        self.nimbusOrder = nimbusOrder
		        self.probe = Probe("PebbleGateway", [.builder("irisMonitorBuilder", { irisMonitorBuilder.instantiate() }), .value("graniteUser", graniteUser), .value("counts", counts), .builder("anyLanternProvidingBuilder", { anyLanternProvidingBuilder.instantiate((graniteUser: Recorder.sample("graniteUser") { GraniteUser() }, nimbusOrder: Recorder.sample("nimbusOrder") { NimbusOrder() }, opalHandler: { [number = Recorder.number("opalHandler")] in number })) }), .closure("opalHandler", { opalHandler() }), .value("identifier", identifier), .value("meadowFeed", meadowFeed), .value("glacierNimbusOrder", glacierNimbusOrder), .value("nimbusOrder", nimbusOrder)])
		    }
		    public let probe: Probe
		    private var visits = 0
		}
		"""#, "TimberTracker.swift": #"""
		public import Sharing
		public import Mapping
		public import SafeDI
		public import ClosingProbe

		@Instantiable
		public final class TimberTracker: Instantiable, BirchProviding, Probed, Sendable {
		    init(retries: Int = 3) {
		        self.retries = retries
		        self.probe = Probe("TimberTracker", [.value("retries", retries)])
		    }
		    private let retries: Int
		    public let probe: Probe
		}
		"""#, "Types.swift": #"""
		public import SafeDI
		public import ClosingProbe
		public import Sharing
		public import Mapping

		@Instantiable(isRoot: true)
		public final class QuillRoot: Instantiable, Probed {
		    @Instantiated private let rippleSessionBuilder: Instantiator<HarborSpace.RippleSession>
		    @Instantiated(fulfilledByType: "IrisManager", onlyIfAvailable: true) let acorning: (any Acorning)?
		    @Instantiated let birchPlannerBuilder: Instantiator<BirchPlanner>
		    @Instantiated let nimbusYarrowQueue: NimbusYarrowQueue
		    @Instantiated(fulfilledByType: "MeadowIndex") let nectarApi: any NectarApi
		    @Instantiated let pebbleCoordinatorBuilder: Instantiator<PebbleCoordinator>
		    public init(rippleSessionBuilder: Instantiator<HarborSpace.RippleSession>, acorning: (any Acorning)?, birchPlannerBuilder: Instantiator<BirchPlanner>, nimbusYarrowQueue: NimbusYarrowQueue, nectarApi: any NectarApi, pebbleCoordinatorBuilder: Instantiator<PebbleCoordinator>) {
		        self.rippleSessionBuilder = rippleSessionBuilder
		        self.acorning = acorning
		        self.birchPlannerBuilder = birchPlannerBuilder
		        self.nimbusYarrowQueue = nimbusYarrowQueue
		        self.nectarApi = nectarApi
		        self.pebbleCoordinatorBuilder = pebbleCoordinatorBuilder
		        self.probe = Probe("QuillRoot", [.builder("rippleSessionBuilder", { rippleSessionBuilder.instantiate({ [text = Recorder.text("names")] in text }) }), .value("acorning", acorning), .builder("birchPlannerBuilder", { birchPlannerBuilder.instantiate(Recorder.sample("glacierNimbusOrder") { NimbusOrder() }) }), .value("nimbusYarrowQueue", nimbusYarrowQueue), .value("nectarApi", nectarApi), .builder("pebbleCoordinatorBuilder", { pebbleCoordinatorBuilder.instantiate() })])
		    }
		    public let probe: Probe
		    private var visits = 0
		}
		"""#, "Views/MeadowBox.swift": #"""
		public import Sharing
		public import Mapping
		public import SafeDI
		public import ClosingProbe

		public final class MeadowBox<T>: Probed {
		    public init(_ value: T, _ probe: Probe) {
		        self.value = value
		        self.probe = probe
		    }

		    public var value: T
		    public let probe: Probe
		}
		"""#, "Views/PrairieTracker.swift": #"""
		public import Sharing
		public import Mapping
		public import SafeDI
		public import ClosingProbe

		@Instantiable
		public struct PrairieTracker: Instantiable, Probed, Sendable {
		    @Received let glacierNimbusOrder: NimbusOrder
		    @Instantiated(fulfilledByType: "PebbleGateway", erasedToConcreteExistential: true) private let anyLanternProvidingBuilder: SendableErasedInstantiator<(graniteUser: GraniteUser, nimbusOrder: NimbusOrder, opalHandler: OpalHandler), AnyLanternProviding>
		    @Forwarded private let identifier: String
		    @Received private let meadowFeed: MeadowFeed
		    @Instantiated let birchStoreBuilder: SendableInstantiator<BirchStore>
		    @Forwarded private let counts: Bool
		    public init(glacierNimbusOrder: NimbusOrder, anyLanternProvidingBuilder: SendableErasedInstantiator<(graniteUser: GraniteUser, nimbusOrder: NimbusOrder, opalHandler: OpalHandler), AnyLanternProviding>, identifier: String, meadowFeed: MeadowFeed, birchStoreBuilder: SendableInstantiator<BirchStore>, counts: Bool) {
		        self.glacierNimbusOrder = glacierNimbusOrder
		        self.anyLanternProvidingBuilder = anyLanternProvidingBuilder
		        self.identifier = identifier
		        self.meadowFeed = meadowFeed
		        self.birchStoreBuilder = birchStoreBuilder
		        self.counts = counts
		        self.probe = Probe("PrairieTracker", [.value("glacierNimbusOrder", glacierNimbusOrder), .builder("anyLanternProvidingBuilder", { anyLanternProvidingBuilder.instantiate((graniteUser: Recorder.sample("graniteUser") { GraniteUser() }, nimbusOrder: Recorder.sample("nimbusOrder") { NimbusOrder() }, opalHandler: { [number = Recorder.number("opalHandler")] in number })) }), .value("identifier", identifier), .value("meadowFeed", meadowFeed), .builder("birchStoreBuilder", { birchStoreBuilder.instantiate() }), .value("counts", counts)])
		    }
		    public let probe: Probe
		    public static func customMock(glacierNimbusOrder: NimbusOrder, anyLanternProvidingBuilder: SendableErasedInstantiator<(graniteUser: GraniteUser, nimbusOrder: NimbusOrder, opalHandler: OpalHandler), AnyLanternProviding>, identifier: String, meadowFeed: MeadowFeed, birchStoreBuilder: SendableInstantiator<BirchStore>, counts: Bool) -> PrairieTracker {
		        PrairieTracker(glacierNimbusOrder: glacierNimbusOrder, anyLanternProvidingBuilder: anyLanternProvidingBuilder, identifier: identifier, meadowFeed: meadowFeed, birchStoreBuilder: birchStoreBuilder, counts: counts)
		    }
		}
		"""#, "Views/ThistleVault.swift": #"""
		public import SafeDI
		public import ClosingProbe
		public import Sharing
		public import Mapping

		@Instantiable(fulfillingAdditionalTypes: [NimbusApi.self, (any AcornProviding).self])
		public final class ThistleVault: Instantiable, NimbusApi, AcornProviding, Probed, Sendable {
		    @Instantiated(fulfilledByType: "IrisMonitor") let zephyrIrisMonitorBuilder: SendableErasedInstantiator<(), IrisMonitor>
		    @Received private let quillKestrelService: QuillKestrelService
		    public init(zephyrIrisMonitorBuilder: SendableErasedInstantiator<(), IrisMonitor>, quillKestrelService: QuillKestrelService) {
		        self.zephyrIrisMonitorBuilder = zephyrIrisMonitorBuilder
		        self.quillKestrelService = quillKestrelService
		        self.probe = Probe("ThistleVault", [.builder("zephyrIrisMonitorBuilder", { zephyrIrisMonitorBuilder.instantiate() }), .value("quillKestrelService", quillKestrelService)])
		    }
		    public let probe: Probe
		}
		"""#, "Views/TypesExtra.swift": #"""
		public import Mapping
		public import Sharing
		public import ClosingProbe
		public import SafeDI

		@Instantiable
		public final class ZincClient: Instantiable, Probed, Sendable {
		    @Instantiated private let harborCoordinatorBuilder: SendableInstantiator<MeadowBox<[Int]>>
		    @Instantiated(fulfilledByType: "ZincCache") let nimbusApi: SendableLazilyInstantiated<any NimbusApi>
		    @Instantiated private let irisManager: SendableLazilyInstantiated<IrisManager>
		    @Instantiated(fulfilledByType: "BirchBadge") let birchBadgeBuilder: SendableErasedInstantiator<(identifier: String, isOpen: Int, nimbusOrder: NimbusOrder), BirchBadge>
		    @Instantiated let juniperRouterBuilder: SendableInstantiator<JuniperRouter>
		    init(harborCoordinatorBuilder: SendableInstantiator<MeadowBox<[Int]>>, nimbusApi: SendableLazilyInstantiated<any NimbusApi>, irisManager: SendableLazilyInstantiated<IrisManager>, birchBadgeBuilder: SendableErasedInstantiator<(identifier: String, isOpen: Int, nimbusOrder: NimbusOrder), BirchBadge>, juniperRouterBuilder: SendableInstantiator<JuniperRouter>, style: ZincClient.Style = .plain) {
		        self.harborCoordinatorBuilder = harborCoordinatorBuilder
		        self.nimbusApi = nimbusApi
		        self.irisManager = irisManager
		        self.birchBadgeBuilder = birchBadgeBuilder
		        self.juniperRouterBuilder = juniperRouterBuilder
		        self.style = style
		        self.probe = Probe("ZincClient", [.builder("harborCoordinatorBuilder", { harborCoordinatorBuilder.instantiate() }), .lazy("nimbusApi", { nimbusApi.instance }), .lazy("irisManager", { irisManager.instance }), .builder("birchBadgeBuilder", { birchBadgeBuilder.instantiate((identifier: Recorder.text("identifier"), isOpen: Recorder.number("isOpen"), nimbusOrder: Recorder.sample("nimbusOrder") { NimbusOrder() })) }), .builder("juniperRouterBuilder", { juniperRouterBuilder.instantiate() }), .value("style", style)])
		    }
		    private let style: ZincClient.Style
		    public let probe: Probe
		    public enum Style: Sendable {
		        case plain, loud
		    }
		}
		"""#, "WillowManager.swift": #"""
		public import SafeDI
		public import ClosingProbe
		public import Mapping
		public import Sharing

		@Instantiable(generateDependencyTree: true)
		public final class WillowManager: Echoing, Instantiable, Probed {
		    @Received let rippleSessionBuilder: Instantiator<HarborSpace.RippleSession>
		    @Instantiated let zincClient: ZincClient
		    @Instantiated(fulfilledByType: "RavenSorter") let ravenSorterBuilder: ErasedInstantiator<(counts2: [String], flintOrder: FlintOrder?, note: String), RavenSorter>
		    @Received let birchPlannerBuilder: Instantiator<BirchPlanner>
		    public init(rippleSessionBuilder: Instantiator<HarborSpace.RippleSession>, zincClient: ZincClient, ravenSorterBuilder: ErasedInstantiator<(counts2: [String], flintOrder: FlintOrder?, note: String), RavenSorter>, birchPlannerBuilder: Instantiator<BirchPlanner>) {
		        self.rippleSessionBuilder = rippleSessionBuilder
		        self.zincClient = zincClient
		        self.ravenSorterBuilder = ravenSorterBuilder
		        self.birchPlannerBuilder = birchPlannerBuilder
		        self.probe = Probe("WillowManager", [.builder("rippleSessionBuilder", { rippleSessionBuilder.instantiate({ [text = Recorder.text("names")] in text }) }), .value("zincClient", zincClient), .builder("ravenSorterBuilder", { ravenSorterBuilder.instantiate((counts2: [Recorder.text("counts2")], flintOrder: Recorder.sample("flintOrder") { FlintOrder() }, note: Recorder.text("note"))) }), .builder("birchPlannerBuilder", { birchPlannerBuilder.instantiate(Recorder.sample("glacierNimbusOrder") { NimbusOrder() }) })])
		    }
		    public let probe: Probe
		    private var visits = 0
		}
		"""#, "ZincCache.swift": #"""
		public import SafeDI
		public import ClosingProbe
		public import Mapping
		public import Sharing

		@Instantiable
		public actor ZincCache: NimbusApi, Instantiable, Probed {
		    @Instantiated let quillKestrelServiceBuilder: SendableInstantiator<QuillKestrelService>
		    public init(quillKestrelServiceBuilder: SendableInstantiator<QuillKestrelService>, retries: Int = 3) {
		        self.quillKestrelServiceBuilder = quillKestrelServiceBuilder
		        self.retries = retries
		        self.probe = Probe("ZincCache", [.builder("quillKestrelServiceBuilder", { quillKestrelServiceBuilder.instantiate() }), .value("retries", retries)])
		    }
		    private let retries: Int
		    public nonisolated let probe: Probe
		}
		"""#]),
	],
	"200786": [
		FrozenAppModule(name: "ClosingProbe", packageName: "probe", runsSafeDI: false, dependencies: [], files: ["ClosingProbe.swift": closingProbeSource]),
		FrozenAppModule(name: "Profile", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe"], files: ["Types.swift": #"""
		import ClosingProbe
		import SafeDI

		public struct AnyFlintProviding: Probed {
		    public init(_ value: any FlintProviding) {
		        self.value = value
		    }

		    public let value: any FlintProviding

		    public var probe: Probe {
		        (value as! any Probed).probe
		    }
		}

		public struct TimberToken: Probed, Sendable {
		    public init() {}
		    public let probe = Probe("TimberToken")
		}

		@Instantiable(fulfillingAdditionalTypes: [(any QuartzVending).self])
		public final class AcornWriter: QuartzVending, Instantiable, Probed {
		    @Received private let sageEngine: SageEngine
		    @Received(onlyIfAvailable: true) let ambering: (any Ambering)?
		    #if LANTERN_TRIAL
		    @Instantiated private let kestrelUmberEditor: UmberEditor
		    public init(sageEngine: SageEngine, ambering: (any Ambering)?, kestrelUmberEditor: UmberEditor) {
		        self.sageEngine = sageEngine
		        self.ambering = ambering
		        self.kestrelUmberEditor = kestrelUmberEditor
		        self.probe = Probe("AcornWriter", [.value("sageEngine", sageEngine), .value("ambering", ambering), .value("kestrelUmberEditor", kestrelUmberEditor)])
		    }
		    #else
		    public init(sageEngine: SageEngine, ambering: (any Ambering)?) {
		        self.sageEngine = sageEngine
		        self.ambering = ambering
		        self.probe = Probe("AcornWriter", [.value("sageEngine", sageEngine), .value("ambering", ambering)])
		    }
		    #endif
		    public let probe: Probe
		    private var visits = 0
		}

		public protocol MapleVending: AnyObject {}

		@Instantiable
		public actor SageEngine: Instantiable, Probed {
		    @Instantiated let umberEditorBuilder: SendableInstantiator<UmberEditor>
		    package init(umberEditorBuilder: SendableInstantiator<UmberEditor>) {
		        self.umberEditorBuilder = umberEditorBuilder
		        self.probe = Probe("SageEngine", [.builder("umberEditorBuilder", { umberEditorBuilder.instantiate() })])
		    }
		    public nonisolated let probe: Probe
		}

		public protocol Sageing: Sendable, AnyObject {}

		@Instantiable(fulfillingAdditionalTypes: [Sageing.self])
		public final class SageEditor: Sageing, Instantiable, FlintProviding, Probed, Sendable {
		    @Received let sageEngine: SageEngine
		    @Instantiated(fulfilledByType: "BasaltGateway") private let meadowApiBuilder: SendableErasedInstantiator<(), any MeadowApi>
		    public init(sageEngine: SageEngine, meadowApiBuilder: SendableErasedInstantiator<(), any MeadowApi>, style: SageEditor.Style = .plain) {
		        self.sageEngine = sageEngine
		        self.meadowApiBuilder = meadowApiBuilder
		        self.style = style
		        self.probe = Probe("SageEditor", [.value("sageEngine", sageEngine), .builder("meadowApiBuilder", { meadowApiBuilder.instantiate() }), .value("style", style)])
		    }
		    private let style: SageEditor.Style
		    public let probe: Probe
		    public enum Style: Sendable {
		        case plain, loud
		    }
		}

		public protocol QuartzVending {}

		public protocol Junipering {}

		public struct AnySageing: Probed, Sendable {
		    public init(_ value: any Sageing) {
		        self.value = value
		    }

		    public let value: any Sageing

		    public var probe: Probe {
		        (value as! any Probed).probe
		    }
		}

		public protocol IrisApi {}

		public protocol MeadowApi {}

		@Instantiable
		public actor UmberEditor: Instantiable, Probed {
		    package init() {
		        self.probe = Probe("UmberEditor", [])
		    }
		    public nonisolated let probe: Probe
		}

		public protocol VelvetDetecting: Sendable {}

		public protocol Ambering: Sendable {}

		public protocol FlintProviding {}

		@Instantiable(fulfillingAdditionalTypes: [MapleVending.self])
		open class LanternGateway: Instantiable, MapleVending, Probed {
		    @Instantiated(fulfilledByType: "JuniperCoordinator") private let irisApiBuilder: ErasedInstantiator<(), any IrisApi>
		    @Forwarded let timberToken: TimberToken?
		    @Received(onlyIfAvailable: true) let title: String?
		    @Forwarded private let kelpTimberToken: TimberToken
		    @Received let sageEngine: SageEngine
		    public init(irisApiBuilder: ErasedInstantiator<(), any IrisApi>, timberToken: TimberToken?, title: String?, kelpTimberToken: TimberToken, sageEngine: SageEngine) {
		        self.irisApiBuilder = irisApiBuilder
		        self.timberToken = timberToken
		        self.title = title
		        self.kelpTimberToken = kelpTimberToken
		        self.sageEngine = sageEngine
		        self.probe = Probe("LanternGateway", [.builder("irisApiBuilder", { irisApiBuilder.instantiate() }), .value("timberToken", timberToken), .value("title", title), .value("kelpTimberToken", kelpTimberToken), .value("sageEngine", sageEngine)])
		    }
		    public let probe: Probe
		    private var visits = 0
		}
		"""#]),
		FrozenAppModule(name: "Billing", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Profile"], files: ["BasaltGateway.swift": #"""
		import ClosingProbe
		import SafeDI
		import Profile

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [MeadowApi.self])
		public struct BasaltGateway: Instantiable, MeadowApi, Probed {
		    public init(quillUplandProviding: any UplandProviding, juniperBadge: JuniperBadge, orchidApi: any OrchidApi & UplandProviding, `class`: LazilyInstantiated<JuniperBadge>, amberingBuilder: ErasedInstantiator<(), any Ambering>, uplandProviding: LazilyInstantiated<any UplandProviding & OrchidApi>, umberEditor: UmberEditor, sageEngine: SageEngine, limit: @autoclosure () -> Int = 7) {
		        self.quillUplandProviding = quillUplandProviding
		        self.juniperBadge = juniperBadge
		        self.orchidApi = orchidApi
		        self.class = `class`
		        self.amberingBuilder = amberingBuilder
		        self.uplandProviding = uplandProviding
		        self.umberEditor = umberEditor
		        self.sageEngine = sageEngine
		        self.limit = limit()
		        self.probe = Probe("BasaltGateway", [.value("quillUplandProviding", quillUplandProviding), .value("juniperBadge", juniperBadge), .value("orchidApi", orchidApi), .lazy("class", { `class`.instance }), .builder("amberingBuilder", { amberingBuilder.instantiate() }), .lazy("uplandProviding", { uplandProviding.instance }), .value("umberEditor", umberEditor), .value("sageEngine", sageEngine), .value("limit", self.limit)])
		    }
		    @Received(fulfilledByDependencyNamed: "uplandProviding", ofType: (any UplandProviding & OrchidApi).self) private let quillUplandProviding: any UplandProviding
		    @Instantiated let juniperBadge: JuniperBadge
		    @Instantiated let orchidApi: any OrchidApi & UplandProviding
		    @Instantiated let `class`: LazilyInstantiated<JuniperBadge>
		    @Instantiated(fulfilledByType: "EmberStore") private let amberingBuilder: ErasedInstantiator<(), any Ambering>
		    @Instantiated private let uplandProviding: LazilyInstantiated<any UplandProviding & OrchidApi>
		    @Instantiated private let umberEditor: UmberEditor
		    @Received let sageEngine: SageEngine
		    private let limit: Int
		    public let probe: Probe
		}

		public protocol OrchidApi {}

		@Instantiable
		public struct JuniperCoordinator: IrisApi, Instantiable, Probed {
		    @Received let sageEngine: SageEngine
		    @Instantiated let sageEngineBuilder: Instantiator<SageEngine>
		    @Instantiated let lanternGatewayBuilder: Instantiator<LanternGateway>
		    public init(sageEngine: SageEngine, sageEngineBuilder: Instantiator<SageEngine>, lanternGatewayBuilder: Instantiator<LanternGateway>) {
		        self.sageEngine = sageEngine
		        self.sageEngineBuilder = sageEngineBuilder
		        self.lanternGatewayBuilder = lanternGatewayBuilder
		        self.probe = Probe("JuniperCoordinator", [.value("sageEngine", sageEngine), .builder("sageEngineBuilder", { sageEngineBuilder.instantiate() }), .builder("lanternGatewayBuilder", { lanternGatewayBuilder.instantiate((kelpTimberToken: Recorder.sample("kelpTimberToken") { TimberToken() }, timberToken: Recorder.sample("timberToken") { TimberToken() })) })])
		    }
		    public let probe: Probe
		}
		"""#, "Views/BasaltWriter.swift": #"""
		import SafeDI
		import Profile
		import ClosingProbe

		@Instantiable
		public final class BasaltWriter: Instantiable, Probed {
		    public init(sageEngine: SageEngine, acornWriter: AcornWriter, retries: Int = 3) {
		        self.sageEngine = sageEngine
		        self.acornWriter = acornWriter
		        self.retries = retries
		        self.probe = Probe("BasaltWriter", [.value("sageEngine", sageEngine), .value("acornWriter", acornWriter), .value("retries", retries)])
		    }
		    @Received let sageEngine: SageEngine
		    @Instantiated private let acornWriter: AcornWriter
		    private let retries: Int
		    public let probe: Probe
		    private var visits = 0
		}

		@Instantiable(fulfillingAdditionalTypes: [Junipering.self])
		public struct JuniperBadge: Instantiable, Junipering, Probed {
		    init(ambering: (any Ambering)?, anyFlintProviding: LazilyInstantiated<AnyFlintProviding>, sageEngine: SageEngine, timberToken2: TimberToken?) {
		        self.ambering = ambering
		        self.anyFlintProviding = anyFlintProviding
		        self.sageEngine = sageEngine
		        self.timberToken2 = timberToken2
		        self.probe = Probe("JuniperBadge", [.value("ambering", ambering), .lazy("anyFlintProviding", { anyFlintProviding.instance }), .value("sageEngine", sageEngine), .value("timberToken2", timberToken2)])
		    }
		    @Instantiated(fulfilledByType: "EmberStore", onlyIfAvailable: true) let ambering: (any Ambering)?
		    @Instantiated(fulfilledByType: "RavenService", erasedToConcreteExistential: true) let anyFlintProviding: LazilyInstantiated<AnyFlintProviding>
		    @Received let sageEngine: SageEngine
		    @Received(onlyIfAvailable: true) let timberToken2: TimberToken?
		    public let probe: Probe
		}

		public protocol PrairieDetecting: Sendable {}
		"""#, "ZincReader.swift": #"""
		import Profile
		import ClosingProbe
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [(OrchidApi & UplandProviding).self, (any FlintProviding).self, (any OrchidApi).self])
		public struct ZincReader: Instantiable, FlintProviding, UplandProviding, OrchidApi, Probed {
		    @Instantiated let juniperBadgeBuilder: Instantiator<JuniperBadge>
		    @Instantiated let juniperCoordinator: JuniperCoordinator
		    @Instantiated let prairieSageEditorBuilder: Instantiator<SageEditor>
		    @Received let sageEngine: SageEngine
		    @Received let juniperBadge: JuniperBadge
		    @Received let `class`: LazilyInstantiated<JuniperBadge>
		    @Received(onlyIfAvailable: true) private let title: String?
		    init(juniperBadgeBuilder: Instantiator<JuniperBadge>, juniperCoordinator: JuniperCoordinator, prairieSageEditorBuilder: Instantiator<SageEditor>, sageEngine: SageEngine, juniperBadge: JuniperBadge, `class`: LazilyInstantiated<JuniperBadge>, title: String?) {
		        self.juniperBadgeBuilder = juniperBadgeBuilder
		        self.juniperCoordinator = juniperCoordinator
		        self.prairieSageEditorBuilder = prairieSageEditorBuilder
		        self.sageEngine = sageEngine
		        self.juniperBadge = juniperBadge
		        self.class = `class`
		        self.title = title
		        self.probe = Probe("ZincReader", [.builder("juniperBadgeBuilder", { juniperBadgeBuilder.instantiate() }), .value("juniperCoordinator", juniperCoordinator), .builder("prairieSageEditorBuilder", { prairieSageEditorBuilder.instantiate() }), .value("sageEngine", sageEngine), .value("juniperBadge", juniperBadge), .lazy("class", { `class`.instance }), .value("title", title)])
		    }
		    public let probe: Probe
		}

		public protocol UplandProviding {}
		"""#]),
		FrozenAppModule(name: "App", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Profile", "Billing"], files: ["RavenService.swift": #"""
		import SafeDI
		import Billing
		import ClosingProbe
		import Profile

		@Instantiable
		public final class RavenService: FlintProviding, Instantiable, Probed {
		    @Instantiated(onlyIfAvailable: true) private let velvetDetecting: (any VelvetDetecting)?
		    @Instantiated let basaltWriter: BasaltWriter
		    @Received let sageEngine: SageEngine
		    public init(velvetDetecting: (any VelvetDetecting)?, basaltWriter: BasaltWriter, sageEngine: SageEngine) {
		        self.velvetDetecting = velvetDetecting
		        self.basaltWriter = basaltWriter
		        self.sageEngine = sageEngine
		        self.probe = Probe("RavenService", [.value("velvetDetecting", velvetDetecting), .value("basaltWriter", basaltWriter), .value("sageEngine", sageEngine)])
		    }
		    public let probe: Probe
		    private var visits = 0
		}
		"""#, "SageApi.swift": #"""
		import Profile
		import Billing
		import ClosingProbe
		import SafeDI

		public protocol SageApi: Sendable, AnyObject {}

		public protocol HarborProviding {}

		public enum JuniperSpace {
		    @Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [HarborProviding.self])
		    open class UplandStore: Instantiable, HarborProviding, Probed {
		        init(harborProvidingBuilder: ErasedInstantiator<String, any HarborProviding>, title: String, timberScreenBuilder: Instantiator<TimberScreen>, sageEngine: SageEngine, basaltGateway: LazilyInstantiated<BasaltGateway>) {
		            self.harborProvidingBuilder = harborProvidingBuilder
		            self.title = title
		            self.timberScreenBuilder = timberScreenBuilder
		            self.sageEngine = sageEngine
		            self.basaltGateway = basaltGateway
		            self.probe = Probe("UplandStore", [.builder("harborProvidingBuilder", { harborProvidingBuilder.instantiate(Recorder.text("title")) }), .value("title", title), .builder("timberScreenBuilder", { timberScreenBuilder.instantiate(Recorder.sample("timberToken2") { TimberToken() }) }), .value("sageEngine", sageEngine), .lazy("basaltGateway", { basaltGateway.instance })])
		        }
		        @Received let harborProvidingBuilder: ErasedInstantiator<String, any HarborProviding>
		        @Forwarded private let title: String
		        @Received let timberScreenBuilder: Instantiator<TimberScreen>
		        @Received private let sageEngine: SageEngine
		        @Instantiated let basaltGateway: LazilyInstantiated<BasaltGateway>
		        public let probe: Probe
		        private var visits = 0
		    }
		}
		"""#, "Types.swift": #"""
		import ClosingProbe
		import SafeDI
		import Billing
		import Profile

		@Instantiable(fulfillingAdditionalTypes: [(Ambering & SageApi).self, Ambering.self])
		public final class EmberStore: SageApi, Ambering, Instantiable, Probed, Sendable {
		    @Instantiated(onlyIfAvailable: true) let prairieDetecting: (any PrairieDetecting)?
		    @Received let sageEngine: SageEngine
		    @Instantiated(fulfilledByType: "EmberStore") let yarrowAmberingBuilder: SendableErasedInstantiator<(), any Ambering & SageApi>
		    @Instantiated private let emberStoreBuilder: SendableInstantiator<EmberStore>
		    init(prairieDetecting: (any PrairieDetecting)?, sageEngine: SageEngine, yarrowAmberingBuilder: SendableErasedInstantiator<(), any Ambering & SageApi>, emberStoreBuilder: SendableInstantiator<EmberStore>, caption: String = "plain") {
		        self.prairieDetecting = prairieDetecting
		        self.sageEngine = sageEngine
		        self.yarrowAmberingBuilder = yarrowAmberingBuilder
		        self.emberStoreBuilder = emberStoreBuilder
		        self.caption = caption
		        self.probe = Probe("EmberStore", [.value("prairieDetecting", prairieDetecting), .value("sageEngine", sageEngine), .builder("yarrowAmberingBuilder", { yarrowAmberingBuilder.instantiate() }), .builder("emberStoreBuilder", { emberStoreBuilder.instantiate() }), .value("caption", caption)])
		    }
		    private let caption: String
		    public let probe: Probe
		}

		@Instantiable(generateDependencyTree: true)
		public final class TimberScreen: Instantiable, Probed {
		    public init(quartzVending: LazilyInstantiated<any QuartzVending>, timberScreenBuilder: Instantiator<TimberScreen>, basaltGateway: BasaltGateway, harborProvidingBuilder: ErasedInstantiator<String, any HarborProviding>?, sageEngine: SageEngine, timberToken2: TimberToken, sageEditorBuilder: ErasedInstantiator<(), AnySageing>, mapleVendingBuilder: ErasedInstantiator<(kelpTimberToken: TimberToken, timberToken: TimberToken?), any MapleVending>, alderBasaltGateway: BasaltGateway, style: TimberScreen.Style = TimberScreen.Style.plain) {
		        self.quartzVending = quartzVending
		        self.timberScreenBuilder = timberScreenBuilder
		        self.basaltGateway = basaltGateway
		        self.harborProvidingBuilder = harborProvidingBuilder
		        self.sageEngine = sageEngine
		        self.timberToken2 = timberToken2
		        self.sageEditorBuilder = sageEditorBuilder
		        self.mapleVendingBuilder = mapleVendingBuilder
		        self.alderBasaltGateway = alderBasaltGateway
		        self.style = style
		        self.probe = Probe("TimberScreen", [.lazy("quartzVending", { quartzVending.instance }), .builder("timberScreenBuilder", { timberScreenBuilder.instantiate(Recorder.sample("timberToken2") { TimberToken() }) }), .value("basaltGateway", basaltGateway), .builder("harborProvidingBuilder", harborProvidingBuilder.map { builder in { builder.instantiate(Recorder.text("title")) } }), .value("sageEngine", sageEngine), .value("timberToken2", timberToken2), .builder("sageEditorBuilder", { sageEditorBuilder.instantiate() }), .builder("mapleVendingBuilder", { mapleVendingBuilder.instantiate((kelpTimberToken: Recorder.sample("kelpTimberToken") { TimberToken() }, timberToken: Recorder.sample("timberToken") { TimberToken() })) }), .value("alderBasaltGateway", alderBasaltGateway), .value("style", style)])
		    }
		    @Instantiated private let quartzVending: LazilyInstantiated<any QuartzVending>
		    @Received let timberScreenBuilder: Instantiator<TimberScreen>
		    @Instantiated let basaltGateway: BasaltGateway
		    @Received(onlyIfAvailable: true) let harborProvidingBuilder: ErasedInstantiator<String, any HarborProviding>?
		    @Received let sageEngine: SageEngine
		    @Forwarded private let timberToken2: TimberToken
		    @Instantiated(fulfilledByType: "SageEditor", erasedToConcreteExistential: true) let sageEditorBuilder: ErasedInstantiator<(), AnySageing>
		    @Instantiated(fulfilledByType: "LanternGateway") private let mapleVendingBuilder: ErasedInstantiator<(kelpTimberToken: TimberToken, timberToken: TimberToken?), any MapleVending>
		    @Instantiated private let alderBasaltGateway: BasaltGateway
		    private let style: TimberScreen.Style
		    public let probe: Probe
		    public enum Style: Sendable {
		        case plain, loud
		    }
		    private var visits = 0
		}
		"""#]),
		FrozenAppModule(name: "Top", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Profile", "Billing", "App"], files: ["RippleMain.swift": #"""
		import ClosingProbe
		import Profile
		import Billing
		import App
		import SafeDI

		@Instantiable(isRoot: true)
		public struct RippleMain: Instantiable, Probed {
		    @Instantiated private let sageEngine: SageEngine
		    @Instantiated let timberScreenBuilder: Instantiator<TimberScreen>
		    @Instantiated(fulfilledByType: "JuniperSpace.UplandStore") private let harborProvidingBuilder: ErasedInstantiator<String, any HarborProviding>
		    public init(sageEngine: SageEngine, timberScreenBuilder: Instantiator<TimberScreen>, harborProvidingBuilder: ErasedInstantiator<String, any HarborProviding>) {
		        self.sageEngine = sageEngine
		        self.timberScreenBuilder = timberScreenBuilder
		        self.harborProvidingBuilder = harborProvidingBuilder
		        self.probe = Probe("RippleMain", [.value("sageEngine", sageEngine), .builder("timberScreenBuilder", { timberScreenBuilder.instantiate(Recorder.sample("timberToken2") { TimberToken() }) }), .builder("harborProvidingBuilder", { harborProvidingBuilder.instantiate(Recorder.text("title")) })])
		    }
		    public let probe: Probe
		}
		"""#, "Fillers.swift": #"""
		import ClosingProbe
		import Profile
		import Billing
		import App
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [(any PrairieDetecting).self])
		public final class PrairieStore: Instantiable, PrairieDetecting, Probed, Sendable {
		    public init() {
		        self.probe = Probe("PrairieStore", [])
		    }
		    public let probe: Probe
		}

		@Instantiable(fulfillingAdditionalTypes: [(any VelvetDetecting).self])
		public final class VelvetStore: Instantiable, VelvetDetecting, Probed, Sendable {
		    public init() {
		        self.probe = Probe("VelvetStore", [])
		    }
		    public let probe: Probe
		}
		"""#]),
	],
]
