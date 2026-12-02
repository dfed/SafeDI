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
    public init(featurePanelBuilder: SendableInstantiator<FeaturePanel>, token: Token) { self.featurePanelBuilder = featurePanelBuilder; self.token = token; }
    @Instantiated let featurePanelBuilder: SendableInstantiator<FeaturePanel>
    @Instantiated let token: Token
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init(token: Token?) { self.token = token; }
    @Received(onlyIfAvailable: true) let token: Token?
}
@Instantiable(generateMock: true)
public final class Widget: Instantiable, @unchecked Sendable {
    public init(widgetPart: SendableLazilyInstantiated<WidgetPart>, token: SendableLazilyInstantiated<Token>, gadget: any GadgetApi) { self.widgetPart = widgetPart; self.token = token; self.gadget = gadget; }
    @Instantiated let widgetPart: SendableLazilyInstantiated<WidgetPart>
    @Instantiated let token: SendableLazilyInstantiated<Token>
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
    public init(session: Session, widget: Widget) { self.session = session; self.widget = widget; }
    @Instantiated let session: Session
    @Instantiated let widget: Widget
}
