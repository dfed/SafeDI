import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t2: T2, t6Builder: Instantiator<T6>, t1Builder: Instantiator<T1>) {
        self.t2 = t2
        self.t6Builder = t6Builder
        self.t1Builder = t1Builder
    }

    @Instantiated let t2: T2
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T1: Instantiable {
    public init(beta: Beta?, t3Builder: Instantiator<T3>, t6Builder: Instantiator<T6>, t4: T4, t2Builder: Instantiator<T2>) {
        self.beta = beta
        self.t3Builder = t3Builder
        self.t6Builder = t6Builder
        self.t4 = t4
        self.t2Builder = t2Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t4: T4
    @Instantiated let t2Builder: Instantiator<T2>
}

@Instantiable
public final class T2: Instantiable {
    public init(t6Builder: Instantiator<T6>, t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, t4: T4) {
        self.t6Builder = t6Builder
        self.t1Builder = t1Builder
        self.t3Builder = t3Builder
        self.t4 = t4
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4: T4
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha?, beta: Beta, t5: LazilyInstantiated<T5>, t6Builder: Instantiator<T6>, t1Builder: Instantiator<T1>) {
        self.alpha = alpha
        self.beta = beta
        self.t5 = t5
        self.t6Builder = t6Builder
        self.t1Builder = t1Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Instantiated let beta: Beta
    @Instantiated let t5: LazilyInstantiated<T5>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T4: Instantiable {
    public init(t5: T5, t4Builder: Instantiator<T4>, t1Builder: Instantiator<T1>, alpha: Alpha) {
        self.t5 = t5
        self.t4Builder = t4Builder
        self.t1Builder = t1Builder
        self.alpha = alpha
    }

    @Instantiated let t5: T5
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let alpha: Alpha
}

@Instantiable
public final class T5: Instantiable {
    public init(alpha: Alpha?, gamma: Gamma?, t6Builder: Instantiator<T6>) {
        self.alpha = alpha
        self.gamma = gamma
        self.t6Builder = t6Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T6: Instantiable {
    public init(alpha: Alpha, t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>) {
        self.alpha = alpha
        self.t2Builder = t2Builder
        self.t3Builder = t3Builder
    }

    @Forwarded let alpha: Alpha
    @Instantiated let t2Builder: Instantiator<T2>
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

@Instantiable
public final class Gamma: Instantiable {
    public init() {

    }


}
