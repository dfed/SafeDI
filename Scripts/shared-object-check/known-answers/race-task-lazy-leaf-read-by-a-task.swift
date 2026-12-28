// answer: race-task
// module: App package: apppackage

@Instantiable(isRoot: true, generateMock: true)
public final class Root: Instantiable, @unchecked Sendable {
    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) {
        self.hub = hub
        self.leaf = leaf
    }
    @Instantiated let hub: Hub
    @Instantiated let leaf: LazilyInstantiated<Leaf>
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
    public init(leaf: Leaf, reader: Reader) {
        self.leaf = leaf
        self.reader = reader
    }
    @Instantiated let leaf: Leaf
    @Instantiated let reader: Reader
}
@Instantiable
public final class Reader: Instantiable, @unchecked Sendable {
    public init(opener: Opener, currentLeaf: Leaf?, innerLazy: LazilyInstantiated<Inner>) {
        self.opener = opener
        self.currentLeaf = currentLeaf
        self.innerLazy = innerLazy
    }
    @Instantiated let opener: Opener
    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let currentLeaf: Leaf?
    @Instantiated let innerLazy: LazilyInstantiated<Inner>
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
    public init(leaf: Leaf, hub: Hub) {
        self.leaf = leaf
        self.hub = hub
    }
    @Instantiated let leaf: Leaf
    @Instantiated let hub: Hub
}
@Instantiable
public final class Leaf: Instantiable, @unchecked Sendable {
    public init() {}
}
