import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t6: T6, t2: T2, t3Builder: Instantiator<T3>, t1Builder: Instantiator<T1>) {
        self.t6 = t6
        self.t2 = t2
        self.t3Builder = t3Builder
        self.t1Builder = t1Builder
    }

    @Instantiated let t6: T6
    @Instantiated let t2: T2
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T1: Instantiable {
    public init(alpha: Alpha?, gamma: Gamma, t5Builder: Instantiator<T5>, t7: T7, t3Builder: Instantiator<T3>, t2: T2) {
        self.alpha = alpha
        self.gamma = gamma
        self.t5Builder = t5Builder
        self.t7 = t7
        self.t3Builder = t3Builder
        self.t2 = t2
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let gamma: Gamma
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t7: T7
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t2: T2
}

@Instantiable
public final class T2: Instantiable {
    public init(t7Builder: Instantiator<T7>, t5: T5, t6: T6, t4: LazilyInstantiated<T4>) {
        self.t7Builder = t7Builder
        self.t5 = t5
        self.t6 = t6
        self.t4 = t4
    }

    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t5: T5
    @Instantiated let t6: T6
    @Instantiated let t4: LazilyInstantiated<T4>
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha, beta: Beta?, gamma: Gamma, t7: T7, t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t1Builder: Instantiator<T1>) {
        self.alpha = alpha
        self.beta = beta
        self.gamma = gamma
        self.t7 = t7
        self.t3Builder = t3Builder
        self.t4Builder = t4Builder
        self.t5Builder = t5Builder
        self.t1Builder = t1Builder
    }

    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let gamma: Gamma
    @Instantiated let t7: T7
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T4: Instantiable {
    public init(t6: T6, alpha: Alpha, beta: Beta) {
        self.t6 = t6
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t6: T6
    @Instantiated let alpha: Alpha
    @Instantiated let beta: Beta
}

@Instantiable
public final class T5: Instantiable {
    public init(t7: T7, t6: T6, t4Builder: Instantiator<T4>, alpha: Alpha?, gamma: Gamma?) {
        self.t7 = t7
        self.t6 = t6
        self.t4Builder = t4Builder
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t7: T7
    @Instantiated let t6: T6
    @Instantiated let t4Builder: Instantiator<T4>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T6: Instantiable {
    public init(t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t7Builder: Instantiator<T7>, alpha: Alpha?, beta: Beta?) {
        self.t4Builder = t4Builder
        self.t5Builder = t5Builder
        self.t7Builder = t7Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t7Builder: Instantiator<T7>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T7: Instantiable {
    public init(alpha: Alpha?, gamma: Gamma?, t6Builder: Instantiator<T6>, t1Builder: Instantiator<T1>) {
        self.alpha = alpha
        self.gamma = gamma
        self.t6Builder = t6Builder
        self.t1Builder = t1Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t6Builder: Instantiator<T6>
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
