// answer: apart
// module: App package: shop
@MainActor
@Instantiable(isRoot: true, generatedInitializerAttributes: "@MainActor")
public final class Root: Instantiable {
    public init(home: Home, serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.home = home; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
    @Instantiated public let home: Home
    @Instantiated public let serviceBuilder: Instantiator<Service>
    @Instantiated public let screenBuilder: Instantiator<Screen>
}
@Instantiable
public final class Home: Instantiable {
    public init(serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
    @Instantiated public let serviceBuilder: Instantiator<Service>
    @Instantiated public let screenBuilder: Instantiator<Screen>
}
@Instantiable
public final class Service: Instantiable {
    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
    @Received public let screenBuilder: Instantiator<Screen>
}
@Instantiable
public final class First: Instantiable {
    public init(serviceBuilder: Instantiator<Service>) { self.serviceBuilder = serviceBuilder }
    @Received public let serviceBuilder: Instantiator<Service>
}
@Instantiable
public actor Screen: Instantiable {
    public init(first: First) { self.first = first }
    @Instantiated public let first: First
}
