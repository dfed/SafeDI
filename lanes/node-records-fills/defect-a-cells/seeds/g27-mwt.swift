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
@Instantiable(generateDependencyTree: true, generateMock: true)
public final class FeatureSeam: Instantiable, @unchecked Sendable {
    public init(session: Session?, featurePanelBuilder: Instantiator<FeaturePanel>, seamHoleApi: any HoleApi) { self.session = session; self.featurePanelBuilder = featurePanelBuilder; self.seamHoleApi = seamHoleApi; }
    @Received(onlyIfAvailable: true) let session: Session?
    @Instantiated let featurePanelBuilder: Instantiator<FeaturePanel>
    @Instantiated let seamHoleApi: any HoleApi
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init(token: Token?) { self.token = token; }
    @Received(onlyIfAvailable: true) let token: Token?
}
@Instantiable
public final class WidgetStep: Instantiable, @unchecked Sendable {
    public init(widgetBuilder: Instantiator<Widget>) { self.widgetBuilder = widgetBuilder; }
    @Instantiated let widgetBuilder: Instantiator<Widget>
}
@Instantiable(generateMock: true)
public final class Widget: Instantiable, @unchecked Sendable {
    public init(widgetPart: LazilyInstantiated<WidgetPart>, gadget: any GadgetApi, token: Token, widgetStep: WidgetStep) { self.widgetPart = widgetPart; self.gadget = gadget; self.token = token; self.widgetStep = widgetStep; }
    @Instantiated let widgetPart: LazilyInstantiated<WidgetPart>
    @Instantiated let gadget: any GadgetApi
    @Instantiated let token: Token
    @Instantiated let widgetStep: WidgetStep
}
// module: Kit package: shop
import SafeDI
import Lib
public protocol KitPartApi: Sendable {}
@Instantiable(fulfillingAdditionalTypes: [GadgetApi.self], generateMock: .public)
public final class KitGadget: Instantiable, GadgetApi, @unchecked Sendable {
    init(kitPart: any KitPartApi, token: Token?) { self.kitPart = kitPart; self.token = token; }
    @Instantiated let kitPart: any KitPartApi
    @Received(onlyIfAvailable: true) let token: Token?
}
// module: App package: other
import SafeDI
import Lib
import Kit
@Instantiable(fulfillingAdditionalTypes: [HoleApi.self])
public final class HoleImpl: Instantiable, HoleApi, @unchecked Sendable {
    public init(token: Token?) { self.token = token; }
    @Received(onlyIfAvailable: true) let token: Token?
}
@Instantiable(fulfillingAdditionalTypes: [KitPartApi.self])
public final class KitPartImpl: Instantiable, KitPartApi, @unchecked Sendable {
    public init() {  }
}
@Instantiable(isRoot: true, generateMock: true)
public final class AppRoot: Instantiable, @unchecked Sendable {
    public init(session: Session, featureSeamBuilder: Instantiator<FeatureSeam>) { self.session = session; self.featureSeamBuilder = featureSeamBuilder; }
    @Instantiated let session: Session
    @Instantiated let featureSeamBuilder: Instantiator<FeatureSeam>
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public init(widget: Widget, featureSeam: FeatureSeam) { self.widget = widget; self.featureSeam = featureSeam; }
    @Instantiated let widget: Widget
    @Instantiated let featureSeam: FeatureSeam
}
@Instantiable(generateMock: true)
public final class AppHub: Instantiable, @unchecked Sendable {
    public init(appScreen: AppScreen, widgetBuilder: Instantiator<Widget>) { self.appScreen = appScreen; self.widgetBuilder = widgetBuilder; }
    @Instantiated let appScreen: AppScreen
    @Instantiated let widgetBuilder: Instantiator<Widget>
}
