import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t2: LazilyInstantiated<T2>, t5: LazilyInstantiated<T5>) {
        self.t2 = t2
        self.t5 = t5
    }

    @Instantiated let t2: LazilyInstantiated<T2>
    @Instantiated let t5: LazilyInstantiated<T5>
}

@Instantiable
public final class T1: Instantiable {
    public init(beta: Beta, gamma: Gamma, t3Builder: Instantiator<T3>, t4: T4, t5: T5) {
        self.beta = beta
        self.gamma = gamma
        self.t3Builder = t3Builder
        self.t4 = t4
        self.t5 = t5
    }

    @Forwarded let beta: Beta
    @Instantiated let gamma: Gamma
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4: T4
    @Instantiated let t5: T5
}

@Instantiable
public final class T2: Instantiable {
    public init(alpha: Alpha?, gamma: Gamma?, t3Builder: Instantiator<T3>, t5: T5, t2Builder: Instantiator<T2>) {
        self.alpha = alpha
        self.gamma = gamma
        self.t3Builder = t3Builder
        self.t5 = t5
        self.t2Builder = t2Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t5: T5
    @Instantiated let t2Builder: Instantiator<T2>
}

@Instantiable
public final class T3: Instantiable {
    public init(t3Builder: Instantiator<T3>, t4: T4, t5: T5, t1Builder: Instantiator<T1>, beta: Beta) {
        self.t3Builder = t3Builder
        self.t4 = t4
        self.t5 = t5
        self.t1Builder = t1Builder
        self.beta = beta
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4: T4
    @Instantiated let t5: T5
    @Instantiated let t1Builder: Instantiator<T1>
    @Forwarded let beta: Beta
}

@Instantiable
public final class T4: Instantiable {
    public init(alpha: Alpha) {
        self.alpha = alpha
    }

    @Instantiated let alpha: Alpha
}

@Instantiable
public final class T5: Instantiable {
    public init(t4Builder: Instantiator<T4>, t2Builder: Instantiator<T2>) {
        self.t4Builder = t4Builder
        self.t2Builder = t2Builder
    }

    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t2Builder: Instantiator<T2>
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
