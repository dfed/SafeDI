import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t1Builder: Instantiator<T1>, t2: T2, t3Builder: Instantiator<T3>) {
        self.t1Builder = t1Builder
        self.t2 = t2
        self.t3Builder = t3Builder
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t2: T2
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T1: Instantiable {
    public init(t3Builder: Instantiator<T3>, t2: T2, t4Builder: Instantiator<T4>, gamma: Gamma) {
        self.t3Builder = t3Builder
        self.t2 = t2
        self.t4Builder = t4Builder
        self.gamma = gamma
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t2: T2
    @Instantiated let t4Builder: Instantiator<T4>
    @Forwarded let gamma: Gamma
}

@Instantiable
public final class T2: Instantiable {
    public init(t4: T4, t3Builder: Instantiator<T3>, alpha: Alpha?, gamma: Gamma) {
        self.t4 = t4
        self.t3Builder = t3Builder
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t4: T4
    @Instantiated let t3Builder: Instantiator<T3>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let gamma: Gamma
}

@Instantiable
public final class T3: Instantiable {
    public init(gamma: Gamma, beta: Beta?, t4Builder: Instantiator<T4>, t1Builder: Instantiator<T1>) {
        self.gamma = gamma
        self.beta = beta
        self.t4Builder = t4Builder
        self.t1Builder = t1Builder
    }

    @Forwarded let gamma: Gamma
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T4: Instantiable {
    public init(alpha: Alpha, beta: Beta?, t3Builder: Instantiator<T3>) {
        self.alpha = alpha
        self.beta = beta
        self.t3Builder = t3Builder
    }

    @Instantiated let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t3Builder: Instantiator<T3>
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
