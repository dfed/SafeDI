import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t3Builder: Instantiator<T3>, t6: T6, beta: LazilyInstantiated<Beta>) {
        self.t3Builder = t3Builder
        self.t6 = t6
        self.beta = beta
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6: T6
    @Instantiated let beta: LazilyInstantiated<Beta>
}

@Instantiable
public final class T1: Instantiable {
    public init(t6: T6, t3: T3, t1Builder: Instantiator<T1>, t2: T2, t5: T5, beta: Beta) {
        self.t6 = t6
        self.t3 = t3
        self.t1Builder = t1Builder
        self.t2 = t2
        self.t5 = t5
        self.beta = beta
    }

    @Instantiated let t6: T6
    @Instantiated let t3: T3
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t2: T2
    @Instantiated let t5: T5
    @Forwarded let beta: Beta
}

@Instantiable
public final class T2: Instantiable {
    public init(t5: T5, t4Builder: Instantiator<T4>, t6: T6, alpha: Alpha?, gamma: Gamma?) {
        self.t5 = t5
        self.t4Builder = t4Builder
        self.t6 = t6
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t5: T5
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t6: T6
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha, t6: T6) {
        self.alpha = alpha
        self.t6 = t6
    }

    @Instantiated let alpha: Alpha
    @Instantiated let t6: T6
}

@Instantiable
public final class T4: Instantiable {
    public init(t2Builder: Instantiator<T2>, alpha: Alpha, gamma: Gamma?) {
        self.t2Builder = t2Builder
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T5: Instantiable {
    public init(gamma: Gamma, t3Builder: Instantiator<T3>, t7Builder: Instantiator<T7>, t1Builder: Instantiator<T1>, t4Builder: Instantiator<T4>, t6: T6) {
        self.gamma = gamma
        self.t3Builder = t3Builder
        self.t7Builder = t7Builder
        self.t1Builder = t1Builder
        self.t4Builder = t4Builder
        self.t6 = t6
    }

    @Instantiated let gamma: Gamma
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t6: T6
}

@Instantiable
public final class T6: Instantiable {
    public init(t1Builder: Instantiator<T1>, t4Builder: Instantiator<T4>) {
        self.t1Builder = t1Builder
        self.t4Builder = t4Builder
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T7: Instantiable {
    public init(alpha: Alpha, gamma: Gamma?, t7Builder: Instantiator<T7>) {
        self.alpha = alpha
        self.gamma = gamma
        self.t7Builder = t7Builder
    }

    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t7Builder: Instantiator<T7>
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
