// answer: builder
// module: App package: shop
@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(home: Home, serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.home = home; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
    @Instantiated let home: Home
    @Instantiated let serviceBuilder: Instantiator<Service>
    @Instantiated let screenBuilder: Instantiator<Screen>
}
@Instantiable
public final class Home: Instantiable {
    public init(serviceBuilder: Instantiator<Service>, tabBuilder: Instantiator<Tab>) { self.serviceBuilder = serviceBuilder; self.tabBuilder = tabBuilder }
    @Instantiated let serviceBuilder: Instantiator<Service>
    @Instantiated let tabBuilder: Instantiator<Tab>
}
@Instantiable
public final class Service: Instantiable {
    public init(screenBuilder: Instantiator<Screen>?, tabBuilder: Instantiator<Tab>?) { self.screenBuilder = screenBuilder; self.tabBuilder = tabBuilder }
    @Received(onlyIfAvailable: true) let screenBuilder: Instantiator<Screen>?
    @Received(onlyIfAvailable: true) let tabBuilder: Instantiator<Tab>?
}
@Instantiable
public actor Screen: Instantiable {
    public init(cache: Cache) { self.cache = cache }
    @Instantiated let cache: Cache
    public func built() async -> String { await cache.built() }
}
@Instantiable
public actor Tab: Instantiable {
    public init(cache: Cache) { self.cache = cache }
    @Instantiated let cache: Cache
    public func built() async -> String { await cache.built() }
}
@Instantiable
public actor Cache: Instantiable {
    public init(maker: Instantiator<Service>) { self.maker = maker }
    @Received(fulfilledByDependencyNamed: "serviceBuilder", ofType: Instantiator<Service>.self) let maker: Instantiator<Service>
    public func built() -> String { let service = maker.instantiate(); return String(service.screenBuilder != nil) + String(service.tabBuilder != nil) }
}
