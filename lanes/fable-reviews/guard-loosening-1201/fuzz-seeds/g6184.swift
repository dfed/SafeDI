import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t6: T6, t5: T5, t1: LazilyInstantiated<T1>, t3: T3) {
        self.t6 = t6
        self.t5 = t5
        self.t1 = t1
        self.t3 = t3
    }

    @Instantiated let t6: T6
    @Instantiated let t5: T5
    @Instantiated let t1: LazilyInstantiated<T1>
    @Instantiated let t3: T3
}

@Instantiable
public final class T1: Instantiable {
    public init(beta: Beta?, t4Builder: Instantiator<T4>, t5: T5, t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>, t6: T6, t7Builder: Instantiator<T7>) {
        self.beta = beta
        self.t4Builder = t4Builder
        self.t5 = t5
        self.t2Builder = t2Builder
        self.t3Builder = t3Builder
        self.t6 = t6
        self.t7Builder = t7Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5: T5
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6: T6
    @Instantiated let t7Builder: Instantiator<T7>
}

@Instantiable
public final class T2: Instantiable {
    public init(t3: T3, t1Builder: Instantiator<T1>, t4: LazilyInstantiated<T4>, alpha: Alpha?) {
        self.t3 = t3
        self.t1Builder = t1Builder
        self.t4 = t4
        self.alpha = alpha
    }

    @Instantiated let t3: T3
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4: LazilyInstantiated<T4>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T3: Instantiable {
    public init(beta: Beta, gamma: Gamma?, t5: T5, t7Builder: Instantiator<T7>, t6: T6) {
        self.beta = beta
        self.gamma = gamma
        self.t5 = t5
        self.t7Builder = t7Builder
        self.t6 = t6
    }

    @Instantiated let beta: Beta
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t5: T5
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t6: T6
}

@Instantiable
public final class T4: Instantiable {
    public init(t6Builder: Instantiator<T6>, t3Builder: Instantiator<T3>, gamma: Gamma?) {
        self.t6Builder = t6Builder
        self.t3Builder = t3Builder
        self.gamma = gamma
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t3Builder: Instantiator<T3>
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T5: Instantiable {
    public init(beta: Beta?, t3Builder: Instantiator<T3>) {
        self.beta = beta
        self.t3Builder = t3Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T6: Instantiable {
    public init(alpha: Alpha?, beta: Beta, t7Builder: Instantiator<T7>, t1Builder: Instantiator<T1>, t6Builder: Instantiator<T6>, t3Builder: Instantiator<T3>) {
        self.alpha = alpha
        self.beta = beta
        self.t7Builder = t7Builder
        self.t1Builder = t1Builder
        self.t6Builder = t6Builder
        self.t3Builder = t3Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let beta: Beta
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T7: Instantiable {
    public init(alpha: Alpha, gamma: Gamma?, t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>, t6Builder: Instantiator<T6>) {
        self.alpha = alpha
        self.gamma = gamma
        self.t4Builder = t4Builder
        self.t5Builder = t5Builder
        self.t2Builder = t2Builder
        self.t6Builder = t6Builder
    }

    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t6Builder: Instantiator<T6>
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
