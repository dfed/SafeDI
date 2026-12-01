import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t3: T3, t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>, beta: Beta) {
        self.t3 = t3
        self.t2Builder = t2Builder
        self.t1Builder = t1Builder
        self.beta = beta
    }

    @Instantiated let t3: T3
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let beta: Beta
}

@Instantiable
public final class T1: Instantiable {
    public init(t4: T4, t5: T5, t3: T3, t2Builder: Instantiator<T2>, beta: Beta) {
        self.t4 = t4
        self.t5 = t5
        self.t3 = t3
        self.t2Builder = t2Builder
        self.beta = beta
    }

    @Instantiated let t4: T4
    @Instantiated let t5: T5
    @Instantiated let t3: T3
    @Instantiated let t2Builder: Instantiator<T2>
    @Forwarded let beta: Beta
}

@Instantiable
public final class T2: Instantiable {
    public init(alpha: Alpha, beta: Beta, t4Builder: Instantiator<T4>) {
        self.alpha = alpha
        self.beta = beta
        self.t4Builder = t4Builder
    }

    @Forwarded let alpha: Alpha
    @Instantiated let beta: Beta
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T3: Instantiable {
    public init(t4: T4, t5: T5) {
        self.t4 = t4
        self.t5 = t5
    }

    @Instantiated let t4: T4
    @Instantiated let t5: T5
}

@Instantiable
public final class T4: Instantiable {
    public init(t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>) {
        self.t2Builder = t2Builder
        self.t1Builder = t1Builder
        self.t3Builder = t3Builder
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T5: Instantiable {
    public init(alpha: Alpha?, beta: Beta?, t1Builder: Instantiator<T1>) {
        self.alpha = alpha
        self.beta = beta
        self.t1Builder = t1Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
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
