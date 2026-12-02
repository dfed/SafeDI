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
@Instantiable(generateDependencyTree: true, generateMock: true)
public final class FeatureSeam: Instantiable, @unchecked Sendable {
    public init(session: Session, featurePanel: FeaturePanel) { self.session = session; self.featurePanel = featurePanel; }
    @Received let session: Session
    @Instantiated let featurePanel: FeaturePanel
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init(token: Token?) { self.token = token; }
    @Received(onlyIfAvailable: true) let token: Token?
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
    init(kitPart: SendableLazilyInstantiated<any KitPartApi>) { self.kitPart = kitPart; }
    @Instantiated let kitPart: SendableLazilyInstantiated<any KitPartApi>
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
    public init(session: Session, featureSeam: FeatureSeam) { self.session = session; self.featureSeam = featureSeam; }
    @Instantiated let session: Session
    @Instantiated let featureSeam: FeatureSeam
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public init(session: Session, token: Token, widgetBuilder: SendableInstantiator<Widget>, featureSeam: FeatureSeam) { self.session = session; self.token = token; self.widgetBuilder = widgetBuilder; self.featureSeam = featureSeam; }
    @Instantiated let session: Session
    @Instantiated let token: Token
    @Instantiated let widgetBuilder: SendableInstantiator<Widget>
    @Instantiated let featureSeam: FeatureSeam
}
