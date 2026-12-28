// answer: filled
// module: App package: apppackage

@Instantiable(isRoot: true, generateMock: true)
public final class Root: Instantiable, @unchecked Sendable {
    public init(leaf: SendableLazilyInstantiated<Leaf>, hub: Hub) {
        self.leaf = leaf
        self.hub = hub
    }
    @Instantiated let leaf: SendableLazilyInstantiated<Leaf>
    @Instantiated let hub: Hub
}
@Instantiable
public final class Hub: Instantiable, @unchecked Sendable {
    public init(reader: Reader) {
        self.reader = reader
    }
    @Instantiated let reader: Reader
}
@Instantiable
public final class Reader: Instantiable, @unchecked Sendable {
    public init(innerBuilder: SendableInstantiator<Inner>, currentLeaf: Leaf?, openerBuilder: SendableInstantiator<Opener>) {
        self.innerBuilder = innerBuilder
        self.currentLeaf = currentLeaf
        self.openerBuilder = openerBuilder
    }
    @Instantiated let innerBuilder: SendableInstantiator<Inner>
    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let currentLeaf: Leaf?
    @Instantiated let openerBuilder: SendableInstantiator<Opener>
}
@Instantiable
public final class Inner: Instantiable, @unchecked Sendable {
    public init(inner2Builder: SendableInstantiator<Inner2>) {
        self.inner2Builder = inner2Builder
    }
    @Instantiated let inner2Builder: SendableInstantiator<Inner2>
}
@Instantiable
public final class Inner2: Instantiable, @unchecked Sendable {
    public init(currentLeaf: Leaf?) {
        self.currentLeaf = currentLeaf
    }
    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let currentLeaf: Leaf?
}
@Instantiable
public final class Opener: Instantiable, @unchecked Sendable {
    public init(hubErased: ErasedInstantiator<Void, Hub>, leaf: LazilyInstantiated<Leaf>) {
        self.hubErased = hubErased
        self.leaf = leaf
    }
    @Instantiated(fulfilledByType: "Hub") let hubErased: ErasedInstantiator<Void, Hub>
    @Instantiated let leaf: LazilyInstantiated<Leaf>
}
@Instantiable
public final class Leaf: Instantiable, @unchecked Sendable {
    public init() {}
}
