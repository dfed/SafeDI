import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(alpha: Alpha, t4: T4, t5Builder: Instantiator<T5>, t3Builder: Instantiator<T3>) {
        self.alpha = alpha
        self.t4 = t4
        self.t5Builder = t5Builder
        self.t3Builder = t3Builder
    }

    @Instantiated let alpha: Alpha
    @Instantiated let t4: T4
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T1: Instantiable {
    public init(alpha: Alpha?, t5Builder: Instantiator<T5>, t3Builder: Instantiator<T3>, t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>) {
        self.alpha = alpha
        self.t5Builder = t5Builder
        self.t3Builder = t3Builder
        self.t2Builder = t2Builder
        self.t1Builder = t1Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T2: Instantiable {
    public init(t5: T5, t3: T3, t1Builder: Instantiator<T1>, t4: T4, alpha: Alpha, gamma: Gamma) {
        self.t5 = t5
        self.t3 = t3
        self.t1Builder = t1Builder
        self.t4 = t4
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t5: T5
    @Instantiated let t3: T3
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4: T4
    @Forwarded let alpha: Alpha
    @Instantiated let gamma: Gamma
}

@Instantiable
public final class T3: Instantiable {
    public init(beta: Beta?, gamma: Gamma?, t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>, t4Builder: Instantiator<T4>, t3Builder: Instantiator<T3>, t5Builder: Instantiator<T5>) {
        self.beta = beta
        self.gamma = gamma
        self.t2Builder = t2Builder
        self.t1Builder = t1Builder
        self.t4Builder = t4Builder
        self.t3Builder = t3Builder
        self.t5Builder = t5Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T4: Instantiable {
    public init(t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>, beta: Beta?) {
        self.t2Builder = t2Builder
        self.t3Builder = t3Builder
        self.beta = beta
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3Builder: Instantiator<T3>
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T5: Instantiable {
    public init(gamma: Gamma, t5Builder: Instantiator<T5>) {
        self.gamma = gamma
        self.t5Builder = t5Builder
    }

    @Instantiated let gamma: Gamma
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
