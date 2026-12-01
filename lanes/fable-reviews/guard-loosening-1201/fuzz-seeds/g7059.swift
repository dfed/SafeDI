import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t5: T5, t3Builder: Instantiator<T3>, t6Builder: Instantiator<T6>) {
        self.t5 = t5
        self.t3Builder = t3Builder
        self.t6Builder = t6Builder
    }

    @Instantiated let t5: T5
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T1: Instantiable {
    public init(t2: T2, t6Builder: Instantiator<T6>, t1Builder: Instantiator<T1>, t4Builder: Instantiator<T4>, alpha: Alpha, beta: Beta?) {
        self.t2 = t2
        self.t6Builder = t6Builder
        self.t1Builder = t1Builder
        self.t4Builder = t4Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t2: T2
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4Builder: Instantiator<T4>
    @Received let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T2: Instantiable {
    public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>, t5: T5) {
        self.t3Builder = t3Builder
        self.t4Builder = t4Builder
        self.t5 = t5
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5: T5
}

@Instantiable
public final class T3: Instantiable {
    public init(t6Builder: Instantiator<T6>, t2Builder: Instantiator<T2>, alpha: Alpha) {
        self.t6Builder = t6Builder
        self.t2Builder = t2Builder
        self.alpha = alpha
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t2Builder: Instantiator<T2>
    @Forwarded let alpha: Alpha
}

@Instantiable
public final class T4: Instantiable {
    public init(t3Builder: Instantiator<T3>, t6Builder: Instantiator<T6>, alpha: Alpha, beta: Beta?) {
        self.t3Builder = t3Builder
        self.t6Builder = t6Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6Builder: Instantiator<T6>
    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T5: Instantiable {
    public init(gamma: Gamma?, t6Builder: Instantiator<T6>) {
        self.gamma = gamma
        self.t6Builder = t6Builder
    }

    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T6: Instantiable {
    public init(gamma: Gamma, alpha: Alpha?, beta: Beta?, t3Builder: Instantiator<T3>, t5Builder: Instantiator<T5>) {
        self.gamma = gamma
        self.alpha = alpha
        self.beta = beta
        self.t3Builder = t3Builder
        self.t5Builder = t5Builder
    }

    @Forwarded let gamma: Gamma
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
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
