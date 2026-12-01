import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t4: T4, t3: T3, t1Builder: Instantiator<T1>, t5Builder: Instantiator<T5>, t6Builder: Instantiator<T6>, t2Builder: Instantiator<T2>) {
        self.t4 = t4
        self.t3 = t3
        self.t1Builder = t1Builder
        self.t5Builder = t5Builder
        self.t6Builder = t6Builder
        self.t2Builder = t2Builder
    }

    @Instantiated let t4: T4
    @Instantiated let t3: T3
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t2Builder: Instantiator<T2>
}

@Instantiable
public final class T1: Instantiable {
    public init(alpha: Alpha, gamma: LazilyInstantiated<Gamma>, t2Builder: Instantiator<T2>, t4: T4, t3: T3) {
        self.alpha = alpha
        self.gamma = gamma
        self.t2Builder = t2Builder
        self.t4 = t4
        self.t3 = t3
    }

    @Forwarded let alpha: Alpha
    @Instantiated let gamma: LazilyInstantiated<Gamma>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t4: T4
    @Instantiated let t3: T3
}

@Instantiable
public final class T2: Instantiable {
    public init(gamma: Gamma, t6: T6, t3: T3, t4: T4) {
        self.gamma = gamma
        self.t6 = t6
        self.t3 = t3
        self.t4 = t4
    }

    @Forwarded let gamma: Gamma
    @Instantiated let t6: T6
    @Instantiated let t3: T3
    @Instantiated let t4: T4
}

@Instantiable
public final class T3: Instantiable {
    public init(t5Builder: Instantiator<T5>, t4Builder: Instantiator<T4>, t1Builder: Instantiator<T1>, t6: T6, beta: Beta?, gamma: Gamma) {
        self.t5Builder = t5Builder
        self.t4Builder = t4Builder
        self.t1Builder = t1Builder
        self.t6 = t6
        self.beta = beta
        self.gamma = gamma
    }

    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t6: T6
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let gamma: Gamma
}

@Instantiable
public final class T4: Instantiable {
    public init(gamma: LazilyInstantiated<Gamma>, t4Builder: Instantiator<T4>, t5: T5, t6: LazilyInstantiated<T6>, t3Builder: Instantiator<T3>) {
        self.gamma = gamma
        self.t4Builder = t4Builder
        self.t5 = t5
        self.t6 = t6
        self.t3Builder = t3Builder
    }

    @Instantiated let gamma: LazilyInstantiated<Gamma>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5: T5
    @Instantiated let t6: LazilyInstantiated<T6>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T5: Instantiable {
    public init(t1Builder: Instantiator<T1>, alpha: Alpha?, beta: Beta?) {
        self.t1Builder = t1Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T6: Instantiable {
    public init(t3Builder: Instantiator<T3>, t5Builder: Instantiator<T5>, t6Builder: Instantiator<T6>) {
        self.t3Builder = t3Builder
        self.t5Builder = t5Builder
        self.t6Builder = t6Builder
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t6Builder: Instantiator<T6>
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
