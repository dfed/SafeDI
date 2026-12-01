import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t3: T3, t4Builder: Instantiator<T4>, t1Builder: Instantiator<T1>) {
        self.t3 = t3
        self.t4Builder = t4Builder
        self.t1Builder = t1Builder
    }

    @Instantiated let t3: T3
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T1: Instantiable {
    public init(t3: T3, t7Builder: Instantiator<T7>, alpha: Alpha, beta: Beta?) {
        self.t3 = t3
        self.t7Builder = t7Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t3: T3
    @Instantiated let t7Builder: Instantiator<T7>
    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T2: Instantiable {
    public init(t7Builder: Instantiator<T7>, t4Builder: Instantiator<T4>, beta: Beta?) {
        self.t7Builder = t7Builder
        self.t4Builder = t4Builder
        self.beta = beta
    }

    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t4Builder: Instantiator<T4>
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha?, t3Builder: Instantiator<T3>, t6Builder: Instantiator<T6>, t7Builder: Instantiator<T7>, t1Builder: Instantiator<T1>, t4: T4, t5: T5) {
        self.alpha = alpha
        self.t3Builder = t3Builder
        self.t6Builder = t6Builder
        self.t7Builder = t7Builder
        self.t1Builder = t1Builder
        self.t4 = t4
        self.t5 = t5
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4: T4
    @Instantiated let t5: T5
}

@Instantiable
public final class T4: Instantiable {
    public init(alpha: Alpha?, beta: Beta, gamma: Gamma?, t7Builder: Instantiator<T7>, t1Builder: Instantiator<T1>) {
        self.alpha = alpha
        self.beta = beta
        self.gamma = gamma
        self.t7Builder = t7Builder
        self.t1Builder = t1Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let beta: Beta
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T5: Instantiable {
    public init(beta: Beta?, gamma: Gamma, t7Builder: Instantiator<T7>, t5Builder: Instantiator<T5>) {
        self.beta = beta
        self.gamma = gamma
        self.t7Builder = t7Builder
        self.t5Builder = t5Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let gamma: Gamma
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T6: Instantiable {
    public init(alpha: Alpha, t3Builder: Instantiator<T3>, t2Builder: Instantiator<T2>) {
        self.alpha = alpha
        self.t3Builder = t3Builder
        self.t2Builder = t2Builder
    }

    @Forwarded let alpha: Alpha
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t2Builder: Instantiator<T2>
}

@Instantiable
public final class T7: Instantiable {
    public init(t3Builder: Instantiator<T3>, t1Builder: Instantiator<T1>, t4Builder: Instantiator<T4>, beta: Beta, alpha: Alpha?) {
        self.t3Builder = t3Builder
        self.t1Builder = t1Builder
        self.t4Builder = t4Builder
        self.beta = beta
        self.alpha = alpha
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4Builder: Instantiator<T4>
    @Forwarded let beta: Beta
    @Received(onlyIfAvailable: true) let alpha: Alpha?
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
