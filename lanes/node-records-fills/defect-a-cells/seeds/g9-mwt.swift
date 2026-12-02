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
    public init(featurePanel: FeaturePanel) { self.featurePanel = featurePanel; }
    @Instantiated let featurePanel: FeaturePanel
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init(token: Token?) { self.token = token; }
    @Received(onlyIfAvailable: true) let token: Token?
}
@Instantiable(generateMock: true)
public final class Widget: Instantiable, @unchecked Sendable {
    public init(widgetPartBuilder: SendableInstantiator<WidgetPart>, gadget: any GadgetApi, token: SendableLazilyInstantiated<Token>) { self.widgetPartBuilder = widgetPartBuilder; self.gadget = gadget; self.token = token; }
    @Instantiated let widgetPartBuilder: SendableInstantiator<WidgetPart>
    @Instantiated let gadget: any GadgetApi
    @Instantiated let token: SendableLazilyInstantiated<Token>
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
    public init(featureSeam: FeatureSeam) { self.featureSeam = featureSeam; }
    @Instantiated let featureSeam: FeatureSeam
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public init(session: Session, token: Token, widget: Widget) { self.session = session; self.token = token; self.widget = widget; }
    @Instantiated let session: Session
    @Instantiated let token: Token
    @Instantiated let widget: Widget
}
