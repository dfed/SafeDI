import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t2: T2, t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>) {
        self.t2 = t2
        self.t3Builder = t3Builder
        self.t4Builder = t4Builder
    }

    @Instantiated let t2: T2
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t4Builder: Instantiator<T4>
}

@Instantiable
public final class T1: Instantiable {
    public init(t5: T5, t4: LazilyInstantiated<T4>, t6Builder: Instantiator<T6>, t1Builder: Instantiator<T1>, beta: Beta?) {
        self.t5 = t5
        self.t4 = t4
        self.t6Builder = t6Builder
        self.t1Builder = t1Builder
        self.beta = beta
    }

    @Instantiated let t5: T5
    @Instantiated let t4: LazilyInstantiated<T4>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t1Builder: Instantiator<T1>
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T2: Instantiable {
    public init(alpha: Alpha, beta: Beta?, t2Builder: Instantiator<T2>, t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t1Builder: Instantiator<T1>, t3: LazilyInstantiated<T3>) {
        self.alpha = alpha
        self.beta = beta
        self.t2Builder = t2Builder
        self.t4Builder = t4Builder
        self.t5Builder = t5Builder
        self.t1Builder = t1Builder
        self.t3 = t3
    }

    @Instantiated let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3: LazilyInstantiated<T3>
}

@Instantiable
public final class T3: Instantiable {
    public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, t7Builder: Instantiator<T7>, alpha: Alpha?) {
        self.t1Builder = t1Builder
        self.t3Builder = t3Builder
        self.t7Builder = t7Builder
        self.alpha = alpha
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t7Builder: Instantiator<T7>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T4: Instantiable {
    public init(t4Builder: Instantiator<T4>, t6Builder: Instantiator<T6>, t2Builder: Instantiator<T2>) {
        self.t4Builder = t4Builder
        self.t6Builder = t6Builder
        self.t2Builder = t2Builder
    }

    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t2Builder: Instantiator<T2>
}

@Instantiable
public final class T5: Instantiable {
    public init(t3Builder: Instantiator<T3>, t7: T7) {
        self.t3Builder = t3Builder
        self.t7 = t7
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t7: T7
}

@Instantiable
public final class T6: Instantiable {
    public init(t7Builder: Instantiator<T7>, t1Builder: Instantiator<T1>) {
        self.t7Builder = t7Builder
        self.t1Builder = t1Builder
    }

    @Instantiated let t7Builder: Instantiator<T7>
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T7: Instantiable {
    public init(alpha: Alpha, t7Builder: Instantiator<T7>) {
        self.alpha = alpha
        self.t7Builder = t7Builder
    }

    @Instantiated let alpha: Alpha
    @Instantiated let t7Builder: Instantiator<T7>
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
