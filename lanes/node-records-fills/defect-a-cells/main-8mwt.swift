import SafeDI
@testable import Lib
@testable import Kit
@testable import App
final class CustomGadget: GadgetApi, @unchecked Sendable {}
final class Part: KitPartApi, @unchecked Sendable {}
@main struct Main {
    static func main() {
        let plain = AppScreen.mock(kitPartApiBuilder: { Part() })
        print("not set:", type(of: plain.widgetBuilder.instantiate().gadget))
        let overridden = AppScreen.mock(kitPartApiBuilder: { Part() }, safeDIOverrides: .init(widgetBuilder: .init(gadget: { _ in CustomGadget() })))
        print("set:", type(of: overridden.widgetBuilder.instantiate().gadget))
    }
}
