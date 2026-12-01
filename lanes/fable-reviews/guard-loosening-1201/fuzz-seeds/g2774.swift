import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>, t5: T5, t7Builder: Instantiator<T7>, t1Builder: Instantiator<T1>) {
        self.t2Builder = t2Builder
        self.t3Builder = t3Builder
        self.t4Builder = t4Builder
        self.t5 = t5
        self.t7Builder = t7Builder
        self.t1Builder = t1Builder
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5: T5
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T1: Instantiable {
    public init(t3Builder: Instantiator<T3>, t6Builder: Instantiator<T6>, t5Builder: Instantiator<T5>, t4Builder: Instantiator<T4>) {
        self.t3Builder = t3Builder
        self.t6Builder = t6Builder
        self.t5Builder = t5Builder
        self.t4Builder = t4Builder
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T2: Instantiable {
    public init(beta: Beta, gamma: Gamma, t6Builder: Instantiator<T6>, t4Builder: Instantiator<T4>, t7Builder: Instantiator<T7>) {
        self.beta = beta
        self.gamma = gamma
        self.t6Builder = t6Builder
        self.t4Builder = t4Builder
        self.t7Builder = t7Builder
    }

    @Forwarded let beta: Beta
    @Instantiated let gamma: Gamma
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t7Builder: Instantiator<T7>
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha?, t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>, t4Builder: Instantiator<T4>, t7Builder: Instantiator<T7>, t5Builder: Instantiator<T5>) {
        self.alpha = alpha
        self.t2Builder = t2Builder
        self.t1Builder = t1Builder
        self.t4Builder = t4Builder
        self.t7Builder = t7Builder
        self.t5Builder = t5Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T4: Instantiable {
    public init(t7Builder: Instantiator<T7>, t1Builder: Instantiator<T1>, t5Builder: Instantiator<T5>, t4Builder: Instantiator<T4>, gamma: Gamma, beta: Beta?) {
        self.t7Builder = t7Builder
        self.t1Builder = t1Builder
        self.t5Builder = t5Builder
        self.t4Builder = t4Builder
        self.gamma = gamma
        self.beta = beta
    }

    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t4Builder: Instantiator<T4>
    @Forwarded let gamma: Gamma
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T5: Instantiable {
    public init(t6Builder: Instantiator<T6>, t7Builder: Instantiator<T7>, t3Builder: Instantiator<T3>) {
        self.t6Builder = t6Builder
        self.t7Builder = t7Builder
        self.t3Builder = t3Builder
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T6: Instantiable {
    public init(gamma: Gamma, beta: Beta, t5Builder: Instantiator<T5>, t7Builder: Instantiator<T7>, t4Builder: Instantiator<T4>, t3Builder: Instantiator<T3>) {
        self.gamma = gamma
        self.beta = beta
        self.t5Builder = t5Builder
        self.t7Builder = t7Builder
        self.t4Builder = t4Builder
        self.t3Builder = t3Builder
    }

    @Forwarded let gamma: Gamma
    @Instantiated let beta: Beta
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T7: Instantiable {
    public init(t6Builder: Instantiator<T6>, beta: Beta, alpha: Alpha, gamma: Gamma?) {
        self.t6Builder = t6Builder
        self.beta = beta
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Forwarded let beta: Beta
    @Instantiated let alpha: Alpha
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
