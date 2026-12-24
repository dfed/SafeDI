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

/// A frozen app of the closing run with a library type whose generated initializer doesn’t compile, by seed, written as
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
]
