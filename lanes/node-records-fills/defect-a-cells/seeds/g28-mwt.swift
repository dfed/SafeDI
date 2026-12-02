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
@Instantiable
public final class FeaturePanel: Instantiable, @unchecked Sendable {
    public init(holeApi: any HoleApi, token: Token?) { self.holeApi = holeApi; self.token = token; }
    @Instantiated let holeApi: any HoleApi
    @Received(onlyIfAvailable: true) let token: Token?
}
@Instantiable(generateDependencyTree: true)
public final class FeatureSeam: Instantiable, @unchecked Sendable {
    public init(session: Session?, featurePanelBuilder: SendableInstantiator<FeaturePanel>, seamHoleApi: any HoleApi) { self.session = session; self.featurePanelBuilder = featurePanelBuilder; self.seamHoleApi = seamHoleApi; }
    @Received(onlyIfAvailable: true) let session: Session?
    @Instantiated let featurePanelBuilder: SendableInstantiator<FeaturePanel>
    @Instantiated let seamHoleApi: any HoleApi
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init() {  }
}
@Instantiable(generateMock: true)
public final class Widget: Instantiable, @unchecked Sendable {
    public init(widgetPart: SendableLazilyInstantiated<WidgetPart>, gadget: any GadgetApi, token: Token) { self.widgetPart = widgetPart; self.gadget = gadget; self.token = token; }
    @Instantiated let widgetPart: SendableLazilyInstantiated<WidgetPart>
    @Instantiated let gadget: any GadgetApi
    @Instantiated let token: Token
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
// module: App package: other
import SafeDI
import Lib
import Kit
@Instantiable(fulfillingAdditionalTypes: [HoleApi.self])
public final class HoleImpl: Instantiable, HoleApi, @unchecked Sendable {
    public init() {  }
}
@Instantiable(isRoot: true)
public final class AppRoot: Instantiable, @unchecked Sendable {
    public init(session: Session, featureSeamBuilder: SendableInstantiator<FeatureSeam>) { self.session = session; self.featureSeamBuilder = featureSeamBuilder; }
    @Instantiated let session: Session
    @Instantiated let featureSeamBuilder: SendableInstantiator<FeatureSeam>
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public init(token: Token, widget: Widget, featureSeam: FeatureSeam) { self.token = token; self.widget = widget; self.featureSeam = featureSeam; }
    @Instantiated let token: Token
    @Instantiated let widget: Widget
    @Instantiated let featureSeam: FeatureSeam
}
@Instantiable(generateMock: true)
public final class AppHub: Instantiable, @unchecked Sendable {
    public init(appScreen: AppScreen, widgetBuilder: SendableInstantiator<Widget>) { self.appScreen = appScreen; self.widgetBuilder = widgetBuilder; }
    @Instantiated let appScreen: AppScreen
    @Instantiated let widgetBuilder: SendableInstantiator<Widget>
}
