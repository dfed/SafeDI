import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t1Builder: Instantiator<T1>, t4: T4, t5: T5, t6Builder: Instantiator<T6>) {
        self.t1Builder = t1Builder
        self.t4 = t4
        self.t5 = t5
        self.t6Builder = t6Builder
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t4: T4
    @Instantiated let t5: T5
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T1: Instantiable {
    public init(t3: LazilyInstantiated<T3>, alpha: Alpha?, gamma: Gamma?) {
        self.t3 = t3
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t3: LazilyInstantiated<T3>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T2: Instantiable {
    public init(t1Builder: Instantiator<T1>, t7Builder: Instantiator<T7>, gamma: Gamma?) {
        self.t1Builder = t1Builder
        self.t7Builder = t7Builder
        self.gamma = gamma
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t7Builder: Instantiator<T7>
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T3: Instantiable {
    public init(gamma: Gamma, t6: T6, t4: T4, t7: T7) {
        self.gamma = gamma
        self.t6 = t6
        self.t4 = t4
        self.t7 = t7
    }

    @Instantiated let gamma: Gamma
    @Instantiated let t6: T6
    @Instantiated let t4: T4
    @Instantiated let t7: T7
}

@Instantiable
public final class T4: Instantiable {
    public init(t2Builder: Instantiator<T2>, alpha: Alpha, gamma: Gamma?) {
        self.t2Builder = t2Builder
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let alpha: Alpha
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T5: Instantiable {
    public init(t6Builder: Instantiator<T6>, t3Builder: Instantiator<T3>, alpha: Alpha, gamma: Gamma?) {
        self.t6Builder = t6Builder
        self.t3Builder = t3Builder
        self.alpha = alpha
        self.gamma = gamma
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let alpha: Alpha
    @Received(onlyIfAvailable: true) let gamma: Gamma?
}

@Instantiable
public final class T6: Instantiable {
    public init(t1Builder: Instantiator<T1>, t7Builder: Instantiator<T7>) {
        self.t1Builder = t1Builder
        self.t7Builder = t7Builder
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t7Builder: Instantiator<T7>
}

@Instantiable
public final class T7: Instantiable {
    public init(t2Builder: Instantiator<T2>) {
        self.t2Builder = t2Builder
    }

    @Instantiated let t2Builder: Instantiator<T2>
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
