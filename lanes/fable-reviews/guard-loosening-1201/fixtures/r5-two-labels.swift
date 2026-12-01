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
    public init(tag: Tag?, mode: Mode?, screenBuilder: Instantiator<Screen>, sheetBuilder: Instantiator<Sheet>) {
        self.tag = tag
        self.mode = mode
        self.screenBuilder = screenBuilder
        self.sheetBuilder = sheetBuilder
    }

    @Received(onlyIfAvailable: true) let tag: Tag?
    @Received(onlyIfAvailable: true) let mode: Mode?
    @Instantiated let screenBuilder: Instantiator<Screen>
    @Instantiated let sheetBuilder: Instantiator<Sheet>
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
public final class Sheet: Instantiable {
    public init(mode: Mode, hubBuilder: Instantiator<Hub>) {
        self.mode = mode
        self.hubBuilder = hubBuilder
    }

    @Forwarded let mode: Mode
    @Instantiated let hubBuilder: Instantiator<Hub>
}
