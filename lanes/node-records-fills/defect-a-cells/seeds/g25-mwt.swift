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
    public init(token: Token, featurePanel: SendableLazilyInstantiated<FeaturePanel>, seamHoleApi: any HoleApi) { self.token = token; self.featurePanel = featurePanel; self.seamHoleApi = seamHoleApi; }
    @Instantiated let token: Token
    @Instantiated let featurePanel: SendableLazilyInstantiated<FeaturePanel>
    @Instantiated let seamHoleApi: any HoleApi
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init() {  }
}
@Instantiable(generateMock: true)
public final class Widget: Instantiable, @unchecked Sendable {
    public init(widgetPart: SendableLazilyInstantiated<WidgetPart>, gadget: any GadgetApi) { self.widgetPart = widgetPart; self.gadget = gadget; }
    @Instantiated let widgetPart: SendableLazilyInstantiated<WidgetPart>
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
    public init(featureSeam: FeatureSeam) { self.featureSeam = featureSeam; }
    @Instantiated let featureSeam: FeatureSeam
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public init(widget: Widget) { self.widget = widget; }
    @Instantiated let widget: Widget
}
