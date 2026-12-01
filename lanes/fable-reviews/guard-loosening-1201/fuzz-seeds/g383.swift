import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t2Builder: Instantiator<T2>, t3: T3, t7Builder: Instantiator<T7>) {
        self.t2Builder = t2Builder
        self.t3 = t3
        self.t7Builder = t7Builder
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3: T3
    @Instantiated let t7Builder: Instantiator<T7>
}

@Instantiable
public final class T1: Instantiable {
    public init(t3: LazilyInstantiated<T3>, t4: LazilyInstantiated<T4>, t1Builder: Instantiator<T1>, t6: T6, t2Builder: Instantiator<T2>, alpha: Alpha?) {
        self.t3 = t3
        self.t4 = t4
        self.t1Builder = t1Builder
        self.t6 = t6
        self.t2Builder = t2Builder
        self.alpha = alpha
    }

    @Instantiated let t3: LazilyInstantiated<T3>
    @Instantiated let t4: LazilyInstantiated<T4>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t6: T6
    @Instantiated let t2Builder: Instantiator<T2>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T2: Instantiable {
    public init(t3: T3, t6: T6, t7Builder: Instantiator<T7>, alpha: Alpha, gamma: Gamma?) {
        self.t3 = t3
        self.t6 = t6
        self.t7Builder = t7Builder
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t3: T3
    @Instantiated let t6: T6
    @Instantiated let t7Builder: Instantiator<T7>
    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T3: Instantiable {
    public init(t4: LazilyInstantiated<T4>, t2Builder: Instantiator<T2>, t6Builder: Instantiator<T6>, alpha: Alpha, beta: Beta, gamma: Gamma?) {
        self.t4 = t4
        self.t2Builder = t2Builder
        self.t6Builder = t6Builder
        self.alpha = alpha
        self.beta = beta
        self.gamma = gamma
    }

    @Instantiated let t4: LazilyInstantiated<T4>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let alpha: Alpha
    @Instantiated let beta: Beta
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T4: Instantiable {
    public init(t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t7Builder: Instantiator<T7>, alpha: Alpha?, gamma: Gamma?) {
        self.t4Builder = t4Builder
        self.t5Builder = t5Builder
        self.t7Builder = t7Builder
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t7Builder: Instantiator<T7>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T5: Instantiable {
    public init(alpha: Alpha, beta: Beta?) {
        self.alpha = alpha
        self.beta = beta
    }

    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T6: Instantiable {
    public init(t2Builder: Instantiator<T2>, t5Builder: Instantiator<T5>, t7Builder: Instantiator<T7>, alpha: Alpha?, beta: Beta?) {
        self.t2Builder = t2Builder
        self.t5Builder = t5Builder
        self.t7Builder = t7Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t7Builder: Instantiator<T7>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T7: Instantiable {
    public init(alpha: Alpha, t4Builder: Instantiator<T4>, t3Builder: Instantiator<T3>, t7Builder: Instantiator<T7>) {
        self.alpha = alpha
        self.t4Builder = t4Builder
        self.t3Builder = t3Builder
        self.t7Builder = t7Builder
    }

    @Forwarded let alpha: Alpha
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t3Builder: Instantiator<T3>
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
