import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t2: T2, t3: T3, t4: T4) {
        self.t2 = t2
        self.t3 = t3
        self.t4 = t4
    }

    @Instantiated let t2: T2
    @Instantiated let t3: T3
    @Instantiated let t4: T4
}

@Instantiable
public final class T1: Instantiable {
    public init(t5Builder: Instantiator<T5>, t3Builder: Instantiator<T3>, t2Builder: Instantiator<T2>) {
        self.t5Builder = t5Builder
        self.t3Builder = t3Builder
        self.t2Builder = t2Builder
    }

    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t2Builder: Instantiator<T2>
}

@Instantiable
public final class T2: Instantiable {
    public init(alpha: Alpha?, t3: T3, t5Builder: Instantiator<T5>) {
        self.alpha = alpha
        self.t3 = t3
        self.t5Builder = t5Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let t3: T3
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T3: Instantiable {
    public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>) {
        self.t3Builder = t3Builder
        self.t4Builder = t4Builder
        self.t5Builder = t5Builder
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T4: Instantiable {
    public init(alpha: Alpha?, beta: Beta?) {
        self.alpha = alpha
        self.beta = beta
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T5: Instantiable {
    public init(beta: Beta, t1Builder: Instantiator<T1>) {
        self.beta = beta
        self.t1Builder = t1Builder
    }

    @Forwarded let beta: Beta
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
