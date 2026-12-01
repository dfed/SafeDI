import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t3Builder: Instantiator<T3>, t1: T1, t2: T2) {
        self.t3Builder = t3Builder
        self.t1 = t1
        self.t2 = t2
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t1: T1
    @Instantiated let t2: T2
}

@Instantiable
public final class T1: Instantiable {
    public init(t2: T2, t4Builder: Instantiator<T4>, alpha: Alpha?, gamma: Gamma?) {
        self.t2 = t2
        self.t4Builder = t4Builder
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t2: T2
    @Instantiated let t4Builder: Instantiator<T4>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T2: Instantiable {
    public init(beta: Beta, t2Builder: Instantiator<T2>, t4: LazilyInstantiated<T4>) {
        self.beta = beta
        self.t2Builder = t2Builder
        self.t4 = t4
    }

    @Instantiated let beta: Beta
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t4: LazilyInstantiated<T4>
}

@Instantiable
public final class T3: Instantiable {
    public init(beta: Beta, gamma: Gamma, t4Builder: Instantiator<T4>, t2Builder: Instantiator<T2>, t5: LazilyInstantiated<T5>) {
        self.beta = beta
        self.gamma = gamma
        self.t4Builder = t4Builder
        self.t2Builder = t2Builder
        self.t5 = t5
    }

    @Forwarded let beta: Beta
    @Instantiated let gamma: Gamma
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t5: LazilyInstantiated<T5>
}

@Instantiable
public final class T4: Instantiable {
    public init(beta: Beta?, t5: T5, t1Builder: Instantiator<T1>) {
        self.beta = beta
        self.t5 = t5
        self.t1Builder = t1Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t5: T5
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T5: Instantiable {
    public init(t1Builder: Instantiator<T1>) {
        self.t1Builder = t1Builder
    }

    @Instantiated let t1Builder: Instantiator<T1>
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
