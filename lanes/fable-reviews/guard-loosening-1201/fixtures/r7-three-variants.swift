import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(hubBuilder: Instantiator<Hub>) {
        self.hubBuilder = hubBuilder
    }

    @Instantiated let hubBuilder: Instantiator<Hub>
}

@Instantiable
public final class Tag: Instantiable {
    public init() {

    }


}

@Instantiable
public final class Mode: Instantiable {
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
    public init(tag: Tag?, mode: Mode?) {
        self.tag = tag
        self.mode = mode
    }

    @Received(onlyIfAvailable: true) let tag: Tag?
    @Received(onlyIfAvailable: true) let mode: Mode?
}

@Instantiable
public final class Screen: Instantiable {
    public init(tag: Tag, sheetBuilder: Instantiator<Sheet>, hubBuilder: Instantiator<Hub>) {
        self.tag = tag
        self.sheetBuilder = sheetBuilder
        self.hubBuilder = hubBuilder
    }

    @Forwarded let tag: Tag
    @Instantiated let sheetBuilder: Instantiator<Sheet>
    @Instantiated let hubBuilder: Instantiator<Hub>
}

@Instantiable
public final class Sheet: Instantiable {
    public init(mode: Mode, hubBuilder: Instantiator<Hub>) {
        self.mode = mode
        self.hubBuilder = hubBuilder
    }

    @Forwarded let mode: Mode
    @Instantiated let hubBuilder: Instantiator<Hub>
}
