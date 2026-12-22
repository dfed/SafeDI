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

/// Three frozen apps of the closing run whose functions per path a text rewrite could not merge, by seed: each module with
/// its package, whether SafeDI runs for it, the modules it depends on and its files. `ClosingProbe`, the module that records
/// what each type received, is the same in all three (`closingProbeSource`).
let libraryOwnTreeFrozenApps: [String: [FrozenAppModule]] = [
	"200102": [
		FrozenAppModule(name: "ClosingProbe", packageName: "probe", runsSafeDI: false, dependencies: [], files: ["ClosingProbe.swift": closingProbeSource]),
		FrozenAppModule(name: "Tallying", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe"], files: ["Types.swift": #"""
			import ClosingProbe
			import SafeDI

			@globalActor
			public actor AcornActor {
			    public static let shared = AcornActor()
			}

			public protocol OpalVending {}

			public protocol UplandUmberProviding: Sendable {}

			public struct UplandPlanner: Probed, Sendable {
			    public init(_ probe: Probe) {
			        self.probe = probe
			    }

			    public let probe: Probe
			}

			@Instantiable(fulfillingAdditionalTypes: [(any SageApi).self])
			extension UplandPlanner: Instantiable, SageApi {
			    package static func instantiate() -> UplandPlanner {
			        UplandPlanner(Probe("UplandPlanner", []))
			    }
			}

			public protocol SaffronProviding: Sendable {}

			@Instantiable
			public final class HarborManager: MapleProviding, Instantiable, Probed, Sendable {
			    @Received(onlyIfAvailable: true) let identifier: Int?
			    @Received let lanternMake: String?
			    @SafeDI.Received let saffronProvidingBuilder: SendableErasedInstantiator<(), any SaffronProviding>
			    @Instantiated let uplandPlanner: UplandPlanner
			    @Received let harborManagerBuilder: SendableInstantiator<HarborManager>
			    package init(identifier: Int?, lanternMake: String?, saffronProvidingBuilder: SendableErasedInstantiator<(), any SaffronProviding>, uplandPlanner: UplandPlanner, harborManagerBuilder: SendableInstantiator<HarborManager>) {
			        self.identifier = identifier
			        self.lanternMake = lanternMake
			        self.saffronProvidingBuilder = saffronProvidingBuilder
			        self.uplandPlanner = uplandPlanner
			        self.harborManagerBuilder = harborManagerBuilder
			        self.probe = Probe("HarborManager", [.value("identifier", identifier), .value("lanternMake", lanternMake), .builder("saffronProvidingBuilder", { saffronProvidingBuilder.instantiate() }), .value("uplandPlanner", uplandPlanner), .builder("harborManagerBuilder", { harborManagerBuilder.instantiate() })])
			    }
			    public let probe: Probe
			}

			@Instantiable
			public final class ZephyrLedger: HarborProviding, Instantiable, Probed {
			    @Received private let saffronProvidingBuilder: SafeDI.SendableErasedInstantiator<(), any SaffronProviding>
			    @Received let lanternMake: String?
			    public init(saffronProvidingBuilder: SafeDI.SendableErasedInstantiator<(), any SaffronProviding>, lanternMake: String?) {
			        self.saffronProvidingBuilder = saffronProvidingBuilder
			        self.lanternMake = lanternMake
			        self.probe = Probe("ZephyrLedger", [.builder("saffronProvidingBuilder", { saffronProvidingBuilder.instantiate() }), .value("lanternMake", lanternMake)])
			    }
			    public let probe: Probe
			    private var visits = 0
			}

			public protocol Zincing {}

			package protocol SageApi: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class LinenReader: Instantiable, Probed {
			    public init(linenReaderBuilder: ErasedInstantiator<(), LinenReader>, hint: String? = nil) {
			        self.linenReaderBuilder = linenReaderBuilder
			        self.hint = hint
			        self.probe = Probe("LinenReader", [.builder("linenReaderBuilder", { linenReaderBuilder.instantiate() }), .value("hint", hint)])
			    }
			    @Received private let linenReaderBuilder: ErasedInstantiator<(), LinenReader>
			    private let hint: String?
			    public let probe: Probe
			    private var visits = 0
			}

			package protocol MapleProviding: Sendable {}

			@SafeDI.Instantiable(fulfillingAdditionalTypes: [(any IndigoProviding).self])
			public final class CedarParser: Instantiable, IndigoProviding, BasaltProviding, Probed, Sendable {
			    @SafeDI.Instantiated(fulfilledByType: "NimbusIndex") let zincingBuilder: SafeDI.SendableErasedInstantiator<(), any Zincing>
			    public init(zincingBuilder: SafeDI.SendableErasedInstantiator<(), any Zincing>) {
			        self.zincingBuilder = zincingBuilder
			        self.probe = Probe("CedarParser", [.builder("zincingBuilder", { zincingBuilder.instantiate() })])
			    }
			    public let probe: Probe
			}

			public struct VesperUser: Probed, Sendable {
			    public init() {}
			    public let probe = Probe("VesperUser")
			}

			package protocol BasaltProviding: Sendable {}

			package protocol KestrelProviding: Sendable {}

			public protocol IndigoProviding: Sendable {}

			@AcornActor
			@Instantiable(fulfillingAdditionalTypes: [UplandUmberProviding.self])
			public final class UplandCache: UplandUmberProviding, Instantiable, Probed, Sendable {
			    @Received private let lanternMake: String?
			    @SafeDI.Forwarded let vesperUser: VesperUser
			    @Received(fulfilledByDependencyNamed: "cedarParser", ofType: CedarParser.self) let indigoProviding: any IndigoProviding
			    @SafeDI.Received let harborManagerBuilder: SafeDI.SendableInstantiator<HarborManager>
			    @Forwarded let cedarParser: CedarParser
			    @SafeDI.Instantiated let zephyrLedgerBuilder: SendableInstantiator<ZephyrLedger>
			    @SafeDI.Received let saffronProvidingBuilder: SendableErasedInstantiator<(), any SaffronProviding>
			    public nonisolated init(lanternMake: String?, vesperUser: VesperUser, indigoProviding: any IndigoProviding, harborManagerBuilder: SafeDI.SendableInstantiator<HarborManager>, cedarParser: CedarParser, zephyrLedgerBuilder: SendableInstantiator<ZephyrLedger>, saffronProvidingBuilder: SendableErasedInstantiator<(), any SaffronProviding>) {
			        self.lanternMake = lanternMake
			        self.vesperUser = vesperUser
			        self.indigoProviding = indigoProviding
			        self.harborManagerBuilder = harborManagerBuilder
			        self.cedarParser = cedarParser
			        self.zephyrLedgerBuilder = zephyrLedgerBuilder
			        self.saffronProvidingBuilder = saffronProvidingBuilder
			        self.probe = Probe("UplandCache", [.value("lanternMake", lanternMake), .value("vesperUser", vesperUser), .value("indigoProviding", indigoProviding), .builder("harborManagerBuilder", { harborManagerBuilder.instantiate() }), .value("cedarParser", cedarParser), .builder("zephyrLedgerBuilder", { zephyrLedgerBuilder.instantiate() }), .builder("saffronProvidingBuilder", { saffronProvidingBuilder.instantiate() })])
			    }
			    public nonisolated let probe: Probe
			}

			public protocol MeadowApi {}

			public protocol HarborProviding: AnyObject {}
			"""#]),
		FrozenAppModule(name: "Onboarding", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Tallying"], files: ["Models/AcornProviding.swift": #"""
			import SafeDI
			import ClosingProbe
			import Tallying

			package protocol AcornProviding: Sendable {}
			"""#, "Models/TimberDetecting.swift": #"""
			import SafeDI
			import Tallying
			import ClosingProbe

			public protocol TimberDetecting: Sendable {}

			public protocol QuillProviding: Sendable {}

			@SafeDI.Instantiable
			open class KestrelTracker: Instantiable, Probed {
			    public init(quillProvidingBuilder: SafeDI.ErasedInstantiator<(), any QuillProviding>, saffronProvidingBuilder: SendableErasedInstantiator<(), any SaffronProviding>, harborProviding: any HarborProviding, lanternMake: String?, zephyrLedger: ZephyrLedger, basaltKestrelTrackerBuilder: SafeDI.ErasedInstantiator<(), KestrelTracker>) {
			        self.quillProvidingBuilder = quillProvidingBuilder
			        self.saffronProvidingBuilder = saffronProvidingBuilder
			        self.harborProviding = harborProviding
			        self.lanternMake = lanternMake
			        self.zephyrLedger = zephyrLedger
			        self.basaltKestrelTrackerBuilder = basaltKestrelTrackerBuilder
			        self.probe = Probe("KestrelTracker", [.builder("quillProvidingBuilder", { quillProvidingBuilder.instantiate() }), .builder("saffronProvidingBuilder", { saffronProvidingBuilder.instantiate() }), .value("harborProviding", harborProviding), .value("lanternMake", lanternMake), .value("zephyrLedger", zephyrLedger), .builder("basaltKestrelTrackerBuilder", { basaltKestrelTrackerBuilder.instantiate() })])
			    }
			    @Instantiated(fulfilledByType: "PrairieLoader") private let quillProvidingBuilder: SafeDI.ErasedInstantiator<(), any QuillProviding>
			    @Received let saffronProvidingBuilder: SendableErasedInstantiator<(), any SaffronProviding>
			    @Received(fulfilledByDependencyNamed: "zephyrLedger", ofType: ZephyrLedger.self) let harborProviding: any HarborProviding
			    @Received let lanternMake: String?
			    @SafeDI.Instantiated let zephyrLedger: ZephyrLedger
			    @Instantiated(fulfilledByType: "KestrelTracker") let basaltKestrelTrackerBuilder: SafeDI.ErasedInstantiator<(), KestrelTracker>
			    public let probe: Probe
			    private var visits = 0
			}
			"""#, "Prairieing.swift": #"""
			import Tallying
			import ClosingProbe
			import SafeDI

			public protocol Prairieing {}

			package protocol AlderApi: Sendable {}

			@AcornActor
			@Instantiable(generateDependencyTree: true)
			public struct EmberEditor: Instantiable, Probed {
			    @Received(onlyIfAvailable: true) let cedarParserBuilder: Instantiator<CedarParser>?
			    @SafeDI.Instantiated let kestrelTrackerBuilder: Instantiator<KestrelTracker>
			    @SafeDI.Instantiated private let opalMixer: any OpalVending
			    @SafeDI.Instantiated let kestrelTracker5: KestrelTracker
			    @SafeDI.Instantiated private let kestrelTracker: SafeDI.LazilyInstantiated<KestrelTracker>
			    #if HARBOR_BETA
			    @Instantiated let prairieGateway: PrairieGateway
			    public init(cedarParserBuilder: Instantiator<CedarParser>?, kestrelTrackerBuilder: Instantiator<KestrelTracker>, opalMixer: any OpalVending, kestrelTracker5: KestrelTracker, kestrelTracker: SafeDI.LazilyInstantiated<KestrelTracker>, prairieGateway: PrairieGateway) {
			        self.cedarParserBuilder = cedarParserBuilder
			        self.kestrelTrackerBuilder = kestrelTrackerBuilder
			        self.opalMixer = opalMixer
			        self.kestrelTracker5 = kestrelTracker5
			        self.kestrelTracker = kestrelTracker
			        self.prairieGateway = prairieGateway
			        self.probe = Probe("EmberEditor", [.builder("cedarParserBuilder", cedarParserBuilder.map { builder in { builder.instantiate() } }), .builder("kestrelTrackerBuilder", { kestrelTrackerBuilder.instantiate() }), .value("opalMixer", opalMixer), .value("kestrelTracker5", kestrelTracker5), .lazy("kestrelTracker", { kestrelTracker.instance }), .value("prairieGateway", prairieGateway)])
			    }
			    #else
			    public init(cedarParserBuilder: Instantiator<CedarParser>?, kestrelTrackerBuilder: Instantiator<KestrelTracker>, opalMixer: any OpalVending, kestrelTracker5: KestrelTracker, kestrelTracker: SafeDI.LazilyInstantiated<KestrelTracker>) {
			        self.cedarParserBuilder = cedarParserBuilder
			        self.kestrelTrackerBuilder = kestrelTrackerBuilder
			        self.opalMixer = opalMixer
			        self.kestrelTracker5 = kestrelTracker5
			        self.kestrelTracker = kestrelTracker
			        self.probe = Probe("EmberEditor", [.builder("cedarParserBuilder", cedarParserBuilder.map { builder in { builder.instantiate() } }), .builder("kestrelTrackerBuilder", { kestrelTrackerBuilder.instantiate() }), .value("opalMixer", opalMixer), .value("kestrelTracker5", kestrelTracker5), .lazy("kestrelTracker", { kestrelTracker.instance })])
			    }
			    #endif
			    public nonisolated let probe: Probe
			}
			"""#, "Types.swift": #"""
			import Tallying
			import SafeDI
			import ClosingProbe

			@Instantiable
			public actor UmberTracker: Instantiable, Probed {
			    public init(caption: String = "plain") {
			        self.caption = caption
			        self.probe = Probe("UmberTracker", [.value("caption", caption)])
			    }
			    private let caption: String
			    public nonisolated let probe: Probe
			}

			@SafeDI.Instantiable(fulfillingAdditionalTypes: [MeadowApi.self])
			package final class GraniteSorter: MeadowApi, Instantiable, Probed {
			    @Instantiated let prairieGateway: PrairieGateway
			    package init(prairieGateway: PrairieGateway) {
			        self.prairieGateway = prairieGateway
			        self.probe = Probe("GraniteSorter", [.value("prairieGateway", prairieGateway)])
			    }
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "VelvetLoader.swift": #"""
			import Tallying
			import ClosingProbe
			import SafeDI

			@SafeDI.Instantiable(fulfillingAdditionalTypes: [AcornProviding.self])
			package actor VelvetLoader: Instantiable, AcornProviding, Probed {
			    package init(velvetLoaderBuilder: SendableErasedInstantiator<(), any AcornProviding>) {
			        self.velvetLoaderBuilder = velvetLoaderBuilder
			        self.probe = Probe("VelvetLoader", [.builder("velvetLoaderBuilder", { velvetLoaderBuilder.instantiate() })])
			    }
			    @SafeDI.Received let velvetLoaderBuilder: SendableErasedInstantiator<(), any AcornProviding>
			    package nonisolated let probe: Probe
			}

			@Instantiable
			public struct WharfManager: Instantiable, Probed {
			    @Received let saffronProvidingBuilder: SafeDI.SendableErasedInstantiator<(), any SaffronProviding>
			    @SafeDI.Instantiated private let wharfManagerBuilder: Instantiator<WharfManager>
			    @Instantiated let uplandCacheBuilder: Instantiator<UplandCache>
			    public init(saffronProvidingBuilder: SafeDI.SendableErasedInstantiator<(), any SaffronProviding>, wharfManagerBuilder: Instantiator<WharfManager>, uplandCacheBuilder: Instantiator<UplandCache>) {
			        self.saffronProvidingBuilder = saffronProvidingBuilder
			        self.wharfManagerBuilder = wharfManagerBuilder
			        self.uplandCacheBuilder = uplandCacheBuilder
			        self.probe = Probe("WharfManager", [.builder("saffronProvidingBuilder", { saffronProvidingBuilder.instantiate() }), .builder("wharfManagerBuilder", { wharfManagerBuilder.instantiate() }), .builder("uplandCacheBuilder", { guard let known0: CedarParser = Recorder.known("CedarParser") else { return "not called" }; return uplandCacheBuilder.instantiate((cedarParser: known0, vesperUser: Recorder.sample("vesperUser") { VesperUser() })) })])
			    }
			    public let probe: Probe
			}
			"""#, "Views/OpalMixer.swift": #"""
			import Tallying
			import SafeDI
			import ClosingProbe

			@SafeDI.Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any OpalVending).self])
			public final class OpalMixer: OpalVending, Instantiable, Probed {
			    public init(birchCache: (any Prairieing)?, lanternMake: String?, birchKestrelTracker: KestrelTracker) {
			        self.birchCache = birchCache
			        self.lanternMake = lanternMake
			        self.birchKestrelTracker = birchKestrelTracker
			        self.probe = Probe("OpalMixer", [.value("birchCache", birchCache), .value("lanternMake", lanternMake), .value("birchKestrelTracker", birchKestrelTracker)])
			    }
			    @Instantiated(onlyIfAvailable: true) let birchCache: (any Prairieing)?
			    @Received private let lanternMake: String?
			    @Instantiated private let birchKestrelTracker: KestrelTracker
			    public let probe: Probe
			    private var visits = 0
			}

			@Instantiable
			public actor PrairieGateway: Instantiable, Probed {
			    @SafeDI.Received let quillReaderBuilder: SendableErasedInstantiator<QuillReader.ForwardedProperties, QuillReader>
			    @SafeDI.Received let graniteSorterBuilder: SafeDI.SendableInstantiator<GraniteSorter>
			    package init(quillReaderBuilder: SendableErasedInstantiator<QuillReader.ForwardedProperties, QuillReader>, graniteSorterBuilder: SafeDI.SendableInstantiator<GraniteSorter>) {
			        self.quillReaderBuilder = quillReaderBuilder
			        self.graniteSorterBuilder = graniteSorterBuilder
			        self.probe = Probe("PrairieGateway", [.builder("quillReaderBuilder", { quillReaderBuilder.instantiate((linenMake: [Recorder.text("linenMake")], note: Recorder.text("note"))) }), .builder("graniteSorterBuilder", { graniteSorterBuilder.instantiate() })])
			    }
			    public nonisolated let probe: Probe
			    nonisolated func platform() -> String {
			        #if os(Linux)
			        "linux"
			        #else
			        "other"
			        #endif
			    }
			}
			"""#, "Views/QuillReader.swift": #"""
			import SafeDI
			import Tallying
			import ClosingProbe

			@SafeDI.Instantiable
			package struct QuillReader: Instantiable, Probed {
			    package init(linenMake: [String], note: String?, graniteSorterBuilder: SafeDI.SendableInstantiator<GraniteSorter>, graniteQuillReaderBuilder: Instantiator<QuillReader>) {
			        self.linenMake = linenMake
			        self.note = note
			        self.graniteSorterBuilder = graniteSorterBuilder
			        self.graniteQuillReaderBuilder = graniteQuillReaderBuilder
			        self.probe = Probe("QuillReader", [.value("linenMake", linenMake), .value("note", note), .builder("graniteSorterBuilder", { graniteSorterBuilder.instantiate() }), .builder("graniteQuillReaderBuilder", { graniteQuillReaderBuilder.instantiate((linenMake: [Recorder.text("linenMake")], note: Recorder.text("note"))) })])
			    }
			    @SafeDI.Forwarded private let linenMake: [String]
			    @SafeDI.Forwarded let note: String?
			    @Received let graniteSorterBuilder: SafeDI.SendableInstantiator<GraniteSorter>
			    @Instantiated let graniteQuillReaderBuilder: Instantiator<QuillReader>
			    package let probe: Probe
			}
			"""#]),
		FrozenAppModule(name: "App", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Tallying", "Onboarding"], files: ["DriftCache.swift": #"""
			import Onboarding
			import SafeDI
			import Tallying
			import ClosingProbe

			@Instantiable(fulfillingAdditionalTypes: [AlderApi.self])
			public final class DriftCache: AlderApi, Instantiable, Probed, Sendable {
			    public init(lanternMake: String?, make: Int, nectarQueueBuilder: SendableInstantiator<NectarQueue>, saffronProvidingBuilder: SendableErasedInstantiator<(), any SaffronProviding>, opalVendingBuilder: SafeDI.SendableErasedInstantiator<(), any OpalVending>, counts: String?, identifier: Int) {
			        self.lanternMake = lanternMake
			        self.make = make
			        self.nectarQueueBuilder = nectarQueueBuilder
			        self.saffronProvidingBuilder = saffronProvidingBuilder
			        self.opalVendingBuilder = opalVendingBuilder
			        self.counts = counts
			        self.identifier = identifier
			        self.probe = Probe("DriftCache", [.value("lanternMake", lanternMake), .value("make", make), .builder("nectarQueueBuilder", { nectarQueueBuilder.instantiate() }), .builder("saffronProvidingBuilder", { saffronProvidingBuilder.instantiate() }), .builder("opalVendingBuilder", { opalVendingBuilder.instantiate() }), .value("counts", counts), .value("identifier", identifier)])
			    }
			    @SafeDI.Received let lanternMake: String?
			    @Forwarded let make: Int
			    @Instantiated let nectarQueueBuilder: SendableInstantiator<NectarQueue>
			    @SafeDI.Received let saffronProvidingBuilder: SendableErasedInstantiator<(), any SaffronProviding>
			    @Instantiated(fulfilledByType: "OpalMixer") let opalVendingBuilder: SafeDI.SendableErasedInstantiator<(), any OpalVending>
			    @Forwarded private let counts: String?
			    @SafeDI.Forwarded let identifier: Int
			    public let probe: Probe
			}
			"""#, "Models/MeadowMain.swift": #"""
			import Tallying
			import Onboarding
			import ClosingProbe
			import SafeDI

			@AcornActor
			@Instantiable(isRoot: true)
			public final class MeadowMain: Instantiable, Probed {
			    package init(velvetLoaderBuilder: SendableErasedInstantiator<(), any AcornProviding>, kestrelProviding: SafeDI.LazilyInstantiated<any KestrelProviding>, cedarParserBuilder: Instantiator<CedarParser>, meadowServiceBuilder: SafeDI.Instantiator<MeadowService>) {
			        self.velvetLoaderBuilder = velvetLoaderBuilder
			        self.kestrelProviding = kestrelProviding
			        self.cedarParserBuilder = cedarParserBuilder
			        self.meadowServiceBuilder = meadowServiceBuilder
			        self.probe = Probe("MeadowMain", [.builder("velvetLoaderBuilder", { velvetLoaderBuilder.instantiate() }), .lazy("kestrelProviding", { kestrelProviding.instance }), .builder("cedarParserBuilder", { cedarParserBuilder.instantiate() }), .builder("meadowServiceBuilder", { meadowServiceBuilder.instantiate(Recorder.text("lanternMake")) })])
			    }
			    @SafeDI.Instantiated(fulfilledByType: "VelvetLoader") private let velvetLoaderBuilder: SendableErasedInstantiator<(), any AcornProviding>
			    @Instantiated(fulfilledByType: "WharfService") let kestrelProviding: SafeDI.LazilyInstantiated<any KestrelProviding>
			    @Instantiated private let cedarParserBuilder: Instantiator<CedarParser>
			    @SafeDI.Instantiated let meadowServiceBuilder: SafeDI.Instantiator<MeadowService>
			    public nonisolated let probe: Probe
			}
			"""#, "Models/PrairieLoader.swift": #"""
			import Onboarding
			import Tallying
			import ClosingProbe
			import SafeDI

			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any QuillProviding).self])
			public struct PrairieLoader: QuillProviding, Instantiable, Probed, Sendable {
			    @SafeDI.Received private let saffronProvidingBuilder: SafeDI.SendableErasedInstantiator<(), any SaffronProviding>
			    @SafeDI.Instantiated let amberManager: AmberManager
			    public init(saffronProvidingBuilder: SafeDI.SendableErasedInstantiator<(), any SaffronProviding>, amberManager: AmberManager) {
			        self.saffronProvidingBuilder = saffronProvidingBuilder
			        self.amberManager = amberManager
			        self.probe = Probe("PrairieLoader", [.builder("saffronProvidingBuilder", { saffronProvidingBuilder.instantiate() }), .value("amberManager", amberManager)])
			    }
			    public let probe: Probe
			}
			"""#, "NectarQueue.swift": #"""
			import Onboarding
			import Tallying
			import SafeDI
			import ClosingProbe

			@SafeDI.Instantiable
			public final class NectarQueue: Instantiable, Probed {
			    init(nectarQueueBuilder: SendableInstantiator<NectarQueue>, umberTracker: SendableLazilyInstantiated<UmberTracker>, caption: String = "plain") {
			        self.nectarQueueBuilder = nectarQueueBuilder
			        self.umberTracker = umberTracker
			        self.caption = caption
			        self.probe = Probe("NectarQueue", [.builder("nectarQueueBuilder", { nectarQueueBuilder.instantiate() }), .lazy("umberTracker", { umberTracker.instance }), .value("caption", caption)])
			    }
			    @SafeDI.Received let nectarQueueBuilder: SendableInstantiator<NectarQueue>
			    @Instantiated let umberTracker: SendableLazilyInstantiated<UmberTracker>
			    private let caption: String
			    public let probe: Probe
			    private var visits = 0
			}
			"""#, "Views/AmberManager.swift": #"""
			import ClosingProbe
			import Tallying
			import SafeDI
			import Onboarding

			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any SaffronProviding).self])
			public final class AmberManager: SaffronProviding, Instantiable, Probed, Sendable {
			    init(duneWharfManagerBuilder: SendableInstantiator<WharfManager>, opalVendingBuilder: SendableErasedInstantiator<(), any OpalVending>?, harborManagerBuilder: SendableInstantiator<HarborManager>, lanternMake: String?) {
			        self.duneWharfManagerBuilder = duneWharfManagerBuilder
			        self.opalVendingBuilder = opalVendingBuilder
			        self.harborManagerBuilder = harborManagerBuilder
			        self.lanternMake = lanternMake
			        self.probe = Probe("AmberManager", [.builder("duneWharfManagerBuilder", { duneWharfManagerBuilder.instantiate() }), .builder("opalVendingBuilder", opalVendingBuilder.map { builder in { builder.instantiate() } }), .builder("harborManagerBuilder", { harborManagerBuilder.instantiate() }), .value("lanternMake", lanternMake)])
			    }
			    @Instantiated let duneWharfManagerBuilder: SendableInstantiator<WharfManager>
			    @SafeDI.Received(onlyIfAvailable: true) private let opalVendingBuilder: SendableErasedInstantiator<(), any OpalVending>?
			    @SafeDI.Instantiated let harborManagerBuilder: SendableInstantiator<HarborManager>
			    @SafeDI.Received let lanternMake: String?
			    public let probe: Probe
			}
			"""#, "Views/BirchCache.swift": #"""
			import ClosingProbe
			import SafeDI
			import Onboarding
			import Tallying

			@Instantiable(fulfillingAdditionalTypes: [(any Prairieing).self])
			public final class BirchCache: Instantiable, Prairieing, Probed {
			    public init(timberDetecting: (any TimberDetecting)?, lanternMake: String?) {
			        self.timberDetecting = timberDetecting
			        self.lanternMake = lanternMake
			        self.probe = Probe("BirchCache", [.value("timberDetecting", timberDetecting), .value("lanternMake", lanternMake)])
			    }
			    @SafeDI.Instantiated(onlyIfAvailable: true) private let timberDetecting: (any TimberDetecting)?
			    @Received let lanternMake: String?
			    public let probe: Probe
			    private var visits = 0
			}
			"""#, "Views/MeadowService.swift": #"""
			import ClosingProbe
			import SafeDI
			import Onboarding
			import Tallying

			@Instantiable(generateDependencyTree: true, generatedInitializerAttributes: "@AcornActor")
			public struct MeadowService: Instantiable, Probed {
			    @SafeDI.Instantiated(fulfilledByType: "LinenReader") let linenReaderBuilder: SafeDI.ErasedInstantiator<(), LinenReader>
			    @SafeDI.Forwarded private let lanternMake: String?
			    @Instantiated let emberEditorBuilder: Instantiator<EmberEditor>
			    @SafeDI.Instantiated let driftCacheBuilder: SafeDI.Instantiator<DriftCache>
			    @SafeDI.Instantiated(fulfilledByType: "AmberManager") let saffronProvidingBuilder: SendableErasedInstantiator<(), any SaffronProviding>
			    @SafeDI.Received let meadowServiceBuilder: Instantiator<MeadowService>
			    public init(linenReaderBuilder: SafeDI.ErasedInstantiator<(), LinenReader>, lanternMake: String?, emberEditorBuilder: Instantiator<EmberEditor>, driftCacheBuilder: SafeDI.Instantiator<DriftCache>, saffronProvidingBuilder: SendableErasedInstantiator<(), any SaffronProviding>, meadowServiceBuilder: Instantiator<MeadowService>, ratio: Double = 0.5) {
			        self.linenReaderBuilder = linenReaderBuilder
			        self.lanternMake = lanternMake
			        self.emberEditorBuilder = emberEditorBuilder
			        self.driftCacheBuilder = driftCacheBuilder
			        self.saffronProvidingBuilder = saffronProvidingBuilder
			        self.meadowServiceBuilder = meadowServiceBuilder
			        self.ratio = ratio
			        self.probe = Probe("MeadowService", [.builder("linenReaderBuilder", { linenReaderBuilder.instantiate() }), .value("lanternMake", lanternMake), .builder("emberEditorBuilder", { emberEditorBuilder.instantiate() }), .builder("driftCacheBuilder", { driftCacheBuilder.instantiate((counts: Recorder.text("counts"), identifier: Recorder.number("identifier"), make: Recorder.number("make"))) }), .builder("saffronProvidingBuilder", { saffronProvidingBuilder.instantiate() }), .builder("meadowServiceBuilder", { meadowServiceBuilder.instantiate(Recorder.text("lanternMake")) }), .value("ratio", ratio)])
			    }
			    private let ratio: Double
			    public let probe: Probe
			}
			"""#, "Views/NimbusIndex.swift": #"""
			import Tallying
			import ClosingProbe
			import SafeDI
			import Onboarding

			@SafeDI.Instantiable(fulfillingAdditionalTypes: [Zincing.self])
			final class NimbusIndex: Zincing, Instantiable, Probed {
			    init(zincingBuilder: SendableErasedInstantiator<(), any Zincing>, uplandPlannerBuilder: Instantiator<UplandPlanner>, limit: @autoclosure () -> Int = 7) {
			        self.zincingBuilder = zincingBuilder
			        self.uplandPlannerBuilder = uplandPlannerBuilder
			        self.limit = limit()
			        self.probe = Probe("NimbusIndex", [.builder("zincingBuilder", { zincingBuilder.instantiate() }), .builder("uplandPlannerBuilder", { uplandPlannerBuilder.instantiate() }), .value("limit", self.limit)])
			    }
			    @Received let zincingBuilder: SendableErasedInstantiator<(), any Zincing>
			    @Instantiated let uplandPlannerBuilder: Instantiator<UplandPlanner>
			    private let limit: Int
			    let probe: Probe
			    private var visits = 0
			    func platform() -> String {
			        #if os(Linux)
			        "linux"
			        #else
			        "other"
			        #endif
			    }
			}
			"""#, "WharfService.swift": #"""
			import Onboarding
			import Tallying
			import SafeDI
			import ClosingProbe

			@Instantiable(fulfillingAdditionalTypes: [(any KestrelProviding).self])
			package struct WharfService: Instantiable, KestrelProviding, Probed, Sendable {
			    package init(nectarQueueBuilder: SendableInstantiator<NectarQueue>, quillReaderBuilder: SafeDI.SendableErasedInstantiator<QuillReader.ForwardedProperties, QuillReader>, kestrelProviding: (any KestrelProviding)?, graniteSorterBuilder: SafeDI.SendableInstantiator<GraniteSorter>) {
			        self.nectarQueueBuilder = nectarQueueBuilder
			        self.quillReaderBuilder = quillReaderBuilder
			        self.kestrelProviding = kestrelProviding
			        self.graniteSorterBuilder = graniteSorterBuilder
			        self.probe = Probe("WharfService", [.builder("nectarQueueBuilder", { nectarQueueBuilder.instantiate() }), .builder("quillReaderBuilder", { quillReaderBuilder.instantiate((linenMake: [Recorder.text("linenMake")], note: Recorder.text("note"))) }), .value("kestrelProviding", kestrelProviding), .builder("graniteSorterBuilder", { graniteSorterBuilder.instantiate() })])
			    }
			    @SafeDI.Instantiated private let nectarQueueBuilder: SendableInstantiator<NectarQueue>
			    @Instantiated(fulfilledByType: "QuillReader") private let quillReaderBuilder: SafeDI.SendableErasedInstantiator<QuillReader.ForwardedProperties, QuillReader>
			    @Received(onlyIfAvailable: true) let kestrelProviding: (any KestrelProviding)?
			    @Instantiated let graniteSorterBuilder: SafeDI.SendableInstantiator<GraniteSorter>
			    package let probe: Probe
			}
			"""#]),
	],
	"200116": [
		FrozenAppModule(name: "ClosingProbe", packageName: "probe", runsSafeDI: false, dependencies: [], files: ["ClosingProbe.swift": closingProbeSource]),
		FrozenAppModule(name: "Settings", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe"], files: ["DriftVending.swift": #"""
			import SafeDI
			import ClosingProbe

			public protocol DriftVending {}
			"""#, "GlacierBase.swift": #"""
			import SafeDI
			import ClosingProbe

			open class GlacierBase {
			    public init() {}
			}

			public protocol Prairieing {}
			"""#, "MapleMixer.swift": #"""
			import SafeDI
			import ClosingProbe

			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any AlderProviding).self])
			public final class MapleMixer: AlderProviding, Instantiable, Probed {
			    @Instantiated let hazelSorterBuilder: Instantiator<HazelSorter>
			    @Received(onlyIfAvailable: true) private let counts: Bool?
			    @Instantiated let driftVending: any DriftVending
			    @Instantiated let lanternRouter5: LanternRouter
			    @Received(onlyIfAvailable: true) private let amberSorterBuilder: SendableInstantiator<AmberSorter>?
			    @Received let title: String?
			    @Instantiated let mapleLedgerBuilder: Instantiator<MapleLedger>
			    package init(hazelSorterBuilder: Instantiator<HazelSorter>, title: String?, amberSorterBuilder: SendableInstantiator<AmberSorter>?, driftVending: any DriftVending, mapleLedgerBuilder: Instantiator<MapleLedger>, lanternRouter5: LanternRouter, counts: Bool?) {
			        self.hazelSorterBuilder = hazelSorterBuilder
			        self.counts = counts
			        self.driftVending = driftVending
			        self.lanternRouter5 = lanternRouter5
			        self.amberSorterBuilder = amberSorterBuilder
			        self.title = title
			        self.mapleLedgerBuilder = mapleLedgerBuilder
			        self.probe = Probe("MapleMixer", [.builder("hazelSorterBuilder", { hazelSorterBuilder.instantiate() }), .value("counts", counts), .value("driftVending", driftVending), .value("lanternRouter5", lanternRouter5), .builder("amberSorterBuilder", amberSorterBuilder.map { builder in { builder.instantiate() } }), .value("title", title), .builder("mapleLedgerBuilder", { mapleLedgerBuilder.instantiate() })])
			    }
			    public let probe: Probe
			    private var visits = 0
			}
			"""#, "Models/CedarOrder.swift": #"""
			import ClosingProbe
			import SafeDI

			public struct CedarOrder: Probed, Sendable {
			    public init() {}
			    public let probe = Probe("CedarOrder")
			}

			public protocol DriftProviding: Sendable {}

			public struct AnyPrairieing: Probed {
			    public init(_ value: any Prairieing) {
			        self.value = value
			    }

			    public let value: any Prairieing

			    public var probe: Probe {
			        (value as! any Probed).probe
			    }
			}
			"""#, "Models/RavenLoader.swift": #"""
			import ClosingProbe
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public struct RavenLoader: Instantiable, Probed {
			    @Instantiated let indigoHazelSorter: LazilyInstantiated<HazelSorter>
			    @Forwarded let hazelSorter: HazelSorter
			    @Forwarded let cedarOrder: CedarOrder
			    public init(cedarOrder: CedarOrder, indigoHazelSorter: LazilyInstantiated<HazelSorter>, hazelSorter: HazelSorter) {
			        self.indigoHazelSorter = indigoHazelSorter
			        self.hazelSorter = hazelSorter
			        self.cedarOrder = cedarOrder
			        self.probe = Probe("RavenLoader", [.lazy("indigoHazelSorter", { indigoHazelSorter.instance }), .value("hazelSorter", hazelSorter), .value("cedarOrder", cedarOrder)])
			    }
			    public let probe: Probe
			}

			@Instantiable
			public final class LanternRouter: Instantiable, Probed {
			    public init() {
			        self.probe = Probe("LanternRouter", [])
			    }
			    public let probe: Probe
			    private var visits = 0
			}
			"""#, "Models/RippleUser.swift": #"""
			import SafeDI
			import ClosingProbe

			public struct RippleUser: Probed, Sendable {
			    public init() {}
			    public let probe = Probe("RippleUser")
			}

			@Instantiable(fulfillingAdditionalTypes: [DriftVending.self])
			public struct MapleLedger: Instantiable, DriftVending, Probed {
			    public init(title: String?, hazelSorterBuilder7: SendableInstantiator<HazelSorter>, zincSession: (any NimbusVending)?, pebbleMixer: (any UplandProviding)?, zephyrLedger: AnyPrairieing) {
			        self.title = title
			        self.pebbleMixer = pebbleMixer
			        self.zephyrLedger = zephyrLedger
			        self.hazelSorterBuilder7 = hazelSorterBuilder7
			        self.zincSession = zincSession
			        self.probe = Probe("MapleLedger", [.value("title", title), .value("pebbleMixer", pebbleMixer), .value("zephyrLedger", zephyrLedger), .builder("hazelSorterBuilder7", { hazelSorterBuilder7.instantiate() }), .value("zincSession", zincSession)])
			    }
			    @Received let title: String?
			    @Received(onlyIfAvailable: true) let pebbleMixer: (any UplandProviding)?
			    @Instantiated(fulfilledByType: "ZephyrLedger", erasedToConcreteExistential: true) let zephyrLedger: AnyPrairieing
			    @Instantiated private let hazelSorterBuilder7: SendableInstantiator<HazelSorter>
			    @Instantiated(fulfilledByType: "ZincSession", onlyIfAvailable: true) private let zincSession: (any NimbusVending)?
			    public let probe: Probe
			}

			package protocol AlderProviding {}

			@Instantiable
			open class AmberSorter: Instantiable, Probed {
			    package init() {
			        self.probe = Probe("AmberSorter", [])
			    }
			    public let probe: Probe
			    private var visits = 0
			}
			"""#, "Types.swift": #"""
			import SafeDI
			import ClosingProbe

			@Instantiable
			public final class PebbleMixer: UplandProviding, Instantiable, Probed, Sendable {
			    public init(title: String?, zincRouterBuilder: SendableInstantiator<FernBox<String>>) {
			        self.zincRouterBuilder = zincRouterBuilder
			        self.title = title
			        self.probe = Probe("PebbleMixer", [.builder("zincRouterBuilder", { zincRouterBuilder.instantiate() }), .value("title", title)])
			    }
			    @Instantiated let zincRouterBuilder: SendableInstantiator<FernBox<String>>
			    @Received let title: String?
			    public let probe: Probe
			}

			public protocol NimbusVending {}
			"""#, "TypesExtra.swift": #"""
			import ClosingProbe
			import SafeDI

			public final class FernBox<T>: Probed {
			    public init(_ value: T, _ probe: Probe) {
			        self.value = value
			        self.probe = probe
			    }

			    public var value: T
			    public let probe: Probe
			}

			@Instantiable
			public final class SageService: Instantiable, Probed {
			    public init(title: String?) {
			        self.title = title
			        self.probe = Probe("SageService", [.value("title", title)])
			    }
			    @Received let title: String?
			    public let probe: Probe
			    private var visits = 0
			}
			"""#, "UplandProviding.swift": #"""
			import SafeDI
			import ClosingProbe

			public protocol UplandProviding: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public struct PebbleMonitor: Instantiable, Probed {
			    @Received let hazelPebbleMonitorBuilder: SendableErasedInstantiator<(), PebbleMonitor>
			    @Received let birchWriter: BirchWriter
			    @Instantiated let pebbleMonitorBuilder: SendableInstantiator<PebbleMonitor>
			    public init(pebbleMonitorBuilder: SendableInstantiator<PebbleMonitor>, birchWriter: BirchWriter, hazelPebbleMonitorBuilder: SendableErasedInstantiator<(), PebbleMonitor>, caption: String = "plain", hint: String? = nil) {
			        self.hazelPebbleMonitorBuilder = hazelPebbleMonitorBuilder
			        self.birchWriter = birchWriter
			        self.pebbleMonitorBuilder = pebbleMonitorBuilder
			        self.caption = caption
			        self.hint = hint
			        self.probe = Probe("PebbleMonitor", [.builder("hazelPebbleMonitorBuilder", { hazelPebbleMonitorBuilder.instantiate() }), .value("birchWriter", birchWriter), .builder("pebbleMonitorBuilder", { pebbleMonitorBuilder.instantiate() }), .value("caption", caption), .value("hint", hint)])
			    }
			    private let caption: String
			    private let hint: String?
			    public let probe: Probe
			}
			"""#, "Views/FernBoxInstantiable.swift": #"""
			import ClosingProbe
			import SafeDI

			@Instantiable
			extension FernBox: Instantiable {
			    package static func instantiate(zincRouterBuilder: SendableInstantiator<FernBox<String>>) -> FernBox<String> {
			        FernBox<String>("", Probe("ZincRouter", [.builder("zincRouterBuilder", { zincRouterBuilder.instantiate() })]))
			    }
			}
			"""#, "Views/HazelSorter.swift": #"""
			import ClosingProbe
			import SafeDI

			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [NimbusVending.self])
			public final class HazelSorter: GlacierBase, NimbusVending, Instantiable, Probed {
			    init(title: String?, thistleMapleLedgerBuilder: Instantiator<MapleLedger>, pebbleMixer: (any UplandProviding)?, retries: Int = 3) {
			        self.pebbleMixer = pebbleMixer
			        self.thistleMapleLedgerBuilder = thistleMapleLedgerBuilder
			        self.title = title
			        self.retries = retries
			        self.probe = Probe("HazelSorter", [.value("pebbleMixer", pebbleMixer), .builder("thistleMapleLedgerBuilder", { thistleMapleLedgerBuilder.instantiate() }), .value("title", title), .value("retries", retries)])
			        super.init()
			    }
			    @Received(onlyIfAvailable: true) let pebbleMixer: (any UplandProviding)?
			    @Instantiated let thistleMapleLedgerBuilder: Instantiator<MapleLedger>
			    @Received let title: String?
			    private let retries: Int
			    public let probe: Probe
			    private var visits = 0
			}

			@Instantiable(generateDependencyTree: true)
			public final class BirchWriter: Instantiable, Probed, Sendable {
			    package init(driftProviding: (any DriftProviding)?, yarrowEngineBuilder: SendableInstantiator<YarrowEngine>) {
			        self.yarrowEngineBuilder = yarrowEngineBuilder
			        self.driftProviding = driftProviding
			        self.probe = Probe("BirchWriter", [.builder("yarrowEngineBuilder", { yarrowEngineBuilder.instantiate(Recorder.sample("rippleUser") { RippleUser() }) }), .value("driftProviding", driftProviding)])
			    }
			    @Instantiated let yarrowEngineBuilder: SendableInstantiator<YarrowEngine>
			    @Received(onlyIfAvailable: true) let driftProviding: (any DriftProviding)?
			    public let probe: Probe
			}

			public protocol Willowing {}

			public struct AnyWillowing: Probed {
			    public init(_ value: any Willowing) {
			        self.value = value
			    }

			    public let value: any Willowing

			    public var probe: Probe {
			        (value as! any Probed).probe
			    }
			}
			"""#, "YarrowEngine.swift": #"""
			import ClosingProbe
			import SafeDI

			@Instantiable
			public final class YarrowEngine: Instantiable, Probed {
			    @Forwarded let rippleUser: RippleUser
			    @Received private let yarrowEngineBuilder: SendableInstantiator<YarrowEngine>
			    public init(yarrowEngineBuilder: SendableInstantiator<YarrowEngine>, rippleUser: RippleUser) {
			        self.rippleUser = rippleUser
			        self.yarrowEngineBuilder = yarrowEngineBuilder
			        self.probe = Probe("YarrowEngine", [.value("rippleUser", rippleUser), .builder("yarrowEngineBuilder", { yarrowEngineBuilder.instantiate(Recorder.sample("rippleUser") { RippleUser() }) })])
			    }
			    public let probe: Probe
			    private var visits = 0
			}
			"""#]),
		FrozenAppModule(name: "App", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Settings"], files: ["Models/JadeCoordinator.swift": #"""
			import SafeDI
			import ClosingProbe
			import Settings

			@Instantiable(generateDependencyTree: true)
			struct JadeCoordinator: Instantiable, Probed, Sendable {
			    @Instantiated let amberSorterBuilder: SendableInstantiator<AmberSorter>
			    @Forwarded let counts: Bool
			    @Instantiated(fulfilledByType: "KestrelReader") private let graniteKestrelReaderBuilder: SendableErasedInstantiator<String?, KestrelReader>
			    init(counts: Bool, amberSorterBuilder: SendableInstantiator<AmberSorter>, graniteKestrelReaderBuilder: SendableErasedInstantiator<String?, KestrelReader>) {
			        self.amberSorterBuilder = amberSorterBuilder
			        self.counts = counts
			        self.graniteKestrelReaderBuilder = graniteKestrelReaderBuilder
			        self.probe = Probe("JadeCoordinator", [.builder("amberSorterBuilder", { amberSorterBuilder.instantiate() }), .value("counts", counts), .builder("graniteKestrelReaderBuilder", { graniteKestrelReaderBuilder.instantiate(Recorder.text("title")) })])
			    }
			    let probe: Probe
			}
			"""#, "Models/RavenQueue.swift": #"""
			import Settings
			import ClosingProbe
			import SafeDI

			@Instantiable
			open class RavenQueue: Instantiable, Willowing, Probed {
			    @Forwarded private let flintLoader: FlintLoader
			    @Received let ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>
			    public init(ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>, flintLoader: FlintLoader) {
			        self.flintLoader = flintLoader
			        self.ravenQueueBuilder = ravenQueueBuilder
			        self.probe = Probe("RavenQueue", [.value("flintLoader", flintLoader), .builder("ravenQueueBuilder", { guard let known0: FlintLoader = Recorder.known("FlintLoader") else { return "not called" }; return ravenQueueBuilder.instantiate(known0) })])
			    }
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

			#if DEBUG
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Prairieing.self])
			public struct ZephyrLedger: Instantiable, Prairieing, Probed {
			    public init(title: String?) {
			        self.title = title
			        self.probe = Probe("ZephyrLedger", [.value("title", title)])
			    }
			    @Received let title: String?
			    public let probe: Probe
			}
			#else
			@Instantiable(fulfillingAdditionalTypes: [Prairieing.self])
			public final class ZephyrLedgerRelease: Instantiable, Probed, Prairieing {
			    public init() {}
			    public let probe = Probe("ZephyrLedgerRelease")
			}
			#endif
			"""#, "Models/ZincSession.swift": #"""
			import SafeDI
			import ClosingProbe
			import Settings

			@Instantiable
			public final class ZincSession: Instantiable, NimbusVending, Probed, Sendable {
			    @Received let title: String?
			    @Instantiated(fulfilledByType: "ZincSession") private let zincSessionBuilder: SendableErasedInstantiator<(), ZincSession>
			    public init(title: String?, zincSessionBuilder: SendableErasedInstantiator<(), ZincSession>) {
			        self.title = title
			        self.zincSessionBuilder = zincSessionBuilder
			        self.probe = Probe("ZincSession", [.value("title", title), .builder("zincSessionBuilder", { zincSessionBuilder.instantiate() })])
			    }
			    public let probe: Probe
			}

			@Instantiable
			public final class GraniteCache: Instantiable, Probed {
			    @Received private let title: String?
			    @Instantiated private let mapleMixerBuilder: Instantiator<MapleMixer>
			    @Instantiated let kestrelRavenLoaderBuilder: Instantiator<RavenLoader>
			    @Received let pebbleMixer: any UplandProviding
			    @Instantiated private let amberSorter: AmberSorter
			    public init(amberSorter: AmberSorter, mapleMixerBuilder: Instantiator<MapleMixer>, title: String?, pebbleMixer: any UplandProviding, kestrelRavenLoaderBuilder: Instantiator<RavenLoader>) {
			        self.title = title
			        self.mapleMixerBuilder = mapleMixerBuilder
			        self.kestrelRavenLoaderBuilder = kestrelRavenLoaderBuilder
			        self.pebbleMixer = pebbleMixer
			        self.amberSorter = amberSorter
			        self.probe = Probe("GraniteCache", [.value("title", title), .builder("mapleMixerBuilder", { mapleMixerBuilder.instantiate() }), .builder("kestrelRavenLoaderBuilder", { guard let known1: HazelSorter = Recorder.known("HazelSorter") else { return "not called" }; return kestrelRavenLoaderBuilder.instantiate((cedarOrder: Recorder.sample("cedarOrder") { CedarOrder() }, hazelSorter: known1)) }), .value("pebbleMixer", pebbleMixer), .value("amberSorter", amberSorter)])
			    }
			    public let probe: Probe
			    private var visits = 0
			}

			@Instantiable(generateDependencyTree: true)
			open class FlintLoader: Instantiable, Probed {
			    init(ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>, caption: String = "plain") {
			        self.ravenQueueBuilder = ravenQueueBuilder
			        self.caption = caption
			        self.probe = Probe("FlintLoader", [.builder("ravenQueueBuilder", { guard let known0: FlintLoader = Recorder.known("FlintLoader") else { return "not called" }; return ravenQueueBuilder.instantiate(known0) }), .value("caption", caption)])
			    }
			    @Received let ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>
			    private let caption: String
			    public let probe: Probe
			    private var visits = 0
			}
			"""#, "RavenCache.swift": #"""
			import Settings
			import SafeDI
			import ClosingProbe

			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [DriftProviding.self])
			public final class RavenCache: Instantiable, DriftProviding, Probed, Sendable {
			    @Received private let ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>
			    @Instantiated(fulfilledByType: "PebbleMonitor") let hazelPebbleMonitorBuilder: SendableErasedInstantiator<(), PebbleMonitor>
			    @Instantiated private let birchWriter: BirchWriter
			    @Instantiated private let flintLoaderBuilder: SendableInstantiator<FlintLoader>
			    init(ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>, birchWriter: BirchWriter, flintLoaderBuilder: SendableInstantiator<FlintLoader>, hazelPebbleMonitorBuilder: SendableErasedInstantiator<(), PebbleMonitor>) {
			        self.ravenQueueBuilder = ravenQueueBuilder
			        self.hazelPebbleMonitorBuilder = hazelPebbleMonitorBuilder
			        self.birchWriter = birchWriter
			        self.flintLoaderBuilder = flintLoaderBuilder
			        self.probe = Probe("RavenCache", [.builder("ravenQueueBuilder", { guard let known0: FlintLoader = Recorder.known("FlintLoader") else { return "not called" }; return ravenQueueBuilder.instantiate(known0) }), .builder("hazelPebbleMonitorBuilder", { hazelPebbleMonitorBuilder.instantiate() }), .value("birchWriter", birchWriter), .builder("flintLoaderBuilder", { flintLoaderBuilder.instantiate() })])
			    }
			    public let probe: Probe
			}
			"""#, "Types.swift": #"""
			import ClosingProbe
			import Settings
			import SafeDI

			package protocol AlderDetecting: Sendable {}

			@Instantiable
			public final class NectarRouter: Instantiable, Probed {
			    @Instantiated(fulfilledByType: "RavenCache") private let driftProviding: LazilyInstantiated<any DriftProviding>
			    @Received let ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>
			    @Received private let nectarRouterBuilder: ErasedInstantiator<(), NectarRouter>
			    @Instantiated(onlyIfAvailable: true) private let alderDetecting: (any AlderDetecting)?
			    #if DEBUG
			    @Instantiated private let flintLoader: FlintLoader
			    init(nectarRouterBuilder: ErasedInstantiator<(), NectarRouter>, alderDetecting: (any AlderDetecting)?, flintLoader: FlintLoader, ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>, driftProviding: LazilyInstantiated<any DriftProviding>, retries: Int = 3, limit: @autoclosure () -> Int = 7) {
			        self.driftProviding = driftProviding
			        self.ravenQueueBuilder = ravenQueueBuilder
			        self.nectarRouterBuilder = nectarRouterBuilder
			        self.alderDetecting = alderDetecting
			        self.flintLoader = flintLoader
			        self.retries = retries
			        self.limit = limit()
			        self.probe = Probe("NectarRouter", [.lazy("driftProviding", { driftProviding.instance }), .builder("ravenQueueBuilder", { guard let known0: FlintLoader = Recorder.known("FlintLoader") else { return "not called" }; return ravenQueueBuilder.instantiate(known0) }), .builder("nectarRouterBuilder", { nectarRouterBuilder.instantiate() }), .value("alderDetecting", alderDetecting), .value("flintLoader", flintLoader), .value("retries", retries), .value("limit", self.limit)])
			    }
			    #else
			    init(ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>, nectarRouterBuilder: ErasedInstantiator<(), NectarRouter>, alderDetecting: (any AlderDetecting)?, driftProviding: LazilyInstantiated<any DriftProviding>, retries: Int = 3, limit: @autoclosure () -> Int = 7) {
			        self.driftProviding = driftProviding
			        self.ravenQueueBuilder = ravenQueueBuilder
			        self.nectarRouterBuilder = nectarRouterBuilder
			        self.alderDetecting = alderDetecting
			        self.retries = retries
			        self.limit = limit()
			        self.probe = Probe("NectarRouter", [.lazy("driftProviding", { driftProviding.instance }), .builder("ravenQueueBuilder", { guard let known0: FlintLoader = Recorder.known("FlintLoader") else { return "not called" }; return ravenQueueBuilder.instantiate(known0) }), .builder("nectarRouterBuilder", { nectarRouterBuilder.instantiate() }), .value("alderDetecting", alderDetecting), .value("retries", retries), .value("limit", self.limit)])
			    }
			    #endif
			    private let retries: Int
			    private let limit: Int
			    public let probe: Probe
			    private var visits = 0
			}

			@Instantiable(generateDependencyTree: true)
			public final class KestrelReader: Instantiable, Probed {
			    @Instantiated let sageService: SageService
			    @Instantiated(fulfilledByType: "RavenLoader") private let ravenLoaderBuilder: ErasedInstantiator<(cedarOrder: CedarOrder, hazelSorter: HazelSorter), RavenLoader>
			    @Instantiated(fulfilledByType: "PebbleMixer") let pebbleMixer: SendableLazilyInstantiated<any UplandProviding>
			    @Forwarded private let title: String?
			    @Instantiated let graniteCache: GraniteCache
			    @Instantiated let mapleMixer: LazilyInstantiated<MapleMixer>
			    init(title: String?, ravenLoaderBuilder: ErasedInstantiator<(cedarOrder: CedarOrder, hazelSorter: HazelSorter), RavenLoader>, mapleMixer: LazilyInstantiated<MapleMixer>, graniteCache: GraniteCache, sageService: SageService, pebbleMixer: SendableLazilyInstantiated<any UplandProviding>) {
			        self.sageService = sageService
			        self.ravenLoaderBuilder = ravenLoaderBuilder
			        self.pebbleMixer = pebbleMixer
			        self.title = title
			        self.graniteCache = graniteCache
			        self.mapleMixer = mapleMixer
			        self.probe = Probe("KestrelReader", [.value("sageService", sageService), .builder("ravenLoaderBuilder", { guard let known1: HazelSorter = Recorder.known("HazelSorter") else { return "not called" }; return ravenLoaderBuilder.instantiate((cedarOrder: Recorder.sample("cedarOrder") { CedarOrder() }, hazelSorter: known1)) }), .lazy("pebbleMixer", { pebbleMixer.instance }), .value("title", title), .value("graniteCache", graniteCache), .lazy("mapleMixer", { mapleMixer.instance })])
			    }
			    public let probe: Probe
			    private var visits = 0
			}

			@Instantiable(isRoot: true)
			struct VesperApp: Instantiable, Probed {
			    @Instantiated(fulfilledByType: "KestrelReader") let kestrelReaderBuilder: ErasedInstantiator<String?, KestrelReader>
			    @Instantiated(fulfilledByType: "RavenQueue", erasedToConcreteExistential: true) let ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>
			    @Instantiated let lanternRouter: LanternRouter
			    @Instantiated(fulfilledByType: "NectarRouter") let nectarRouterBuilder: ErasedInstantiator<(), NectarRouter>
			    @Instantiated let jadeCoordinatorBuilder: Instantiator<JadeCoordinator>
			    init(kestrelReaderBuilder: ErasedInstantiator<String?, KestrelReader>, lanternRouter: LanternRouter, ravenQueueBuilder: SendableErasedInstantiator<FlintLoader, AnyWillowing>, nectarRouterBuilder: ErasedInstantiator<(), NectarRouter>, jadeCoordinatorBuilder: Instantiator<JadeCoordinator>) {
			        self.kestrelReaderBuilder = kestrelReaderBuilder
			        self.ravenQueueBuilder = ravenQueueBuilder
			        self.lanternRouter = lanternRouter
			        self.nectarRouterBuilder = nectarRouterBuilder
			        self.jadeCoordinatorBuilder = jadeCoordinatorBuilder
			        self.probe = Probe("VesperApp", [.builder("kestrelReaderBuilder", { kestrelReaderBuilder.instantiate(Recorder.text("title")) }), .builder("ravenQueueBuilder", { guard let known0: FlintLoader = Recorder.known("FlintLoader") else { return "not called" }; return ravenQueueBuilder.instantiate(known0) }), .value("lanternRouter", lanternRouter), .builder("nectarRouterBuilder", { nectarRouterBuilder.instantiate() }), .builder("jadeCoordinatorBuilder", { jadeCoordinatorBuilder.instantiate(Recorder.flag("counts")) })])
			    }
			    let probe: Probe
			}
			"""#]),
	],
	"200740": [
		FrozenAppModule(name: "ClosingProbe", packageName: "probe", runsSafeDI: false, dependencies: [], files: ["ClosingProbe.swift": closingProbeSource]),
		FrozenAppModule(name: "Storing", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe"], files: ["BasaltSorter.swift": #"""
			import ClosingProbe
			import SafeDI

			@Instantiable
			package struct BasaltSorter: Instantiable, Probed {
			    package init() {
			        self.probe = Probe("BasaltSorter", [])
			    }
			    package let probe: Probe
			}

			package protocol Birching: AnyObject {}

			package protocol Basalting: Sendable {}

			package protocol EchoProviding {}
			"""#, "CedarProviding.swift": #"""
			import SafeDI
			import ClosingProbe

			package protocol CedarProviding: AnyObject {}

			@Instantiable
			package final class OpalStore: Instantiable, Probed {
			    package init(ratio: Double = 0.5) {
			        self.ratio = ratio
			        self.probe = Probe("OpalStore", [.value("ratio", ratio)])
			    }
			    private let ratio: Double
			    package let probe: Probe
			    private var visits = 0
			}

			package struct VelvetScreen: Probed {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable
			extension VelvetScreen: Instantiable, Ambering {
			    package static func instantiate(velvetScreenBuilder: SendableInstantiator<VelvetScreen>) -> VelvetScreen {
			        VelvetScreen(Probe("VelvetScreen", [.builder("velvetScreenBuilder", { velvetScreenBuilder.instantiate() })]))
			    }
			}

			package struct AnyUplandVending: Probed {
			    package init(_ value: any UplandVending) {
			        self.value = value
			    }

			    package let value: any UplandVending

			    package var probe: Probe {
			        (value as! any Probed).probe
			    }
			}
			"""#, "FernIndex.swift": #"""
			import ClosingProbe
			import SafeDI

			@Instantiable
			package final class FernIndex: Instantiable, Probed {
			    @Received let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    @Received private let hazelCounts: @Sendable () -> String
			    package init(hazelCounts: @escaping @Sendable () -> String, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>, limit: @autoclosure () -> Int = 7) {
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.hazelCounts = hazelCounts
			        self.limit = limit()
			        self.probe = Probe("FernIndex", [.builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .closure("hazelCounts", { hazelCounts() }), .value("limit", self.limit)])
			    }
			    private let limit: Int
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "KestrelApi.swift": #"""
			import SafeDI
			import ClosingProbe

			package protocol KestrelApi: Sendable {}

			#if DEBUG
			@Instantiable(fulfillingAdditionalTypes: [AcornVending.self])
			package final class FlintPlanner: AcornVending, Instantiable, Probed {
			    @Received private let quartzNames: Bool
			    @Received let counts: Int
			    @Received let flintPlannerBuilder: SendableInstantiator<FlintPlanner>
			    package init(flintPlannerBuilder: SendableInstantiator<FlintPlanner>, quartzNames: Bool, counts: Int) {
			        self.quartzNames = quartzNames
			        self.counts = counts
			        self.flintPlannerBuilder = flintPlannerBuilder
			        self.probe = Probe("FlintPlanner", [.value("quartzNames", quartzNames), .value("counts", counts), .builder("flintPlannerBuilder", { flintPlannerBuilder.instantiate() })])
			    }
			    package let probe: Probe
			    private var visits = 0
			}
			#else
			@Instantiable(fulfillingAdditionalTypes: [AcornVending.self])
			package final class FlintPlannerRelease: Instantiable, Probed, AcornVending {
			    package init() {}
			    package let probe = Probe("FlintPlannerRelease")
			}
			#endif
			"""#, "LinenApi.swift": #"""
			import SafeDI
			import ClosingProbe

			package protocol LinenApi {}

			@Instantiable(generateDependencyTree: true)
			package struct NimbusUplandPlanner: Instantiable, Probed {
			    package init(style: NimbusUplandPlanner.Style = .plain) {
			        self.style = style
			        self.probe = Probe("NimbusUplandPlanner", [.value("style", style)])
			    }
			    private let style: NimbusUplandPlanner.Style
			    package let probe: Probe
			    package enum Style: Sendable {
			        case plain, loud
			    }
			    func platform() -> String {
			        #if os(Linux)
			        "linux"
			        #else
			        "other"
			        #endif
			    }
			}

			package struct AnyJuniperProviding: Probed {
			    package init(_ value: any JuniperProviding) {
			        self.value = value
			    }

			    package let value: any JuniperProviding

			    package var probe: Probe {
			        (value as! any Probed).probe
			    }
			}
			"""#, "Models/AcornService.swift": #"""
			import SafeDI
			import ClosingProbe

			@Instantiable
			package final class AcornService: Instantiable, Probed {
			    @Instantiated(fulfilledByType: "IndigoEngine") private let indigoEngineBuilder: ErasedInstantiator<(), IndigoEngine>
			    @Received(onlyIfAvailable: true) private let make: [String: Int]?
			    @Received(onlyIfAvailable: true) let mapleMeadowUser: MeadowUser?
			    package init(make: [String: Int]?, mapleMeadowUser: MeadowUser?, indigoEngineBuilder: ErasedInstantiator<(), IndigoEngine>) {
			        self.indigoEngineBuilder = indigoEngineBuilder
			        self.make = make
			        self.mapleMeadowUser = mapleMeadowUser
			        self.probe = Probe("AcornService", [.builder("indigoEngineBuilder", { indigoEngineBuilder.instantiate() }), .value("make", make), .value("mapleMeadowUser", mapleMeadowUser)])
			    }
			    package let probe: Probe
			    private var visits = 0
			}

			@Instantiable(fulfillingAdditionalTypes: [(any LinenApi).self])
			package final class CobaltGateway: Instantiable, LinenApi, Probed {
			    package init(cobaltMixer: CobaltMixer, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>, hazelCounts: @escaping @Sendable () -> String, hint: String? = nil) {
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.cobaltMixer = cobaltMixer
			        self.hazelCounts = hazelCounts
			        self.hint = hint
			        self.probe = Probe("CobaltGateway", [.builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .value("cobaltMixer", cobaltMixer), .closure("hazelCounts", { hazelCounts() }), .value("hint", hint)])
			    }
			    @Received let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    @Instantiated let cobaltMixer: CobaltMixer
			    @Received let hazelCounts: @Sendable () -> String
			    private let hint: String?
			    package let probe: Probe
			    private var visits = 0
			}

			package struct MeadowUser: Probed, Sendable {
			    package init() {}
			    package let probe = Probe("MeadowUser")
			}

			package protocol VelvetProviding {}
			"""#, "Models/Aldering.swift": #"""
			import SafeDI
			import ClosingProbe

			package protocol Aldering: Sendable {}
			"""#, "Models/AnyBirching.swift": #"""
			import ClosingProbe
			import SafeDI

			package struct AnyBirching: Probed {
			    package init(_ value: any Birching) {
			        self.value = value
			    }

			    package let value: any Birching

			    package var probe: Probe {
			        (value as! any Probed).probe
			    }
			}

			package protocol Ambering {}

			@Instantiable
			package actor PrairieBadge: Instantiable, Probed {
			    package init(linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>?, emberRavenProvidingBuilder: SendableErasedInstantiator<(), any EmberRavenProviding>) {
			        self.linenApiBuilder29 = linenApiBuilder29
			        self.emberRavenProvidingBuilder = emberRavenProvidingBuilder
			        self.probe = Probe("PrairieBadge", [.builder("linenApiBuilder29", linenApiBuilder29.map { builder in { builder.instantiate() } }), .builder("emberRavenProvidingBuilder", { emberRavenProvidingBuilder.instantiate() })])
			    }
			    @Received(onlyIfAvailable: true) let linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>?
			    @Instantiated(fulfilledByType: "WharfEditor") let emberRavenProvidingBuilder: SendableErasedInstantiator<(), any EmberRavenProviding>
			    package nonisolated let probe: Probe
			}

			package struct QuillUser: Probed, Sendable {
			    package init() {}
			    package let probe = Probe("QuillUser")
			}
			"""#, "Models/WillowMixer.swift": #"""
			import ClosingProbe
			import SafeDI

			@Instantiable
			package final class WillowMixer: Instantiable, Probed {
			    @Received(onlyIfAvailable: true) let basalting: (any Basalting)?
			    @Received(onlyIfAvailable: true) let make: [String: Int]?
			    @Received(onlyIfAvailable: true) private let indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>?
			    @Received(onlyIfAvailable: true) private let velvetScreenBuilder: SendableInstantiator<VelvetScreen>?
			    package init(indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>?, basalting: (any Basalting)?, velvetScreenBuilder: SendableInstantiator<VelvetScreen>?, make: [String: Int]?) {
			        self.basalting = basalting
			        self.make = make
			        self.indigoSorterBuilder = indigoSorterBuilder
			        self.velvetScreenBuilder = velvetScreenBuilder
			        self.probe = Probe("WillowMixer", [.value("basalting", basalting), .value("make", make), .builder("indigoSorterBuilder", indigoSorterBuilder.map { builder in { builder.instantiate((nectarMeadowUser: Recorder.sample("nectarMeadowUser") { MeadowUser() }, quillMeadowUser: Recorder.sample("quillMeadowUser") { MeadowUser() })) } }), .builder("velvetScreenBuilder", velvetScreenBuilder.map { builder in { builder.instantiate() } })])
			    }
			    package let probe: Probe
			    private var visits = 0
			}

			package protocol OrchidApi: Sendable {}

			package protocol UplandVending: AnyObject {}

			package struct AnyUmberGlacierVending: Probed {
			    package init(_ value: any UmberGlacierVending) {
			        self.value = value
			    }

			    package let value: any UmberGlacierVending

			    package var probe: Probe {
			        (value as! any Probed).probe
			    }
			}
			"""#, "NimbusTimberIndex.swift": #"""
			import SafeDI
			import ClosingProbe

			@Instantiable(generateDependencyTree: true)
			package struct NimbusTimberIndex: Instantiable, Probed {
			    package init(anyUmberGlacierVendingBuilder: ErasedInstantiator<(), AnyUmberGlacierVending>, linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>, retries: Int = 3) {
			        self.anyUmberGlacierVendingBuilder = anyUmberGlacierVendingBuilder
			        self.linenApiBuilder29 = linenApiBuilder29
			        self.retries = retries
			        self.probe = Probe("NimbusTimberIndex", [.builder("anyUmberGlacierVendingBuilder", { anyUmberGlacierVendingBuilder.instantiate() }), .builder("linenApiBuilder29", { linenApiBuilder29.instantiate() }), .value("retries", retries)])
			    }
			    @Instantiated(fulfilledByType: "TimberMonitor", erasedToConcreteExistential: true) private let anyUmberGlacierVendingBuilder: ErasedInstantiator<(), AnyUmberGlacierVending>
			    @Received let linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>
			    private let retries: Int
			    package let probe: Probe
			}
			"""#, "Types.swift": #"""
			import ClosingProbe
			import SafeDI

			@Instantiable
			package struct ZincService: Instantiable, Probed {
			    package init(counts30: Bool?, make: [String: Int], anyUplandVending: AnyUplandVending, hint: String? = nil) {
			        self.anyUplandVending = anyUplandVending
			        self.make = make
			        self.counts30 = counts30
			        self.hint = hint
			        self.probe = Probe("ZincService", [.value("anyUplandVending", anyUplandVending), .value("make", make), .value("counts30", counts30), .value("hint", hint)])
			    }
			    @Instantiated(fulfilledByType: "GraniteLoader", erasedToConcreteExistential: true) let anyUplandVending: AnyUplandVending
			    @Received let make: [String: Int]
			    @Received(onlyIfAvailable: true) let counts30: Bool?
			    private let hint: String?
			    package let probe: Probe
			}
			"""#, "VesperCache.swift": #"""
			import ClosingProbe
			import SafeDI

			@Instantiable
			package struct VesperCache: Instantiable, Probed, Sendable {
			    package init(alderIsOpen: String, quillUser: QuillUser) {
			        self.quillUser = quillUser
			        self.alderIsOpen = alderIsOpen
			        self.probe = Probe("VesperCache", [.value("quillUser", quillUser), .value("alderIsOpen", alderIsOpen)])
			    }
			    @Forwarded private let quillUser: QuillUser
			    @Forwarded private let alderIsOpen: String
			    package let probe: Probe
			}

			package protocol JuniperProviding {}

			@Instantiable
			package final class CobaltMixer: Instantiable, Probed {
			    @Received(onlyIfAvailable: true) let indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>?
			    package init(indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>?) {
			        self.indigoSorterBuilder = indigoSorterBuilder
			        self.probe = Probe("CobaltMixer", [.builder("indigoSorterBuilder", indigoSorterBuilder.map { builder in { builder.instantiate((nectarMeadowUser: Recorder.sample("nectarMeadowUser") { MeadowUser() }, quillMeadowUser: Recorder.sample("quillMeadowUser") { MeadowUser() })) } })])
			    }
			    package let probe: Probe
			    private var visits = 0
			    func platform() -> String {
			        #if os(Linux)
			        "linux"
			        #else
			        "other"
			        #endif
			    }
			}

			package protocol AcornVending {}
			"""#, "Views/IndigoSorter.swift": #"""
			import ClosingProbe
			import SafeDI

			package enum ZincSpace {
			    @Instantiable
			    package final class IndigoSorter: Instantiable, Probed {
			        @Received let make: [String: Int]
			        @Forwarded let quillMeadowUser: MeadowUser
			        @Instantiated let prairieBadgeBuilder: Instantiator<PrairieBadge>
			        @Received let meadowUser: MeadowUser
			        @Received let echoMake: [String]
			        @Received private let indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>
			        @Forwarded let nectarMeadowUser: MeadowUser
			        #if DEBUG
			        @Instantiated let cobaltMixer: CobaltMixer
			        package init(indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>, cobaltMixer: CobaltMixer, prairieBadgeBuilder: Instantiator<PrairieBadge>, nectarMeadowUser: MeadowUser, quillMeadowUser: MeadowUser, echoMake: [String], make: [String: Int], meadowUser: MeadowUser) {
			            self.make = make
			            self.quillMeadowUser = quillMeadowUser
			            self.cobaltMixer = cobaltMixer
			            self.prairieBadgeBuilder = prairieBadgeBuilder
			            self.meadowUser = meadowUser
			            self.echoMake = echoMake
			            self.indigoSorterBuilder = indigoSorterBuilder
			            self.nectarMeadowUser = nectarMeadowUser
			            self.probe = Probe("IndigoSorter", [.value("make", make), .value("quillMeadowUser", quillMeadowUser), .value("cobaltMixer", cobaltMixer), .builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .value("meadowUser", meadowUser), .value("echoMake", echoMake), .builder("indigoSorterBuilder", { indigoSorterBuilder.instantiate((nectarMeadowUser: Recorder.sample("nectarMeadowUser") { MeadowUser() }, quillMeadowUser: Recorder.sample("quillMeadowUser") { MeadowUser() })) }), .value("nectarMeadowUser", nectarMeadowUser)])
			        }
			        #else
			        package init(make: [String: Int], nectarMeadowUser: MeadowUser, meadowUser: MeadowUser, prairieBadgeBuilder: Instantiator<PrairieBadge>, indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>, echoMake: [String], quillMeadowUser: MeadowUser) {
			            self.make = make
			            self.quillMeadowUser = quillMeadowUser
			            self.prairieBadgeBuilder = prairieBadgeBuilder
			            self.meadowUser = meadowUser
			            self.echoMake = echoMake
			            self.indigoSorterBuilder = indigoSorterBuilder
			            self.nectarMeadowUser = nectarMeadowUser
			            self.probe = Probe("IndigoSorter", [.value("make", make), .value("quillMeadowUser", quillMeadowUser), .builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .value("meadowUser", meadowUser), .value("echoMake", echoMake), .builder("indigoSorterBuilder", { indigoSorterBuilder.instantiate((nectarMeadowUser: Recorder.sample("nectarMeadowUser") { MeadowUser() }, quillMeadowUser: Recorder.sample("quillMeadowUser") { MeadowUser() })) }), .value("nectarMeadowUser", nectarMeadowUser)])
			        }
			        #endif
			        package let probe: Probe
			        private var visits = 0
			    }
			}
			"""#, "Views/NectarReader.swift": #"""
			import SafeDI
			import ClosingProbe

			@Instantiable
			package final class NectarReader: Instantiable, Probed, Sendable {
			    @Forwarded let prairieBadge: PrairieBadge
			    @Forwarded let wharfPrairieBadge: PrairieBadge
			    package init(wharfPrairieBadge: PrairieBadge, prairieBadge: PrairieBadge) {
			        self.prairieBadge = prairieBadge
			        self.wharfPrairieBadge = wharfPrairieBadge
			        self.probe = Probe("NectarReader", [.value("prairieBadge", prairieBadge), .value("wharfPrairieBadge", wharfPrairieBadge)])
			    }
			    package let probe: Probe
			}

			package protocol EmberRavenProviding: Sendable {}
			"""#, "Views/ZincParser.swift": #"""
			import ClosingProbe
			import SafeDI

			@Instantiable
			package final class ZincParser: Instantiable, Probed {
			    @Received let zincParserBuilder: SendableErasedInstantiator<(), ZincParser>
			    package init(zincParserBuilder: SendableErasedInstantiator<(), ZincParser>) {
			        self.zincParserBuilder = zincParserBuilder
			        self.probe = Probe("ZincParser", [.builder("zincParserBuilder", { zincParserBuilder.instantiate() })])
			    }
			    package let probe: Probe
			    private var visits = 0
			}

			package protocol UmberGlacierVending {}

			@Instantiable
			package final class IndigoEngine: Instantiable, Probed {
			    package init(mapleMeadowUser: MeadowUser?, uplandMake: Bool?, nectarMeadowUser: MeadowUser?, anyJuniperProvidingBuilder: ErasedInstantiator<(), AnyJuniperProviding>, ratio: Double = 0.5) {
			        self.uplandMake = uplandMake
			        self.anyJuniperProvidingBuilder = anyJuniperProvidingBuilder
			        self.mapleMeadowUser = mapleMeadowUser
			        self.nectarMeadowUser = nectarMeadowUser
			        self.ratio = ratio
			        self.probe = Probe("IndigoEngine", [.value("uplandMake", uplandMake), .builder("anyJuniperProvidingBuilder", { anyJuniperProvidingBuilder.instantiate() }), .value("mapleMeadowUser", mapleMeadowUser), .value("nectarMeadowUser", nectarMeadowUser), .value("ratio", ratio)])
			    }
			    @Received(onlyIfAvailable: true) private let uplandMake: Bool?
			    @Instantiated(fulfilledByType: "UmberMonitor", erasedToConcreteExistential: true) private let anyJuniperProvidingBuilder: ErasedInstantiator<(), AnyJuniperProviding>
			    @Received(onlyIfAvailable: true) let mapleMeadowUser: MeadowUser?
			    @Received(onlyIfAvailable: true) let nectarMeadowUser: MeadowUser?
			    private let ratio: Double
			    package let probe: Probe
			    private var visits = 0
			}
			"""#]),
		FrozenAppModule(name: "Onboarding", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Storing"], files: ["AmberApi.swift": #"""
			import SafeDI
			import ClosingProbe
			import Storing

			nonisolated package protocol AmberApi {}
			"""#, "GlacierIndex.swift": #"""
			import SafeDI
			import ClosingProbe
			import Storing

			@Instantiable
			nonisolated package struct GlacierIndex: Instantiable, Probed, Sendable {
			    @Received(onlyIfAvailable: true) let nectarQuartzPanel: QuartzPanel?
			    package init(nectarQuartzPanel: QuartzPanel?) {
			        self.nectarQuartzPanel = nectarQuartzPanel
			        self.probe = Probe("GlacierIndex", [.value("nectarQuartzPanel", nectarQuartzPanel)])
			    }
			    package let probe: Probe
			}
			"""#, "GraniteLoader.swift": #"""
			import SafeDI
			import Storing
			import ClosingProbe

			@Instantiable(fulfillingAdditionalTypes: [(any BasaltRippleVending).self])
			nonisolated package final class GraniteLoader: KelpProviding, BasaltRippleVending, Instantiable, UplandVending, Probed {
			    package init() {
			        self.probe = Probe("GraniteLoader", [])
			    }
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "IndigoProviding.swift": #"""
			import Storing
			import SafeDI
			import ClosingProbe

			nonisolated package protocol IndigoProviding: Sendable {}
			"""#, "KelpProviding.swift": #"""
			import SafeDI
			import ClosingProbe
			import Storing

			nonisolated package protocol KelpProviding {}
			"""#, "MapleStore.swift": #"""
			import SafeDI
			import Storing
			import ClosingProbe

			@Instantiable
			nonisolated package final class MapleStore: Instantiable, Probed {
			    package init(hazelCounts: (@Sendable () -> String)?, rippleProvidingBuilder: ErasedInstantiator<(), any RippleProviding>, retries: Int = 3) {
			        self.hazelCounts = hazelCounts
			        self.rippleProvidingBuilder = rippleProvidingBuilder
			        self.retries = retries
			        self.probe = Probe("MapleStore", [.closure("hazelCounts", hazelCounts.map { call in { call() } }), .builder("rippleProvidingBuilder", { rippleProvidingBuilder.instantiate() }), .value("retries", retries)])
			    }
			    @Received(onlyIfAvailable: true) let hazelCounts: (@Sendable () -> String)?
			    @Instantiated(fulfilledByType: "HazelVault") let rippleProvidingBuilder: ErasedInstantiator<(), any RippleProviding>
			    private let retries: Int
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "Models/BirchTracker.swift": #"""
			import Storing
			import ClosingProbe
			import SafeDI

			nonisolated package final class BirchTracker: Probed {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable
			nonisolated extension BirchTracker: Instantiable {
			    package static func instantiate(caption: String = "plain") -> BirchTracker {
			        BirchTracker(Probe("BirchTracker", [.value("caption", caption)]))
			    }
			}
			"""#, "Models/DuneTracker.swift": #"""
			import ClosingProbe
			import SafeDI
			import Storing

			@Instantiable
			nonisolated package final class DuneTracker: Instantiable, Probed {
			    @Received private let amberNote: Int
			    @Received private let note: String
			    package init(note: String, amberNote: Int) {
			        self.amberNote = amberNote
			        self.note = note
			        self.probe = Probe("DuneTracker", [.value("amberNote", amberNote), .value("note", note)])
			    }
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "Models/FlintLedger.swift": #"""
			import ClosingProbe
			import Storing
			import SafeDI

			@Instantiable
			nonisolated package final class FlintLedger: Instantiable, Probed {
			    @Received private let flintLedgerBuilder: SendableErasedInstantiator<(), FlintLedger>
			    @Received private let indigoIdentifier: String?
			    @Received(onlyIfAvailable: true) let flintPlannerBuilder: SendableInstantiator<FlintPlanner>?
			    #if DEBUG
			    @Instantiated let nimbusUplandPlanner: NimbusUplandPlanner
			    package init(flintPlannerBuilder: SendableInstantiator<FlintPlanner>?, nimbusUplandPlanner: NimbusUplandPlanner, indigoIdentifier: String?, flintLedgerBuilder: SendableErasedInstantiator<(), FlintLedger>) {
			        self.flintLedgerBuilder = flintLedgerBuilder
			        self.indigoIdentifier = indigoIdentifier
			        self.nimbusUplandPlanner = nimbusUplandPlanner
			        self.flintPlannerBuilder = flintPlannerBuilder
			        self.probe = Probe("FlintLedger", [.builder("flintLedgerBuilder", { flintLedgerBuilder.instantiate() }), .value("indigoIdentifier", indigoIdentifier), .value("nimbusUplandPlanner", nimbusUplandPlanner), .builder("flintPlannerBuilder", flintPlannerBuilder.map { builder in { builder.instantiate() } })])
			    }
			    #else
			    package init(indigoIdentifier: String?, flintPlannerBuilder: SendableInstantiator<FlintPlanner>?, flintLedgerBuilder: SendableErasedInstantiator<(), FlintLedger>) {
			        self.flintLedgerBuilder = flintLedgerBuilder
			        self.indigoIdentifier = indigoIdentifier
			        self.flintPlannerBuilder = flintPlannerBuilder
			        self.probe = Probe("FlintLedger", [.builder("flintLedgerBuilder", { flintLedgerBuilder.instantiate() }), .value("indigoIdentifier", indigoIdentifier), .builder("flintPlannerBuilder", flintPlannerBuilder.map { builder in { builder.instantiate() } })])
			    }
			    #endif
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "PrairieProviding.swift": #"""
			import Storing
			import SafeDI
			import ClosingProbe

			nonisolated package protocol PrairieProviding: Sendable {}
			"""#, "RippleProviding.swift": #"""
			import Storing
			import ClosingProbe
			import SafeDI

			nonisolated package protocol RippleProviding {}
			"""#, "SageProviding.swift": #"""
			import Storing
			import ClosingProbe
			import SafeDI

			nonisolated package protocol SageProviding {}
			"""#, "ThistleQueue.swift": #"""
			import SafeDI
			import Storing
			import ClosingProbe

			@Instantiable(fulfillingAdditionalTypes: [Birching.self])
			nonisolated package final class ThistleQueue: Instantiable, Birching, Probed {
			    package init(make: [String: Int], glacierIndex: LazilyInstantiated<GlacierIndex>, graniteLoaderBuilder: SendableInstantiator<GraniteLoader>?, onFinish: @escaping @Sendable () -> Void = {}) {
			        self.make = make
			        self.graniteLoaderBuilder = graniteLoaderBuilder
			        self.glacierIndex = glacierIndex
			        self.onFinish = onFinish
			        self.probe = Probe("ThistleQueue", [.value("make", make), .builder("graniteLoaderBuilder", graniteLoaderBuilder.map { builder in { builder.instantiate() } }), .lazy("glacierIndex", { glacierIndex.instance }), .closure("onFinish", { onFinish(); return "called" })])
			    }
			    @Received let make: [String: Int]
			    @Received(onlyIfAvailable: true) let graniteLoaderBuilder: SendableInstantiator<GraniteLoader>?
			    @Instantiated private let glacierIndex: LazilyInstantiated<GlacierIndex>
			    private let onFinish: @Sendable () -> Void
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "Types.swift": #"""
			import ClosingProbe
			import Storing
			import SafeDI

			@MainActor
			@Instantiable
			package struct QuartzPanel: Instantiable, Probed, Sendable {
			    package nonisolated init(hazelCounts: @escaping @Sendable () -> String, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>, echoProvidingBuilder: SendableErasedInstantiator<MeadowUser, any EchoProviding>?) {
			        self.echoProvidingBuilder = echoProvidingBuilder
			        self.hazelCounts = hazelCounts
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.probe = Probe("QuartzPanel", [.builder("echoProvidingBuilder", echoProvidingBuilder.map { builder in { builder.instantiate(Recorder.sample("meadowUser") { MeadowUser() }) } }), .closure("hazelCounts", { hazelCounts() }), .builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() })])
			    }
			    @Received(onlyIfAvailable: true) private let echoProvidingBuilder: SendableErasedInstantiator<MeadowUser, any EchoProviding>?
			    @Received let hazelCounts: @Sendable () -> String
			    @Received let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    package nonisolated let probe: Probe
			}
			"""#, "TypesExtraExtra.swift": #"""
			import Storing
			import SafeDI
			import ClosingProbe

			nonisolated package protocol HazelVending {}
			"""#, "UmberVault.swift": #"""
			import ClosingProbe
			import Storing
			import SafeDI

			nonisolated package enum AcornSpace {
			    @Instantiable(fulfillingAdditionalTypes: [(any Ambering).self])
			    nonisolated package final class UmberVault: CedarProviding, Instantiable, Ambering, Probed {
			        @Received(onlyIfAvailable: true) let zincParserBuilder: SendableErasedInstantiator<(), ZincParser>?
			        package init(zincParserBuilder: SendableErasedInstantiator<(), ZincParser>?) {
			            self.zincParserBuilder = zincParserBuilder
			            self.probe = Probe("UmberVault", [.builder("zincParserBuilder", zincParserBuilder.map { builder in { builder.instantiate() } })])
			        }
			        package let probe: Probe
			        private var visits = 0
			    }
			}
			"""#, "Views/BasaltRippleVending.swift": #"""
			import SafeDI
			import Storing
			import ClosingProbe

			nonisolated package protocol BasaltRippleVending: KelpProviding {}
			"""#, "Views/CobaltVending.swift": #"""
			import ClosingProbe
			import Storing
			import SafeDI

			nonisolated package protocol CobaltVending {}
			"""#, "Views/DriftLedger.swift": #"""
			import SafeDI
			import ClosingProbe
			import Storing

			@Instantiable
			nonisolated package final class DriftLedger: Instantiable, Probed {
			    @Received let hazelCounts: @Sendable () -> String
			    @Received let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    @Instantiated let driftLedgerBuilder: Instantiator<DriftLedger>
			    @Received let nectarQuartzPanel: QuartzPanel
			    package init(prairieBadgeBuilder: SendableInstantiator<PrairieBadge>, driftLedgerBuilder: Instantiator<DriftLedger>, nectarQuartzPanel: QuartzPanel, hazelCounts: @escaping @Sendable () -> String) {
			        self.hazelCounts = hazelCounts
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.driftLedgerBuilder = driftLedgerBuilder
			        self.nectarQuartzPanel = nectarQuartzPanel
			        self.probe = Probe("DriftLedger", [.closure("hazelCounts", { hazelCounts() }), .builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .builder("driftLedgerBuilder", { driftLedgerBuilder.instantiate() }), .value("nectarQuartzPanel", nectarQuartzPanel)])
			    }
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "Views/TypesExtra.swift": #"""
			import Storing
			import SafeDI
			import ClosingProbe

			nonisolated package enum SageSpace {
			    @Instantiable(fulfillingAdditionalTypes: [(any HazelVending).self])
			    nonisolated package final class JadeCoordinator: HazelVending, Instantiable, Probed {
			        @Received private let linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>
			        @Received(onlyIfAvailable: true) let flintPlannerBuilder: SendableInstantiator<FlintPlanner>?
			        package init(linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>, flintPlannerBuilder: SendableInstantiator<FlintPlanner>?) {
			            self.linenApiBuilder29 = linenApiBuilder29
			            self.flintPlannerBuilder = flintPlannerBuilder
			            self.probe = Probe("JadeCoordinator", [.builder("linenApiBuilder29", { linenApiBuilder29.instantiate() }), .builder("flintPlannerBuilder", flintPlannerBuilder.map { builder in { builder.instantiate() } })])
			        }
			        package let probe: Probe
			        private var visits = 0
			    }
			}
			"""#, "Views/TypesExtraExtraExtra.swift": #"""
			import ClosingProbe
			import Storing
			import SafeDI

			@Instantiable
			nonisolated package final class OpalClient: Instantiable, Probed {
			    @Forwarded private let echoMake: [String]
			    @Forwarded let make: [String: Int]
			    @Received(onlyIfAvailable: true) let velvetScreenBuilder: SendableInstantiator<VelvetScreen>?
			    @Forwarded private let meadowUser: MeadowUser
			    @Instantiated private let indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>
			    package init(indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>, make: [String: Int], velvetScreenBuilder: SendableInstantiator<VelvetScreen>?, echoMake: [String], meadowUser: MeadowUser, ratio: Double = 0.5) {
			        self.echoMake = echoMake
			        self.make = make
			        self.velvetScreenBuilder = velvetScreenBuilder
			        self.meadowUser = meadowUser
			        self.indigoSorterBuilder = indigoSorterBuilder
			        self.ratio = ratio
			        self.probe = Probe("OpalClient", [.value("echoMake", echoMake), .value("make", make), .builder("velvetScreenBuilder", velvetScreenBuilder.map { builder in { builder.instantiate() } }), .value("meadowUser", meadowUser), .builder("indigoSorterBuilder", { indigoSorterBuilder.instantiate((nectarMeadowUser: Recorder.sample("nectarMeadowUser") { MeadowUser() }, quillMeadowUser: Recorder.sample("quillMeadowUser") { MeadowUser() })) }), .value("ratio", ratio)])
			    }
			    private let ratio: Double
			    package let probe: Probe
			    private var visits = 0
			}
			"""#]),
		FrozenAppModule(name: "Tallying", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Storing", "Onboarding"], files: ["BasaltManager.swift": #"""
			import Storing
			import SafeDI
			import ClosingProbe
			import Onboarding

			@Instantiable(generateDependencyTree: true)
			package actor BasaltManager: Instantiable, Probed {
			    @Received let glacierIndex: GlacierIndex
			    @Forwarded private let saffronIsOpen: String
			    @Forwarded private let quartzPanel: QuartzPanel
			    package init(glacierIndex: GlacierIndex, quartzPanel: QuartzPanel, saffronIsOpen: String, style: BasaltManager.Style = BasaltManager.Style.plain) {
			        self.glacierIndex = glacierIndex
			        self.saffronIsOpen = saffronIsOpen
			        self.quartzPanel = quartzPanel
			        self.style = style
			        self.probe = Probe("BasaltManager", [.value("glacierIndex", glacierIndex), .value("saffronIsOpen", saffronIsOpen), .value("quartzPanel", quartzPanel), .value("style", style)])
			    }
			    private let style: BasaltManager.Style
			    package nonisolated let probe: Probe
			    package enum Style: Sendable {
			        case plain, loud
			    }
			    nonisolated func platform() -> String {
			        #if os(Linux)
			        "linux"
			        #else
			        "other"
			        #endif
			    }
			}
			"""#, "GlacierTracker.swift": #"""
			import Onboarding
			import ClosingProbe
			import Storing
			import SafeDI

			@Instantiable
			package struct GlacierTracker: Instantiable, Probed, Sendable {
			    package init(nectarQuartzPanel: QuartzPanel?) {
			        self.nectarQuartzPanel = nectarQuartzPanel
			        self.probe = Probe("GlacierTracker", [.value("nectarQuartzPanel", nectarQuartzPanel)])
			    }
			    @Received(onlyIfAvailable: true) let nectarQuartzPanel: QuartzPanel?
			    package let probe: Probe
			}

			package protocol OrchidVending {}

			package class NimbusBase {
			    package init() {}
			}
			"""#, "HarborBase.swift": #"""
			import Storing
			import ClosingProbe
			import Onboarding
			import SafeDI

			package class HarborBase {
			    package init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [HarborBase.self])
			package final class WharfMonitor: HarborBase, Instantiable, Probed {
			    @Instantiated private let velvetProviding: any VelvetProviding & TimberApi
			    package init(velvetProviding: any VelvetProviding & TimberApi) {
			        self.velvetProviding = velvetProviding
			        self.probe = Probe("WharfMonitor", [.value("velvetProviding", velvetProviding)])
			        super.init()
			    }
			    package let probe: Probe
			    private var visits = 0
			}

			@Instantiable
			package struct JadeIndex: Instantiable, Probed {
			    @Received let indigoIdentifier: String?
			    @Received let jadeIndexBuilder: SendableInstantiator<JadeIndex>
			    package init(indigoIdentifier: String?, jadeIndexBuilder: SendableInstantiator<JadeIndex>) {
			        self.indigoIdentifier = indigoIdentifier
			        self.jadeIndexBuilder = jadeIndexBuilder
			        self.probe = Probe("JadeIndex", [.value("indigoIdentifier", indigoIdentifier), .builder("jadeIndexBuilder", { jadeIndexBuilder.instantiate() })])
			    }
			    package let probe: Probe
			}
			"""#, "HarborIndigoProviding.swift": #"""
			import Storing
			import SafeDI
			import Onboarding
			import ClosingProbe

			package protocol HarborIndigoProviding {}

			@Instantiable(generateDependencyTree: true)
			package struct SaffronService: Instantiable, Probed {
			    #if DEBUG
			    @Instantiated private let quartzPanel: QuartzPanel
			    package init(quartzPanel: QuartzPanel) {
			        self.quartzPanel = quartzPanel
			        self.probe = Probe("SaffronService", [.value("quartzPanel", quartzPanel)])
			    }
			    #else
			    package init() {
			        self.probe = Probe("SaffronService", [])
			    }
			    #endif
			    package let probe: Probe
			}

			package struct AmberOrder: Probed, Sendable {
			    package init() {}
			    package let probe = Probe("AmberOrder")
			}

			package protocol TimberApi {}
			"""#, "Models/Graniteing.swift": #"""
			import ClosingProbe
			import Onboarding
			import SafeDI
			import Storing

			package protocol Graniteing: Sendable {}

			@Instantiable(fulfillingAdditionalTypes: [NimbusBase.self])
			package final class FlintMixer: NimbusBase, Instantiable, Probed {
			    override package init() {
			        self.probe = Probe("FlintMixer", [])
			        super.init()
			    }
			    package let probe: Probe
			    private var visits = 0
			}

			package protocol QuillDetecting: Sendable {}

			package protocol OpalDetecting: Sendable {}
			"""#, "Models/Types.swift": #"""
			import Storing
			import ClosingProbe
			import Onboarding
			import SafeDI

			package final class AmberManager: Probed {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable
			extension AmberManager: Instantiable {
			    package static func instantiate(make: [String: Int]) -> AmberManager {
			        AmberManager(Probe("AmberManager", [.value("make", make)]))
			    }
			}

			@Instantiable(fulfillingAdditionalTypes: [(VelvetProviding & TimberApi).self, (any VelvetProviding).self, (any TimberApi).self])
			package final class QuillVault: WillowBase, VelvetProviding, TimberApi, Instantiable, Probed {
			    package init(graniteLoaderBuilder: Instantiator<GraniteLoader>, birchTracker: BirchTracker) {
			        self.birchTracker = birchTracker
			        self.graniteLoaderBuilder = graniteLoaderBuilder
			        self.probe = Probe("QuillVault", [.value("birchTracker", birchTracker), .builder("graniteLoaderBuilder", { graniteLoaderBuilder.instantiate() })])
			        super.init()
			    }
			    @Instantiated let birchTracker: BirchTracker
			    @Instantiated let graniteLoaderBuilder: Instantiator<GraniteLoader>
			    package let probe: Probe
			    private var visits = 0
			}

			package protocol MeadowVending {}

			package protocol RippleVending {}
			"""#, "Models/TypesExtraExtra.swift": #"""
			import Storing
			import SafeDI
			import Onboarding
			import ClosingProbe

			@Instantiable(fulfillingAdditionalTypes: [PrairieProviding.self])
			package final class ZincStore: Instantiable, PrairieProviding, Probed, Sendable {
			    @Received(onlyIfAvailable: true) let velvetScreenBuilder: SendableInstantiator<VelvetScreen>?
			    @Instantiated let zincStoreBuilder: SendableInstantiator<ZincStore>
			    package init(velvetScreenBuilder: SendableInstantiator<VelvetScreen>?, zincStoreBuilder: SendableInstantiator<ZincStore>) {
			        self.velvetScreenBuilder = velvetScreenBuilder
			        self.zincStoreBuilder = zincStoreBuilder
			        self.probe = Probe("ZincStore", [.builder("velvetScreenBuilder", velvetScreenBuilder.map { builder in { builder.instantiate() } }), .builder("zincStoreBuilder", { zincStoreBuilder.instantiate() })])
			    }
			    package let probe: Probe
			}
			"""#, "PebbleParser.swift": #"""
			import Onboarding
			import SafeDI
			import ClosingProbe
			import Storing

			@Instantiable
			package struct PebbleParser: Instantiable, OrchidVending, Probed {
			    #if DEBUG
			    @Instantiated let willowMixer: WillowMixer
			    package init(willowMixer: WillowMixer) {
			        self.willowMixer = willowMixer
			        self.probe = Probe("PebbleParser", [.value("willowMixer", willowMixer)])
			    }
			    #else
			    package init() {
			        self.probe = Probe("PebbleParser", [])
			    }
			    #endif
			    package let probe: Probe
			}
			"""#, "TypesExtra.swift": #"""
			import Storing
			import ClosingProbe
			import SafeDI
			import Onboarding

			package final class LinenSession: Probed {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable
			extension LinenSession: Instantiable {
			    package static func instantiate() -> LinenSession {
			        LinenSession(Probe("LinenSession", []))
			    }
			}
			"""#, "WillowBase.swift": #"""
			import Onboarding
			import ClosingProbe
			import SafeDI
			import Storing

			package class WillowBase {
			    package init() {}
			}
			"""#, "YarrowCache.swift": #"""
			import Onboarding
			import ClosingProbe
			import Storing
			import SafeDI

			@Instantiable
			package struct YarrowCache: Instantiable, Probed {
			    @Forwarded let flintMixer: FlintMixer
			    @Received(onlyIfAvailable: true) let amberNote: Int?
			    @Received(onlyIfAvailable: true) let counts: Int?
			    @Received(onlyIfAvailable: true) let nectarMeadowUser: MeadowUser?
			    @Forwarded let mapleIdentifier: String?
			    @Forwarded let isOpen: [String]
			    package init(amberNote: Int?, flintMixer: FlintMixer, mapleIdentifier: String?, counts: Int?, nectarMeadowUser: MeadowUser?, isOpen: [String]) {
			        self.flintMixer = flintMixer
			        self.amberNote = amberNote
			        self.counts = counts
			        self.nectarMeadowUser = nectarMeadowUser
			        self.mapleIdentifier = mapleIdentifier
			        self.isOpen = isOpen
			        self.probe = Probe("YarrowCache", [.value("flintMixer", flintMixer), .value("amberNote", amberNote), .value("counts", counts), .value("nectarMeadowUser", nectarMeadowUser), .value("mapleIdentifier", mapleIdentifier), .value("isOpen", isOpen)])
			    }
			    package let probe: Probe
			}

			package protocol QuillApi: Sendable {}
			"""#]),
		FrozenAppModule(name: "Billing", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Storing", "Tallying"], files: ["AnyJunipering.swift": #"""
			import Tallying
			import SafeDI
			import Storing
			import Onboarding
			import ClosingProbe

			package struct AnyJunipering: Probed, Sendable {
			    package init(_ value: any Junipering) {
			        self.value = value
			    }

			    package let value: any Junipering

			    package var probe: Probe {
			        (value as! any Probed).probe
			    }
			}

			@Instantiable(generateDependencyTree: true)
			package struct FernLedger: Instantiable, Probed {
			    @Received(onlyIfAvailable: true) private let hazelCounts: (@Sendable () -> String)?
			    @Received(onlyIfAvailable: true) let graniteLoaderBuilder: SendableInstantiator<GraniteLoader>?
			    @Instantiated private let yarrowCacheBuilder: Instantiator<YarrowCache>
			    package init(hazelCounts: (@Sendable () -> String)?, yarrowCacheBuilder: Instantiator<YarrowCache>, graniteLoaderBuilder: SendableInstantiator<GraniteLoader>?, ratio: Double = 0.5) {
			        self.hazelCounts = hazelCounts
			        self.graniteLoaderBuilder = graniteLoaderBuilder
			        self.yarrowCacheBuilder = yarrowCacheBuilder
			        self.ratio = ratio
			        self.probe = Probe("FernLedger", [.closure("hazelCounts", hazelCounts.map { call in { call() } }), .builder("graniteLoaderBuilder", graniteLoaderBuilder.map { builder in { builder.instantiate() } }), .builder("yarrowCacheBuilder", { guard let known0: FlintMixer = Recorder.known("FlintMixer") else { return "not called" }; return yarrowCacheBuilder.instantiate((flintMixer: known0, isOpen: [Recorder.text("isOpen")], mapleIdentifier: Recorder.text("mapleIdentifier"))) }), .value("ratio", ratio)])
			    }
			    private let ratio: Double
			    package let probe: Probe
			}

			package protocol Junipering: Sendable {}

			@Instantiable
			package final class GraniteFeed: Instantiable, Probed {
			    package init(linenSessionBuilder: Instantiator<LinenSession>, velvetScreenBuilder: SendableInstantiator<VelvetScreen>?, limit: @autoclosure () -> Int = 7, style: GraniteFeed.Style = .plain) {
			        self.velvetScreenBuilder = velvetScreenBuilder
			        self.linenSessionBuilder = linenSessionBuilder
			        self.limit = limit()
			        self.style = style
			        self.probe = Probe("GraniteFeed", [.builder("velvetScreenBuilder", velvetScreenBuilder.map { builder in { builder.instantiate() } }), .builder("linenSessionBuilder", { linenSessionBuilder.instantiate() }), .value("limit", self.limit), .value("style", style)])
			    }
			    @Received(onlyIfAvailable: true) private let velvetScreenBuilder: SendableInstantiator<VelvetScreen>?
			    @Instantiated let linenSessionBuilder: Instantiator<LinenSession>
			    private let limit: Int
			    private let style: GraniteFeed.Style
			    package let probe: Probe
			    package enum Style: Sendable {
			        case plain, loud
			    }
			    private var visits = 0
			}
			"""#, "AnySaffronProviding.swift": #"""
			import Tallying
			import Onboarding
			import ClosingProbe
			import SafeDI
			import Storing

			package struct AnySaffronProviding: Probed {
			    package init(_ value: any SaffronProviding) {
			        self.value = value
			    }

			    package let value: any SaffronProviding

			    package var probe: Probe {
			        (value as! any Probed).probe
			    }
			}
			"""#, "JadeEditor.swift": #"""
			import Tallying
			import ClosingProbe
			import Onboarding
			import Storing
			import SafeDI

			package struct JadeEditor: Probed {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable
			extension JadeEditor: Instantiable {
			    package static func instantiate(for mapleMeadowUser: MeadowUser, basalting: any Basalting) -> JadeEditor {
			        JadeEditor(Probe("JadeEditor", [.value("mapleMeadowUser", mapleMeadowUser), .value("basalting", basalting)]))
			    }
			}

			@Instantiable
			package struct ThistleMonitor: Instantiable, Probed {
			    package init(zincParserBuilder: SendableErasedInstantiator<(), ZincParser>?, basaltAcornLedger: LazilyInstantiated<any IndigoProviding>, flintMixerBuilder: Instantiator<FlintMixer>) {
			        self.zincParserBuilder = zincParserBuilder
			        self.basaltAcornLedger = basaltAcornLedger
			        self.flintMixerBuilder = flintMixerBuilder
			        self.probe = Probe("ThistleMonitor", [.builder("zincParserBuilder", zincParserBuilder.map { builder in { builder.instantiate() } }), .lazy("basaltAcornLedger", { basaltAcornLedger.instance }), .builder("flintMixerBuilder", { flintMixerBuilder.instantiate() })])
			    }
			    @Received(onlyIfAvailable: true) let zincParserBuilder: SendableErasedInstantiator<(), ZincParser>?
			    @Instantiated(fulfilledByType: "AcornLedger") let basaltAcornLedger: LazilyInstantiated<any IndigoProviding>
			    @Instantiated let flintMixerBuilder: Instantiator<FlintMixer>
			    package let probe: Probe
			}

			@Instantiable
			package final class YarrowMonitor: Instantiable, Probed {
			    @Received let amberNote: Int
			    @Instantiated(onlyIfAvailable: true) let lanternDefault: (any QuillDetecting)?
			    @Forwarded private let glacierIsOpen: String
			    package init(glacierIsOpen: String, lanternDefault: (any QuillDetecting)?, amberNote: Int, ratio: Double = 0.5) {
			        self.amberNote = amberNote
			        self.lanternDefault = lanternDefault
			        self.glacierIsOpen = glacierIsOpen
			        self.ratio = ratio
			        self.probe = Probe("YarrowMonitor", [.value("amberNote", amberNote), .value("lanternDefault", lanternDefault), .value("glacierIsOpen", glacierIsOpen), .value("ratio", ratio)])
			    }
			    private let ratio: Double
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "MeadowStore.swift": #"""
			import ClosingProbe
			import Tallying
			import SafeDI
			import Onboarding
			import Storing

			@Instantiable(fulfillingAdditionalTypes: [Aldering.self])
			package final class MeadowStore: OrchidVending, Aldering, Instantiable, Probed, Sendable {
			    @Received(onlyIfAvailable: true) private let graniteStore: GraniteStore?
			    @Instantiated let graniteFeedBuilder: SendableInstantiator<GraniteFeed>
			    @Received private let velvetScreenBuilder: SendableInstantiator<VelvetScreen>
			    package init(graniteFeedBuilder: SendableInstantiator<GraniteFeed>, graniteStore: GraniteStore?, velvetScreenBuilder: SendableInstantiator<VelvetScreen>, limit: @autoclosure () -> Int = 7) {
			        self.graniteStore = graniteStore
			        self.graniteFeedBuilder = graniteFeedBuilder
			        self.velvetScreenBuilder = velvetScreenBuilder
			        self.limit = limit()
			        self.probe = Probe("MeadowStore", [.value("graniteStore", graniteStore), .builder("graniteFeedBuilder", { graniteFeedBuilder.instantiate() }), .builder("velvetScreenBuilder", { velvetScreenBuilder.instantiate() }), .value("limit", self.limit)])
			    }
			    private let limit: Int
			    package let probe: Probe
			}

			package protocol SaffronProviding {}

			package struct OpalMixer: Probed, Sendable {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable(fulfillingAdditionalTypes: [(any OrchidApi).self])
			extension OpalMixer: Instantiable, OrchidApi {
			    package static func instantiate(zephyrReaderBuilder: SendableInstantiator<ZephyrReader>, counts30: Bool, make: [String: Int], kestrelGraniteStore: GraniteStore) -> OpalMixer {
			        OpalMixer(Probe("OpalMixer", [.builder("zephyrReaderBuilder", { zephyrReaderBuilder.instantiate(Recorder.flag("counts30")) }), .value("counts30", counts30), .value("make", make), .value("kestrelGraniteStore", kestrelGraniteStore)]))
			    }
			}

			@Instantiable
			package final class VelvetEditor: Instantiable, Probed, Sendable {
			    @Received(onlyIfAvailable: true) let meadowUser: MeadowUser?
			    @Received let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    @Forwarded let meadowStore: MeadowStore
			    @Received let velvetEditorBuilder: SendableInstantiator<VelvetEditor>
			    @Instantiated let fernIndexBuilder: SendableInstantiator<FernIndex>
			    package init(fernIndexBuilder: SendableInstantiator<FernIndex>, meadowStore: MeadowStore, velvetEditorBuilder: SendableInstantiator<VelvetEditor>, meadowUser: MeadowUser?, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>, retries: Int = 3) {
			        self.meadowUser = meadowUser
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.meadowStore = meadowStore
			        self.velvetEditorBuilder = velvetEditorBuilder
			        self.fernIndexBuilder = fernIndexBuilder
			        self.retries = retries
			        self.probe = Probe("VelvetEditor", [.value("meadowUser", meadowUser), .builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .value("meadowStore", meadowStore), .builder("velvetEditorBuilder", { guard let known0: MeadowStore = Recorder.known("MeadowStore") else { return "not called" }; return velvetEditorBuilder.instantiate(known0) }), .builder("fernIndexBuilder", { fernIndexBuilder.instantiate() }), .value("retries", retries)])
			    }
			    private let retries: Int
			    package let probe: Probe
			}
			"""#, "Types.swift": #"""
			import Tallying
			import SafeDI
			import Storing
			import ClosingProbe
			import Onboarding

			@Instantiable(generateDependencyTree: true)
			package final class LanternPanel: OrchidVending, Instantiable, Probed {
			    @Received(onlyIfAvailable: true) let graniteLoaderBuilder: SendableInstantiator<GraniteLoader>?
			    package init(graniteLoaderBuilder: SendableInstantiator<GraniteLoader>?) {
			        self.graniteLoaderBuilder = graniteLoaderBuilder
			        self.probe = Probe("LanternPanel", [.builder("graniteLoaderBuilder", graniteLoaderBuilder.map { builder in { builder.instantiate() } })])
			    }
			    package let probe: Probe
			    private var visits = 0
			}

			package protocol ZincDetecting: Sendable {}

			@Instantiable(fulfillingAdditionalTypes: [PrairieBase.self])
			package final class ZephyrReader: PrairieBase, Instantiable, Probed {
			    package init(kestrelGraniteStore: GraniteStore, counts30: Bool, zincService: ZincService, zephyrReaderBuilder: SendableInstantiator<ZephyrReader>, opalMixerBuilder: ErasedInstantiator<(), OpalMixer>, rippleVendingBuilder: SendableErasedInstantiator<(), any RippleVending>) {
			        self.kestrelGraniteStore = kestrelGraniteStore
			        self.zephyrReaderBuilder = zephyrReaderBuilder
			        self.rippleVendingBuilder = rippleVendingBuilder
			        self.opalMixerBuilder = opalMixerBuilder
			        self.zincService = zincService
			        self.counts30 = counts30
			        self.probe = Probe("ZephyrReader", [.value("kestrelGraniteStore", kestrelGraniteStore), .builder("zephyrReaderBuilder", { zephyrReaderBuilder.instantiate(Recorder.flag("counts30")) }), .builder("rippleVendingBuilder", { rippleVendingBuilder.instantiate() }), .builder("opalMixerBuilder", { opalMixerBuilder.instantiate() }), .value("zincService", zincService), .value("counts30", counts30)])
			        super.init()
			    }
			    @Instantiated let kestrelGraniteStore: GraniteStore
			    @Received let zephyrReaderBuilder: SendableInstantiator<ZephyrReader>
			    @Received let rippleVendingBuilder: SendableErasedInstantiator<(), any RippleVending>
			    @Instantiated(fulfilledByType: "OpalMixer") let opalMixerBuilder: ErasedInstantiator<(), OpalMixer>
			    @Instantiated let zincService: ZincService
			    @Forwarded let counts30: Bool
			    package let probe: Probe
			    private var visits = 0
			}

			package struct FlintRouter: Probed {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable
			extension FlintRouter: Instantiable {
			    package static func instantiate() -> FlintRouter {
			        FlintRouter(Probe("FlintRouter", []))
			    }
			}
			"""#, "TypesExtra.swift": #"""
			import ClosingProbe
			import Tallying
			import SafeDI
			import Storing
			import Onboarding

			@Instantiable
			package actor GraniteStore: Instantiable, Probed {
			    @Received(onlyIfAvailable: true) private let zincParserBuilder: SendableErasedInstantiator<(), ZincParser>?
			    package init(zincParserBuilder: SendableErasedInstantiator<(), ZincParser>?) {
			        self.zincParserBuilder = zincParserBuilder
			        self.probe = Probe("GraniteStore", [.builder("zincParserBuilder", zincParserBuilder.map { builder in { builder.instantiate() } })])
			    }
			    package nonisolated let probe: Probe
			}

			package protocol QuartzJuniperApi {}

			package protocol RavenProviding {}
			"""#, "Views/Kelping.swift": #"""
			import SafeDI
			import Tallying
			import ClosingProbe
			import Storing
			import Onboarding

			package protocol Kelping {}

			package protocol TimberVending: Sendable {}

			package protocol ZephyrProviding {}
			"""#, "Views/OrchidEngine.swift": #"""
			import SafeDI
			import Storing
			import Tallying
			import Onboarding
			import ClosingProbe

			@Instantiable
			package final class OrchidEngine: Instantiable, Probed {
			    @Received private let make: [String: Int]
			    @Received(onlyIfAvailable: true) let velvetScreenBuilder: SendableInstantiator<VelvetScreen>?
			    @Instantiated(fulfilledByType: "ThistleLedger", erasedToConcreteExistential: true) private let anyJunipering: LazilyInstantiated<AnyJunipering>
			    @Instantiated(fulfilledByType: "DuneLoader") let quartzDuneLoaderBuilder: ErasedInstantiator<[String: Int], any SageProviding>
			    #if DEBUG
			    @Instantiated private let flintMixer: FlintMixer
			    package init(velvetScreenBuilder: SendableInstantiator<VelvetScreen>?, quartzDuneLoaderBuilder: ErasedInstantiator<[String: Int], any SageProviding>, anyJunipering: LazilyInstantiated<AnyJunipering>, flintMixer: FlintMixer, make: [String: Int], hint: String? = nil) {
			        self.make = make
			        self.velvetScreenBuilder = velvetScreenBuilder
			        self.anyJunipering = anyJunipering
			        self.quartzDuneLoaderBuilder = quartzDuneLoaderBuilder
			        self.flintMixer = flintMixer
			        self.hint = hint
			        self.probe = Probe("OrchidEngine", [.value("make", make), .builder("velvetScreenBuilder", velvetScreenBuilder.map { builder in { builder.instantiate() } }), .lazy("anyJunipering", { anyJunipering.instance }), .builder("quartzDuneLoaderBuilder", { quartzDuneLoaderBuilder.instantiate([Recorder.text("make"): Recorder.number("make")]) }), .value("flintMixer", flintMixer), .value("hint", hint)])
			    }
			    #else
			    package init(anyJunipering: LazilyInstantiated<AnyJunipering>, quartzDuneLoaderBuilder: ErasedInstantiator<[String: Int], any SageProviding>, velvetScreenBuilder: SendableInstantiator<VelvetScreen>?, make: [String: Int], hint: String? = nil) {
			        self.make = make
			        self.velvetScreenBuilder = velvetScreenBuilder
			        self.anyJunipering = anyJunipering
			        self.quartzDuneLoaderBuilder = quartzDuneLoaderBuilder
			        self.hint = hint
			        self.probe = Probe("OrchidEngine", [.value("make", make), .builder("velvetScreenBuilder", velvetScreenBuilder.map { builder in { builder.instantiate() } }), .lazy("anyJunipering", { anyJunipering.instance }), .builder("quartzDuneLoaderBuilder", { quartzDuneLoaderBuilder.instantiate([Recorder.text("make"): Recorder.number("make")]) }), .value("hint", hint)])
			    }
			    #endif
			    private let hint: String?
			    package let probe: Probe
			    private var visits = 0
			}

			package struct GlacierSession: Probed, Sendable {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable
			extension GlacierSession: Instantiable {
			    package static func instantiate(cobaltVendingBuilder: SendableErasedInstantiator<(), any CobaltVending>) -> GlacierSession {
			        GlacierSession(Probe("GlacierSession", [.builder("cobaltVendingBuilder", { cobaltVendingBuilder.instantiate() })]))
			    }
			}

			package class PrairieBase {
			    package init() {}
			}

			package enum PebbleSpace {
			    @Instantiable
			    package struct UmberParser: Instantiable, Probed {
			        package init() {
			            self.probe = Probe("UmberParser", [])
			        }
			        package let probe: Probe
			    }
			}
			"""#]),
		FrozenAppModule(name: "Drawing", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Tallying", "Billing"], files: ["FlintProviding.swift": #"""
			import Storing
			import Tallying
			import Onboarding
			import ClosingProbe
			import SafeDI
			import Billing

			package protocol FlintProviding {}
			"""#, "HarborClient.swift": #"""
			import Tallying
			import Billing
			import ClosingProbe
			import Onboarding
			import Storing
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			package final class HarborClient: Instantiable, Probed {
			    @Forwarded let kestrelGateway: KestrelGateway
			    @Forwarded private let graniteAmberOrder: AmberOrder
			    @Forwarded let identifier: [String]
			    @Received let umberCounts: Bool
			    @Instantiated let quillVault: QuillVault
			    package init(kestrelGateway: KestrelGateway, graniteAmberOrder: AmberOrder, identifier: [String], quillVault: QuillVault, umberCounts: Bool) {
			        self.kestrelGateway = kestrelGateway
			        self.graniteAmberOrder = graniteAmberOrder
			        self.identifier = identifier
			        self.umberCounts = umberCounts
			        self.quillVault = quillVault
			        self.probe = Probe("HarborClient", [.value("kestrelGateway", kestrelGateway), .value("graniteAmberOrder", graniteAmberOrder), .value("identifier", identifier), .value("umberCounts", umberCounts), .value("quillVault", quillVault)])
			    }
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "HazelVault.swift": #"""
			import SafeDI
			import ClosingProbe
			import Tallying
			import Billing
			import Storing
			import Onboarding

			@Instantiable(fulfillingAdditionalTypes: [RippleProviding.self])
			package final class HazelVault: Instantiable, RippleProviding, Probed {
			    @Instantiated private let mapleStore: MapleStore
			    package init(mapleStore: MapleStore, ratio: Double = 0.5) {
			        self.mapleStore = mapleStore
			        self.ratio = ratio
			        self.probe = Probe("HazelVault", [.value("mapleStore", mapleStore), .value("ratio", ratio)])
			    }
			    private let ratio: Double
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "JadeFeed.swift": #"""
			import Onboarding
			import Tallying
			import Storing
			import Billing
			import ClosingProbe
			import SafeDI

			@Instantiable
			package final class JadeFeed: Instantiable, Probed {
			    package init(note26: String?, isOpen: [String], yarrowLoaderBuilder: ErasedInstantiator<(), YarrowLoader>, wharfMonitor: HarborBase) {
			        self.note26 = note26
			        self.yarrowLoaderBuilder = yarrowLoaderBuilder
			        self.wharfMonitor = wharfMonitor
			        self.isOpen = isOpen
			        self.probe = Probe("JadeFeed", [.value("note26", note26), .builder("yarrowLoaderBuilder", { yarrowLoaderBuilder.instantiate() }), .value("wharfMonitor", wharfMonitor), .value("isOpen", isOpen)])
			    }
			    @Forwarded let note26: String?
			    @Instantiated(fulfilledByType: "YarrowLoader") let yarrowLoaderBuilder: ErasedInstantiator<(), YarrowLoader>
			    @Instantiated(fulfilledByType: "WharfMonitor") private let wharfMonitor: HarborBase
			    @Forwarded let isOpen: [String]
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "LanternIrisProviding.swift": #"""
			import Onboarding
			import Storing
			import ClosingProbe
			import Tallying
			import Billing
			import SafeDI

			package protocol LanternIrisProviding {}
			"""#, "Models/KestrelGateway.swift": #"""
			import Tallying
			import Storing
			import Billing
			import Onboarding
			import SafeDI
			import ClosingProbe

			@Instantiable
			package final class KestrelGateway: Instantiable, Probed {
			    @Instantiated let yarrowCacheBuilder: Instantiator<YarrowCache>
			    @Received(onlyIfAvailable: true) let opalIdentifier: String?
			    @Instantiated(fulfilledByType: "LanternPanel") let orchidVending: LazilyInstantiated<any OrchidVending>
			    package init(yarrowCacheBuilder: Instantiator<YarrowCache>, orchidVending: LazilyInstantiated<any OrchidVending>, opalIdentifier: String?) {
			        self.yarrowCacheBuilder = yarrowCacheBuilder
			        self.opalIdentifier = opalIdentifier
			        self.orchidVending = orchidVending
			        self.probe = Probe("KestrelGateway", [.builder("yarrowCacheBuilder", { guard let known0: FlintMixer = Recorder.known("FlintMixer") else { return "not called" }; return yarrowCacheBuilder.instantiate((flintMixer: known0, isOpen: [Recorder.text("isOpen")], mapleIdentifier: Recorder.text("mapleIdentifier"))) }), .value("opalIdentifier", opalIdentifier), .lazy("orchidVending", { orchidVending.instance })])
			    }
			    package let probe: Probe
			    private var visits = 0
			    func platform() -> String {
			        #if os(Linux)
			        "linux"
			        #else
			        "other"
			        #endif
			    }
			}
			"""#, "Models/OpalApi.swift": #"""
			import SafeDI
			import Billing
			import Tallying
			import Storing
			import ClosingProbe
			import Onboarding

			package protocol OpalApi {}
			"""#, "Models/PebbleHandler.swift": #"""
			import Onboarding
			import Tallying
			import SafeDI
			import ClosingProbe
			import Storing
			import Billing

			package typealias PebbleHandler = () -> Int
			"""#, "Models/QuillCourier.swift": #"""
			import ClosingProbe
			import Billing
			import Storing
			import Onboarding
			import SafeDI
			import Tallying

			package enum TimberSpace {
			    @Instantiable
			    package final class QuillCourier: Instantiable, Probed {
			        @Received(onlyIfAvailable: true) let nectarMeadowUser: MeadowUser?
			        @Instantiated let kestrelEditor: KestrelEditor
			        @Received let linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>
			        @Received let wharfVendingBuilder: SendableErasedInstantiator<(), any WharfVending>
			        package init(nectarMeadowUser: MeadowUser?, wharfVendingBuilder: SendableErasedInstantiator<(), any WharfVending>, kestrelEditor: KestrelEditor, linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>) {
			            self.nectarMeadowUser = nectarMeadowUser
			            self.kestrelEditor = kestrelEditor
			            self.linenApiBuilder29 = linenApiBuilder29
			            self.wharfVendingBuilder = wharfVendingBuilder
			            self.probe = Probe("QuillCourier", [.value("nectarMeadowUser", nectarMeadowUser), .value("kestrelEditor", kestrelEditor), .builder("linenApiBuilder29", { linenApiBuilder29.instantiate() }), .builder("wharfVendingBuilder", { wharfVendingBuilder.instantiate() })])
			        }
			        package let probe: Probe
			        private var visits = 0
			    }
			}
			"""#, "Models/Types.swift": #"""
			import ClosingProbe
			import Billing
			import Tallying
			import Onboarding
			import SafeDI
			import Storing

			@Instantiable
			package struct IndigoWriter: Instantiable, Probed {
			    @Instantiated private let kestrelCoordinator: LazilyInstantiated<KestrelCoordinator>
			    @Received(onlyIfAvailable: true) let `in`: SendableInstantiator<IndigoWriter>?
			    @Instantiated let opalStore: LazilyInstantiated<OpalStore>
			    package init(`in`: SendableInstantiator<IndigoWriter>?, kestrelCoordinator: LazilyInstantiated<KestrelCoordinator>, opalStore: LazilyInstantiated<OpalStore>, ratio: Double = 0.5) {
			        self.kestrelCoordinator = kestrelCoordinator
			        self.in = `in`
			        self.opalStore = opalStore
			        self.ratio = ratio
			        self.probe = Probe("IndigoWriter", [.lazy("kestrelCoordinator", { kestrelCoordinator.instance }), .builder("in", `in`.map { builder in { builder.instantiate() } }), .lazy("opalStore", { opalStore.instance }), .value("ratio", ratio)])
			    }
			    private let ratio: Double
			    package let probe: Probe
			}
			"""#, "Models/UmberApi.swift": #"""
			import Tallying
			import SafeDI
			import Onboarding
			import Storing
			import Billing
			import ClosingProbe

			package protocol UmberApi: AnyObject {}
			"""#, "Models/YarrowLoader.swift": #"""
			import Billing
			import ClosingProbe
			import SafeDI
			import Storing
			import Onboarding
			import Tallying

			@Instantiable
			package final class YarrowLoader: Instantiable, Kelping, Probed {
			    package init(kestrelEditor: KestrelEditor) {
			        self.kestrelEditor = kestrelEditor
			        self.probe = Probe("YarrowLoader", [.value("kestrelEditor", kestrelEditor)])
			    }
			    @Instantiated let kestrelEditor: KestrelEditor
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "NectarSession.swift": #"""
			import SafeDI
			import Onboarding
			import Tallying
			import ClosingProbe
			import Storing
			import Billing

			@Instantiable
			package struct NectarSession: Instantiable, Probed, Sendable {
			    @Received(onlyIfAvailable: true) let opalIdentifier: String?
			    @Instantiated(fulfilledByType: "AcornService") private let acornServiceBuilder: SendableErasedInstantiator<(), AcornService>
			    @Received(onlyIfAvailable: true) let acornLedger: AcornLedger?
			    package init(opalIdentifier: String?, acornServiceBuilder: SendableErasedInstantiator<(), AcornService>, acornLedger: AcornLedger?, onFinish: @escaping @Sendable () -> Void = {}, style: NectarSession.Style = .plain) {
			        self.opalIdentifier = opalIdentifier
			        self.acornServiceBuilder = acornServiceBuilder
			        self.acornLedger = acornLedger
			        self.onFinish = onFinish
			        self.style = style
			        self.probe = Probe("NectarSession", [.value("opalIdentifier", opalIdentifier), .builder("acornServiceBuilder", { acornServiceBuilder.instantiate() }), .value("acornLedger", acornLedger), .closure("onFinish", { onFinish(); return "called" }), .value("style", style)])
			    }
			    private let onFinish: @Sendable () -> Void
			    private let style: NectarSession.Style
			    package let probe: Probe
			    package enum Style: Sendable {
			        case plain, loud
			    }
			}
			"""#, "RippleService.swift": #"""
			import Tallying
			import Storing
			import ClosingProbe
			import Onboarding
			import Billing
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [(any OpalApi).self, ZephyrBase.self])
			package final class RippleService: ZephyrBase, OpalApi, Instantiable, Probed {
			    @Received let amberNote: Int
			    @Instantiated(fulfilledByType: "YarrowMonitor") private let yarrowMonitorBuilder: ErasedInstantiator<String, YarrowMonitor>
			    @Received private let note: String
			    @Forwarded let pebbleHandler: PebbleHandler
			    package init(pebbleHandler: @escaping PebbleHandler, amberNote: Int, note: String, yarrowMonitorBuilder: ErasedInstantiator<String, YarrowMonitor>, ratio: Double = 0.5) {
			        self.amberNote = amberNote
			        self.yarrowMonitorBuilder = yarrowMonitorBuilder
			        self.note = note
			        self.pebbleHandler = pebbleHandler
			        self.ratio = ratio
			        self.probe = Probe("RippleService", [.value("amberNote", amberNote), .builder("yarrowMonitorBuilder", { yarrowMonitorBuilder.instantiate(Recorder.text("glacierIsOpen")) }), .value("note", note), .closure("pebbleHandler", { pebbleHandler() }), .value("ratio", ratio)])
			        super.init()
			    }
			    private let ratio: Double
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "TypesExtra.swift": #"""
			import Billing
			import ClosingProbe
			import Onboarding
			import Storing
			import Tallying
			import SafeDI

			@Instantiable
			package struct KestrelCoordinator: Instantiable, Probed {
			    @Instantiated private let umberVault: AcornSpace.UmberVault
			    @Received(fulfilledByDependencyNamed: "umberVault", ofType: AcornSpace.UmberVault.self) let cedarProviding: any CedarProviding
			    package init(cedarProviding: any CedarProviding, umberVault: AcornSpace.UmberVault) {
			        self.umberVault = umberVault
			        self.cedarProviding = cedarProviding
			        self.probe = Probe("KestrelCoordinator", [.value("umberVault", umberVault), .value("cedarProviding", cedarProviding)])
			    }
			    package let probe: Probe
			}
			"""#, "TypesExtraExtraExtra.swift": #"""
			import ClosingProbe
			import Onboarding
			import Billing
			import Storing
			import SafeDI
			import Tallying

			package enum QuillSpace {
			    @Instantiable
			    package final class QuillSession: Instantiable, Probed {
			        @Received let meadowUser: MeadowUser
			        @Instantiated private let velvetGatewayBuilder: SendableInstantiator<VelvetGateway>
			        @Received(onlyIfAvailable: true) let saffronKestrelSorterBuilder: SendableErasedInstantiator<(amberOrder: AmberOrder?, meadowUser: MeadowUser), any VelvetApi & Graniteing>?
			        package init(velvetGatewayBuilder: SendableInstantiator<VelvetGateway>, meadowUser: MeadowUser, saffronKestrelSorterBuilder: SendableErasedInstantiator<(amberOrder: AmberOrder?, meadowUser: MeadowUser), any VelvetApi & Graniteing>?) {
			            self.meadowUser = meadowUser
			            self.velvetGatewayBuilder = velvetGatewayBuilder
			            self.saffronKestrelSorterBuilder = saffronKestrelSorterBuilder
			            self.probe = Probe("QuillSession", [.value("meadowUser", meadowUser), .builder("velvetGatewayBuilder", { velvetGatewayBuilder.instantiate() }), .builder("saffronKestrelSorterBuilder", saffronKestrelSorterBuilder.map { builder in { builder.instantiate((amberOrder: Recorder.sample("amberOrder") { AmberOrder() }, meadowUser: Recorder.sample("meadowUser") { MeadowUser() })) } })])
			        }
			        package let probe: Probe
			        private var visits = 0
			    }
			}
			"""#, "TypesExtraExtraExtraExtra.swift": #"""
			import SafeDI
			import ClosingProbe
			import Tallying
			import Billing
			import Onboarding
			import Storing

			package struct AcornLedger: Probed, Sendable {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable(fulfillingAdditionalTypes: [IndigoProviding.self])
			extension AcornLedger: Instantiable, IndigoProviding {
			    package static func instantiate() -> AcornLedger {
			        AcornLedger(Probe("AcornLedger", []))
			    }
			}
			"""#, "Views/KestrelEditor.swift": #"""
			import ClosingProbe
			import Tallying
			import SafeDI
			import Onboarding
			import Billing
			import Storing

			@Instantiable(generateDependencyTree: true)
			package final class KestrelEditor: Instantiable, Probed {
			    @Received(onlyIfAvailable: true) private let linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>?
			    package init(linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>?) {
			        self.linenApiBuilder29 = linenApiBuilder29
			        self.probe = Probe("KestrelEditor", [.builder("linenApiBuilder29", linenApiBuilder29.map { builder in { builder.instantiate() } })])
			    }
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "Views/TypesExtraExtra.swift": #"""
			import SafeDI
			import ClosingProbe
			import Onboarding
			import Tallying
			import Storing
			import Billing

			package protocol VelvetApi: Sendable {}
			"""#, "Views/VelvetGateway.swift": #"""
			import ClosingProbe
			import Tallying
			import SafeDI
			import Billing
			import Onboarding
			import Storing

			@Instantiable(fulfillingAdditionalTypes: [(any AmberApi).self])
			package struct VelvetGateway: AmberApi, Instantiable, Probed {
			    @Instantiated(onlyIfAvailable: true) let zincDetecting: (any ZincDetecting)?
			    @Received(onlyIfAvailable: true) private let amberOrder: AmberOrder?
			    @Instantiated let acornService: AcornService
			    @Received private let quillSessionBuilder: SendableInstantiator<QuillSpace.QuillSession>
			    @Received let velvetGatewayBuilder: SendableInstantiator<VelvetGateway>
			    package init(acornService: AcornService, quillSessionBuilder: SendableInstantiator<QuillSpace.QuillSession>, zincDetecting: (any ZincDetecting)?, amberOrder: AmberOrder?, velvetGatewayBuilder: SendableInstantiator<VelvetGateway>, onFinish: @escaping @Sendable () -> Void = {}) {
			        self.zincDetecting = zincDetecting
			        self.amberOrder = amberOrder
			        self.acornService = acornService
			        self.quillSessionBuilder = quillSessionBuilder
			        self.velvetGatewayBuilder = velvetGatewayBuilder
			        self.onFinish = onFinish
			        self.probe = Probe("VelvetGateway", [.value("zincDetecting", zincDetecting), .value("amberOrder", amberOrder), .value("acornService", acornService), .builder("quillSessionBuilder", { quillSessionBuilder.instantiate() }), .builder("velvetGatewayBuilder", { velvetGatewayBuilder.instantiate() }), .closure("onFinish", { onFinish(); return "called" })])
			    }
			    private let onFinish: @Sendable () -> Void
			    package let probe: Probe
			}
			"""#, "Views/WillowVending.swift": #"""
			import SafeDI
			import Tallying
			import ClosingProbe
			import Storing
			import Billing
			import Onboarding

			package protocol WillowVending: Sendable {}
			"""#, "WharfVending.swift": #"""
			import Tallying
			import Onboarding
			import Billing
			import Storing
			import ClosingProbe
			import SafeDI

			package protocol WharfVending: AnyObject {}
			"""#, "ZephyrBase.swift": #"""
			import Storing
			import Billing
			import Tallying
			import SafeDI
			import ClosingProbe
			import Onboarding

			package class ZephyrBase {
			    package init() {}
			}
			"""#]),
		FrozenAppModule(name: "Greeting", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Storing", "Drawing"], files: ["Models/MeadowGateway.swift": #"""
			import Drawing
			import ClosingProbe
			import Tallying
			import Onboarding
			import Billing
			import SafeDI
			import Storing

			@Instantiable
			package struct MeadowGateway: Instantiable, MeadowVending, Probed {
			    @Instantiated let fernLedger: LazilyInstantiated<FernLedger>
			    @Instantiated let nectarSession: LazilyInstantiated<NectarSession>
			    @Received(onlyIfAvailable: true) let flintLedgerBuilder: SendableErasedInstantiator<(), FlintLedger>?
			    package init(nectarSession: LazilyInstantiated<NectarSession>, flintLedgerBuilder: SendableErasedInstantiator<(), FlintLedger>?, fernLedger: LazilyInstantiated<FernLedger>) {
			        self.fernLedger = fernLedger
			        self.nectarSession = nectarSession
			        self.flintLedgerBuilder = flintLedgerBuilder
			        self.probe = Probe("MeadowGateway", [.lazy("fernLedger", { fernLedger.instance }), .lazy("nectarSession", { nectarSession.instance }), .builder("flintLedgerBuilder", flintLedgerBuilder.map { builder in { builder.instantiate() } })])
			    }
			    package let probe: Probe
			}
			"""#, "PebbleLoader.swift": #"""
			import Billing
			import SafeDI
			import ClosingProbe
			import Tallying
			import Storing
			import Onboarding
			import Drawing

			package struct PebbleLoader: Probed, Sendable {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable
			extension PebbleLoader: Instantiable {
			    package static func instantiate(for flintPlannerBuilder: SendableInstantiator<FlintPlanner>, for quartzNames: Bool, counts: Int, for names: Bool) -> PebbleLoader {
			        PebbleLoader(Probe("PebbleLoader", [.builder("flintPlannerBuilder", { flintPlannerBuilder.instantiate() }), .value("quartzNames", quartzNames), .value("counts", counts), .value("names", names)]))
			    }
			}
			"""#, "PebbleSorter.swift": #"""
			import Drawing
			import Storing
			import Onboarding
			import Tallying
			import Billing
			import SafeDI
			import ClosingProbe

			@Instantiable
			package final class PebbleSorter: Instantiable, Probed {
			    @Instantiated private let duneTracker: DuneTracker
			    @Instantiated let rippleServiceBuilder: Instantiator<RippleService>
			    @Instantiated private let graniteFeed: GraniteFeed
			    @Forwarded let note: String
			    @Received private let pebbleSorterBuilder: SendableErasedInstantiator<String, PebbleSorter>
			    #if DEBUG
			    @Instantiated let opalPanel: OpalPanel
			    package init(opalPanel: OpalPanel, pebbleSorterBuilder: SendableErasedInstantiator<String, PebbleSorter>, note: String, rippleServiceBuilder: Instantiator<RippleService>, graniteFeed: GraniteFeed, duneTracker: DuneTracker) {
			        self.duneTracker = duneTracker
			        self.rippleServiceBuilder = rippleServiceBuilder
			        self.graniteFeed = graniteFeed
			        self.note = note
			        self.pebbleSorterBuilder = pebbleSorterBuilder
			        self.opalPanel = opalPanel
			        self.probe = Probe("PebbleSorter", [.value("duneTracker", duneTracker), .builder("rippleServiceBuilder", { rippleServiceBuilder.instantiate({ [number = Recorder.number("pebbleHandler")] in number }) }), .value("graniteFeed", graniteFeed), .value("note", note), .builder("pebbleSorterBuilder", { pebbleSorterBuilder.instantiate(Recorder.text("note")) }), .value("opalPanel", opalPanel)])
			    }
			    #else
			    package init(note: String, pebbleSorterBuilder: SendableErasedInstantiator<String, PebbleSorter>, rippleServiceBuilder: Instantiator<RippleService>, duneTracker: DuneTracker, graniteFeed: GraniteFeed) {
			        self.duneTracker = duneTracker
			        self.rippleServiceBuilder = rippleServiceBuilder
			        self.graniteFeed = graniteFeed
			        self.note = note
			        self.pebbleSorterBuilder = pebbleSorterBuilder
			        self.probe = Probe("PebbleSorter", [.value("duneTracker", duneTracker), .builder("rippleServiceBuilder", { rippleServiceBuilder.instantiate({ [number = Recorder.number("pebbleHandler")] in number }) }), .value("graniteFeed", graniteFeed), .value("note", note), .builder("pebbleSorterBuilder", { pebbleSorterBuilder.instantiate(Recorder.text("note")) })])
			    }
			    #endif
			    package let probe: Probe
			    private var visits = 0
			}

			@Instantiable
			package struct AmberRouter: Instantiable, Probed {
			    @Instantiated(fulfilledByType: "VesperDuneCache") let quartzJuniperApiBuilder: ErasedInstantiator<(), any QuartzJuniperApi>
			    @Received(onlyIfAvailable: true) let hazelCounts: (@Sendable () -> String)?
			    @Received(onlyIfAvailable: true) private let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>?
			    @Received let graniteCoordinatorBuilder: SendableInstantiator<GraniteCoordinator>
			    @Received private let amberRouterBuilder: SendableInstantiator<AmberRouter>
			    #if DEBUG
			    @Instantiated private let pebbleParser: PebbleParser
			    package init(graniteCoordinatorBuilder: SendableInstantiator<GraniteCoordinator>, quartzJuniperApiBuilder: ErasedInstantiator<(), any QuartzJuniperApi>, amberRouterBuilder: SendableInstantiator<AmberRouter>, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>?, hazelCounts: (@Sendable () -> String)?, pebbleParser: PebbleParser) {
			        self.quartzJuniperApiBuilder = quartzJuniperApiBuilder
			        self.hazelCounts = hazelCounts
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.graniteCoordinatorBuilder = graniteCoordinatorBuilder
			        self.pebbleParser = pebbleParser
			        self.amberRouterBuilder = amberRouterBuilder
			        self.probe = Probe("AmberRouter", [.builder("quartzJuniperApiBuilder", { quartzJuniperApiBuilder.instantiate() }), .closure("hazelCounts", hazelCounts.map { call in { call() } }), .builder("prairieBadgeBuilder", prairieBadgeBuilder.map { builder in { builder.instantiate() } }), .builder("graniteCoordinatorBuilder", { graniteCoordinatorBuilder.instantiate() }), .value("pebbleParser", pebbleParser), .builder("amberRouterBuilder", { amberRouterBuilder.instantiate() })])
			    }
			    #else
			    package init(graniteCoordinatorBuilder: SendableInstantiator<GraniteCoordinator>, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>?, quartzJuniperApiBuilder: ErasedInstantiator<(), any QuartzJuniperApi>, hazelCounts: (@Sendable () -> String)?, amberRouterBuilder: SendableInstantiator<AmberRouter>) {
			        self.quartzJuniperApiBuilder = quartzJuniperApiBuilder
			        self.hazelCounts = hazelCounts
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.graniteCoordinatorBuilder = graniteCoordinatorBuilder
			        self.amberRouterBuilder = amberRouterBuilder
			        self.probe = Probe("AmberRouter", [.builder("quartzJuniperApiBuilder", { quartzJuniperApiBuilder.instantiate() }), .closure("hazelCounts", hazelCounts.map { call in { call() } }), .builder("prairieBadgeBuilder", prairieBadgeBuilder.map { builder in { builder.instantiate() } }), .builder("graniteCoordinatorBuilder", { graniteCoordinatorBuilder.instantiate() }), .builder("amberRouterBuilder", { amberRouterBuilder.instantiate() })])
			    }
			    #endif
			    package let probe: Probe
			}

			package struct ThistleLedger: Probed, Sendable {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Junipering).self])
			extension ThistleLedger: Instantiable, Junipering {
			    package static func instantiate(for make: [String: Int]) -> ThistleLedger {
			        ThistleLedger(Probe("ThistleLedger", [.value("make", make)]))
			    }
			}
			"""#, "SaffronScreen.swift": #"""
			import Drawing
			import Tallying
			import Billing
			import SafeDI
			import Storing
			import Onboarding
			import ClosingProbe

			@Instantiable
			package struct SaffronScreen: Instantiable, Probed {
			    @Received(onlyIfAvailable: true) let thistleCourierBuilder: SendableErasedInstantiator<(), any UmberApi>?
			    @Instantiated let jadeCoordinator: LazilyInstantiated<any HazelVending>
			    package init(jadeCoordinator: LazilyInstantiated<any HazelVending>, thistleCourierBuilder: SendableErasedInstantiator<(), any UmberApi>?, hint: String? = nil) {
			        self.thistleCourierBuilder = thistleCourierBuilder
			        self.jadeCoordinator = jadeCoordinator
			        self.hint = hint
			        self.probe = Probe("SaffronScreen", [.builder("thistleCourierBuilder", thistleCourierBuilder.map { builder in { builder.instantiate() } }), .lazy("jadeCoordinator", { jadeCoordinator.instance }), .value("hint", hint)])
			    }
			    private let hint: String?
			    package let probe: Probe
			}

			@Instantiable(fulfillingAdditionalTypes: [(any CobaltVending).self])
			package final class LinenLedger: CobaltVending, Instantiable, Probed {
			    package init(cobaltVendingBuilder: SendableErasedInstantiator<(), any CobaltVending>, glacierSession: GlacierSession, onFinish: @escaping @Sendable () -> Void = {}) {
			        self.cobaltVendingBuilder = cobaltVendingBuilder
			        self.glacierSession = glacierSession
			        self.onFinish = onFinish
			        self.probe = Probe("LinenLedger", [.builder("cobaltVendingBuilder", { cobaltVendingBuilder.instantiate() }), .value("glacierSession", glacierSession), .closure("onFinish", { onFinish(); return "called" })])
			    }
			    @Received let cobaltVendingBuilder: SendableErasedInstantiator<(), any CobaltVending>
			    @Instantiated let glacierSession: GlacierSession
			    private let onFinish: @Sendable () -> Void
			    package let probe: Probe
			    private var visits = 0
			}

			@Instantiable
			package final class GraniteCoordinator: Instantiable, Probed {
			    @Instantiated let driftCoordinator: DriftCoordinator
			    @Instantiated private let glacierTracker: GlacierTracker
			    @Received let amberRouterBuilder: SendableInstantiator<AmberRouter>
			    @Received(fulfilledByDependencyNamed: "driftCoordinator", ofType: DriftCoordinator.self) let harborIndigoProviding: any HarborIndigoProviding
			    #if DEBUG
			    @Instantiated let nectarGlacierTracker: GlacierTracker
			    package init(amberRouterBuilder: SendableInstantiator<AmberRouter>, glacierTracker: GlacierTracker, harborIndigoProviding: any HarborIndigoProviding, nectarGlacierTracker: GlacierTracker, driftCoordinator: DriftCoordinator, style: GraniteCoordinator.Style = GraniteCoordinator.Style.plain) {
			        self.driftCoordinator = driftCoordinator
			        self.glacierTracker = glacierTracker
			        self.amberRouterBuilder = amberRouterBuilder
			        self.nectarGlacierTracker = nectarGlacierTracker
			        self.harborIndigoProviding = harborIndigoProviding
			        self.style = style
			        self.probe = Probe("GraniteCoordinator", [.value("driftCoordinator", driftCoordinator), .value("glacierTracker", glacierTracker), .builder("amberRouterBuilder", { amberRouterBuilder.instantiate() }), .value("nectarGlacierTracker", nectarGlacierTracker), .value("harborIndigoProviding", harborIndigoProviding), .value("style", style)])
			    }
			    #else
			    package init(amberRouterBuilder: SendableInstantiator<AmberRouter>, driftCoordinator: DriftCoordinator, glacierTracker: GlacierTracker, harborIndigoProviding: any HarborIndigoProviding, style: GraniteCoordinator.Style = GraniteCoordinator.Style.plain) {
			        self.driftCoordinator = driftCoordinator
			        self.glacierTracker = glacierTracker
			        self.amberRouterBuilder = amberRouterBuilder
			        self.harborIndigoProviding = harborIndigoProviding
			        self.style = style
			        self.probe = Probe("GraniteCoordinator", [.value("driftCoordinator", driftCoordinator), .value("glacierTracker", glacierTracker), .builder("amberRouterBuilder", { amberRouterBuilder.instantiate() }), .value("harborIndigoProviding", harborIndigoProviding), .value("style", style)])
			    }
			    #endif
			    private let style: GraniteCoordinator.Style
			    package let probe: Probe
			    package enum Style: Sendable {
			        case plain, loud
			    }
			    private var visits = 0
			}
			"""#, "Types.swift": #"""
			import Drawing
			import Tallying
			import Billing
			import ClosingProbe
			import Onboarding
			import Storing
			import SafeDI

			package protocol Timbering: Sendable, AnyObject {}

			@Instantiable(fulfillingAdditionalTypes: [HarborIndigoProviding.self])
			package final class DriftCoordinator: Instantiable, HarborIndigoProviding, Probed {
			    package init(nectarQuartzPanel: QuartzPanel?, retries: Int = 3) {
			        self.nectarQuartzPanel = nectarQuartzPanel
			        self.retries = retries
			        self.probe = Probe("DriftCoordinator", [.value("nectarQuartzPanel", nectarQuartzPanel), .value("retries", retries)])
			    }
			    @Received(onlyIfAvailable: true) private let nectarQuartzPanel: QuartzPanel?
			    private let retries: Int
			    package let probe: Probe
			    private var visits = 0
			}

			@Instantiable
			package struct OpalPanel: ZephyrProviding, Instantiable, Probed {
			    package init(timberRepeat: SendableLazilyInstantiated<PebbleLoader>?) {
			        self.timberRepeat = timberRepeat
			        self.probe = Probe("OpalPanel", [.lazy("timberRepeat", timberRepeat.map { lazy in { lazy.instance } })])
			    }
			    @Received(onlyIfAvailable: true) let timberRepeat: SendableLazilyInstantiated<PebbleLoader>?
			    package let probe: Probe
			}
			"""#, "UplandQuartzLoader.swift": #"""
			import Drawing
			import Billing
			import SafeDI
			import ClosingProbe
			import Storing
			import Onboarding
			import Tallying

			@Instantiable
			package final class UplandQuartzLoader: Instantiable, Probed {
			    @Received let graniteLoaderBuilder: SendableInstantiator<GraniteLoader>
			    @Received let zincParserBuilder: SendableErasedInstantiator<(), ZincParser>
			    @Received let opalIdentifier: String?
			    @Instantiated let meadowGateway: MeadowGateway
			    @Instantiated let kestrelGateway: LazilyInstantiated<KestrelGateway>
			    @Instantiated let acornLedger: AcornLedger
			    #if DEBUG
			    @Instantiated let kestrelEditor: KestrelEditor
			    package init(kestrelGateway: LazilyInstantiated<KestrelGateway>, zincParserBuilder: SendableErasedInstantiator<(), ZincParser>, kestrelEditor: KestrelEditor, meadowGateway: MeadowGateway, acornLedger: AcornLedger, graniteLoaderBuilder: SendableInstantiator<GraniteLoader>, opalIdentifier: String?) {
			        self.graniteLoaderBuilder = graniteLoaderBuilder
			        self.kestrelEditor = kestrelEditor
			        self.zincParserBuilder = zincParserBuilder
			        self.opalIdentifier = opalIdentifier
			        self.meadowGateway = meadowGateway
			        self.kestrelGateway = kestrelGateway
			        self.acornLedger = acornLedger
			        self.probe = Probe("UplandQuartzLoader", [.builder("graniteLoaderBuilder", { graniteLoaderBuilder.instantiate() }), .value("kestrelEditor", kestrelEditor), .builder("zincParserBuilder", { zincParserBuilder.instantiate() }), .value("opalIdentifier", opalIdentifier), .value("meadowGateway", meadowGateway), .lazy("kestrelGateway", { kestrelGateway.instance }), .value("acornLedger", acornLedger)])
			    }
			    #else
			    package init(kestrelGateway: LazilyInstantiated<KestrelGateway>, zincParserBuilder: SendableErasedInstantiator<(), ZincParser>, meadowGateway: MeadowGateway, graniteLoaderBuilder: SendableInstantiator<GraniteLoader>, opalIdentifier: String?, acornLedger: AcornLedger) {
			        self.graniteLoaderBuilder = graniteLoaderBuilder
			        self.zincParserBuilder = zincParserBuilder
			        self.opalIdentifier = opalIdentifier
			        self.meadowGateway = meadowGateway
			        self.kestrelGateway = kestrelGateway
			        self.acornLedger = acornLedger
			        self.probe = Probe("UplandQuartzLoader", [.builder("graniteLoaderBuilder", { graniteLoaderBuilder.instantiate() }), .builder("zincParserBuilder", { zincParserBuilder.instantiate() }), .value("opalIdentifier", opalIdentifier), .value("meadowGateway", meadowGateway), .lazy("kestrelGateway", { kestrelGateway.instance }), .value("acornLedger", acornLedger)])
			    }
			    #endif
			    package let probe: Probe
			    private var visits = 0
			}

			package protocol GlacierIndigoing: AnyObject {}
			"""#, "Views/GlacierPresenter.swift": #"""
			import Storing
			import Tallying
			import SafeDI
			import Onboarding
			import ClosingProbe
			import Drawing
			import Billing

			@Instantiable
			package final class GlacierPresenter: Instantiable, Probed {
			    package init(opalDetecting: (any OpalDetecting)?, quartzNames: Bool, counts: Int, glacierPresenterBuilder: Instantiator<GlacierPresenter>, names: Bool, onFinish: @escaping @Sendable () -> Void = {}) {
			        self.opalDetecting = opalDetecting
			        self.glacierPresenterBuilder = glacierPresenterBuilder
			        self.quartzNames = quartzNames
			        self.counts = counts
			        self.names = names
			        self.onFinish = onFinish
			        self.probe = Probe("GlacierPresenter", [.value("opalDetecting", opalDetecting), .builder("glacierPresenterBuilder", { glacierPresenterBuilder.instantiate() }), .value("quartzNames", quartzNames), .value("counts", counts), .value("names", names), .closure("onFinish", { onFinish(); return "called" })])
			    }
			    @Instantiated(onlyIfAvailable: true) let opalDetecting: (any OpalDetecting)?
			    @Received let glacierPresenterBuilder: Instantiator<GlacierPresenter>
			    @Received let quartzNames: Bool
			    @Received let counts: Int
			    @Received private let names: Bool
			    private let onFinish: @Sendable () -> Void
			    package let probe: Probe
			    private var visits = 0
			}
			"""#]),
		FrozenAppModule(name: "Profile", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Storing", "Drawing", "Greeting"], files: ["GlacierClient.swift": #"""
			import ClosingProbe
			import SafeDI
			import Billing
			import Greeting
			import Drawing
			import Tallying
			import Onboarding
			import Storing

			@MainActor
			@Instantiable(fulfillingAdditionalTypes: [(any KestrelApi).self])
			package struct GlacierClient: KestrelApi, Instantiable, Probed, Sendable {
			    @Instantiated(fulfilledByType: "GlacierSpace.AcornFeed") let vesperAcornFeedBuilder: SendableErasedInstantiator<Bool, any FlintProviding>
			    @Instantiated private let jadeEngine: SendableLazilyInstantiated<JadeEngine>
			    package nonisolated init(jadeEngine: SendableLazilyInstantiated<JadeEngine>, vesperAcornFeedBuilder: SendableErasedInstantiator<Bool, any FlintProviding>, ratio: Double = 0.5) {
			        self.vesperAcornFeedBuilder = vesperAcornFeedBuilder
			        self.jadeEngine = jadeEngine
			        self.ratio = ratio
			        self.probe = Probe("GlacierClient", [.builder("vesperAcornFeedBuilder", { vesperAcornFeedBuilder.instantiate(Recorder.flag("uplandMake")) }), .lazy("jadeEngine", { jadeEngine.instance }), .value("ratio", ratio)])
			    }
			    private let ratio: Double
			    package nonisolated let probe: Probe
			}

			nonisolated package struct IndigoLoader: Probed {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable(fulfillingAdditionalTypes: [RavenProviding.self])
			nonisolated extension IndigoLoader: Instantiable, RavenProviding {
			    package static func instantiate(meadowVaultBuilder: SendableInstantiator<MeadowVault>, indigoLoaderBuilder: SendableInstantiator<IndigoLoader>) -> IndigoLoader {
			        IndigoLoader(Probe("IndigoLoader", [.builder("meadowVaultBuilder", { meadowVaultBuilder.instantiate() }), .builder("indigoLoaderBuilder", { indigoLoaderBuilder.instantiate() })]))
			    }
			}
			"""#, "IndigoEditor.swift": #"""
			import Greeting
			import Tallying
			import Billing
			import Onboarding
			import SafeDI
			import Storing
			import Drawing
			import ClosingProbe

			@Instantiable(fulfillingAdditionalTypes: [SaffronProviding.self])
			nonisolated package final class IndigoEditor: SaffronProviding, Instantiable, Probed {
			    @Received(onlyIfAvailable: true) let opalDuneLoaderBuilder: SendableErasedInstantiator<[String: Int], any LanternIrisProviding>?
			    @Instantiated let orchidEngine: OrchidEngine
			    @Instantiated let amberManager: AmberManager
			    @Received let make: [String: Int]
			    @Received(onlyIfAvailable: true) let emberVending: (any EmberVending)?
			    package init(make: [String: Int], amberManager: AmberManager, opalDuneLoaderBuilder: SendableErasedInstantiator<[String: Int], any LanternIrisProviding>?, orchidEngine: OrchidEngine, emberVending: (any EmberVending)?, hint: String? = nil) {
			        self.opalDuneLoaderBuilder = opalDuneLoaderBuilder
			        self.orchidEngine = orchidEngine
			        self.amberManager = amberManager
			        self.make = make
			        self.emberVending = emberVending
			        self.hint = hint
			        self.probe = Probe("IndigoEditor", [.builder("opalDuneLoaderBuilder", opalDuneLoaderBuilder.map { builder in { builder.instantiate([Recorder.text("make"): Recorder.number("make")]) } }), .value("orchidEngine", orchidEngine), .value("amberManager", amberManager), .value("make", make), .value("emberVending", emberVending), .value("hint", hint)])
			    }
			    private let hint: String?
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "Models/MeadowVault.swift": #"""
			import Tallying
			import Billing
			import Greeting
			import Drawing
			import SafeDI
			import Storing
			import Onboarding
			import ClosingProbe

			@Instantiable
			nonisolated package final class MeadowVault: Instantiable, Probed {
			    package init(`default`: LazilyInstantiated<IndigoWriter>, zincParserBuilder: SendableErasedInstantiator<(), ZincParser>?) {
			        self.zincParserBuilder = zincParserBuilder
			        self.default = `default`
			        self.probe = Probe("MeadowVault", [.builder("zincParserBuilder", zincParserBuilder.map { builder in { builder.instantiate() } }), .lazy("default", { `default`.instance })])
			    }
			    @Received(onlyIfAvailable: true) let zincParserBuilder: SendableErasedInstantiator<(), ZincParser>?
			    @Instantiated let `default`: LazilyInstantiated<IndigoWriter>
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "VelvetService.swift": #"""
			import Onboarding
			import Storing
			import ClosingProbe
			import Drawing
			import SafeDI
			import Billing
			import Greeting
			import Tallying

			nonisolated package struct VelvetService: Probed, Sendable {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable
			nonisolated extension VelvetService: Instantiable {
			    package static func instantiate(velvetServiceBuilder: SendableInstantiator<VelvetService>) -> VelvetService {
			        VelvetService(Probe("VelvetService", [.builder("velvetServiceBuilder", { velvetServiceBuilder.instantiate() })]))
			    }
			}
			"""#, "VesperDuneCache.swift": #"""
			import SafeDI
			import Tallying
			import Onboarding
			import ClosingProbe
			import Billing
			import Greeting
			import Storing
			import Drawing

			nonisolated package struct VesperDuneCache: Probed {
			    package init(_ probe: Probe) {
			        self.probe = probe
			    }

			    package let probe: Probe
			}

			@Instantiable
			nonisolated extension VesperDuneCache: Instantiable, QuartzJuniperApi {
			    package static func instantiate(graniteCoordinatorBuilder: SendableInstantiator<GraniteCoordinator>, retries: Int = 3) -> VesperDuneCache {
			        VesperDuneCache(Probe("VesperDuneCache", [.builder("graniteCoordinatorBuilder", { graniteCoordinatorBuilder.instantiate() }), .value("retries", retries)]))
			    }
			}

			@Instantiable
			nonisolated package final class EchoClient: RippleVending, Instantiable, Probed {
			    package init(thistleMonitorBuilder: Instantiator<ThistleMonitor>, anyBirching: AnyBirching, caption: String = "plain") {
			        self.thistleMonitorBuilder = thistleMonitorBuilder
			        self.anyBirching = anyBirching
			        self.caption = caption
			        self.probe = Probe("EchoClient", [.builder("thistleMonitorBuilder", { thistleMonitorBuilder.instantiate() }), .value("anyBirching", anyBirching), .value("caption", caption)])
			    }
			    @Instantiated private let thistleMonitorBuilder: Instantiator<ThistleMonitor>
			    @Instantiated(fulfilledByType: "ThistleQueue", erasedToConcreteExistential: true) private let anyBirching: AnyBirching
			    private let caption: String
			    package let probe: Probe
			    private var visits = 0
			}

			@Instantiable
			nonisolated package struct BirchQueue: Instantiable, Probed {
			    @Received let birchQueueBuilder: SendableInstantiator<BirchQueue>
			    @Instantiated let yarrowLoaderBuilder: Instantiator<YarrowLoader>
			    @Forwarded let linenCounts: [String]
			    @Received private let emberVending: any EmberVending
			    @Received private let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    @Received private let hazelCounts: @Sendable () -> String
			    @Received private let nectarQuartzPanel: QuartzPanel
			    package init(yarrowLoaderBuilder: Instantiator<YarrowLoader>, hazelCounts: @escaping @Sendable () -> String, linenCounts: [String], prairieBadgeBuilder: SendableInstantiator<PrairieBadge>, birchQueueBuilder: SendableInstantiator<BirchQueue>, nectarQuartzPanel: QuartzPanel, emberVending: any EmberVending) {
			        self.birchQueueBuilder = birchQueueBuilder
			        self.yarrowLoaderBuilder = yarrowLoaderBuilder
			        self.linenCounts = linenCounts
			        self.emberVending = emberVending
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.hazelCounts = hazelCounts
			        self.nectarQuartzPanel = nectarQuartzPanel
			        self.probe = Probe("BirchQueue", [.builder("birchQueueBuilder", { birchQueueBuilder.instantiate([Recorder.text("linenCounts")]) }), .builder("yarrowLoaderBuilder", { yarrowLoaderBuilder.instantiate() }), .value("linenCounts", linenCounts), .value("emberVending", emberVending), .builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .closure("hazelCounts", { hazelCounts() }), .value("nectarQuartzPanel", nectarQuartzPanel)])
			    }
			    package let probe: Probe
			}
			"""#, "Views/EmberVending.swift": #"""
			import Tallying
			import Greeting
			import Storing
			import Drawing
			import ClosingProbe
			import Billing
			import SafeDI
			import Onboarding

			nonisolated package protocol EmberVending: Sendable {}

			nonisolated package protocol BirchIrising: Sendable {}

			@Instantiable
			nonisolated package final class HarborSorter: GlacierIndigoing, Instantiable, Probed {
			    package init(basaltManagerBuilder: Instantiator<BasaltManager>, zephyrProviding: any ZephyrProviding, glacierIndex: GlacierIndex, opalPanel: OpalPanel, saffronKestrelSorterBuilder: SendableErasedInstantiator<(amberOrder: AmberOrder?, meadowUser: MeadowUser), any VelvetApi & Graniteing>) {
			        self.zephyrProviding = zephyrProviding
			        self.opalPanel = opalPanel
			        self.saffronKestrelSorterBuilder = saffronKestrelSorterBuilder
			        self.basaltManagerBuilder = basaltManagerBuilder
			        self.glacierIndex = glacierIndex
			        self.probe = Probe("HarborSorter", [.value("zephyrProviding", zephyrProviding), .value("opalPanel", opalPanel), .builder("saffronKestrelSorterBuilder", { saffronKestrelSorterBuilder.instantiate((amberOrder: Recorder.sample("amberOrder") { AmberOrder() }, meadowUser: Recorder.sample("meadowUser") { MeadowUser() })) }), .builder("basaltManagerBuilder", { guard let known0: QuartzPanel = Recorder.known("QuartzPanel") else { return "not called" }; return basaltManagerBuilder.instantiate((quartzPanel: known0, saffronIsOpen: Recorder.text("saffronIsOpen"))) }), .value("glacierIndex", glacierIndex)])
			    }
			    @Received(fulfilledByDependencyNamed: "opalPanel", ofType: OpalPanel.self) let zephyrProviding: any ZephyrProviding
			    @Instantiated private let opalPanel: OpalPanel
			    @Instantiated(fulfilledByType: "KestrelSorter") let saffronKestrelSorterBuilder: SendableErasedInstantiator<(amberOrder: AmberOrder?, meadowUser: MeadowUser), any VelvetApi & Graniteing>
			    @Instantiated let basaltManagerBuilder: Instantiator<BasaltManager>
			    @Received let glacierIndex: GlacierIndex
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "Views/TimberMonitor.swift": #"""
			import ClosingProbe
			import Drawing
			import Tallying
			import SafeDI
			import Storing
			import Greeting
			import Onboarding
			import Billing

			@Instantiable(fulfillingAdditionalTypes: [UmberGlacierVending.self])
			nonisolated package final class TimberMonitor: Instantiable, WharfVending, UmberGlacierVending, Probed {
			    package init(names: Bool?, wharfVendingBuilder: SendableErasedInstantiator<(), any WharfVending>, saffronScreen: LazilyInstantiated<SaffronScreen>, zincTracker: SendableLazilyInstantiated<any WillowVending>?, linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>, nimbusTimberIndex: NimbusTimberIndex) {
			        self.linenApiBuilder29 = linenApiBuilder29
			        self.wharfVendingBuilder = wharfVendingBuilder
			        self.nimbusTimberIndex = nimbusTimberIndex
			        self.saffronScreen = saffronScreen
			        self.zincTracker = zincTracker
			        self.names = names
			        self.probe = Probe("TimberMonitor", [.builder("linenApiBuilder29", { linenApiBuilder29.instantiate() }), .builder("wharfVendingBuilder", { wharfVendingBuilder.instantiate() }), .value("nimbusTimberIndex", nimbusTimberIndex), .lazy("saffronScreen", { saffronScreen.instance }), .lazy("zincTracker", zincTracker.map { lazy in { lazy.instance } }), .value("names", names)])
			    }
			    @Received let linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>
			    @Received private let wharfVendingBuilder: SendableErasedInstantiator<(), any WharfVending>
			    @Instantiated let nimbusTimberIndex: NimbusTimberIndex
			    @Instantiated let saffronScreen: LazilyInstantiated<SaffronScreen>
			    @Received(onlyIfAvailable: true) private let zincTracker: SendableLazilyInstantiated<any WillowVending>?
			    @Received(onlyIfAvailable: true) let names: Bool?
			    package let probe: Probe
			    private var visits = 0
			}

			@Instantiable
			nonisolated package struct JadeEngine: Instantiable, Probed, Sendable {
			    @Received(onlyIfAvailable: true) let indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>?
			    @Received(onlyIfAvailable: true) private let prairieBadge: SendableLazilyInstantiated<PrairieBadge>?
			    @Received(onlyIfAvailable: true) let emberEngineBuilder: SendableErasedInstantiator<(), any TimberVending>?
			    package init(indigoSorterBuilder: SendableInstantiator<ZincSpace.IndigoSorter>?, prairieBadge: SendableLazilyInstantiated<PrairieBadge>?, emberEngineBuilder: SendableErasedInstantiator<(), any TimberVending>?) {
			        self.indigoSorterBuilder = indigoSorterBuilder
			        self.prairieBadge = prairieBadge
			        self.emberEngineBuilder = emberEngineBuilder
			        self.probe = Probe("JadeEngine", [.builder("indigoSorterBuilder", indigoSorterBuilder.map { builder in { builder.instantiate((nectarMeadowUser: Recorder.sample("nectarMeadowUser") { MeadowUser() }, quillMeadowUser: Recorder.sample("quillMeadowUser") { MeadowUser() })) } }), .lazy("prairieBadge", prairieBadge.map { lazy in { lazy.instance } }), .builder("emberEngineBuilder", emberEngineBuilder.map { builder in { builder.instantiate() } })])
			    }
			    package let probe: Probe
			}

			nonisolated package struct AnyBirchIrising: Probed, Sendable {
			    package init(_ value: any BirchIrising) {
			        self.value = value
			    }

			    package let value: any BirchIrising

			    package var probe: Probe {
			        (value as! any Probed).probe
			    }
			}
			"""#]),
		FrozenAppModule(name: "Library", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Storing", "Onboarding", "Drawing"], files: ["EmberEngine.swift": #"""
			import SafeDI
			import Drawing
			import Storing
			import Tallying
			import Onboarding
			import Billing
			import ClosingProbe

			@Instantiable(fulfillingAdditionalTypes: [(any TimberVending).self])
			package final class EmberEngine: TimberVending, Instantiable, Probed, Sendable {
			    package init(flintLedgerBuilder: SendableErasedInstantiator<(), FlintLedger>, emberEngineBuilder: SendableErasedInstantiator<(), any TimberVending>, jadeIndexBuilder: SendableInstantiator<JadeIndex>, indigoIdentifier: String?, acornFeedBuilder: SendableErasedInstantiator<Bool, GlacierSpace.AcornFeed>, caption: String = "plain") {
			        self.jadeIndexBuilder = jadeIndexBuilder
			        self.emberEngineBuilder = emberEngineBuilder
			        self.indigoIdentifier = indigoIdentifier
			        self.flintLedgerBuilder = flintLedgerBuilder
			        self.acornFeedBuilder = acornFeedBuilder
			        self.caption = caption
			        self.probe = Probe("EmberEngine", [.builder("jadeIndexBuilder", { jadeIndexBuilder.instantiate() }), .builder("emberEngineBuilder", { emberEngineBuilder.instantiate() }), .value("indigoIdentifier", indigoIdentifier), .builder("flintLedgerBuilder", { flintLedgerBuilder.instantiate() }), .builder("acornFeedBuilder", { acornFeedBuilder.instantiate(Recorder.flag("uplandMake")) }), .value("caption", caption)])
			    }
			    @Instantiated private let jadeIndexBuilder: SendableInstantiator<JadeIndex>
			    @Received private let emberEngineBuilder: SendableErasedInstantiator<(), any TimberVending>
			    @Received let indigoIdentifier: String?
			    @Instantiated(fulfilledByType: "FlintLedger") private let flintLedgerBuilder: SendableErasedInstantiator<(), FlintLedger>
			    @Instantiated(fulfilledByType: "GlacierSpace.AcornFeed") private let acornFeedBuilder: SendableErasedInstantiator<Bool, GlacierSpace.AcornFeed>
			    private let caption: String
			    package let probe: Probe
			}

			@Instantiable
			package final class VelvetQueue: Instantiable, Probed {
			    package init(vesperCacheBuilder: Instantiator<VesperCache>, basaltSorterBuilder: SendableErasedInstantiator<(), BasaltSorter>, nectarReaderBuilder: Instantiator<NectarReader>) {
			        self.basaltSorterBuilder = basaltSorterBuilder
			        self.vesperCacheBuilder = vesperCacheBuilder
			        self.nectarReaderBuilder = nectarReaderBuilder
			        self.probe = Probe("VelvetQueue", [.builder("basaltSorterBuilder", { basaltSorterBuilder.instantiate() }), .builder("vesperCacheBuilder", { vesperCacheBuilder.instantiate((alderIsOpen: Recorder.text("alderIsOpen"), quillUser: Recorder.sample("quillUser") { QuillUser() })) }), .builder("nectarReaderBuilder", { guard let known0: PrairieBadge = Recorder.known("PrairieBadge") else { return "not called" }; guard let known1: PrairieBadge = Recorder.known("PrairieBadge") else { return "not called" }; return nectarReaderBuilder.instantiate((prairieBadge: known0, wharfPrairieBadge: known1)) })])
			    }
			    @Instantiated(fulfilledByType: "BasaltSorter") private let basaltSorterBuilder: SendableErasedInstantiator<(), BasaltSorter>
			    @Instantiated let vesperCacheBuilder: Instantiator<VesperCache>
			    @Instantiated private let nectarReaderBuilder: Instantiator<NectarReader>
			    package let probe: Probe
			    private var visits = 0
			}

			@Instantiable(fulfillingAdditionalTypes: [(any QuillApi).self])
			package final class DriftScreen: QuillApi, Instantiable, Probed, Sendable {
			    package init(cobaltVendingBuilder: SendableErasedInstantiator<(), any CobaltVending>, `in`: SendableInstantiator<IndigoWriter>) {
			        self.in = `in`
			        self.cobaltVendingBuilder = cobaltVendingBuilder
			        self.probe = Probe("DriftScreen", [.builder("in", { `in`.instantiate() }), .builder("cobaltVendingBuilder", { cobaltVendingBuilder.instantiate() })])
			    }
			    @Instantiated let `in`: SendableInstantiator<IndigoWriter>
			    @Instantiated(fulfilledByType: "LinenLedger") let cobaltVendingBuilder: SendableErasedInstantiator<(), any CobaltVending>
			    package let probe: Probe
			}
			"""#, "FernMixer.swift": #"""
			import Storing
			import Onboarding
			import Drawing
			import Billing
			import Tallying
			import ClosingProbe
			import SafeDI

			@Instantiable
			package struct FernMixer: Instantiable, Probed {
			    @Instantiated let hazelVault: HazelVault
			    @Instantiated let juniperSession: LazilyInstantiated<JuniperSession>
			    @Received(onlyIfAvailable: true) private let kestrelQueue: KestrelQueue?
			    @Received(fulfilledByDependencyNamed: "kestrelQueue", ofType: KestrelQueue.self) let basalting: any Basalting
			    @Forwarded let mapleMeadowUser: MeadowUser
			    @Instantiated let jadeEditor: LazilyInstantiated<JadeEditor>
			    package init(mapleMeadowUser: MeadowUser, jadeEditor: LazilyInstantiated<JadeEditor>, hazelVault: HazelVault, juniperSession: LazilyInstantiated<JuniperSession>, basalting: any Basalting, kestrelQueue: KestrelQueue?) {
			        self.hazelVault = hazelVault
			        self.juniperSession = juniperSession
			        self.kestrelQueue = kestrelQueue
			        self.basalting = basalting
			        self.mapleMeadowUser = mapleMeadowUser
			        self.jadeEditor = jadeEditor
			        self.probe = Probe("FernMixer", [.value("hazelVault", hazelVault), .lazy("juniperSession", { juniperSession.instance }), .value("kestrelQueue", kestrelQueue), .value("basalting", basalting), .value("mapleMeadowUser", mapleMeadowUser), .lazy("jadeEditor", { jadeEditor.instance })])
			    }
			    package let probe: Probe
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Basalting).self])
			package struct KestrelQueue: Basalting, Instantiable, Probed, Sendable {
			    @Received(onlyIfAvailable: true) let make: [String: Int]?
			    @Received(onlyIfAvailable: true) let prairieBadge: SendableLazilyInstantiated<PrairieBadge>?
			    @Received(onlyIfAvailable: true) private let zincTracker: SendableLazilyInstantiated<any WillowVending>?
			    @Instantiated let glacierClient: any KestrelApi
			    package init(prairieBadge: SendableLazilyInstantiated<PrairieBadge>?, make: [String: Int]?, zincTracker: SendableLazilyInstantiated<any WillowVending>?, glacierClient: any KestrelApi) {
			        self.make = make
			        self.prairieBadge = prairieBadge
			        self.zincTracker = zincTracker
			        self.glacierClient = glacierClient
			        self.probe = Probe("KestrelQueue", [.value("make", make), .lazy("prairieBadge", prairieBadge.map { lazy in { lazy.instance } }), .lazy("zincTracker", zincTracker.map { lazy in { lazy.instance } }), .value("glacierClient", glacierClient)])
			    }
			    package let probe: Probe
			}

			@Instantiable
			package final class JuniperSession: Instantiable, Probed {
			    package init(kestrelSorterBuilder: Instantiator<KestrelSorter>, kestrelQueue: KestrelQueue, indigoKestrelSorterBuilder: SendableInstantiator<KestrelSorter>, willowMixerBuilder: Instantiator<WillowMixer>) {
			        self.willowMixerBuilder = willowMixerBuilder
			        self.kestrelQueue = kestrelQueue
			        self.indigoKestrelSorterBuilder = indigoKestrelSorterBuilder
			        self.kestrelSorterBuilder = kestrelSorterBuilder
			        self.probe = Probe("JuniperSession", [.builder("willowMixerBuilder", { willowMixerBuilder.instantiate() }), .value("kestrelQueue", kestrelQueue), .builder("indigoKestrelSorterBuilder", { indigoKestrelSorterBuilder.instantiate((amberOrder: Recorder.sample("amberOrder") { AmberOrder() }, meadowUser: Recorder.sample("meadowUser") { MeadowUser() })) }), .builder("kestrelSorterBuilder", { kestrelSorterBuilder.instantiate((amberOrder: Recorder.sample("amberOrder") { AmberOrder() }, meadowUser: Recorder.sample("meadowUser") { MeadowUser() })) })])
			    }
			    @Instantiated let willowMixerBuilder: Instantiator<WillowMixer>
			    @Received let kestrelQueue: KestrelQueue
			    @Received let indigoKestrelSorterBuilder: SendableInstantiator<KestrelSorter>
			    @Instantiated private let kestrelSorterBuilder: Instantiator<KestrelSorter>
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "Models/KestrelSorter.swift": #"""
			import Tallying
			import Billing
			import Drawing
			import ClosingProbe
			import SafeDI
			import Storing
			import Onboarding

			@Instantiable(fulfillingAdditionalTypes: [(VelvetApi & Graniteing).self, VelvetApi.self, Graniteing.self])
			package actor KestrelSorter: VelvetApi, Graniteing, Instantiable, Probed {
			    @Forwarded let amberOrder: AmberOrder?
			    @Instantiated private let quillSessionBuilder: SendableInstantiator<QuillSpace.QuillSession>
			    @Forwarded private let meadowUser: MeadowUser
			    package init(quillSessionBuilder: SendableInstantiator<QuillSpace.QuillSession>, amberOrder: AmberOrder?, meadowUser: MeadowUser) {
			        self.amberOrder = amberOrder
			        self.quillSessionBuilder = quillSessionBuilder
			        self.meadowUser = meadowUser
			        self.probe = Probe("KestrelSorter", [.value("amberOrder", amberOrder), .builder("quillSessionBuilder", { quillSessionBuilder.instantiate() }), .value("meadowUser", meadowUser)])
			    }
			    package nonisolated let probe: Probe
			}
			"""#, "NectarService.swift": #"""
			import Billing
			import Storing
			import Tallying
			import ClosingProbe
			import Drawing
			import SafeDI
			import Onboarding

			@Instantiable
			package final class NectarService: Instantiable, Probed, Sendable {
			    @Received(onlyIfAvailable: true) private let names: Bool?
			    @Instantiated let thistleMonitorBuilder: SendableInstantiator<ThistleMonitor>
			    package init(thistleMonitorBuilder: SendableInstantiator<ThistleMonitor>, names: Bool?) {
			        self.names = names
			        self.thistleMonitorBuilder = thistleMonitorBuilder
			        self.probe = Probe("NectarService", [.value("names", names), .builder("thistleMonitorBuilder", { thistleMonitorBuilder.instantiate() })])
			    }
			    package let probe: Probe
			}
			"""#, "Views/HarborLedger.swift": #"""
			import ClosingProbe
			import Billing
			import Onboarding
			import Drawing
			import SafeDI
			import Storing
			import Tallying

			@Instantiable
			package final class HarborLedger: Instantiable, Probed {
			    @Forwarded let umberCounts: Bool
			    @Instantiated private let harborClientBuilder: Instantiator<HarborClient>
			    @Forwarded let kestrelIn: @Sendable () -> String
			    @Forwarded let glacierToken: GlacierToken
			    @Received(onlyIfAvailable: true) let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>?
			    @Received(onlyIfAvailable: true) private let juniperApiBuilder: SendableErasedInstantiator<(), any JuniperApi>?
			    package init(prairieBadgeBuilder: SendableInstantiator<PrairieBadge>?, juniperApiBuilder: SendableErasedInstantiator<(), any JuniperApi>?, harborClientBuilder: Instantiator<HarborClient>, kestrelIn: @escaping @Sendable () -> String, glacierToken: GlacierToken, umberCounts: Bool, retries: Int = 3) {
			        self.umberCounts = umberCounts
			        self.harborClientBuilder = harborClientBuilder
			        self.kestrelIn = kestrelIn
			        self.glacierToken = glacierToken
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.juniperApiBuilder = juniperApiBuilder
			        self.retries = retries
			        self.probe = Probe("HarborLedger", [.value("umberCounts", umberCounts), .builder("harborClientBuilder", { guard let known2: KestrelGateway = Recorder.known("KestrelGateway") else { return "not called" }; return harborClientBuilder.instantiate((graniteAmberOrder: Recorder.sample("graniteAmberOrder") { AmberOrder() }, identifier: [Recorder.text("identifier")], kestrelGateway: known2)) }), .closure("kestrelIn", { kestrelIn() }), .value("glacierToken", glacierToken), .builder("prairieBadgeBuilder", prairieBadgeBuilder.map { builder in { builder.instantiate() } }), .builder("juniperApiBuilder", juniperApiBuilder.map { builder in { builder.instantiate() } }), .value("retries", retries)])
			    }
			    private let retries: Int
			    package let probe: Probe
			    private var visits = 0
			}

			@Instantiable
			package struct QuartzCourier: Instantiable, Probed {
			    @Received let echoProvidingBuilder: SendableErasedInstantiator<MeadowUser, any EchoProviding>
			    @Received let juniperApiBuilder: SendableErasedInstantiator<(), any JuniperApi>
			    @Instantiated let saffronService: SaffronService
			    @Received let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    @Instantiated(fulfilledByType: "KestrelGateway") private let kestrelGatewayBuilder: ErasedInstantiator<(), KestrelGateway>
			    @Received let nectarQuartzPanel: QuartzPanel
			    @Received(onlyIfAvailable: true) let hazelCounts: (@Sendable () -> String)?
			    package init(saffronService: SaffronService, juniperApiBuilder: SendableErasedInstantiator<(), any JuniperApi>, kestrelGatewayBuilder: ErasedInstantiator<(), KestrelGateway>, echoProvidingBuilder: SendableErasedInstantiator<MeadowUser, any EchoProviding>, nectarQuartzPanel: QuartzPanel, hazelCounts: (@Sendable () -> String)?, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>) {
			        self.echoProvidingBuilder = echoProvidingBuilder
			        self.juniperApiBuilder = juniperApiBuilder
			        self.saffronService = saffronService
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.kestrelGatewayBuilder = kestrelGatewayBuilder
			        self.nectarQuartzPanel = nectarQuartzPanel
			        self.hazelCounts = hazelCounts
			        self.probe = Probe("QuartzCourier", [.builder("echoProvidingBuilder", { echoProvidingBuilder.instantiate(Recorder.sample("meadowUser") { MeadowUser() }) }), .builder("juniperApiBuilder", { juniperApiBuilder.instantiate() }), .value("saffronService", saffronService), .builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .builder("kestrelGatewayBuilder", { kestrelGatewayBuilder.instantiate() }), .value("nectarQuartzPanel", nectarQuartzPanel), .closure("hazelCounts", hazelCounts.map { call in { call() } })])
			    }
			    package let probe: Probe
			}

			package protocol JuniperApi {}

			package struct GlacierToken: Probed, Sendable {
			    package init() {}
			    package let probe = Probe("GlacierToken")
			}
			"""#, "Views/Zephyring.swift": #"""
			import Drawing
			import ClosingProbe
			import Onboarding
			import Storing
			import SafeDI
			import Billing
			import Tallying

			package protocol Zephyring: AnyObject {}

			package enum GlacierSpace {
			    @Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any FlintProviding).self])
			    package final class AcornFeed: FlintProviding, Instantiable, Probed {
			        package init(meadowVendingBuilder: SendableErasedInstantiator<(), any MeadowVending>, basaltingBuilder: ErasedInstantiator<(), any Basalting>, uplandMake: Bool) {
			            self.meadowVendingBuilder = meadowVendingBuilder
			            self.basaltingBuilder = basaltingBuilder
			            self.uplandMake = uplandMake
			            self.probe = Probe("AcornFeed", [.builder("meadowVendingBuilder", { meadowVendingBuilder.instantiate() }), .builder("basaltingBuilder", { basaltingBuilder.instantiate() }), .value("uplandMake", uplandMake)])
			        }
			        @Instantiated(fulfilledByType: "MeadowGateway") let meadowVendingBuilder: SendableErasedInstantiator<(), any MeadowVending>
			        @Instantiated(fulfilledByType: "KestrelQueue") let basaltingBuilder: ErasedInstantiator<(), any Basalting>
			        @Forwarded let uplandMake: Bool
			        package let probe: Probe
			        private var visits = 0
			    }
			}

			package protocol ZincApi: Sendable {}
			"""#]),
		FrozenAppModule(name: "Netting", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Storing", "Tallying", "Greeting", "Library"], files: ["DriftMonitor.swift": #"""
			import Tallying
			import Drawing
			import Greeting
			import ClosingProbe
			import SafeDI
			import Onboarding
			import Storing
			import Billing
			import Library

			@Instantiable(fulfillingAdditionalTypes: [Zephyring.self])
			package final class DriftMonitor: Zephyring, Instantiable, Probed {
			    package init(kelpManagerBuilder: SendableInstantiator<KelpManager>, nimbusUplandPlanner: LazilyInstantiated<NimbusUplandPlanner>, quartzNames: Bool, driftMonitorBuilder: SendableErasedInstantiator<DriftMonitor.ForwardedProperties, DriftMonitor>, cedarCounts: Int, repeat19: @escaping () -> Int) {
			        self.driftMonitorBuilder = driftMonitorBuilder
			        self.repeat19 = repeat19
			        self.cedarCounts = cedarCounts
			        self.quartzNames = quartzNames
			        self.kelpManagerBuilder = kelpManagerBuilder
			        self.nimbusUplandPlanner = nimbusUplandPlanner
			        self.probe = Probe("DriftMonitor", [.builder("driftMonitorBuilder", { driftMonitorBuilder.instantiate((cedarCounts: Recorder.number("cedarCounts"), repeat19: { [number = Recorder.number("repeat19")] in number })) }), .closure("repeat19", { repeat19() }), .value("cedarCounts", cedarCounts), .value("quartzNames", quartzNames), .builder("kelpManagerBuilder", { kelpManagerBuilder.instantiate() }), .lazy("nimbusUplandPlanner", { nimbusUplandPlanner.instance })])
			    }
			    @Received private let driftMonitorBuilder: SendableErasedInstantiator<DriftMonitor.ForwardedProperties, DriftMonitor>
			    @Forwarded let repeat19: () -> Int
			    @Forwarded let cedarCounts: Int
			    @Received let quartzNames: Bool
			    @Received private let kelpManagerBuilder: SendableInstantiator<KelpManager>
			    @Instantiated let nimbusUplandPlanner: LazilyInstantiated<NimbusUplandPlanner>
			    package let probe: Probe
			    private var visits = 0
			}
			"""#, "KelpManager.swift": #"""
			import Library
			import Billing
			import Drawing
			import Tallying
			import Onboarding
			import Storing
			import SafeDI
			import Greeting
			import ClosingProbe

			@Instantiable
			package struct KelpManager: Instantiable, Probed {
			    package init(umberParser: LazilyInstantiated<PebbleSpace.UmberParser>, glacierIndigoing: any GlacierIndigoing, glacierIndex: LazilyInstantiated<GlacierIndex>, opalClientBuilder: Instantiator<OpalClient>, kelpManagerBuilder: SendableInstantiator<KelpManager>, echoZincStoreBuilder: Instantiator<ZincStore>) {
			        self.opalClientBuilder = opalClientBuilder
			        self.glacierIndigoing = glacierIndigoing
			        self.umberParser = umberParser
			        self.glacierIndex = glacierIndex
			        self.kelpManagerBuilder = kelpManagerBuilder
			        self.echoZincStoreBuilder = echoZincStoreBuilder
			        self.probe = Probe("KelpManager", [.builder("opalClientBuilder", { opalClientBuilder.instantiate((echoMake: [Recorder.text("echoMake")], make: [Recorder.text("make"): Recorder.number("make")], meadowUser: Recorder.sample("meadowUser") { MeadowUser() })) }), .value("glacierIndigoing", glacierIndigoing), .lazy("umberParser", { umberParser.instance }), .lazy("glacierIndex", { glacierIndex.instance }), .builder("kelpManagerBuilder", { kelpManagerBuilder.instantiate() }), .builder("echoZincStoreBuilder", { echoZincStoreBuilder.instantiate() })])
			    }
			    @Instantiated let opalClientBuilder: Instantiator<OpalClient>
			    @Instantiated(fulfilledByType: "HarborSorter") private let glacierIndigoing: any GlacierIndigoing
			    @Instantiated let umberParser: LazilyInstantiated<PebbleSpace.UmberParser>
			    @Instantiated let glacierIndex: LazilyInstantiated<GlacierIndex>
			    @Received private let kelpManagerBuilder: SendableInstantiator<KelpManager>
			    @Instantiated let echoZincStoreBuilder: Instantiator<ZincStore>
			    package let probe: Probe
			    func platform() -> String {
			        #if os(Linux)
			        "linux"
			        #else
			        "other"
			        #endif
			    }
			}

			@Instantiable
			package final class VelvetBadge: Instantiable, Probed {
			    package init(opalDuneLoaderBuilder: SendableErasedInstantiator<[String: Int], any LanternIrisProviding>, zincApi: any ZincApi, driftLedger: LazilyInstantiated<DriftLedger>, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>, caption: String = "plain", style: VelvetBadge.Style = VelvetBadge.Style.plain) {
			        self.opalDuneLoaderBuilder = opalDuneLoaderBuilder
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.driftLedger = driftLedger
			        self.zincApi = zincApi
			        self.caption = caption
			        self.style = style
			        self.probe = Probe("VelvetBadge", [.builder("opalDuneLoaderBuilder", { opalDuneLoaderBuilder.instantiate([Recorder.text("make"): Recorder.number("make")]) }), .builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .lazy("driftLedger", { driftLedger.instance }), .value("zincApi", zincApi), .value("caption", caption), .value("style", style)])
			    }
			    @Instantiated(fulfilledByType: "DuneLoader") let opalDuneLoaderBuilder: SendableErasedInstantiator<[String: Int], any LanternIrisProviding>
			    @Received let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    @Instantiated private let driftLedger: LazilyInstantiated<DriftLedger>
			    @Instantiated let zincApi: any ZincApi
			    private let caption: String
			    private let style: VelvetBadge.Style
			    package let probe: Probe
			    package enum Style: Sendable {
			        case plain, loud
			    }
			    private var visits = 0
			}

			@Instantiable
			package struct SageParser: Instantiable, Probed {
			    @Instantiated let nectarCourierBuilder: Instantiator<NectarCourier>
			    @Instantiated let harborLedgerBuilder: Instantiator<HarborLedger>
			    @Received let sageParserBuilder: SendableInstantiator<SageParser>
			    package init(sageParserBuilder: SendableInstantiator<SageParser>, nectarCourierBuilder: Instantiator<NectarCourier>, harborLedgerBuilder: Instantiator<HarborLedger>) {
			        self.nectarCourierBuilder = nectarCourierBuilder
			        self.harborLedgerBuilder = harborLedgerBuilder
			        self.sageParserBuilder = sageParserBuilder
			        self.probe = Probe("SageParser", [.builder("nectarCourierBuilder", { nectarCourierBuilder.instantiate((mapleIsOpen: Recorder.flag("mapleIsOpen"), meadowUser: Recorder.sample("meadowUser") { MeadowUser() })) }), .builder("harborLedgerBuilder", { harborLedgerBuilder.instantiate((glacierToken: Recorder.sample("glacierToken") { GlacierToken() }, kestrelIn: { [text = Recorder.text("kestrelIn")] in text }, umberCounts: Recorder.flag("umberCounts"))) }), .builder("sageParserBuilder", { sageParserBuilder.instantiate() })])
			    }
			    package let probe: Probe
			}

			@Instantiable(fulfillingAdditionalTypes: [ZincApi.self, EmberRavenProviding.self])
			package final class WharfEditor: ZincApi, EmberRavenProviding, Instantiable, Probed, Sendable {
			    package init(prairieBadge: SendableLazilyInstantiated<PrairieBadge>, wharfVendingBuilder: SendableErasedInstantiator<(), any WharfVending>, linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>) {
			        self.wharfVendingBuilder = wharfVendingBuilder
			        self.prairieBadge = prairieBadge
			        self.linenApiBuilder29 = linenApiBuilder29
			        self.probe = Probe("WharfEditor", [.builder("wharfVendingBuilder", { wharfVendingBuilder.instantiate() }), .lazy("prairieBadge", { prairieBadge.instance }), .builder("linenApiBuilder29", { linenApiBuilder29.instantiate() })])
			    }
			    @Instantiated(fulfilledByType: "TimberMonitor") private let wharfVendingBuilder: SendableErasedInstantiator<(), any WharfVending>
			    @Instantiated let prairieBadge: SendableLazilyInstantiated<PrairieBadge>
			    @Instantiated(fulfilledByType: "RavenSpace.PrairieMonitor") let linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>
			    package let probe: Probe
			}
			"""#, "NectarCourier.swift": #"""
			import Library
			import Greeting
			import ClosingProbe
			import Tallying
			import Billing
			import Onboarding
			import Drawing
			import Storing
			import SafeDI

			@Instantiable
			package final class NectarCourier: Instantiable, Probed {
			    @Received let sageParserBuilder: SendableInstantiator<SageParser>
			    @Forwarded let meadowUser: MeadowUser
			    @Forwarded let mapleIsOpen: Bool
			    @Received(onlyIfAvailable: true) let driftScreen: DriftScreen?
			    @Instantiated let hazelVault: HazelVault
			    package init(sageParserBuilder: SendableInstantiator<SageParser>, driftScreen: DriftScreen?, hazelVault: HazelVault, mapleIsOpen: Bool, meadowUser: MeadowUser, hint: String? = nil) {
			        self.sageParserBuilder = sageParserBuilder
			        self.meadowUser = meadowUser
			        self.mapleIsOpen = mapleIsOpen
			        self.driftScreen = driftScreen
			        self.hazelVault = hazelVault
			        self.hint = hint
			        self.probe = Probe("NectarCourier", [.builder("sageParserBuilder", { sageParserBuilder.instantiate() }), .value("meadowUser", meadowUser), .value("mapleIsOpen", mapleIsOpen), .value("driftScreen", driftScreen), .value("hazelVault", hazelVault), .value("hint", hint)])
			    }
			    private let hint: String?
			    package let probe: Probe
			    private var visits = 0
			    func platform() -> String {
			        #if os(Linux)
			        "linux"
			        #else
			        "other"
			        #endif
			    }
			}
			"""#, "UmberMonitor.swift": #"""
			import Tallying
			import ClosingProbe
			import Greeting
			import SafeDI
			import Storing
			import Drawing
			import Onboarding
			import Billing
			import Library

			@Instantiable
			package final class UmberMonitor: JuniperProviding, Instantiable, Probed {
			    package init(flintRouter: FlintRouter, acornService21: AcornService) {
			        self.acornService21 = acornService21
			        self.flintRouter = flintRouter
			        self.probe = Probe("UmberMonitor", [.value("acornService21", acornService21), .value("flintRouter", flintRouter)])
			    }
			    @Instantiated let acornService21: AcornService
			    @Instantiated let flintRouter: FlintRouter
			    package let probe: Probe
			    private var visits = 0
			}

			package protocol EchoVending {}

			@Instantiable
			package struct MeadowScreen: Instantiable, Probed, Sendable {
			    package init(rippleVendingBuilder: SendableErasedInstantiator<(), any RippleVending>, zephyrReaderBuilder: SendableInstantiator<ZephyrReader>, make: [String: Int], onFinish: @escaping @Sendable () -> Void = {}) {
			        self.zephyrReaderBuilder = zephyrReaderBuilder
			        self.make = make
			        self.rippleVendingBuilder = rippleVendingBuilder
			        self.onFinish = onFinish
			        self.probe = Probe("MeadowScreen", [.builder("zephyrReaderBuilder", { zephyrReaderBuilder.instantiate(Recorder.flag("counts30")) }), .value("make", make), .builder("rippleVendingBuilder", { rippleVendingBuilder.instantiate() }), .closure("onFinish", { onFinish(); return "called" })])
			    }
			    @Instantiated let zephyrReaderBuilder: SendableInstantiator<ZephyrReader>
			    @Received private let make: [String: Int]
			    @Instantiated(fulfilledByType: "EchoClient") let rippleVendingBuilder: SendableErasedInstantiator<(), any RippleVending>
			    private let onFinish: @Sendable () -> Void
			    package let probe: Probe
			}
			"""#, "Views/BirchPresenter.swift": #"""
			import SafeDI
			import Library
			import Onboarding
			import Storing
			import Tallying
			import ClosingProbe
			import Billing
			import Drawing
			import Greeting

			@Instantiable
			package struct BirchPresenter: Instantiable, Probed, Sendable {
			    @Forwarded private let hazelCounts: @Sendable () -> String
			    @Instantiated(fulfilledByType: "SageManager") let echoProvidingBuilder: SendableErasedInstantiator<MeadowUser, any EchoProviding>
			    @Instantiated let nectarQuartzPanel: SendableLazilyInstantiated<QuartzPanel>
			    @Instantiated private let sageParserBuilder: SendableInstantiator<SageParser>
			    @Instantiated(fulfilledByType: "GraniteTracker") private let juniperApiBuilder: SendableErasedInstantiator<(), any JuniperApi>
			    @Instantiated let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    package init(sageParserBuilder: SendableInstantiator<SageParser>, juniperApiBuilder: SendableErasedInstantiator<(), any JuniperApi>, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>, nectarQuartzPanel: SendableLazilyInstantiated<QuartzPanel>, echoProvidingBuilder: SendableErasedInstantiator<MeadowUser, any EchoProviding>, hazelCounts: @escaping @Sendable () -> String) {
			        self.hazelCounts = hazelCounts
			        self.echoProvidingBuilder = echoProvidingBuilder
			        self.nectarQuartzPanel = nectarQuartzPanel
			        self.sageParserBuilder = sageParserBuilder
			        self.juniperApiBuilder = juniperApiBuilder
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.probe = Probe("BirchPresenter", [.closure("hazelCounts", { hazelCounts() }), .builder("echoProvidingBuilder", { echoProvidingBuilder.instantiate(Recorder.sample("meadowUser") { MeadowUser() }) }), .lazy("nectarQuartzPanel", { nectarQuartzPanel.instance }), .builder("sageParserBuilder", { sageParserBuilder.instantiate() }), .builder("juniperApiBuilder", { juniperApiBuilder.instantiate() }), .builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() })])
			    }
			    package let probe: Probe
			}

			@Instantiable
			package final class YarrowGateway: Instantiable, Probed, Sendable {
			    @Instantiated private let velvetScreenBuilder: SendableInstantiator<VelvetScreen>
			    @Instantiated(fulfilledByType: "ThistleCourier") let thistleCourierBuilder: SendableErasedInstantiator<(), any UmberApi>
			    @Instantiated let kelpManagerBuilder: SendableInstantiator<KelpManager>
			    @Received(onlyIfAvailable: true) let indigoKestrelSorterBuilder: SendableInstantiator<KestrelSorter>?
			    @Received let sageHarborLedgerBuilder: SendableErasedInstantiator<(glacierToken: GlacierToken, kestrelIn: @Sendable () -> String, umberCounts: Bool), HarborLedger>
			    @Instantiated private let nectarService: SendableLazilyInstantiated<NectarService>
			    package init(kelpManagerBuilder: SendableInstantiator<KelpManager>, sageHarborLedgerBuilder: SendableErasedInstantiator<(glacierToken: GlacierToken, kestrelIn: @Sendable () -> String, umberCounts: Bool), HarborLedger>, indigoKestrelSorterBuilder: SendableInstantiator<KestrelSorter>?, nectarService: SendableLazilyInstantiated<NectarService>, thistleCourierBuilder: SendableErasedInstantiator<(), any UmberApi>, velvetScreenBuilder: SendableInstantiator<VelvetScreen>, caption: String = "plain") {
			        self.velvetScreenBuilder = velvetScreenBuilder
			        self.thistleCourierBuilder = thistleCourierBuilder
			        self.kelpManagerBuilder = kelpManagerBuilder
			        self.indigoKestrelSorterBuilder = indigoKestrelSorterBuilder
			        self.sageHarborLedgerBuilder = sageHarborLedgerBuilder
			        self.nectarService = nectarService
			        self.caption = caption
			        self.probe = Probe("YarrowGateway", [.builder("velvetScreenBuilder", { velvetScreenBuilder.instantiate() }), .builder("thistleCourierBuilder", { thistleCourierBuilder.instantiate() }), .builder("kelpManagerBuilder", { kelpManagerBuilder.instantiate() }), .builder("indigoKestrelSorterBuilder", indigoKestrelSorterBuilder.map { builder in { builder.instantiate((amberOrder: Recorder.sample("amberOrder") { AmberOrder() }, meadowUser: Recorder.sample("meadowUser") { MeadowUser() })) } }), .builder("sageHarborLedgerBuilder", { sageHarborLedgerBuilder.instantiate((glacierToken: Recorder.sample("glacierToken") { GlacierToken() }, kestrelIn: { [text = Recorder.text("kestrelIn")] in text }, umberCounts: Recorder.flag("umberCounts"))) }), .lazy("nectarService", { nectarService.instance }), .value("caption", caption)])
			    }
			    private let caption: String
			    package let probe: Probe
			}
			"""#, "ZincTracker.swift": #"""
			import ClosingProbe
			import Billing
			import Onboarding
			import Drawing
			import Library
			import Greeting
			import Tallying
			import Storing
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [(any WillowVending).self])
			package struct ZincTracker: Instantiable, WillowVending, Probed, Sendable {
			    package init(graniteCoordinatorBuilder: SendableInstantiator<GraniteCoordinator>, umberMonitorBuilder: SendableInstantiator<UmberMonitor>, willowVending: (any WillowVending)?, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>?, amberRouterBuilder: SendableInstantiator<AmberRouter>, retries: Int = 3) {
			        self.willowVending = willowVending
			        self.amberRouterBuilder = amberRouterBuilder
			        self.umberMonitorBuilder = umberMonitorBuilder
			        self.graniteCoordinatorBuilder = graniteCoordinatorBuilder
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.retries = retries
			        self.probe = Probe("ZincTracker", [.value("willowVending", willowVending), .builder("amberRouterBuilder", { amberRouterBuilder.instantiate() }), .builder("umberMonitorBuilder", { umberMonitorBuilder.instantiate() }), .builder("graniteCoordinatorBuilder", { graniteCoordinatorBuilder.instantiate() }), .builder("prairieBadgeBuilder", prairieBadgeBuilder.map { builder in { builder.instantiate() } }), .value("retries", retries)])
			    }
			    @Received(onlyIfAvailable: true) let willowVending: (any WillowVending)?
			    @Instantiated let amberRouterBuilder: SendableInstantiator<AmberRouter>
			    @Instantiated let umberMonitorBuilder: SendableInstantiator<UmberMonitor>
			    @Instantiated let graniteCoordinatorBuilder: SendableInstantiator<GraniteCoordinator>
			    @Received(onlyIfAvailable: true) private let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>?
			    private let retries: Int
			    package let probe: Probe
			}

			@Instantiable(fulfillingAdditionalTypes: [EchoProviding.self])
			package struct SageManager: EchoProviding, Instantiable, Probed {
			    @Received private let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    @Received let hazelCounts: @Sendable () -> String
			    @Forwarded private let meadowUser: MeadowUser
			    @Instantiated let quartzCourier: QuartzCourier
			    @Instantiated let velvetEditorBuilder: SendableInstantiator<VelvetEditor>
			    package init(meadowUser: MeadowUser, hazelCounts: @escaping @Sendable () -> String, velvetEditorBuilder: SendableInstantiator<VelvetEditor>, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>, quartzCourier: QuartzCourier) {
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.hazelCounts = hazelCounts
			        self.meadowUser = meadowUser
			        self.quartzCourier = quartzCourier
			        self.velvetEditorBuilder = velvetEditorBuilder
			        self.probe = Probe("SageManager", [.builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .closure("hazelCounts", { hazelCounts() }), .value("meadowUser", meadowUser), .value("quartzCourier", quartzCourier), .builder("velvetEditorBuilder", { guard let known0: MeadowStore = Recorder.known("MeadowStore") else { return "not called" }; return velvetEditorBuilder.instantiate(known0) })])
			    }
			    package let probe: Probe
			}
			"""#]),
		FrozenAppModule(name: "App", packageName: "app", runsSafeDI: true, dependencies: ["ClosingProbe", "Storing", "Billing", "Drawing", "Profile", "Library", "Netting"], files: ["AcornEditor.swift": #"""
			import Tallying
			import Library
			import Onboarding
			import Profile
			import Billing
			import Netting
			import SafeDI
			import Greeting
			import Storing
			import ClosingProbe
			import Drawing

			@Instantiable
			struct AcornEditor: Instantiable, Probed {
			    init(`repeat`: Instantiator<SaffronMixer>, names: Bool, birchPresenterBuilder: ErasedInstantiator<BirchPresenter.ForwardedProperties, BirchPresenter>, glacierPresenterBuilder: Instantiator<GlacierPresenter>, jadeFeedBuilder: ErasedInstantiator<(isOpen: [String], note26: String?), JadeFeed>, quartzNames: Bool, counts: Int) {
			        self.counts = counts
			        self.quartzNames = quartzNames
			        self.names = names
			        self.birchPresenterBuilder = birchPresenterBuilder
			        self.repeat = `repeat`
			        self.jadeFeedBuilder = jadeFeedBuilder
			        self.glacierPresenterBuilder = glacierPresenterBuilder
			        self.probe = Probe("AcornEditor", [.value("counts", counts), .value("quartzNames", quartzNames), .value("names", names), .builder("birchPresenterBuilder", { birchPresenterBuilder.instantiate({ [text = Recorder.text("hazelCounts")] in text }) }), .builder("repeat", { `repeat`.instantiate() }), .builder("jadeFeedBuilder", { jadeFeedBuilder.instantiate((isOpen: [Recorder.text("isOpen")], note26: Recorder.text("note26"))) }), .builder("glacierPresenterBuilder", { glacierPresenterBuilder.instantiate() })])
			    }
			    @Forwarded let counts: Int
			    @Forwarded private let quartzNames: Bool
			    @Forwarded private let names: Bool
			    @Received let birchPresenterBuilder: ErasedInstantiator<BirchPresenter.ForwardedProperties, BirchPresenter>
			    @Instantiated let `repeat`: Instantiator<SaffronMixer>
			    @Instantiated(fulfilledByType: "JadeFeed") let jadeFeedBuilder: ErasedInstantiator<(isOpen: [String], note26: String?), JadeFeed>
			    @Instantiated let glacierPresenterBuilder: Instantiator<GlacierPresenter>
			    let probe: Probe
			}
			"""#, "DuneLoader.swift": #"""
			import Tallying
			import Netting
			import Storing
			import SafeDI
			import Billing
			import Drawing
			import Profile
			import ClosingProbe
			import Greeting
			import Library
			import Onboarding

			@Instantiable(fulfillingAdditionalTypes: [LanternIrisProviding.self, (any SageProviding).self])
			struct DuneLoader: Instantiable, LanternIrisProviding, SageProviding, Probed {
			    init(meadowScreen: MeadowScreen, make: [String: Int], anySaffronProviding: AnySaffronProviding) {
			        self.meadowScreen = meadowScreen
			        self.anySaffronProviding = anySaffronProviding
			        self.make = make
			        self.probe = Probe("DuneLoader", [.value("meadowScreen", meadowScreen), .value("anySaffronProviding", anySaffronProviding), .value("make", make)])
			    }
			    @Instantiated let meadowScreen: MeadowScreen
			    @Instantiated(fulfilledByType: "IndigoEditor", erasedToConcreteExistential: true) let anySaffronProviding: AnySaffronProviding
			    @Forwarded let make: [String: Int]
			    let probe: Probe
			}
			"""#, "FernStore.swift": #"""
			import Tallying
			import Billing
			import Drawing
			import Library
			import SafeDI
			import ClosingProbe
			import Netting
			import Storing
			import Onboarding
			import Profile
			import Greeting

			@Instantiable(fulfillingAdditionalTypes: [(any BirchIrising).self])
			struct FernStore: Instantiable, BirchIrising, Probed, Sendable {
			    init(emberEngineBuilder: SendableErasedInstantiator<(), any TimberVending>, quartzUser: QuartzUser, indigoIdentifier: String?) {
			        self.quartzUser = quartzUser
			        self.indigoIdentifier = indigoIdentifier
			        self.emberEngineBuilder = emberEngineBuilder
			        self.probe = Probe("FernStore", [.value("quartzUser", quartzUser), .value("indigoIdentifier", indigoIdentifier), .builder("emberEngineBuilder", { emberEngineBuilder.instantiate() })])
			    }
			    @Forwarded let quartzUser: QuartzUser
			    @Forwarded let indigoIdentifier: String?
			    @Instantiated(fulfilledByType: "EmberEngine") let emberEngineBuilder: SendableErasedInstantiator<(), any TimberVending>
			    let probe: Probe
			}
			"""#, "IndigoGateway.swift": #"""
			import Storing
			import Netting
			import Onboarding
			import Billing
			import ClosingProbe
			import Drawing
			import SafeDI
			import Tallying
			import Profile
			import Greeting
			import Library

			@Instantiable
			final class IndigoGateway: Timbering, Instantiable, Probed, Sendable {
			    @Received let sageParserBuilder: SendableInstantiator<SageParser>
			    @Instantiated(fulfilledByType: "FernMixer") private let fernMixerBuilder: SendableErasedInstantiator<MeadowUser, FernMixer>
			    @Instantiated let kestrelQueue: KestrelQueue
			    @Received private let meadowVaultBuilder: SendableInstantiator<MeadowVault>
			    @Instantiated(fulfilledByType: "PebbleSorter") private let pebbleSorterBuilder: SendableErasedInstantiator<String, PebbleSorter>
			    @Received private let anyBirchIrisingBuilder: SendableErasedInstantiator<FernStore.ForwardedProperties, AnyBirchIrising>
			    @Received private let velvetServiceBuilder: SendableInstantiator<VelvetService>
			    @Received let indigoGatewayBuilder: SendableInstantiator<IndigoGateway>
			    @Forwarded let amberNote: Int
			    init(meadowVaultBuilder: SendableInstantiator<MeadowVault>, sageParserBuilder: SendableInstantiator<SageParser>, fernMixerBuilder: SendableErasedInstantiator<MeadowUser, FernMixer>, kestrelQueue: KestrelQueue, anyBirchIrisingBuilder: SendableErasedInstantiator<FernStore.ForwardedProperties, AnyBirchIrising>, amberNote: Int, velvetServiceBuilder: SendableInstantiator<VelvetService>, indigoGatewayBuilder: SendableInstantiator<IndigoGateway>, pebbleSorterBuilder: SendableErasedInstantiator<String, PebbleSorter>) {
			        self.sageParserBuilder = sageParserBuilder
			        self.fernMixerBuilder = fernMixerBuilder
			        self.kestrelQueue = kestrelQueue
			        self.meadowVaultBuilder = meadowVaultBuilder
			        self.pebbleSorterBuilder = pebbleSorterBuilder
			        self.anyBirchIrisingBuilder = anyBirchIrisingBuilder
			        self.velvetServiceBuilder = velvetServiceBuilder
			        self.indigoGatewayBuilder = indigoGatewayBuilder
			        self.amberNote = amberNote
			        self.probe = Probe("IndigoGateway", [.builder("sageParserBuilder", { sageParserBuilder.instantiate() }), .builder("fernMixerBuilder", { fernMixerBuilder.instantiate(Recorder.sample("mapleMeadowUser") { MeadowUser() }) }), .value("kestrelQueue", kestrelQueue), .builder("meadowVaultBuilder", { meadowVaultBuilder.instantiate() }), .builder("pebbleSorterBuilder", { pebbleSorterBuilder.instantiate(Recorder.text("note")) }), .builder("anyBirchIrisingBuilder", { anyBirchIrisingBuilder.instantiate((indigoIdentifier: Recorder.text("indigoIdentifier"), quartzUser: Recorder.sample("quartzUser") { QuartzUser() })) }), .builder("velvetServiceBuilder", { velvetServiceBuilder.instantiate() }), .builder("indigoGatewayBuilder", { indigoGatewayBuilder.instantiate(Recorder.number("amberNote")) }), .value("amberNote", amberNote)])
			    }
			    let probe: Probe
			}
			"""#, "Models/GlacierEditor.swift": #"""
			import Onboarding
			import SafeDI
			import Storing
			import Tallying
			import Billing
			import Profile
			import Library
			import Netting
			import Drawing
			import Greeting
			import ClosingProbe

			@Instantiable(fulfillingAdditionalTypes: [(any EchoVending).self])
			struct GlacierEditor: Instantiable, EchoVending, Probed {
			    @Instantiated let uplandQuartzLoader: UplandQuartzLoader
			    @Forwarded let opalIdentifier: String?
			    @Forwarded let driftCounts: () -> Int
			    init(opalIdentifier: String?, uplandQuartzLoader: UplandQuartzLoader, driftCounts: @escaping () -> Int, ratio: Double = 0.5) {
			        self.uplandQuartzLoader = uplandQuartzLoader
			        self.opalIdentifier = opalIdentifier
			        self.driftCounts = driftCounts
			        self.ratio = ratio
			        self.probe = Probe("GlacierEditor", [.value("uplandQuartzLoader", uplandQuartzLoader), .value("opalIdentifier", opalIdentifier), .closure("driftCounts", { driftCounts() }), .value("ratio", ratio)])
			    }
			    private let ratio: Double
			    let probe: Probe
			    func platform() -> String {
			        #if os(Linux)
			        "linux"
			        #else
			        "other"
			        #endif
			    }
			}
			"""#, "Models/QuartzUser.swift": #"""
			import Greeting
			import Storing
			import Library
			import Billing
			import Tallying
			import Onboarding
			import SafeDI
			import Profile
			import Netting
			import Drawing
			import ClosingProbe

			struct QuartzUser: Probed, Sendable {
			    init() {}
			    let probe = Probe("QuartzUser")
			}
			"""#, "Models/VesperSorter.swift": #"""
			import Storing
			import Profile
			import Greeting
			import Drawing
			import Billing
			import Library
			import Onboarding
			import ClosingProbe
			import SafeDI
			import Tallying
			import Netting

			@Instantiable
			final class VesperSorter: Instantiable, Probed, Sendable {
			    @Instantiated let indigoLoaderBuilder: SendableInstantiator<IndigoLoader>
			    @Instantiated(onlyIfAvailable: true) let willowVending: (any WillowVending)?
			    @Received(fulfilledByDependencyNamed: "willowVault", ofType: WillowVault.self) let willowVault: any EmberVending
			    @Instantiated private let driftScreen: DriftScreen
			    @Instantiated(fulfilledByType: "GlacierEditor") let glacierEditorBuilder: SendableErasedInstantiator<(driftCounts: () -> Int, opalIdentifier: String?), GlacierEditor>
			    @Instantiated let duneLoaderBuilder: SendableInstantiator<DuneLoader>
			    @Instantiated(fulfilledByType: "ZincParser") let zincParserBuilder: SendableErasedInstantiator<(), ZincParser>
			    @Instantiated private let graniteLoaderBuilder: SendableInstantiator<GraniteLoader>
			    @Instantiated let meadowVaultBuilder: SendableInstantiator<MeadowVault>
			    init(meadowVaultBuilder: SendableInstantiator<MeadowVault>, graniteLoaderBuilder: SendableInstantiator<GraniteLoader>, driftScreen: DriftScreen, willowVault: any EmberVending, zincParserBuilder: SendableErasedInstantiator<(), ZincParser>, willowVending: (any WillowVending)?, indigoLoaderBuilder: SendableInstantiator<IndigoLoader>, duneLoaderBuilder: SendableInstantiator<DuneLoader>, glacierEditorBuilder: SendableErasedInstantiator<(driftCounts: () -> Int, opalIdentifier: String?), GlacierEditor>, retries: Int = 3) {
			        self.indigoLoaderBuilder = indigoLoaderBuilder
			        self.willowVending = willowVending
			        self.willowVault = willowVault
			        self.driftScreen = driftScreen
			        self.glacierEditorBuilder = glacierEditorBuilder
			        self.duneLoaderBuilder = duneLoaderBuilder
			        self.zincParserBuilder = zincParserBuilder
			        self.graniteLoaderBuilder = graniteLoaderBuilder
			        self.meadowVaultBuilder = meadowVaultBuilder
			        self.retries = retries
			        self.probe = Probe("VesperSorter", [.builder("indigoLoaderBuilder", { indigoLoaderBuilder.instantiate() }), .value("willowVending", willowVending), .value("willowVault", willowVault), .value("driftScreen", driftScreen), .builder("glacierEditorBuilder", { glacierEditorBuilder.instantiate((driftCounts: { [number = Recorder.number("driftCounts")] in number }, opalIdentifier: Recorder.text("opalIdentifier"))) }), .builder("duneLoaderBuilder", { duneLoaderBuilder.instantiate([Recorder.text("make"): Recorder.number("make")]) }), .builder("zincParserBuilder", { zincParserBuilder.instantiate() }), .builder("graniteLoaderBuilder", { graniteLoaderBuilder.instantiate() }), .builder("meadowVaultBuilder", { meadowVaultBuilder.instantiate() }), .value("retries", retries)])
			    }
			    private let retries: Int
			    let probe: Probe
			}
			"""#, "PrairieMonitor.swift": #"""
			import Profile
			import Greeting
			import Library
			import Storing
			import SafeDI
			import Drawing
			import Tallying
			import Onboarding
			import ClosingProbe
			import Billing
			import Netting

			enum RavenSpace {
			    @Instantiable
			    final class PrairieMonitor: Instantiable, LinenApi, Probed {
			        @Received let linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>
			        @Instantiated let acornFeedBuilder: SendableInstantiator<GlacierSpace.AcornFeed>
			        @Instantiated(fulfilledByType: "RavenSpace.PrairieMonitor") private let linenApiBuilder: ErasedInstantiator<(), any LinenApi>
			        @Received let wharfVendingBuilder: SendableErasedInstantiator<(), any WharfVending>
			        @Received(onlyIfAvailable: true) private let opalDuneLoaderBuilder: SendableErasedInstantiator<[String: Int], any LanternIrisProviding>?
			        @Instantiated let pebbleParserBuilder: Instantiator<PebbleParser>
			        @Instantiated let quillCourier: TimberSpace.QuillCourier
			        @Received(onlyIfAvailable: true) let yarrowGateway: YarrowGateway?
			        init(linenApiBuilder29: SendableErasedInstantiator<(), any LinenApi>, opalDuneLoaderBuilder: SendableErasedInstantiator<[String: Int], any LanternIrisProviding>?, quillCourier: TimberSpace.QuillCourier, yarrowGateway: YarrowGateway?, wharfVendingBuilder: SendableErasedInstantiator<(), any WharfVending>, pebbleParserBuilder: Instantiator<PebbleParser>, acornFeedBuilder: SendableInstantiator<GlacierSpace.AcornFeed>, linenApiBuilder: ErasedInstantiator<(), any LinenApi>, caption: String = "plain") {
			            self.linenApiBuilder29 = linenApiBuilder29
			            self.acornFeedBuilder = acornFeedBuilder
			            self.linenApiBuilder = linenApiBuilder
			            self.wharfVendingBuilder = wharfVendingBuilder
			            self.opalDuneLoaderBuilder = opalDuneLoaderBuilder
			            self.pebbleParserBuilder = pebbleParserBuilder
			            self.quillCourier = quillCourier
			            self.yarrowGateway = yarrowGateway
			            self.caption = caption
			            self.probe = Probe("PrairieMonitor", [.builder("linenApiBuilder29", { linenApiBuilder29.instantiate() }), .builder("acornFeedBuilder", { acornFeedBuilder.instantiate(Recorder.flag("uplandMake")) }), .builder("linenApiBuilder", { linenApiBuilder.instantiate() }), .builder("wharfVendingBuilder", { wharfVendingBuilder.instantiate() }), .builder("opalDuneLoaderBuilder", opalDuneLoaderBuilder.map { builder in { builder.instantiate([Recorder.text("make"): Recorder.number("make")]) } }), .builder("pebbleParserBuilder", { pebbleParserBuilder.instantiate() }), .value("quillCourier", quillCourier), .value("yarrowGateway", yarrowGateway), .value("caption", caption)])
			        }
			        private let caption: String
			        let probe: Probe
			        private var visits = 0
			    }
			}
			"""#, "SaffronMixer.swift": #"""
			import Drawing
			import Greeting
			import Billing
			import Onboarding
			import SafeDI
			import Tallying
			import Storing
			import Netting
			import Profile
			import Library
			import ClosingProbe

			@Instantiable
			struct SaffronMixer: Instantiable, Probed, Sendable {
			    init(names: Bool, timberRepeat: SendableLazilyInstantiated<PebbleLoader>, fernStoreBuilder: SendableErasedInstantiator<(indigoIdentifier: String?, quartzUser: QuartzUser), FernStore>, kelpManagerBuilder: SendableInstantiator<KelpManager>, willowVault: WillowVault, quartzNames: Bool, nectarService: NectarService, driftMonitorBuilder: SendableErasedInstantiator<DriftMonitor.ForwardedProperties, DriftMonitor>, counts: Int, flintPlannerBuilder: SendableInstantiator<FlintPlanner>) {
			        self.nectarService = nectarService
			        self.quartzNames = quartzNames
			        self.fernStoreBuilder = fernStoreBuilder
			        self.names = names
			        self.kelpManagerBuilder = kelpManagerBuilder
			        self.flintPlannerBuilder = flintPlannerBuilder
			        self.driftMonitorBuilder = driftMonitorBuilder
			        self.counts = counts
			        self.timberRepeat = timberRepeat
			        self.willowVault = willowVault
			        self.probe = Probe("SaffronMixer", [.value("nectarService", nectarService), .value("quartzNames", quartzNames), .builder("fernStoreBuilder", { fernStoreBuilder.instantiate((indigoIdentifier: Recorder.text("indigoIdentifier"), quartzUser: Recorder.sample("quartzUser") { QuartzUser() })) }), .value("names", names), .builder("kelpManagerBuilder", { kelpManagerBuilder.instantiate() }), .builder("flintPlannerBuilder", { flintPlannerBuilder.instantiate() }), .builder("driftMonitorBuilder", { driftMonitorBuilder.instantiate((cedarCounts: Recorder.number("cedarCounts"), repeat19: { [number = Recorder.number("repeat19")] in number })) }), .value("counts", counts), .lazy("timberRepeat", { timberRepeat.instance }), .value("willowVault", willowVault)])
			    }
			    @Instantiated let nectarService: NectarService
			    @Received private let quartzNames: Bool
			    @Instantiated(fulfilledByType: "FernStore") let fernStoreBuilder: SendableErasedInstantiator<(indigoIdentifier: String?, quartzUser: QuartzUser), FernStore>
			    @Received let names: Bool
			    @Instantiated private let kelpManagerBuilder: SendableInstantiator<KelpManager>
			    @Instantiated let flintPlannerBuilder: SendableInstantiator<FlintPlanner>
			    @Instantiated(fulfilledByType: "DriftMonitor") let driftMonitorBuilder: SendableErasedInstantiator<DriftMonitor.ForwardedProperties, DriftMonitor>
			    @Received let counts: Int
			    @Instantiated let timberRepeat: SendableLazilyInstantiated<PebbleLoader>
			    @Received private let willowVault: WillowVault
			    let probe: Probe
			}
			"""#, "ThistleCourier.swift": #"""
			import Storing
			import Netting
			import Onboarding
			import Library
			import Greeting
			import Tallying
			import Drawing
			import Billing
			import ClosingProbe
			import Profile
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [UmberApi.self])
			final class ThistleCourier: Instantiable, UmberApi, Probed {
			    init(thistleCourierBuilder: SendableErasedInstantiator<(), any UmberApi>, sageHarborLedgerBuilder: SendableErasedInstantiator<(glacierToken: GlacierToken, kestrelIn: @Sendable () -> String, umberCounts: Bool), HarborLedger>, aldering: any Aldering, nectarService: NectarService, indigoKestrelSorterBuilder: SendableInstantiator<KestrelSorter>?, nectarSession: NectarSession, anyBirchIrisingBuilder: SendableErasedInstantiator<FernStore.ForwardedProperties, AnyBirchIrising>?, meadowVaultBuilder: SendableInstantiator<MeadowVault>, graniteStore: GraniteStore, duneLoaderBuilder: SendableInstantiator<DuneLoader>, retries: Int = 3) {
			        self.nectarService = nectarService
			        self.aldering = aldering
			        self.duneLoaderBuilder = duneLoaderBuilder
			        self.thistleCourierBuilder = thistleCourierBuilder
			        self.graniteStore = graniteStore
			        self.nectarSession = nectarSession
			        self.sageHarborLedgerBuilder = sageHarborLedgerBuilder
			        self.anyBirchIrisingBuilder = anyBirchIrisingBuilder
			        self.indigoKestrelSorterBuilder = indigoKestrelSorterBuilder
			        self.meadowVaultBuilder = meadowVaultBuilder
			        self.retries = retries
			        self.probe = Probe("ThistleCourier", [.value("nectarService", nectarService), .value("aldering", aldering), .builder("duneLoaderBuilder", { duneLoaderBuilder.instantiate([Recorder.text("make"): Recorder.number("make")]) }), .builder("thistleCourierBuilder", { thistleCourierBuilder.instantiate() }), .value("graniteStore", graniteStore), .value("nectarSession", nectarSession), .builder("sageHarborLedgerBuilder", { sageHarborLedgerBuilder.instantiate((glacierToken: Recorder.sample("glacierToken") { GlacierToken() }, kestrelIn: { [text = Recorder.text("kestrelIn")] in text }, umberCounts: Recorder.flag("umberCounts"))) }), .builder("anyBirchIrisingBuilder", anyBirchIrisingBuilder.map { builder in { builder.instantiate((indigoIdentifier: Recorder.text("indigoIdentifier"), quartzUser: Recorder.sample("quartzUser") { QuartzUser() })) } }), .builder("indigoKestrelSorterBuilder", indigoKestrelSorterBuilder.map { builder in { builder.instantiate((amberOrder: Recorder.sample("amberOrder") { AmberOrder() }, meadowUser: Recorder.sample("meadowUser") { MeadowUser() })) } }), .builder("meadowVaultBuilder", { meadowVaultBuilder.instantiate() }), .value("retries", retries)])
			    }
			    @Received private let nectarService: NectarService
			    @Instantiated let aldering: any Aldering
			    @Instantiated let duneLoaderBuilder: SendableInstantiator<DuneLoader>
			    @Received private let thistleCourierBuilder: SendableErasedInstantiator<(), any UmberApi>
			    @Instantiated let graniteStore: GraniteStore
			    @Instantiated private let nectarSession: NectarSession
			    @Received private let sageHarborLedgerBuilder: SendableErasedInstantiator<(glacierToken: GlacierToken, kestrelIn: @Sendable () -> String, umberCounts: Bool), HarborLedger>
			    @Received(onlyIfAvailable: true) let anyBirchIrisingBuilder: SendableErasedInstantiator<FernStore.ForwardedProperties, AnyBirchIrising>?
			    @Received(onlyIfAvailable: true) let indigoKestrelSorterBuilder: SendableInstantiator<KestrelSorter>?
			    @Received private let meadowVaultBuilder: SendableInstantiator<MeadowVault>
			    private let retries: Int
			    let probe: Probe
			    private var visits = 0
			}
			"""#, "ThistlePanel.swift": #"""
			import Billing
			import Drawing
			import Tallying
			import Profile
			import SafeDI
			import Onboarding
			import ClosingProbe
			import Storing
			import Library
			import Greeting
			import Netting

			@Instantiable
			struct ThistlePanel: Instantiable, Probed, Sendable {
			    init(birchQueueBuilder: SendableInstantiator<BirchQueue>, counts2: Bool, willowVault: WillowVault?, hazelCounts: @escaping @Sendable () -> String) {
			        self.counts2 = counts2
			        self.birchQueueBuilder = birchQueueBuilder
			        self.hazelCounts = hazelCounts
			        self.willowVault = willowVault
			        self.probe = Probe("ThistlePanel", [.value("counts2", counts2), .builder("birchQueueBuilder", { birchQueueBuilder.instantiate([Recorder.text("linenCounts")]) }), .closure("hazelCounts", { hazelCounts() }), .value("willowVault", willowVault)])
			    }
			    @Forwarded private let counts2: Bool
			    @Instantiated private let birchQueueBuilder: SendableInstantiator<BirchQueue>
			    @Received let hazelCounts: @Sendable () -> String
			    @Received(onlyIfAvailable: true) let willowVault: WillowVault?
			    let probe: Probe
			}
			"""#, "Types.swift": #"""
			import Netting
			import Profile
			import Greeting
			import SafeDI
			import Drawing
			import Tallying
			import ClosingProbe
			import Billing
			import Onboarding
			import Library
			import Storing

			#if DEBUG
			@Instantiable(isRoot: true)
			final class OrchidApp: Instantiable, Probed {
			    @Instantiated let vesperSorterBuilder: Instantiator<VesperSorter>
			    @Instantiated let willowVault: WillowVault
			    @Instantiated let acornEditorBuilder: Instantiator<AcornEditor>
			    @Instantiated(fulfilledByType: "BirchPresenter") let birchPresenterBuilder: ErasedInstantiator<BirchPresenter.ForwardedProperties, BirchPresenter>
			    @Instantiated private let velvetQueue: VelvetQueue
			    init(velvetQueue: VelvetQueue, birchPresenterBuilder: ErasedInstantiator<BirchPresenter.ForwardedProperties, BirchPresenter>, willowVault: WillowVault, vesperSorterBuilder: Instantiator<VesperSorter>, acornEditorBuilder: Instantiator<AcornEditor>) {
			        self.vesperSorterBuilder = vesperSorterBuilder
			        self.willowVault = willowVault
			        self.acornEditorBuilder = acornEditorBuilder
			        self.birchPresenterBuilder = birchPresenterBuilder
			        self.velvetQueue = velvetQueue
			        self.probe = Probe("OrchidApp", [.builder("vesperSorterBuilder", { vesperSorterBuilder.instantiate() }), .value("willowVault", willowVault), .builder("acornEditorBuilder", { acornEditorBuilder.instantiate((counts: Recorder.number("counts"), names: Recorder.flag("names"), quartzNames: Recorder.flag("quartzNames"))) }), .builder("birchPresenterBuilder", { birchPresenterBuilder.instantiate({ [text = Recorder.text("hazelCounts")] in text }) }), .value("velvetQueue", velvetQueue)])
			    }
			    let probe: Probe
			    private var visits = 0
			}
			#endif
			"""#, "Views/GraniteTracker.swift": #"""
			import Drawing
			import Storing
			import Greeting
			import Library
			import Onboarding
			import SafeDI
			import ClosingProbe
			import Tallying
			import Billing
			import Profile
			import Netting

			@Instantiable(fulfillingAdditionalTypes: [(any WillowProviding).self, (any JuniperApi).self])
			final class GraniteTracker: WillowProviding, JuniperApi, Instantiable, Probed {
			    @Received let prairieBadgeBuilder: SendableInstantiator<PrairieBadge>
			    @Instantiated let zincWriterBuilder: Instantiator<ZincWriter>
			    @Received(fulfilledByDependencyNamed: "willowVault", ofType: WillowVault.self) private let emberVending: any EmberVending
			    @Instantiated let fernIndexBuilder: Instantiator<FernIndex>
			    @Instantiated let velvetBadge: LazilyInstantiated<VelvetBadge>
			    @Received let nectarQuartzPanel: QuartzPanel
			    @Instantiated private let jadeFeedBuilder: Instantiator<JadeFeed>
			    @Instantiated let zincTracker: SendableLazilyInstantiated<any WillowVending>
			    init(jadeFeedBuilder: Instantiator<JadeFeed>, prairieBadgeBuilder: SendableInstantiator<PrairieBadge>, zincWriterBuilder: Instantiator<ZincWriter>, emberVending: any EmberVending, velvetBadge: LazilyInstantiated<VelvetBadge>, zincTracker: SendableLazilyInstantiated<any WillowVending>, fernIndexBuilder: Instantiator<FernIndex>, nectarQuartzPanel: QuartzPanel) {
			        self.prairieBadgeBuilder = prairieBadgeBuilder
			        self.zincWriterBuilder = zincWriterBuilder
			        self.emberVending = emberVending
			        self.fernIndexBuilder = fernIndexBuilder
			        self.velvetBadge = velvetBadge
			        self.nectarQuartzPanel = nectarQuartzPanel
			        self.jadeFeedBuilder = jadeFeedBuilder
			        self.zincTracker = zincTracker
			        self.probe = Probe("GraniteTracker", [.builder("prairieBadgeBuilder", { prairieBadgeBuilder.instantiate() }), .builder("zincWriterBuilder", { zincWriterBuilder.instantiate() }), .value("emberVending", emberVending), .builder("fernIndexBuilder", { fernIndexBuilder.instantiate() }), .lazy("velvetBadge", { velvetBadge.instance }), .value("nectarQuartzPanel", nectarQuartzPanel), .builder("jadeFeedBuilder", { jadeFeedBuilder.instantiate((isOpen: [Recorder.text("isOpen")], note26: Recorder.text("note26"))) }), .lazy("zincTracker", { zincTracker.instance })])
			    }
			    let probe: Probe
			    private var visits = 0
			}
			"""#, "Views/VesperLedger.swift": #"""
			import Tallying
			import Storing
			import SafeDI
			import Netting
			import ClosingProbe
			import Greeting
			import Library
			import Profile
			import Billing
			import Onboarding
			import Drawing

			@Instantiable
			final class VesperLedger: Instantiable, Probed, Sendable {
			    init(driftScreen: SendableLazilyInstantiated<DriftScreen>, sageYarrowGateway: YarrowGateway, quillApi: any QuillApi, indigoGatewayBuilder: SendableInstantiator<IndigoGateway>, sageParserBuilder: SendableInstantiator<SageParser>, zincApi: SendableLazilyInstantiated<any ZincApi>, meadowVaultBuilder: SendableInstantiator<MeadowVault>, sageHarborLedgerBuilder: SendableErasedInstantiator<(glacierToken: GlacierToken, kestrelIn: @Sendable () -> String, umberCounts: Bool), HarborLedger>?, indigoKestrelSorterBuilder: SendableInstantiator<KestrelSorter>, retries: Int = 3) {
			        self.meadowVaultBuilder = meadowVaultBuilder
			        self.quillApi = quillApi
			        self.sageParserBuilder = sageParserBuilder
			        self.indigoGatewayBuilder = indigoGatewayBuilder
			        self.indigoKestrelSorterBuilder = indigoKestrelSorterBuilder
			        self.sageHarborLedgerBuilder = sageHarborLedgerBuilder
			        self.zincApi = zincApi
			        self.driftScreen = driftScreen
			        self.sageYarrowGateway = sageYarrowGateway
			        self.retries = retries
			        self.probe = Probe("VesperLedger", [.builder("meadowVaultBuilder", { meadowVaultBuilder.instantiate() }), .value("quillApi", quillApi), .builder("sageParserBuilder", { sageParserBuilder.instantiate() }), .builder("indigoGatewayBuilder", { indigoGatewayBuilder.instantiate(Recorder.number("amberNote")) }), .builder("indigoKestrelSorterBuilder", { indigoKestrelSorterBuilder.instantiate((amberOrder: Recorder.sample("amberOrder") { AmberOrder() }, meadowUser: Recorder.sample("meadowUser") { MeadowUser() })) }), .builder("sageHarborLedgerBuilder", sageHarborLedgerBuilder.map { builder in { builder.instantiate((glacierToken: Recorder.sample("glacierToken") { GlacierToken() }, kestrelIn: { [text = Recorder.text("kestrelIn")] in text }, umberCounts: Recorder.flag("umberCounts"))) } }), .lazy("zincApi", { zincApi.instance }), .lazy("driftScreen", { driftScreen.instance }), .value("sageYarrowGateway", sageYarrowGateway), .value("retries", retries)])
			    }
			    @Received let meadowVaultBuilder: SendableInstantiator<MeadowVault>
			    @Received(fulfilledByDependencyNamed: "driftScreen", ofType: DriftScreen.self) private let quillApi: any QuillApi
			    @Instantiated private let sageParserBuilder: SendableInstantiator<SageParser>
			    @Instantiated let indigoGatewayBuilder: SendableInstantiator<IndigoGateway>
			    @Instantiated let indigoKestrelSorterBuilder: SendableInstantiator<KestrelSorter>
			    @Received(onlyIfAvailable: true) let sageHarborLedgerBuilder: SendableErasedInstantiator<(glacierToken: GlacierToken, kestrelIn: @Sendable () -> String, umberCounts: Bool), HarborLedger>?
			    @Instantiated private let zincApi: SendableLazilyInstantiated<any ZincApi>
			    @Instantiated private let driftScreen: SendableLazilyInstantiated<DriftScreen>
			    @Instantiated private let sageYarrowGateway: YarrowGateway
			    private let retries: Int
			    let probe: Probe
			}
			"""#, "Views/WillowProviding.swift": #"""
			import Onboarding
			import Greeting
			import SafeDI
			import Profile
			import Billing
			import Drawing
			import Storing
			import Tallying
			import Library
			import ClosingProbe
			import Netting

			protocol WillowProviding {}
			"""#, "WillowVault.swift": #"""
			import Billing
			import ClosingProbe
			import Greeting
			import Drawing
			import Library
			import SafeDI
			import Onboarding
			import Tallying
			import Profile
			import Netting
			import Storing

			@Instantiable(generateDependencyTree: true)
			struct WillowVault: Instantiable, EmberVending, Probed, Sendable {
			    @Instantiated(fulfilledByType: "HarborLedger") let sageHarborLedgerBuilder: SendableErasedInstantiator<(glacierToken: GlacierToken, kestrelIn: @Sendable () -> String, umberCounts: Bool), HarborLedger>
			    @Instantiated private let yarrowGateway: YarrowGateway
			    @Instantiated(fulfilledByType: "FernStore", erasedToConcreteExistential: true) let anyBirchIrisingBuilder: SendableErasedInstantiator<FernStore.ForwardedProperties, AnyBirchIrising>
			    @Instantiated private let meadowVaultBuilder: SendableInstantiator<MeadowVault>
			    @Instantiated let vesperLedgerBuilder: SendableInstantiator<VesperLedger>
			    @Instantiated let velvetServiceBuilder: SendableInstantiator<VelvetService>
			    init(velvetServiceBuilder: SendableInstantiator<VelvetService>, yarrowGateway: YarrowGateway, meadowVaultBuilder: SendableInstantiator<MeadowVault>, anyBirchIrisingBuilder: SendableErasedInstantiator<FernStore.ForwardedProperties, AnyBirchIrising>, sageHarborLedgerBuilder: SendableErasedInstantiator<(glacierToken: GlacierToken, kestrelIn: @Sendable () -> String, umberCounts: Bool), HarborLedger>, vesperLedgerBuilder: SendableInstantiator<VesperLedger>) {
			        self.sageHarborLedgerBuilder = sageHarborLedgerBuilder
			        self.yarrowGateway = yarrowGateway
			        self.anyBirchIrisingBuilder = anyBirchIrisingBuilder
			        self.meadowVaultBuilder = meadowVaultBuilder
			        self.vesperLedgerBuilder = vesperLedgerBuilder
			        self.velvetServiceBuilder = velvetServiceBuilder
			        self.probe = Probe("WillowVault", [.builder("sageHarborLedgerBuilder", { sageHarborLedgerBuilder.instantiate((glacierToken: Recorder.sample("glacierToken") { GlacierToken() }, kestrelIn: { [text = Recorder.text("kestrelIn")] in text }, umberCounts: Recorder.flag("umberCounts"))) }), .value("yarrowGateway", yarrowGateway), .builder("anyBirchIrisingBuilder", { anyBirchIrisingBuilder.instantiate((indigoIdentifier: Recorder.text("indigoIdentifier"), quartzUser: Recorder.sample("quartzUser") { QuartzUser() })) }), .builder("meadowVaultBuilder", { meadowVaultBuilder.instantiate() }), .builder("vesperLedgerBuilder", { vesperLedgerBuilder.instantiate() }), .builder("velvetServiceBuilder", { velvetServiceBuilder.instantiate() })])
			    }
			    let probe: Probe
			}
			"""#, "ZincWriter.swift": #"""
			import Billing
			import ClosingProbe
			import Drawing
			import Greeting
			import Tallying
			import Library
			import Profile
			import Onboarding
			import Netting
			import SafeDI
			import Storing

			@Instantiable
			final class ZincWriter: Instantiable, Probed {
			    init(echoProvidingBuilder: SendableErasedInstantiator<MeadowUser, any EchoProviding>?, emberVending: any EmberVending, thistlePanelBuilder: ErasedInstantiator<Bool, ThistlePanel>, cobaltGateway: any LinenApi) {
			        self.cobaltGateway = cobaltGateway
			        self.echoProvidingBuilder = echoProvidingBuilder
			        self.emberVending = emberVending
			        self.thistlePanelBuilder = thistlePanelBuilder
			        self.probe = Probe("ZincWriter", [.value("cobaltGateway", cobaltGateway), .builder("echoProvidingBuilder", echoProvidingBuilder.map { builder in { builder.instantiate(Recorder.sample("meadowUser") { MeadowUser() }) } }), .value("emberVending", emberVending), .builder("thistlePanelBuilder", { thistlePanelBuilder.instantiate(Recorder.flag("counts2")) })])
			    }
			    @Instantiated let cobaltGateway: any LinenApi
			    @Received(onlyIfAvailable: true) let echoProvidingBuilder: SendableErasedInstantiator<MeadowUser, any EchoProviding>?
			    @Received let emberVending: any EmberVending
			    @Instantiated(fulfilledByType: "ThistlePanel") let thistlePanelBuilder: ErasedInstantiator<Bool, ThistlePanel>
			    let probe: Probe
			    private var visits = 0
			}
			"""#]),
	],
]

/// The source of the closing run's `ClosingProbe` module.
let closingProbeSource = #"""
// Records what the types of a drawn graph receive, when they are created and when they are released.
// A drawn program runs on one thread, so nothing here is locked.

/// A drawn type, or an eraser around one.
public protocol Probed {
    var probe: Probe { get }
}

/// One thing a type received.
public struct Field {
    enum Kind {
        case value(Any?)
        case action(String, (() -> Any?)?)
    }

    let label: String
    let kind: Kind
    /// The builder or lazy value itself, which is an object of SafeDI's.
    var holder: AnyObject?

    public static func value(_ label: String, _ value: Any?) -> Field {
        Field(label: label, kind: .value(value))
    }

    /// A builder: the walk calls it. `nil` for a builder that is `nil`.
    public static func builder(_ label: String, _ call: (() -> Any?)?) -> Field {
        Field(label: label, kind: .action("()", call))
    }

    public static func builder(_ label: String, of holder: AnyObject?, _ call: (() -> Any?)?) -> Field {
        Field(label: label, kind: .action("()", call), holder: holder)
    }

    public static func lazy(_ label: String, of holder: AnyObject?, _ read: (() -> Any?)?) -> Field {
        Field(label: label, kind: .action(".instance", read), holder: holder)
    }

    public static func lazy(_ label: String, _ read: (() -> Any?)?) -> Field {
        Field(label: label, kind: .action(".instance", read))
    }

    public static func closure(_ label: String, _ call: (() -> Any?)?) -> Field {
        Field(label: label, kind: .action("{}", call))
    }
}

/// Held by one created instance (by every copy of it, for a struct), so its lifetime is the instance’s.
public final class Probe: @unchecked Sendable {
    public init(_ type: String, _ fields: [Field] = []) {
        self.type = type
        self.fields = fields
        id = Recorder.created(type)
        stand = Recorder.standIn
    }

    deinit {
        Recorder.instances[id].released = Recorder.step
    }

    let id: Int
    let type: String
    var fields: [Field]
    /// The place a stand-in was handed in at. Nil for an instance SafeDI’s code created.
    var stand: String?
    var isGiven = false
}

/// What a builder answered whose forwarded values the walk could not supply.
struct NoSample {}

public enum Recorder {
    struct Instance {
        let type: String
        let created: Int
        var released: Int?
        var stand: Bool
        var number: Int?
    }

    nonisolated(unsafe) static var instances = [Instance]()
    nonisolated(unsafe) static var step = 0
    nonisolated(unsafe) static var standIn: String?
    nonisolated(unsafe) static var cache = [String: Any]()
    nonisolated(unsafe) static var marks = [String]()
    nonisolated(unsafe) static var foreign = [(object: Weak, probe: Probe)]()

    struct Weak {
        weak var object: AnyObject?
    }

    static func created(_ type: String) -> Int {
        instances.append(Instance(type: type, created: step, released: nil, stand: standIn != nil, number: nil))
        return instances.count - 1
    }

    // MARK: values the walk forwards

    public static func text(_ label: String) -> String { "\(label)@\(step)" }
    public static func number(_ label: String) -> Int { step * 100 + label.utf8.reduce(0) { ($0 + Int($1)) % 100 } }
    /// Mixed from the label and the step, so that two flags of one call differ in every other call.
    public static func flag(_ label: String) -> Bool {
        var mixed = "\(label)@\(step)".utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
        // Without this the last characters, the step, hardly reach the bit that is read.
        mixed = (mixed ^ (mixed >> 33)) &* 0xff51_afd7_ed55_8ccd
        return (mixed >> 33) & 1 == 1
    }

    /// The first instance of the type the walk met, or a stand-in.
    public static func known<T>(_ type: String) -> T? {
        if let met = known[type] as? T { return met }
        return makers[type].flatMap { make in shared("any " + type, make) as? T }
    }

    /// The driver's functions that make a stand-in, by type.
    nonisolated(unsafe) public static var makers = [String: () -> Any]()
    nonisolated(unsafe) static var known = [String: Any]()

    // MARK: stand-ins

    /// A value handed to SafeDI’s code from outside, which the walk names by its place and does not enter.
    public static func sample<T>(_ place: String, _ make: () -> T) -> T {
        let outer = standIn
        standIn = outer ?? "\(place)@\(step)"
        defer { standIn = outer }
        return make()
    }

    /// One stand-in per type, for what stand-ins themselves need.
    public static func shared<T>(_ type: String, _ make: () -> T) -> T {
        if let held = cache[type], let made = held as? T { return made }
        if making.contains(type) { return blank() }
        making.insert(type)
        let made = sample("shared", make)
        making.remove(type)
        cache[type] = made
        return made
    }

    nonisolated(unsafe) static var making = Set<String>()

    /// Two types may each need the other in their initializers. The walk never enters a stand-in’s own needs, so
    /// nothing reads this value: its references are null, which Swift retains and releases without effect.
    private static func blank<T>() -> T {
        withUnsafeTemporaryAllocation(byteCount: MemoryLayout<T>.stride, alignment: MemoryLayout<T>.alignment) { memory in
            memory.initializeMemory(as: UInt8.self, repeating: 0)
            return memory.baseAddress!.assumingMemoryBound(to: T.self).pointee
        }
    }

    /// What an override answers: a stand-in that holds the arguments the override was handed.
    public static func given<T>(_ place: String, _ fields: [Field], _ make: () -> T) -> T {
        let made = sample(place, make)
        if let probe = probe(of: made) {
            probe.stand = place
            probe.fields = fields
            probe.isGiven = true
            instances[probe.id].stand = false
        }
        return made
    }

    public static func mark(_ place: String) { marks.append(place) }

    /// For a type of another framework, which cannot hold a probe.
    public static func register(_ object: AnyObject, _ type: String, _ fields: [Field]) {
        foreign.append((Weak(object: object), Probe(type, fields)))
    }

    static func probe(of value: Any) -> Probe? {
        if let probed = value as? any Probed { return probed.probe }
        guard type(of: value) is AnyClass else { return nil }
        let object = value as AnyObject
        return foreign.last { $0.object.object === object }?.probe
    }

    /// Which builders and lazy values the walk met, by the field that held them. Weak, unless the pass keeps them alive.
    nonisolated(unsafe) static var holders = [ObjectIdentifier: (object: Weak, number: Int)]()
    nonisolated(unsafe) static var held = [(field: String, number: Int)]()
    nonisolated(unsafe) static var kept = [AnyObject?]()
    nonisolated(unsafe) static var keeps = false
    nonisolated(unsafe) static var holderCount = 0

    static func met(_ holder: AnyObject, _ field: String) {
        let key = ObjectIdentifier(holder)
        if let known = holders[key], known.object.object === holder {
            held.append((field, known.number))
        } else {
            holderCount += 1
            holders[key] = (Weak(object: holder), holderCount)
            held.append((field, holderCount))
        }
        if keeps { kept.append(holder) }
    }

    /// The planted faults count in the first pass only.
    static func hitNow() {
        if !keeps { print("{\"hit\": 1}") }
    }

    static func nextStep() {
        foreign.removeAll { $0.object.object == nil }
        step += 1
    }

    /// Says that a planted fault ran and mattered: `old` was not nil, and not the same instance as `new`.
    public static func hit(_ old: Any?, _ new: Any? = nil) {
        guard let old else { return }
        if let new, let first = probe(of: old), let second = probe(of: new), first === second { return }
        hitNow()
    }

    /// Whether a planted fault runs for the first time in this pass.
    public static func first(_ place: String) -> Bool { places.insert(place).inserted }
    nonisolated(unsafe) static var places = Set<String>()

    /// A planted fault that keeps handing out the first value it saw. It mattered once a later one is another.
    public static func stale<Value>(_ place: String, _ value: Value) -> Value {
        guard let first = firsts[place] as? Value else {
            firsts[place] = value
            return value
        }
        if String(describing: first) != String(describing: value) { hitNow() }
        return first
    }
    nonisolated(unsafe) static var firsts: [String: Any] = [:]

    /// A planted fault that creates a lazy value too early. It mattered if the first read came in a later step, or never.
    public final class Early: @unchecked Sendable {
        public init() {}
        private let made = Recorder.step
        private var isRead = false

        public func read() {
            if !isRead, Recorder.step > made { hitNow() }
            isRead = true
        }

        deinit {
            if !isRead { hitNow() }
        }
    }

    /// A planted fault that holds a value too long. It mattered if this was the last thing that held it.
    public final class Held: @unchecked Sendable {
        public init(_ value: Any) {
            self.value = value
            id = Recorder.probe(of: value)?.id
        }

        private var value: Any?
        private let id: Int?
        private let run = Recorder.runs

        deinit {
            let wasReleased = run != Recorder.runs || id.map { Recorder.instances[$0].released != nil } ?? true
            value = nil
            if !wasReleased, let id, Recorder.instances[id].released != nil { hitNow() }
        }
    }

    nonisolated(unsafe) static var runs = 0

    // MARK: the walk

    /// Creates a value, walks everything it reaches in a fixed order, releases it, and prints the record as one line.
    public static func run(_ name: String, _ make: () -> Any) {
        // Runs that an earlier start of the program finished or crashed in.
        if let skipped = getenv("CLOSING_SKIP"), String(cString: skipped).split(separator: "\n").contains(Substring(name)) { return }
        print("{\"start\": \(quoted(name))}")
        flush()
        let limit = getenv("CLOSING_ACTIONS").flatMap { Int(String(cString: $0)) } ?? 1000
        keeps = false
        let (lines, cut) = pass(make, limit)
        let fields = held
        let created = instances.filter { !$0.stand }
        let rows = created.map { "[\(quoted($0.type)), \($0.number ?? -1), \($0.created), \($0.released ?? -1)]" }
        // The same walk again, now holding on to each builder, and letting go of them one at a time at the end, from the
        // first and then from the last. What only a builder keeps alive is released when that builder is.
        var ends = [String]()
        keeps = true
        for backwards in [false, true] {
            let (again, _) = pass(make, limit, backwards)
            guard again == lines else { continue }
            ends.append("[" + instances.filter { !$0.stand }.map { "\($0.released ?? -1)" }.joined(separator: ", ") + "]")
        }
        keeps = false
        let holders = fields.map { "[\(quoted($0.field)), \($0.number)]" }
        print("{\"run\": \(quoted(name)), \"cut\": \(cut), \"lines\": [\(lines.map(quoted).joined(separator: ", "))], \"instances\": [\(rows.joined(separator: ", "))], \"holders\": [\(holders.joined(separator: ", "))], \"ends\": [\(ends.joined(separator: ", "))]}")
        flush()
    }

    private static func pass(_ make: () -> Any, _ limit: Int, _ backwards: Bool = false) -> ([String], Bool) {
        step = 0
        runs += 1
        instances = []; cache = [:]; marks = []; foreign = []; known = [:]
        places = []; firsts = [:]; holders = [:]; held = []; kept = []; holderCount = 0
        var lines = [String]()
        var results: [Any?] = [make()]
        var cut = false
        walk(&results, &lines, &cut, limit)
        known = [:]
        cache = [:]
        for index in results.indices {
            nextStep()
            results[index] = nil
        }
        for index in backwards ? Array(kept.indices.reversed()) : Array(kept.indices) {
            nextStep()
            kept[index] = nil
        }
        nextStep()
        nextStep()
        return (lines, cut)
    }

    private struct Action {
        let name: String
        let call: () -> Any?
        let isBuilder: Bool
    }

    private static func walk(_ results: inout [Any?], _ lines: inout [String], _ cut: inout Bool, _ limit: Int) {
        var count = 0
        var actions = [Action]()
        var waiting = [(name: String, probe: Probe)]()

        func described(_ value: Any?) -> String {
            guard let value else { return "nil" }
            if let probe = probe(of: value) {
                if let number = instances[probe.id].number { return "\(probe.type)#\(number)" }
                if let stand = probe.stand, !probe.isGiven { return "\(probe.type) from \(stand)" }
                count += 1
                instances[probe.id].number = count
                let name = "\(probe.type)#\(count)"
                if !probe.isGiven, known[probe.type] == nil { known[probe.type] = value }
                waiting.append((name, probe))
                return probe.isGiven ? "\(name) from \(probe.stand ?? "")" : name
            }
            if value is NoSample { return "not called" }
            let mirror = Mirror(reflecting: value)
            switch mirror.displayStyle {
            case .optional:
                return mirror.children.first.map { described($0.value) } ?? "nil"
            case .tuple:
                return "(" + mirror.children.map { described($0.value) }.joined(separator: ", ") + ")"
            default:
                if value is String || value is Int || value is Bool || value is Double || value is [String] || value is [String: Int] || value is [Int] {
                    return "\(value)"
                }
                if mirror.displayStyle == .enum { return ".\(value)" }
                return "some \(type(of: value))"
            }
        }

        func enter() {
            while !waiting.isEmpty {
                let (name, probe) = waiting.removeFirst()
                for field in probe.fields {
                    if let holder = field.holder { met(holder, "\(name).\(field.label)") }
                    switch field.kind {
                    case let .value(value):
                        lines.append("\(name).\(field.label) = \(described(value))")
                    case let .action(suffix, call):
                        if let call {
                            actions.append(Action(name: "\(name).\(field.label)\(suffix)", call: call, isBuilder: suffix == "()"))
                        } else {
                            lines.append("\(name).\(field.label) = nil")
                        }
                    }
                }
            }
        }

        func perform(_ action: Action, again: Bool) {
            nextStep()
            marks = []
            let result = action.call()
            results.append(result)
            lines.append("\(action.name)\(again ? " again" : "") = \(described(result))\(marks.isEmpty ? "" : " marked \(marks)")")
        }

        lines.append("root = \(described(results[0]))")
        enter()
        var next = 0
        while next < actions.count, next < limit {
            perform(actions[next], again: false)
            enter()
            next += 1
        }
        cut = next < actions.count
        // A builder makes a new instance each time it is called.
        for action in actions.prefix(60).filter(\.isBuilder).prefix(12) {
            perform(action, again: true)
            enter()
        }
    }

    private static func quoted(_ text: String) -> String {
        "\"" + text.replacingOccurrences("\\", "\\\\").replacingOccurrences("\"", "\\\"") + "\""
    }
}

private extension String {
    func replacingOccurrences(_ old: Character, _ new: String) -> String {
        reduce(into: "") { $1 == old ? $0.append(new) : $0.append($1) }
    }
}

#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

private func flush() {
    fflush(nil)
}
"""#
