import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t6Builder: Instantiator<T6>, t1: T1, t5: T5) {
        self.t6Builder = t6Builder
        self.t1 = t1
        self.t5 = t5
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t1: T1
    @Instantiated let t5: T5
}

@Instantiable
public final class T1: Instantiable {
    public init(t3: T3, t4: T4, t2: T2) {
        self.t3 = t3
        self.t4 = t4
        self.t2 = t2
    }

    @Instantiated let t3: T3
    @Instantiated let t4: T4
    @Instantiated let t2: T2
}

@Instantiable
public final class T2: Instantiable {
    public init(t1Builder: Instantiator<T1>, t6: T6, alpha: Alpha?) {
        self.t1Builder = t1Builder
        self.t6 = t6
        self.alpha = alpha
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t6: T6
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha, beta: Beta?, t4: T4, t6Builder: Instantiator<T6>, t3Builder: Instantiator<T3>) {
        self.alpha = alpha
        self.beta = beta
        self.t4 = t4
        self.t6Builder = t6Builder
        self.t3Builder = t3Builder
    }

    @Instantiated let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t4: T4
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T4: Instantiable {
    public init(t1Builder: Instantiator<T1>) {
        self.t1Builder = t1Builder
    }

    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T5: Instantiable {
    public init(alpha: Alpha?, beta: Beta?, t6: T6, t2Builder: Instantiator<T2>) {
        self.alpha = alpha
        self.beta = beta
        self.t6 = t6
        self.t2Builder = t2Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t6: T6
    @Instantiated let t2Builder: Instantiator<T2>
}

@Instantiable
public final class T6: Instantiable {
    public init(beta: Beta?, t1Builder: Instantiator<T1>) {
        self.beta = beta
        self.t1Builder = t1Builder
    }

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
