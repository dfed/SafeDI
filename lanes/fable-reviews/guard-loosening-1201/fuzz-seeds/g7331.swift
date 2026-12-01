import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t2Builder: Instantiator<T2>, t4Builder: Instantiator<T4>) {
        self.t2Builder = t2Builder
        self.t4Builder = t4Builder
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T1: Instantiable {
    public init(t2Builder: Instantiator<T2>, t4Builder: Instantiator<T4>, alpha: Alpha?) {
        self.t2Builder = t2Builder
        self.t4Builder = t4Builder
        self.alpha = alpha
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t4Builder: Instantiator<T4>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T2: Instantiable {
    public init(t4: T4, t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>, alpha: Alpha) {
        self.t4 = t4
        self.t2Builder = t2Builder
        self.t3Builder = t3Builder
        self.alpha = alpha
    }

    @Instantiated let t4: T4
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3Builder: Instantiator<T3>
    @Forwarded let alpha: Alpha
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha?, beta: Beta?, t5Builder: Instantiator<T5>, t3Builder: Instantiator<T3>) {
        self.alpha = alpha
        self.beta = beta
        self.t5Builder = t5Builder
        self.t3Builder = t3Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T4: Instantiable {
    public init(t1Builder: Instantiator<T1>, t5Builder: Instantiator<T5>) {
        self.t1Builder = t1Builder
        self.t5Builder = t5Builder
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T5: Instantiable {
    public init(beta: Beta, alpha: Alpha?, t5Builder: Instantiator<T5>, t1Builder: Instantiator<T1>) {
        self.beta = beta
        self.alpha = alpha
        self.t5Builder = t5Builder
        self.t1Builder = t1Builder
    }

    @Forwarded let beta: Beta
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t1Builder: Instantiator<T1>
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
