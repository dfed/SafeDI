import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t3Builder: Instantiator<T3>, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>) {
        self.t3Builder = t3Builder
        self.t5Builder = t5Builder
        self.t2Builder = t2Builder
        self.t1Builder = t1Builder
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T1: Instantiable {
    public init(alpha: Alpha, t3: T3, t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>) {
        self.alpha = alpha
        self.t3 = t3
        self.t1Builder = t1Builder
        self.t2Builder = t2Builder
    }

    @Forwarded let alpha: Alpha
    @Instantiated let t3: T3
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t2Builder: Instantiator<T2>
}

@Instantiable
public final class T2: Instantiable {
    public init(t5Builder: Instantiator<T5>, alpha: Alpha, beta: Beta?) {
        self.t5Builder = t5Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t5Builder: Instantiator<T5>
    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T3: Instantiable {
    public init(t2Builder: Instantiator<T2>, t4: LazilyInstantiated<T4>, t3Builder: Instantiator<T3>, beta: Beta?) {
        self.t2Builder = t2Builder
        self.t4 = t4
        self.t3Builder = t3Builder
        self.beta = beta
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t4: LazilyInstantiated<T4>
    @Instantiated let t3Builder: Instantiator<T3>
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T4: Instantiable {
    public init(t3Builder: Instantiator<T3>, t1Builder: Instantiator<T1>, t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>) {
        self.t3Builder = t3Builder
        self.t1Builder = t1Builder
        self.t4Builder = t4Builder
        self.t5Builder = t5Builder
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T5: Instantiable {
    public init(t4Builder: Instantiator<T4>, beta: Beta, alpha: Alpha?) {
        self.t4Builder = t4Builder
        self.beta = beta
        self.alpha = alpha
    }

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
