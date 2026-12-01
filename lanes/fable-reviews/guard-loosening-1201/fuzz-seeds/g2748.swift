import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t2Builder: Instantiator<T2>, t5: T5, t4: T4) {
        self.t2Builder = t2Builder
        self.t5 = t5
        self.t4 = t4
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t5: T5
    @Instantiated let t4: T4
}

@Instantiable
public final class T1: Instantiable {
    public init(gamma: Gamma, t4: T4) {
        self.gamma = gamma
        self.t4 = t4
    }

    @Received let gamma: Gamma
    @Instantiated let t4: T4
}

@Instantiable
public final class T2: Instantiable {
    public init(t3Builder: Instantiator<T3>, t4: T4, t5: T5, beta: Beta, alpha: Alpha?, gamma: Gamma?) {
        self.t3Builder = t3Builder
        self.t4 = t4
        self.t5 = t5
        self.beta = beta
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4: T4
    @Instantiated let t5: T5
    @Forwarded let beta: Beta
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha, t4: T4, t2Builder: Instantiator<T2>, t5: T5) {
        self.alpha = alpha
        self.t4 = t4
        self.t2Builder = t2Builder
        self.t5 = t5
    }

    @Forwarded let alpha: Alpha
    @Instantiated let t4: T4
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t5: T5
}

@Instantiable
public final class T4: Instantiable {
    public init(t2Builder: Instantiator<T2>, t5: T5, alpha: Alpha?, gamma: Gamma?) {
        self.t2Builder = t2Builder
        self.t5 = t5
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t5: T5
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T5: Instantiable {
    public init(beta: Beta?, t5Builder: Instantiator<T5>) {
        self.beta = beta
        self.t5Builder = t5Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t5Builder: Instantiator<T5>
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
