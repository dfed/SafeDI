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
    public init(featurePanel: LazilyInstantiated<FeaturePanel>, token: Token) { self.featurePanel = featurePanel; self.token = token; }
    @Instantiated let featurePanel: LazilyInstantiated<FeaturePanel>
    @Instantiated let token: Token
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init(token: Token?, session: Session?) { self.token = token; self.session = session; }
    @Received(onlyIfAvailable: true) let token: Token?
    @Received(onlyIfAvailable: true) let session: Session?
}
@Instantiable
public final class WidgetStep: Instantiable, @unchecked Sendable {
    public init(widgetBuilder: Instantiator<Widget>) { self.widgetBuilder = widgetBuilder; }
    @Instantiated let widgetBuilder: Instantiator<Widget>
}
@Instantiable(generateMock: true)
public final class Widget: Instantiable, @unchecked Sendable {
    public init(widgetPart: WidgetPart, gadget: any GadgetApi, widgetStep: WidgetStep) { self.widgetPart = widgetPart; self.gadget = gadget; self.widgetStep = widgetStep; }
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
    init(kitPart: LazilyInstantiated<any KitPartApi>) { self.kitPart = kitPart; }
    @Instantiated let kitPart: LazilyInstantiated<any KitPartApi>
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
@Instantiable(isRoot: true, generateMock: true)
public final class AppRoot: Instantiable, @unchecked Sendable {
    public init(session: Session, featureSeamBuilder: Instantiator<FeatureSeam>) { self.session = session; self.featureSeamBuilder = featureSeamBuilder; }
    @Instantiated let session: Session
    @Instantiated let featureSeamBuilder: Instantiator<FeatureSeam>
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public init(token: Token, widget: Widget, featureSeamBuilder: Instantiator<FeatureSeam>) { self.token = token; self.widget = widget; self.featureSeamBuilder = featureSeamBuilder; }
    @Instantiated let token: Token
    @Instantiated let widget: Widget
    @Instantiated let featureSeamBuilder: Instantiator<FeatureSeam>
}
