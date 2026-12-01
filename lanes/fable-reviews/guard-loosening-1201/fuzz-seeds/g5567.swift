import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t1: T1, t5: T5, t2: T2, t4Builder: Instantiator<T4>, t3: T3, beta: Beta) {
        self.t1 = t1
        self.t5 = t5
        self.t2 = t2
        self.t4Builder = t4Builder
        self.t3 = t3
        self.beta = beta
    }

    @Instantiated let t1: T1
    @Instantiated let t5: T5
    @Instantiated let t2: T2
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t3: T3
    @Instantiated let beta: Beta
}

@Instantiable
public final class T1: Instantiable {
    public init(t3: T3, t4: T4, t2: T2, alpha: Alpha?) {
        self.t3 = t3
        self.t4 = t4
        self.t2 = t2
        self.alpha = alpha
    }

    @Instantiated let t3: T3
    @Instantiated let t4: T4
    @Instantiated let t2: T2
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T2: Instantiable {
    public init(t7: T7, t3Builder: Instantiator<T3>, alpha: Alpha?, beta: Beta?) {
        self.t7 = t7
        self.t3Builder = t3Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t7: T7
    @Instantiated let t3Builder: Instantiator<T3>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T3: Instantiable {
    public init(t5Builder: Instantiator<T5>, t6Builder: Instantiator<T6>, t2Builder: Instantiator<T2>, alpha: Alpha?) {
        self.t5Builder = t5Builder
        self.t6Builder = t6Builder
        self.t2Builder = t2Builder
        self.alpha = alpha
    }

    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t2Builder: Instantiator<T2>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T4: Instantiable {
    public init(alpha: Alpha?, beta: Beta?, t6Builder: Instantiator<T6>, t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>) {
        self.alpha = alpha
        self.beta = beta
        self.t6Builder = t6Builder
        self.t1Builder = t1Builder
        self.t3Builder = t3Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T5: Instantiable {
    public init(t6Builder: Instantiator<T6>) {
        self.t6Builder = t6Builder
    }

    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T6: Instantiable {
    public init(beta: Beta, alpha: Alpha?, t7Builder: Instantiator<T7>, t1Builder: Instantiator<T1>) {
        self.beta = beta
        self.alpha = alpha
        self.t7Builder = t7Builder
        self.t1Builder = t1Builder
    }

    @Forwarded let beta: Beta
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T7: Instantiable {
    public init(t4Builder: Instantiator<T4>) {
        self.t4Builder = t4Builder
    }

    @Instantiated let t4Builder: Instantiator<T4>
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
