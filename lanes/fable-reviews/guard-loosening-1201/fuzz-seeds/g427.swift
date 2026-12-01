import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t4Builder: Instantiator<T4>, t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>, beta: LazilyInstantiated<Beta>) {
        self.t4Builder = t4Builder
        self.t2Builder = t2Builder
        self.t3Builder = t3Builder
        self.beta = beta
    }

    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let beta: LazilyInstantiated<Beta>
}

@Instantiable
public final class T1: Instantiable {
    public init(t2Builder: Instantiator<T2>, t4Builder: Instantiator<T4>) {
        self.t2Builder = t2Builder
        self.t4Builder = t4Builder
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T2: Instantiable {
    public init(t3Builder: Instantiator<T3>, alpha: Alpha?) {
        self.t3Builder = t3Builder
        self.alpha = alpha
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T3: Instantiable {
    public init(beta: Beta, gamma: Gamma?, t1Builder: Instantiator<T1>, t4Builder: Instantiator<T4>) {
        self.beta = beta
        self.gamma = gamma
        self.t1Builder = t1Builder
        self.t4Builder = t4Builder
    }

    @Forwarded let beta: Beta
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T4: Instantiable {
    public init(t2Builder: Instantiator<T2>, gamma: Gamma) {
        self.t2Builder = t2Builder
        self.gamma = gamma
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Forwarded let gamma: Gamma
}

@Instantiable
public final class Alpha: Instantiable {
    public init() {

    }


}

@Instantiable
public final class Beta: Instantiable {
    public init() {

    }


}

@Instantiable
public final class Gamma: Instantiable {
    public init() {

    }


}
