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
    public init(holeApi: any HoleApi) { self.holeApi = holeApi; }
    @Instantiated let holeApi: any HoleApi
}
@Instantiable(generateDependencyTree: true)
public final class FeatureSeam: Instantiable, @unchecked Sendable {
    public init(session: Session?, featurePanel: LazilyInstantiated<FeaturePanel>, token: Token) { self.session = session; self.featurePanel = featurePanel; self.token = token; }
    @Received(onlyIfAvailable: true) let session: Session?
    @Instantiated let featurePanel: LazilyInstantiated<FeaturePanel>
    @Instantiated let token: Token
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init(session: Session?) { self.session = session; }
    @Received(onlyIfAvailable: true) let session: Session?
}
@Instantiable(generateMock: true)
public final class Widget: Instantiable, @unchecked Sendable {
    public init(token: Token, widgetPart: LazilyInstantiated<WidgetPart>, gadget: any GadgetApi) { self.token = token; self.widgetPart = widgetPart; self.gadget = gadget; }
    @Instantiated let token: Token
    @Instantiated let widgetPart: LazilyInstantiated<WidgetPart>
    @Instantiated let gadget: any GadgetApi
}
// module: Kit package: shop
import SafeDI
import Lib
public protocol KitPartApi: Sendable {}
@Instantiable(fulfillingAdditionalTypes: [GadgetApi.self], generateMock: .public)
public final class KitGadget: Instantiable, GadgetApi, @unchecked Sendable {
    init(token: Token?, kitPart: any KitPartApi) { self.token = token; self.kitPart = kitPart; }
    @Received(onlyIfAvailable: true) let token: Token?
    @Instantiated let kitPart: any KitPartApi
}
// module: App package: shop
import SafeDI
import Lib
import Kit
@Instantiable(fulfillingAdditionalTypes: [HoleApi.self])
public final class HoleImpl: Instantiable, HoleApi, @unchecked Sendable {
    public init() {  }
}
@Instantiable(isRoot: true)
public final class AppRoot: Instantiable, @unchecked Sendable {
    public init(session: Session, featureSeamBuilder: Instantiator<FeatureSeam>) { self.session = session; self.featureSeamBuilder = featureSeamBuilder; }
    @Instantiated let session: Session
    @Instantiated let featureSeamBuilder: Instantiator<FeatureSeam>
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public init(session: Session, widget: Widget, featureSeamBuilder: Instantiator<FeatureSeam>) { self.session = session; self.widget = widget; self.featureSeamBuilder = featureSeamBuilder; }
    @Instantiated let session: Session
    @Instantiated let widget: Widget
    @Instantiated let featureSeamBuilder: Instantiator<FeatureSeam>
}
@Instantiable(generateMock: true)
public final class AppHub: Instantiable, @unchecked Sendable {
    public init(appScreen: AppScreen, widget: Widget) { self.appScreen = appScreen; self.widget = widget; }
    @Instantiated let appScreen: AppScreen
    @Instantiated let widget: Widget
}
