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
public enum DefaultStampCount { nonisolated(unsafe) public static var value = 0 }
public final class DefaultStamp: Sendable { public let serial: Int; public init() { DefaultStampCount.value += 1; serial = DefaultStampCount.value } }
@Instantiable(generateDependencyTree: true)
public final class FeatureSeam: Instantiable, @unchecked Sendable {
    public let defaultStamp: DefaultStamp
    public init(session: Session, holeApi: any HoleApi, defaultStamp: DefaultStamp = DefaultStamp()) { self.session = session; self.holeApi = holeApi; self.defaultStamp = defaultStamp }
    @Received let session: Session
    @Instantiated let holeApi: any HoleApi
}
@Instantiable
public final class WidgetPart: Instantiable, @unchecked Sendable {
    public init() {  }
}
@Instantiable(generateMock: .public)
public final class Widget: Instantiable, @unchecked Sendable {
    public let defaultStamp: DefaultStamp
    init(widgetPart: SendableLazilyInstantiated<WidgetPart>, gadget: any GadgetApi, defaultStamp: DefaultStamp = DefaultStamp()) { self.widgetPart = widgetPart; self.gadget = gadget; self.defaultStamp = defaultStamp }
    @Instantiated let widgetPart: SendableLazilyInstantiated<WidgetPart>
    @Instantiated let gadget: any GadgetApi
}
@Instantiable
public final class Tag: Instantiable, Sendable {
    public init() { serial = 0 }
    public let serial: Int
}
@Instantiable
public final class EnteredParent: Instantiable, @unchecked Sendable {
    public let defaultStamp: DefaultStamp
    public init(childBuilder: Instantiator<EnteredChild>, step: Int = 0, defaultStamp: DefaultStamp = DefaultStamp()) { self.childBuilder = childBuilder; self.step = step; self.defaultStamp = defaultStamp }
    @Instantiated let childBuilder: Instantiator<EnteredChild>
    let step: Int
}
@Instantiable
public final class EnteredChild: Instantiable, @unchecked Sendable {
    public let defaultStamp: DefaultStamp
    public init(parentBuilder: Instantiator<EnteredParent>, tag: SendableLazilyInstantiated<Tag>, step: Int = 0, defaultStamp: DefaultStamp = DefaultStamp()) { self.parentBuilder = parentBuilder; self.tag = tag; self.step = step; self.defaultStamp = defaultStamp }
    @Instantiated let parentBuilder: Instantiator<EnteredParent>
    @Instantiated let tag: SendableLazilyInstantiated<Tag>
    let step: Int
}
@Instantiable(generateMock: true)
public final class EnteredRoot: Instantiable, @unchecked Sendable {
    public let defaultStamp: DefaultStamp
    public init(parentBuilder: Instantiator<EnteredParent>, childBuilder: Instantiator<EnteredChild>, defaultStamp: DefaultStamp = DefaultStamp()) { self.parentBuilder = parentBuilder; self.childBuilder = childBuilder; self.defaultStamp = defaultStamp }
    @Instantiated let parentBuilder: Instantiator<EnteredParent>
    @Instantiated let childBuilder: Instantiator<EnteredChild>
}
// module: App package: shop
import SafeDI
import Lib
@Instantiable(fulfillingAdditionalTypes: [HoleApi.self])
public final class HoleImpl: Instantiable, HoleApi, @unchecked Sendable {
    public init() {  }
}
@Instantiable(isRoot: true)
public final class AppRoot: Instantiable, @unchecked Sendable {
    public let defaultStamp: DefaultStamp
    public init(session: Session, featureSeam: FeatureSeam, defaultStamp: DefaultStamp = DefaultStamp()) { self.session = session; self.featureSeam = featureSeam; self.defaultStamp = defaultStamp }
    @Instantiated let session: Session
    @Instantiated let featureSeam: FeatureSeam
}
@Instantiable(generateMock: true)
public final class AppScreen: Instantiable, @unchecked Sendable {
    public let defaultStamp: DefaultStamp
    public init(session: Session, widget: Widget, defaultStamp: DefaultStamp = DefaultStamp()) { self.session = session; self.widget = widget; self.defaultStamp = defaultStamp }
    @Instantiated let session: Session
    @Instantiated let widget: Widget
}
