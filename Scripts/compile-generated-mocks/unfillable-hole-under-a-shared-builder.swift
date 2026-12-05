import SafeDI

public protocol Api: AnyObject {}

@Instantiable
public final class Repository: Instantiable {
    public init(api: any Api) {
        self.api = api
    }

    @Instantiated public let api: any Api
}

@Instantiable(generateMock: true)
public final class Child: Instantiable {
    public init(repository: Repository) {
        self.repository = repository
    }

    @Instantiated public let repository: Repository
}

@Instantiable(generateMock: true)
public final class Parent: Instantiable {
    public init(childBuilder: Instantiator<Child>) {
        self.childBuilder = childBuilder
    }

    @Instantiated public let childBuilder: Instantiator<Child>
}

@Instantiable(generateMock: true)
public final class OtherParent: Instantiable {
    public init(childBuilder: Instantiator<Child>) {
        self.childBuilder = childBuilder
    }

    @Instantiated public let childBuilder: Instantiator<Child>
}

@Instantiable(generateMock: true)
public final class Top: Instantiable {
    public init(parent: Parent, otherParent: OtherParent) {
        self.parent = parent
        self.otherParent = otherParent
    }

    @Instantiated public let parent: Parent
    @Instantiated public let otherParent: OtherParent
}
