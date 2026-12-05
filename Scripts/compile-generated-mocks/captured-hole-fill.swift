// module: Lib package: shop
import SafeDI
public enum LeafCount { nonisolated(unsafe) public static var calls = 0 }
@Instantiable(generateMock: true)
public final class Leaf: Instantiable, @unchecked Sendable {
    public init(leafPart: LeafPart) { self.leafPart = leafPart; LeafCount.calls += 1; call = LeafCount.calls }
    public let call: Int
    @Instantiated let leafPart: LeafPart
}
public enum ReadLeafCount { nonisolated(unsafe) public static var calls = 0 }
@Instantiable
public final class ReadLeaf: Instantiable, @unchecked Sendable {
    public init(token: Token?) { self.token = token; ReadLeafCount.calls += 1; call = ReadLeafCount.calls }
    public let call: Int
    @Received(onlyIfAvailable: true) let token: Token?
}
public enum ScreenCount { nonisolated(unsafe) public static var calls = 0 }
@Instantiable(generateMock: true)
public final class Screen: Instantiable, @unchecked Sendable {
    public init(screenBuilder: Instantiator<Screen>, readLeaf: ReadLeaf, token: Token, leaf: Leaf) { self.screenBuilder = screenBuilder; self.readLeaf = readLeaf; self.token = token; self.leaf = leaf; ScreenCount.calls += 1; call = ScreenCount.calls }
    public let call: Int
    @Instantiated let screenBuilder: Instantiator<Screen>
    @Instantiated let readLeaf: ReadLeaf
    @Instantiated let token: Token
    @Instantiated let leaf: Leaf
}
public enum LeafHostCount { nonisolated(unsafe) public static var calls = 0 }
@Instantiable(generateMock: true)
public final class LeafHost: Instantiable, @unchecked Sendable {
    public init(leaf: Leaf) { self.leaf = leaf; LeafHostCount.calls += 1; call = LeafHostCount.calls }
    public let call: Int
    @Instantiated let leaf: Leaf
}
public enum LeafPartCount { nonisolated(unsafe) public static var calls = 0 }
@Instantiable
public final class LeafPart: Instantiable, @unchecked Sendable {
    public init() {  LeafPartCount.calls += 1; call = LeafPartCount.calls }
    public let call: Int
}
public protocol HoleApi: Sendable {}
public protocol GadgetApi: Sendable {}
@Instantiable
public final class Session: Instantiable, @unchecked Sendable {
    public init() {  }
}
@Instantiable
public final class Token: Instantiable, @unchecked Sendable {
    public init() {  }
}
@Instantiable
public final class FeaturePanel: Instantiable, @unchecked Sendable {
    public init(holeApi: any HoleApi) { self.holeApi = holeApi; }
    @Instantiated let holeApi: any HoleApi
}
@Instantiable(generateDependencyTree: true)
public final class FeatureSeam: Instantiable, @unchecked Sendable {
    public init(featurePanel: LazilyInstantiated<FeaturePanel>, token: Token, seamHoleApi: any HoleApi) { self.featurePanel = featurePanel; self.token = token; self.seamHoleApi = seamHoleApi; }
    @Instantiated let featurePanel: LazilyInstantiated<FeaturePanel>
    @Instantiated let token: Token
    @Instantiated let seamHoleApi: any HoleApi
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init(token: Token?) { self.token = token; }
    @Received(onlyIfAvailable: true) let token: Token?
}
@Instantiable(generateMock: true)
public final class Widget: Instantiable, @unchecked Sendable {
    public init(widgetPart: LazilyInstantiated<WidgetPart>, gadget: any GadgetApi) { self.widgetPart = widgetPart; self.gadget = gadget; }
    @Instantiated let widgetPart: LazilyInstantiated<WidgetPart>
    @Instantiated let gadget: any GadgetApi
}
public protocol PlugApi: Sendable {}
@Instantiable(generateMock: .public)
public final class Plug: Instantiable, @unchecked Sendable {
    init(plugApi: any PlugApi) { self.plugApi = plugApi; }
    @Instantiated let plugApi: any PlugApi
}
// module: App package: shop
import SafeDI
import Lib
@Instantiable(fulfillingAdditionalTypes: [HoleApi.self])
public final class HoleImpl: Instantiable, HoleApi, @unchecked Sendable {
    public init(session: Session?) { self.session = session; }
    @Received(onlyIfAvailable: true) let session: Session?
}
@Instantiable(fulfillingAdditionalTypes: [GadgetApi.self])
public final class GadgetImpl: Instantiable, GadgetApi, @unchecked Sendable {
    public init() {  }
}
@Instantiable(isRoot: true)
public final class AppRoot: Instantiable, @unchecked Sendable {
    public init(session: Session, featureSeamBuilder: Instantiator<FeatureSeam>) { self.session = session; self.featureSeamBuilder = featureSeamBuilder; }
    @Instantiated let session: Session
    @Instantiated let featureSeamBuilder: Instantiator<FeatureSeam>
}
public protocol GizmoApi: Sendable {}
@Instantiable(generateMock: true)
public final class Gizmo: Instantiable, GizmoApi, @unchecked Sendable {
    public init(session: Session) { self.session = session; }
    @Received let session: Session
}
public enum AnyGizmoCount { nonisolated(unsafe) public static var calls = 0 }
public struct AnyGizmo: @unchecked Sendable {
    public init(_ value: Gizmo) { AnyGizmoCount.calls += 1; self.value = value; self.call = AnyGizmoCount.calls }
    public let value: Gizmo
    public let call: Int
}
@Instantiable(generateMock: true)
public final class GizmoHost: Instantiable, @unchecked Sendable {
    public init(anyGizmoBuilder: ErasedInstantiator<(), AnyGizmo>) { self.anyGizmoBuilder = anyGizmoBuilder; }
    @Instantiated(fulfilledByType: "Gizmo", erasedToConcreteExistential: true) let anyGizmoBuilder: ErasedInstantiator<(), AnyGizmo>
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public init(session: Session, widget: Widget) { self.session = session; self.widget = widget; }
    @Instantiated let session: Session
    @Instantiated let widget: Widget
}
@Instantiable(fulfillingAdditionalTypes: [PlugApi.self])
public final class PlugImpl: Instantiable, PlugApi, @unchecked Sendable {
    public init() {  }
}
@Instantiable
public final class WidgetHolder: Instantiable, @unchecked Sendable {
    public init(plug: Plug, widget: Widget) { self.plug = plug; self.widget = widget; }
    @Instantiated let plug: Plug
    @Instantiated let widget: Widget
}
@Instantiable(generateMock: true)
public final class HolderHost: Instantiable, @unchecked Sendable {
    public init(widgetHolderBuilder: Instantiator<WidgetHolder>) { self.widgetHolderBuilder = widgetHolderBuilder; }
    @Instantiated let widgetHolderBuilder: Instantiator<WidgetHolder>
}
@Instantiable(generateMock: true)
public final class HolderSibling: Instantiable, @unchecked Sendable {
    public init(widgetHolder: WidgetHolder) { self.widgetHolder = widgetHolder; }
    @Instantiated let widgetHolder: WidgetHolder
}
@Instantiable
public final class RingInner: Instantiable, @unchecked Sendable {
    public init(plug: Plug) { self.plug = plug; }
    @Instantiated let plug: Plug
}
@Instantiable
public final class RingStep: Instantiable, @unchecked Sendable {
    public init(ringBuilder: SendableInstantiator<Ring>) { self.ringBuilder = ringBuilder; }
    @Instantiated let ringBuilder: SendableInstantiator<Ring>
}
@Instantiable
public final class Ring: Instantiable, @unchecked Sendable {
    public init(ringStep: RingStep, ringInner: RingInner) { self.ringStep = ringStep; self.ringInner = ringInner; }
    @Instantiated let ringStep: RingStep
    @Instantiated let ringInner: RingInner
}
@Instantiable(generateMock: true)
public final class RingHost: Instantiable, @unchecked Sendable {
    public init(ring: Ring) { self.ring = ring; }
    @Instantiated let ring: Ring
}
