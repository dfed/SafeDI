import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(serviceBuilder: Instantiator<Service>, tag: Tag) {
        self.serviceBuilder = serviceBuilder
        self.tag = tag
    }

    @Instantiated let serviceBuilder: Instantiator<Service>
    @Instantiated let tag: Tag
}

@Instantiable
public final class Tag: Instantiable {
    public init(serviceBuilder: Instantiator<Service>) {
        self.serviceBuilder = serviceBuilder
    }

    @Instantiated let serviceBuilder: Instantiator<Service>
}

@Instantiable
public final class Service: Instantiable {
    public init(tag: Tag?, panel: Panel) {
        self.tag = tag
        self.panel = panel
    }

    @Received(onlyIfAvailable: true) let tag: Tag?
    @Instantiated let panel: Panel
}

@Instantiable
public final class Panel: Instantiable {
    public init(tag: Tag) {
        self.tag = tag
    }

    @Instantiated let tag: Tag
}
