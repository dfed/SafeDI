import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t3: T3, t2: T2, t6Builder: Instantiator<T6>) {
        self.t3 = t3
        self.t2 = t2
        self.t6Builder = t6Builder
    }

    @Instantiated let t3: T3
    @Instantiated let t2: T2
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T1: Instantiable {
    public init(beta: Beta, t6Builder: Instantiator<T6>, t4Builder: Instantiator<T4>) {
        self.beta = beta
        self.t6Builder = t6Builder
        self.t4Builder = t4Builder
    }

    @Forwarded let beta: Beta
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T2: Instantiable {
    public init(alpha: Alpha, beta: Beta?, t3: T3) {
        self.alpha = alpha
        self.beta = beta
        self.t3 = t3
    }

    @Instantiated let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t3: T3
}

@Instantiable
public final class T3: Instantiable {
    public init(t5: T5) {
        self.t5 = t5
    }

    @Instantiated let t5: T5
}

@Instantiable
public final class T4: Instantiable {
    public init(beta: Beta, t5: T5, t3Builder: Instantiator<T3>) {
        self.beta = beta
        self.t5 = t5
        self.t3Builder = t3Builder
    }

    @Forwarded let beta: Beta
    @Instantiated let t5: T5
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T5: Instantiable {
    public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>, t2Builder: Instantiator<T2>, alpha: Alpha?, beta: Beta?) {
        self.t3Builder = t3Builder
        self.t4Builder = t4Builder
        self.t2Builder = t2Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t2Builder: Instantiator<T2>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T6: Instantiable {
    public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>, alpha: Alpha?, beta: Beta?) {
        self.t1Builder = t1Builder
        self.t3Builder = t3Builder
        self.t4Builder = t4Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4Builder: Instantiator<T4>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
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
