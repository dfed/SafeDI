import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t1Builder: Instantiator<T1>, t3: T3, t4: T4) {
        self.t1Builder = t1Builder
        self.t3 = t3
        self.t4 = t4
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3: T3
    @Instantiated let t4: T4
}

@Instantiable
public final class T1: Instantiable {
    public init(beta: Beta, alpha: Alpha?, t3: T3, t2: T2, t1Builder: Instantiator<T1>) {
        self.beta = beta
        self.alpha = alpha
        self.t3 = t3
        self.t2 = t2
        self.t1Builder = t1Builder
    }

    @Forwarded let beta: Beta
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let t3: T3
    @Instantiated let t2: T2
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T2: Instantiable {
    public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>, alpha: Alpha?) {
        self.t3Builder = t3Builder
        self.t4Builder = t4Builder
        self.alpha = alpha
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4Builder: Instantiator<T4>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T3: Instantiable {
    public init(t3Builder: Instantiator<T3>, t2Builder: Instantiator<T2>, t4Builder: Instantiator<T4>) {
        self.t3Builder = t3Builder
        self.t2Builder = t2Builder
        self.t4Builder = t4Builder
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T4: Instantiable {
    public init(beta: Beta?, t3Builder: Instantiator<T3>) {
        self.beta = beta
        self.t3Builder = t3Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t3Builder: Instantiator<T3>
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
