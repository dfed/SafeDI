import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t3Builder: Instantiator<T3>, t6: T6, t2: LazilyInstantiated<T2>, t1Builder: Instantiator<T1>) {
        self.t3Builder = t3Builder
        self.t6 = t6
        self.t2 = t2
        self.t1Builder = t1Builder
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6: T6
    @Instantiated let t2: LazilyInstantiated<T2>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T1: Instantiable {
    public init(t5: T5, t4: T4, t3: T3, alpha: Alpha) {
        self.t5 = t5
        self.t4 = t4
        self.t3 = t3
        self.alpha = alpha
    }

    @Instantiated let t5: T5
    @Instantiated let t4: T4
    @Instantiated let t3: T3
    @Forwarded let alpha: Alpha
}

@Instantiable
public final class T2: Instantiable {
    public init(t5: T5, t1Builder: Instantiator<T1>, alpha: Alpha?, beta: Beta?, gamma: Gamma?) {
        self.t5 = t5
        self.t1Builder = t1Builder
        self.alpha = alpha
        self.beta = beta
        self.gamma = gamma
    }

    @Instantiated let t5: T5
    @Instantiated let t1Builder: Instantiator<T1>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T3: Instantiable {
    public init(t3Builder: Instantiator<T3>, t6: T6, t4: T4, t1Builder: Instantiator<T1>, beta: Beta?) {
        self.t3Builder = t3Builder
        self.t6 = t6
        self.t4 = t4
        self.t1Builder = t1Builder
        self.beta = beta
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6: T6
    @Instantiated let t4: T4
    @Instantiated let t1Builder: Instantiator<T1>
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T4: Instantiable {
    public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, t6: T6, t2Builder: Instantiator<T2>, t5: T5, t4Builder: Instantiator<T4>, alpha: Alpha?) {
        self.t1Builder = t1Builder
        self.t3Builder = t3Builder
        self.t6 = t6
        self.t2Builder = t2Builder
        self.t5 = t5
        self.t4Builder = t4Builder
        self.alpha = alpha
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6: T6
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t5: T5
    @Instantiated let t4Builder: Instantiator<T4>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T5: Instantiable {
    public init(beta: Beta?) {
        self.beta = beta
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T6: Instantiable {
    public init(gamma: Gamma?, t3Builder: Instantiator<T3>, t5Builder: Instantiator<T5>) {
        self.gamma = gamma
        self.t3Builder = t3Builder
        self.t5Builder = t5Builder
    }

    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t5Builder: Instantiator<T5>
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
