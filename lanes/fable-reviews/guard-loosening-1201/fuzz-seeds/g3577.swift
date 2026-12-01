import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t4: T4, t2Builder: Instantiator<T2>, t3: LazilyInstantiated<T3>, alpha: Alpha) {
        self.t4 = t4
        self.t2Builder = t2Builder
        self.t3 = t3
        self.alpha = alpha
    }

    @Instantiated let t4: T4
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3: LazilyInstantiated<T3>
    @Instantiated let alpha: Alpha
}

@Instantiable
public final class T1: Instantiable {
    public init(gamma: Gamma, alpha: Alpha, beta: Beta?, t2: T2, t4: LazilyInstantiated<T4>) {
        self.gamma = gamma
        self.alpha = alpha
        self.beta = beta
        self.t2 = t2
        self.t4 = t4
    }

    @Forwarded let gamma: Gamma
    @Received let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t2: T2
    @Instantiated let t4: LazilyInstantiated<T4>
}

@Instantiable
public final class T2: Instantiable {
    public init(t3Builder: Instantiator<T3>, t2Builder: Instantiator<T2>, alpha: Alpha) {
        self.t3Builder = t3Builder
        self.t2Builder = t2Builder
        self.alpha = alpha
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let alpha: Alpha
}

@Instantiable
public final class T3: Instantiable {
    public init(beta: Beta?, gamma: Gamma?, t1Builder: Instantiator<T1>, t4: T4) {
        self.beta = beta
        self.gamma = gamma
        self.t1Builder = t1Builder
        self.t4 = t4
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4: T4
}

@Instantiable
public final class T4: Instantiable {
    public init(gamma: Gamma) {
        self.gamma = gamma
    }

    @Instantiated let gamma: Gamma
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
