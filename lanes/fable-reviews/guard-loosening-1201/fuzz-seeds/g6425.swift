import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t6Builder: Instantiator<T6>, t7: T7, t2: T2) {
        self.t6Builder = t6Builder
        self.t7 = t7
        self.t2 = t2
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t7: T7
    @Instantiated let t2: T2
}

@Instantiable
public final class T1: Instantiable {
    public init(beta: Beta, t2: T2, t3Builder: Instantiator<T3>, t6: T6, t5Builder: Instantiator<T5>, t7: T7) {
        self.beta = beta
        self.t2 = t2
        self.t3Builder = t3Builder
        self.t6 = t6
        self.t5Builder = t5Builder
        self.t7 = t7
    }

    @Forwarded let beta: Beta
    @Instantiated let t2: T2
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6: T6
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t7: T7
}

@Instantiable
public final class T2: Instantiable {
    public init(t6: T6, t7Builder: Instantiator<T7>, t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>, alpha: Alpha?, beta: Beta?) {
        self.t6 = t6
        self.t7Builder = t7Builder
        self.t4Builder = t4Builder
        self.t5Builder = t5Builder
        self.t2Builder = t2Builder
        self.t1Builder = t1Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t6: T6
    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t1Builder: Instantiator<T1>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T3: Instantiable {
    public init(alpha: Alpha, beta: Beta?, t4: T4) {
        self.alpha = alpha
        self.beta = beta
        self.t4 = t4
    }

    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t4: T4
}

@Instantiable
public final class T4: Instantiable {
    public init(alpha: Alpha?, beta: Beta?, t7: T7, t6: T6, t5Builder: Instantiator<T5>, t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>) {
        self.alpha = alpha
        self.beta = beta
        self.t7 = t7
        self.t6 = t6
        self.t5Builder = t5Builder
        self.t3Builder = t3Builder
        self.t4Builder = t4Builder
    }

    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t7: T7
    @Instantiated let t6: T6
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T5: Instantiable {
    public init(alpha: Alpha, t7: T7) {
        self.alpha = alpha
        self.t7 = t7
    }

    @Forwarded let alpha: Alpha
    @Instantiated let t7: T7
}

@Instantiable
public final class T6: Instantiable {
    public init(t6Builder: Instantiator<T6>, alpha: LazilyInstantiated<Alpha>) {
        self.t6Builder = t6Builder
        self.alpha = alpha
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let alpha: LazilyInstantiated<Alpha>
}

@Instantiable
public final class T7: Instantiable {
    public init(t7Builder: Instantiator<T7>, t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>) {
        self.t7Builder = t7Builder
        self.t2Builder = t2Builder
        self.t1Builder = t1Builder
    }

    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t2Builder: Instantiator<T2>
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
