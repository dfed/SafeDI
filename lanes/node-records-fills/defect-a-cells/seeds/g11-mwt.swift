// module: Lib package: shop
import SafeDI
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
@Instantiable(generateMock: true)
public final class FeaturePanel: Instantiable, @unchecked Sendable {
    public init(holeApi: any HoleApi, token: Token?) { self.holeApi = holeApi; self.token = token; }
    @Instantiated let holeApi: any HoleApi
    @Received(onlyIfAvailable: true) let token: Token?
}
@Instantiable(generateDependencyTree: true)
public final class FeatureSeam: Instantiable, @unchecked Sendable {
    public init(session: Session, featurePanel: FeaturePanel) { self.session = session; self.featurePanel = featurePanel; }
    @Received let session: Session
    @Instantiated let featurePanel: FeaturePanel
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init(token: Token?, session: Session?) { self.token = token; self.session = session; }
    @Received(onlyIfAvailable: true) let token: Token?
    @Received(onlyIfAvailable: true) let session: Session?
}
@Instantiable
public final class WidgetStep: Instantiable, @unchecked Sendable {
    public init(widgetBuilder: SendableInstantiator<Widget>) { self.widgetBuilder = widgetBuilder; }
    @Instantiated let widgetBuilder: SendableInstantiator<Widget>
}
@Instantiable(generateMock: true)
public final class Widget: Instantiable, @unchecked Sendable {
    public init(token: Token, widgetPart: WidgetPart, gadget: any GadgetApi, widgetStep: WidgetStep) { self.token = token; self.widgetPart = widgetPart; self.gadget = gadget; self.widgetStep = widgetStep; }
    @Instantiated let token: Token
    @Instantiated let widgetPart: WidgetPart
    @Instantiated let gadget: any GadgetApi
    @Instantiated let widgetStep: WidgetStep
}
// module: Kit package: shop
import SafeDI
import Lib
public protocol KitPartApi: Sendable {}
@Instantiable(fulfillingAdditionalTypes: [GadgetApi.self], generateMock: .public)
public final class KitGadget: Instantiable, GadgetApi, @unchecked Sendable {
    init(kitPart: any KitPartApi) { self.kitPart = kitPart; }
    @Instantiated let kitPart: any KitPartApi
}
// module: App package: shop
import SafeDI
import Lib
import Kit
@Instantiable(fulfillingAdditionalTypes: [HoleApi.self])
public final class HoleImpl: Instantiable, HoleApi, @unchecked Sendable {
    public init(token: Token?) { self.token = token; }
    @Received(onlyIfAvailable: true) let token: Token?
}
@Instantiable(isRoot: true)
public final class AppRoot: Instantiable, @unchecked Sendable {
    public init(session: Session, featureSeamBuilder: SendableInstantiator<FeatureSeam>) { self.session = session; self.featureSeamBuilder = featureSeamBuilder; }
    @Instantiated let session: Session
    @Instantiated let featureSeamBuilder: SendableInstantiator<FeatureSeam>
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public init(session: Session, widget: Widget) { self.session = session; self.widget = widget; }
    @Instantiated let session: Session
    @Instantiated let widget: Widget
}
