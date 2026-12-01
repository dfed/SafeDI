import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>, t2: T2, t1: T1) {
        self.t3Builder = t3Builder
        self.t4Builder = t4Builder
        self.t2 = t2
        self.t1 = t1
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t2: T2
    @Instantiated let t1: T1
}

@Instantiable
public final class T1: Instantiable {
    public init(t2Builder: Instantiator<T2>, t4Builder: Instantiator<T4>) {
        self.t2Builder = t2Builder
        self.t4Builder = t4Builder
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T2: Instantiable {
    public init(t4Builder: Instantiator<T4>, t3: T3, alpha: Alpha?, beta: Beta?) {
        self.t4Builder = t4Builder
        self.t3 = t3
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t3: T3
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha?, beta: Beta?, t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>) {
        self.alpha = alpha
        self.beta = beta
        self.t1Builder = t1Builder
        self.t3Builder = t3Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T4: Instantiable {
    public init(beta: Beta, t3Builder: Instantiator<T3>) {
        self.beta = beta
        self.t3Builder = t3Builder
    }

    @Forwarded let beta: Beta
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
