import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t5Builder: Instantiator<T5>, t2: T2, t3Builder: Instantiator<T3>, t6Builder: Instantiator<T6>, t1: T1) {
        self.t5Builder = t5Builder
        self.t2 = t2
        self.t3Builder = t3Builder
        self.t6Builder = t6Builder
        self.t1 = t1
    }

    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t2: T2
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t1: T1
}

@Instantiable
public final class T1: Instantiable {
    public init(beta: Beta, t7Builder: Instantiator<T7>, t6Builder: Instantiator<T6>, t5Builder: Instantiator<T5>) {
        self.beta = beta
        self.t7Builder = t7Builder
        self.t6Builder = t6Builder
        self.t5Builder = t5Builder
    }

    @Instantiated let beta: Beta
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T2: Instantiable {
    public init(t6Builder: Instantiator<T6>, t7: T7, alpha: Alpha?) {
        self.t6Builder = t6Builder
        self.t7 = t7
        self.alpha = alpha
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t7: T7
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T3: Instantiable {
    public init(t2Builder: Instantiator<T2>) {
        self.t2Builder = t2Builder
    }

    @Instantiated let t2Builder: Instantiator<T2>
}

@Instantiable
public final class T4: Instantiable {
    public init(alpha: Alpha?, gamma: Gamma?, t1Builder: Instantiator<T1>, t5Builder: Instantiator<T5>, t4Builder: Instantiator<T4>) {
        self.alpha = alpha
        self.gamma = gamma
        self.t1Builder = t1Builder
        self.t5Builder = t5Builder
        self.t4Builder = t4Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T5: Instantiable {
    public init(t7: T7, t4Builder: Instantiator<T4>, alpha: Alpha, beta: Beta?, gamma: Gamma?) {
        self.t7 = t7
        self.t4Builder = t4Builder
        self.alpha = alpha
        self.beta = beta
        self.gamma = gamma
    }

    @Instantiated let t7: T7
    @Instantiated let t4Builder: Instantiator<T4>
    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T6: Instantiable {
    public init(gamma: Gamma, alpha: LazilyInstantiated<Alpha>) {
        self.gamma = gamma
        self.alpha = alpha
    }

    @Forwarded let gamma: Gamma
    @Instantiated let alpha: LazilyInstantiated<Alpha>
}

@Instantiable
public final class T7: Instantiable {
    public init(t2Builder: Instantiator<T2>, t5Builder: Instantiator<T5>, beta: Beta?, gamma: Gamma?) {
        self.t2Builder = t2Builder
        self.t5Builder = t5Builder
        self.beta = beta
        self.gamma = gamma
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t5Builder: Instantiator<T5>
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
