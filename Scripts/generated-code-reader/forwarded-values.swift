// module: App package: shop
public struct Order: Sendable { public init() {} }
public protocol Leaflet: Sendable {}
public final class AnyLeaflet: Sendable { public init(_ value: any Leaflet) { self.value = value }
	public let value: any Leaflet }
@Instantiable
public final class Reader: Instantiable, @unchecked Sendable {
	public init(name: String, order: Order, done: @escaping @Sendable () -> Void, opener: SendableInstantiator<Stamp>) { self.name = name; self.order = order; self.done = done; self.opener = opener }
	@Received public let name: String
	@Received public let order: Order
	@Received public let done: @Sendable () -> Void
	@Received public let opener: SendableInstantiator<Stamp>
}
@Instantiable
public final class Stamp: Instantiable, Sendable { public init() {} }
@Instantiable(fulfillingAdditionalTypes: [Leaflet.self])
public final class PaperLeaflet: Instantiable, Leaflet, @unchecked Sendable {
	public init(name: String, order: Order, done: @escaping @Sendable () -> Void) { self.name = name; self.order = order; self.done = done }
	@Received public let name: String
	@Received public let order: Order
	@Received public let done: @Sendable () -> Void
}
@Instantiable
public final class Page: Instantiable, @unchecked Sendable {
	public init(name: String, order: Order, done: @escaping @Sendable () -> Void, opener: SendableInstantiator<Stamp>, reader: Reader, lazyReader: LazilyInstantiated<Reader>, leafletBuilder: ErasedInstantiator<(), AnyLeaflet>, readerBuilder: SendableInstantiator<Reader>, pageBuilder: Instantiator<Page>) { self.name = name; self.order = order; self.done = done; self.opener = opener; self.reader = reader; self.lazyReader = lazyReader; self.leafletBuilder = leafletBuilder; self.readerBuilder = readerBuilder; self.pageBuilder = pageBuilder }
	@Forwarded public let name: String
	@Forwarded public let order: Order
	@Forwarded public let done: @Sendable () -> Void
	@Forwarded public let opener: SendableInstantiator<Stamp>
	@Instantiated public let reader: Reader
	@Instantiated public let lazyReader: LazilyInstantiated<Reader>
	@Instantiated(fulfilledByType: "PaperLeaflet", erasedToConcreteExistential: true) public let leafletBuilder: ErasedInstantiator<(), AnyLeaflet>
	@Instantiated public let readerBuilder: SendableInstantiator<Reader>
	@Instantiated public let pageBuilder: Instantiator<Page>
}
@Instantiable(isRoot: true)
public final class Root: Instantiable, @unchecked Sendable {
	public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
	@Instantiated public let pageBuilder: Instantiator<Page>
}
