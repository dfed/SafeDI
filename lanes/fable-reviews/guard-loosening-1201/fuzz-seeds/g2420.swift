import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t1Builder: Instantiator<T1>, t4Builder: Instantiator<T4>, t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>, t5Builder: Instantiator<T5>) {
        self.t1Builder = t1Builder
        self.t4Builder = t4Builder
        self.t2Builder = t2Builder
        self.t3Builder = t3Builder
        self.t5Builder = t5Builder
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T1: Instantiable {
    public init(t2Builder: Instantiator<T2>, t3: T3, t4Builder: Instantiator<T4>, alpha: Alpha?, gamma: Gamma?) {
        self.t2Builder = t2Builder
        self.t3 = t3
        self.t4Builder = t4Builder
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3: T3
    @Instantiated let t4Builder: Instantiator<T4>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T2: Instantiable {
    public init(alpha: Alpha?, beta: Beta?, gamma: Gamma, t3: T3, t4: T4, t5Builder: Instantiator<T5>) {
        self.alpha = alpha
        self.beta = beta
        self.gamma = gamma
        self.t3 = t3
        self.t4 = t4
        self.t5Builder = t5Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let gamma: Gamma
    @Instantiated let t3: T3
    @Instantiated let t4: T4
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha, t4: T4) {
        self.alpha = alpha
        self.t4 = t4
    }

    @Instantiated let alpha: Alpha
    @Instantiated let t4: T4
}

@Instantiable
public final class T4: Instantiable {
    public init(beta: Beta?, t4Builder: Instantiator<T4>, t3Builder: Instantiator<T3>, t1Builder: Instantiator<T1>, t5Builder: Instantiator<T5>) {
        self.beta = beta
        self.t4Builder = t4Builder
        self.t3Builder = t3Builder
        self.t1Builder = t1Builder
        self.t5Builder = t5Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T5: Instantiable {
    public init(t2Builder: Instantiator<T2>, alpha: Alpha, beta: Beta?, gamma: Gamma?) {
        self.t2Builder = t2Builder
        self.alpha = alpha
        self.beta = beta
        self.gamma = gamma
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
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
