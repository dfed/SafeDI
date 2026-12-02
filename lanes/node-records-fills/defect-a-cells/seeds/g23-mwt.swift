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
@Instantiable(generateDependencyTree: true, generateMock: true)
public final class FeatureSeam: Instantiable, @unchecked Sendable {
    public init(holeApi: any HoleApi, token: Token) { self.holeApi = holeApi; self.token = token; }
    @Instantiated let holeApi: any HoleApi
    @Instantiated let token: Token
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init() {  }
}
@Instantiable(generateMock: true)
public final class Widget: Instantiable, @unchecked Sendable {
    public init(widgetPart: WidgetPart, gadget: any GadgetApi) { self.widgetPart = widgetPart; self.gadget = gadget; }
    @Instantiated let widgetPart: WidgetPart
    @Instantiated let gadget: any GadgetApi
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
    public init() {  }
}
@Instantiable(isRoot: true, generateMock: true)
public final class AppRoot: Instantiable, @unchecked Sendable {
    public init(featureSeamBuilder: SendableInstantiator<FeatureSeam>) { self.featureSeamBuilder = featureSeamBuilder; }
    @Instantiated let featureSeamBuilder: SendableInstantiator<FeatureSeam>
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public init(session: Session, token: Token, widget: Widget) { self.session = session; self.token = token; self.widget = widget; }
    @Instantiated let session: Session
    @Instantiated let token: Token
    @Instantiated let widget: Widget
}
