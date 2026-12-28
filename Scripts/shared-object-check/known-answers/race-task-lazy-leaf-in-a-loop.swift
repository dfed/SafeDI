// answer: race-task
// module: App package: apppackage

@Instantiable(isRoot: true, generateMock: true)
public final class Root: Instantiable, @unchecked Sendable {
    public init(hub: Hub, leaf: Leaf) {
        self.hub = hub
        self.leaf = leaf
    }
    @Instantiated let hub: Hub
    @Instantiated let leaf: Leaf
}
@Instantiable
public final class Hub: Instantiable, @unchecked Sendable {
    public init(readerErased: SendableErasedInstantiator<Void, Reader>, providerBuilder: SendableInstantiator<Provider>) {
        self.readerErased = readerErased
        self.providerBuilder = providerBuilder
    }
    @Instantiated(fulfilledByType: "Reader") let readerErased: SendableErasedInstantiator<Void, Reader>
    @Instantiated let providerBuilder: SendableInstantiator<Provider>
}
@Instantiable
public final class Provider: Instantiable, @unchecked Sendable {
    public init(leaf: Leaf?, reader: Reader) {
        self.leaf = leaf
        self.reader = reader
    }
    @Instantiated(onlyIfAvailable: true) let leaf: Leaf?
    @Instantiated let reader: Reader
}
@Instantiable
public final class Reader: Instantiable, @unchecked Sendable {
    public init(openerBuilder: Instantiator<Opener>, leaf: Leaf?, inner: Inner) {
        self.openerBuilder = openerBuilder
        self.leaf = leaf
        self.inner = inner
    }
    @Instantiated let openerBuilder: Instantiator<Opener>
    @Received(onlyIfAvailable: true) let leaf: Leaf?
    @Instantiated let inner: Inner
}
@Instantiable(generateMock: true)
public final class Inner: Instantiable, @unchecked Sendable {
    public init(currentLeaf: Leaf?) {
        self.currentLeaf = currentLeaf
    }
    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let currentLeaf: Leaf?
}
@Instantiable
public final class Opener: Instantiable, @unchecked Sendable {
    public init(leaf: LazilyInstantiated<Leaf>, hub: Hub) {
        self.leaf = leaf
        self.hub = hub
    }
    @Instantiated let leaf: LazilyInstantiated<Leaf>
    @Instantiated let hub: Hub
}
@Instantiable
public final class Leaf: Instantiable, @unchecked Sendable {
    public init() {}
}
