import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(logger: Logger, office: Office, spare: Spare) {
        self.logger = logger
        self.office = office
        self.spare = spare
    }

    @Instantiated let logger: Logger
    @Instantiated let office: Office
    @Instantiated let spare: Spare
}

@Instantiable
public final class Logger: Instantiable {
    public init() {

    }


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
public final class Office: Instantiable {
    public init(ownerBuilder: Instantiator<Owner>, screenBuilder: Instantiator<Screen>, tag: Tag?, logger: Logger) {
        self.ownerBuilder = ownerBuilder
        self.screenBuilder = screenBuilder
        self.tag = tag
        self.logger = logger
    }

    @Instantiated let ownerBuilder: Instantiator<Owner>
    @Instantiated let screenBuilder: Instantiator<Screen>
    @Received(onlyIfAvailable: true) let tag: Tag?
    @Received let logger: Logger
}

@Instantiable
public final class Owner: Instantiable {
    public init(service: Service) {
        self.service = service
    }

    @Instantiated let service: Service
}

@Instantiable
public final class Screen: Instantiable {
    public init(tag: Tag, service: Service) {
        self.tag = tag
        self.service = service
    }

    @Forwarded let tag: Tag
    @Instantiated let service: Service
}

@Instantiable
public final class Service: Instantiable {
    public init(middle: Middle, tag: Tag?, logger: Logger) {
        self.middle = middle
        self.tag = tag
        self.logger = logger
    }

    @Instantiated let middle: Middle
    @Received(onlyIfAvailable: true) let tag: Tag?
    @Received let logger: Logger
}

@Instantiable
public final class Middle: Instantiable {
    public init(logger: Logger, officeBuilder: Instantiator<Office>, relayBuilder: Instantiator<Relay>) {
        self.logger = logger
        self.officeBuilder = officeBuilder
        self.relayBuilder = relayBuilder
    }

    @Instantiated let logger: Logger
    @Instantiated let officeBuilder: Instantiator<Office>
    @Instantiated let relayBuilder: Instantiator<Relay>
}

@Instantiable
public final class Relay: Instantiable {
    public init(logger: Logger, officeBuilder: Instantiator<Office>) {
        self.logger = logger
        self.officeBuilder = officeBuilder
    }

    @Instantiated let logger: Logger
    @Instantiated let officeBuilder: Instantiator<Office>
}

@Instantiable
public final class Spare: Instantiable {
    public init(logger: Logger, office: Office) {
        self.logger = logger
        self.office = office
    }

    @Instantiated let logger: Logger
    @Instantiated let office: Office
}
