import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t2: T2, t5Builder: Instantiator<T5>, t4: LazilyInstantiated<T4>, t6Builder: Instantiator<T6>, t3Builder: Instantiator<T3>, t7Builder: Instantiator<T7>) {
        self.t2 = t2
        self.t5Builder = t5Builder
        self.t4 = t4
        self.t6Builder = t6Builder
        self.t3Builder = t3Builder
        self.t7Builder = t7Builder
    }

    @Instantiated let t2: T2
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t4: LazilyInstantiated<T4>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t7Builder: Instantiator<T7>
}

@Instantiable
public final class T1: Instantiable {
    public init(t2Builder: Instantiator<T2>, t4: LazilyInstantiated<T4>, t3: T3, t7Builder: Instantiator<T7>, alpha: Alpha, gamma: Gamma) {
        self.t2Builder = t2Builder
        self.t4 = t4
        self.t3 = t3
        self.t7Builder = t7Builder
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t4: LazilyInstantiated<T4>
    @Instantiated let t3: T3
    @Instantiated let t7Builder: Instantiator<T7>
    @Forwarded let alpha: Alpha
    @Instantiated let gamma: Gamma
}

@Instantiable
public final class T2: Instantiable {
    public init(t2Builder: Instantiator<T2>, t3: T3, beta: Beta?) {
        self.t2Builder = t2Builder
        self.t3 = t3
        self.beta = beta
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3: T3
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T3: Instantiable {
    public init(t7: T7, t5Builder: Instantiator<T5>, t6Builder: Instantiator<T6>) {
        self.t7 = t7
        self.t5Builder = t5Builder
        self.t6Builder = t6Builder
    }

    @Instantiated let t7: T7
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T4: Instantiable {
    public init(alpha: Alpha, beta: Beta?, t7: T7, t5Builder: Instantiator<T5>, t6Builder: Instantiator<T6>) {
        self.alpha = alpha
        self.beta = beta
        self.t7 = t7
        self.t5Builder = t5Builder
        self.t6Builder = t6Builder
    }

    @Instantiated let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t7: T7
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T5: Instantiable {
    public init(beta: Beta, alpha: Alpha?, t4Builder: Instantiator<T4>, t1Builder: Instantiator<T1>, t5Builder: Instantiator<T5>) {
        self.beta = beta
        self.alpha = alpha
        self.t4Builder = t4Builder
        self.t1Builder = t1Builder
        self.t5Builder = t5Builder
    }

    @Forwarded let beta: Beta
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T6: Instantiable {
    public init(t7Builder: Instantiator<T7>, t3Builder: Instantiator<T3>, gamma: Gamma) {
        self.t7Builder = t7Builder
        self.t3Builder = t3Builder
        self.gamma = gamma
    }

    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t3Builder: Instantiator<T3>
    @Forwarded let gamma: Gamma
}

@Instantiable
public final class T7: Instantiable {
    public init(t3Builder: Instantiator<T3>, t2Builder: Instantiator<T2>, t5Builder: Instantiator<T5>, t6Builder: Instantiator<T6>) {
        self.t3Builder = t3Builder
        self.t2Builder = t2Builder
        self.t5Builder = t5Builder
        self.t6Builder = t6Builder
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t5Builder: Instantiator<T5>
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
