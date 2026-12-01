import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(hubBuilder: Instantiator<Hub>, side: Side) {
        self.hubBuilder = hubBuilder
        self.side = side
    }

    @Instantiated let hubBuilder: Instantiator<Hub>
    @Instantiated let side: Side
}

@Instantiable
public final class Tag: Instantiable {
    public init() {

    }


}

@Instantiable
public final class Hub: Instantiable {
    public init(leaf: Leaf, screenBuilder: Instantiator<Screen>) {
        self.leaf = leaf
        self.screenBuilder = screenBuilder
    }

    @Instantiated let leaf: Leaf
    @Instantiated let screenBuilder: Instantiator<Screen>
}

@Instantiable
public final class Leaf: Instantiable {
    public init(tag: Tag?) {
        self.tag = tag
    }

    @Received(onlyIfAvailable: true) let tag: Tag?
}

@Instantiable
public final class Screen: Instantiable {
    public init(tag: Tag, hubBuilder: Instantiator<Hub>) {
        self.tag = tag
        self.hubBuilder = hubBuilder
    }

    @Forwarded let tag: Tag
    @Instantiated let hubBuilder: Instantiator<Hub>
}

@Instantiable
public final class Side: Instantiable {
    public init(screenBuilder: Instantiator<Screen>) {
        self.screenBuilder = screenBuilder
    }

    @Instantiated let screenBuilder: Instantiator<Screen>
}
