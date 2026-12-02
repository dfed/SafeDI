// module: Kit package: shop
import SafeDI
public protocol GadgetApi: Sendable {}
public protocol KitPartApi: Sendable {}
@Instantiable(fulfillingAdditionalTypes: [GadgetApi.self])
public final class KitGadget: Instantiable, GadgetApi, @unchecked Sendable {
    public init(kitPart: any KitPartApi) { self.kitPart = kitPart; }
    @Instantiated let kitPart: any KitPartApi
}
@Instantiable(generateMock: .public)
public final class Panel: Instantiable, @unchecked Sendable {
    public init(gadget: any GadgetApi) { self.gadget = gadget; }
    @Received let gadget: any GadgetApi
}
@Instantiable(generateMock: .public)
public final class Board: Instantiable, @unchecked Sendable {
    public init(gadget: any GadgetApi, panel: Panel) { self.gadget = gadget; self.panel = panel; }
    @Instantiated let gadget: any GadgetApi
    @Instantiated let panel: Panel
}
