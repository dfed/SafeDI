import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t4Builder: Instantiator<T4>, t2Builder: Instantiator<T2>, t5Builder: Instantiator<T5>, t6: T6) {
        self.t4Builder = t4Builder
        self.t2Builder = t2Builder
        self.t5Builder = t5Builder
        self.t6 = t6
    }

    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t6: T6
}

@Instantiable
public final class T1: Instantiable {
    public init(beta: Beta?, t4Builder: Instantiator<T4>, t5: T5, t2Builder: Instantiator<T2>, t6: T6) {
        self.beta = beta
        self.t4Builder = t4Builder
        self.t5 = t5
        self.t2Builder = t2Builder
        self.t6 = t6
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5: T5
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t6: T6
}

@Instantiable
public final class T2: Instantiable {
    public init(alpha: Alpha, t4Builder: Instantiator<T4>, t2Builder: Instantiator<T2>, t6: T6, t5: T5) {
        self.alpha = alpha
        self.t4Builder = t4Builder
        self.t2Builder = t2Builder
        self.t6 = t6
        self.t5 = t5
    }

    @Forwarded let alpha: Alpha
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t6: T6
    @Instantiated let t5: T5
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha?, beta: Beta?, t5: T5, t4Builder: Instantiator<T4>) {
        self.alpha = alpha
        self.beta = beta
        self.t5 = t5
        self.t4Builder = t4Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t5: T5
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T4: Instantiable {
    public init(beta: Beta, alpha: Alpha, t6: T6) {
        self.beta = beta
        self.alpha = alpha
        self.t6 = t6
    }

    @Forwarded let beta: Beta
    @Instantiated let alpha: Alpha
    @Instantiated let t6: T6
}

@Instantiable
public final class T5: Instantiable {
    public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>) {
        self.t1Builder = t1Builder
        self.t3Builder = t3Builder
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T6: Instantiable {
    public init() {

    }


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
