import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(logger: Logger, hubBuilder: Instantiator<Hub>) {
        self.logger = logger
        self.hubBuilder = hubBuilder
    }

    @Instantiated let logger: Logger
    @Instantiated let hubBuilder: Instantiator<Hub>
}

@Instantiable
public final class Logger: Instantiable {
    public init() {

    }


}

@Instantiable
public final class Hub: Instantiable {
    public init(logger: Logger, lazyPanel: LazyPanel, valuePanel: ValuePanel) {
        self.logger = logger
        self.lazyPanel = lazyPanel
        self.valuePanel = valuePanel
    }

    @Received let logger: Logger
    @Instantiated let lazyPanel: LazyPanel
    @Instantiated let valuePanel: ValuePanel
}

@Instantiable
public final class LazyPanel: Instantiable {
    public init(logger: LazilyInstantiated<Logger>, hubBuilder: Instantiator<Hub>) {
        self.logger = logger
        self.hubBuilder = hubBuilder
    }

    @Instantiated let logger: LazilyInstantiated<Logger>
    @Instantiated let hubBuilder: Instantiator<Hub>
}

@Instantiable
public final class ValuePanel: Instantiable {
    public init(logger: Logger, hubBuilder: Instantiator<Hub>) {
        self.logger = logger
        self.hubBuilder = hubBuilder
    }

    @Instantiated let logger: Logger
    @Instantiated let hubBuilder: Instantiator<Hub>
}
