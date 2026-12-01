import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(hub: Hub) {
        self.hub = hub
    }

    @Instantiated let hub: Hub
}

@Instantiable
public final class Tag: Instantiable {
    public init() {

    }


}

@Instantiable
public final class Hub: Instantiable {
    public init(tag: Tag?, screenBuilder: Instantiator<Screen>) {
        self.tag = tag
        self.screenBuilder = screenBuilder
    }

    @Received(onlyIfAvailable: true) let tag: Tag?
    @Instantiated let screenBuilder: Instantiator<Screen>
}

@Instantiable
public final class Screen: Instantiable {
    public init(tag: Tag, hub: LazilyInstantiated<Hub>) {
        self.tag = tag
        self.hub = hub
    }

    @Forwarded let tag: Tag
    @Instantiated let hub: LazilyInstantiated<Hub>
}
