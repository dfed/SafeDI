// A root that builds a call of another package's public mock inside a `@Sendable` function, beside a builder of
// the same label: the builder the call is filled with is bound apart. The two modules are in two packages.

// module: Feed package: feedpkg
import SafeDI

public protocol Api: Sendable {}

@Instantiable(generateMock: .public)
public struct F: Instantiable, Sendable {
    init(api: any Api) {
        self.api = api
    }

    @Instantiated public let api: any Api
}

// module: App package: apppkg
import Feed
import SafeDI

@Instantiable(fulfillingAdditionalTypes: [Api.self])
public struct Live: Api, Instantiable, Sendable {
    public init() {}
}

@Instantiable
public struct Hub: Instantiable, Sendable {
    public init(f: F) {
        self.f = f
    }

    @Instantiated public let f: F
}

@Instantiable(generateMock: true)
public struct First: Instantiable {
    public init(hub: Hub) {
        self.hub = hub
    }

    @Instantiated public let hub: Hub
}

@Instantiable(generateMock: true)
public struct Second: Instantiable {
    public init(hubBuilder: SendableInstantiator<Hub>, apiSendableBuilder: Gadget) {
        self.hubBuilder = hubBuilder
        self.apiSendableBuilder = apiSendableBuilder
    }

    @Instantiated public let hubBuilder: SendableInstantiator<Hub>
    @Instantiated public let apiSendableBuilder: Gadget
}

@Instantiable
public struct Gadget: Instantiable, Sendable {
    public init() {}
}
