import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t3Builder: Instantiator<T3>, t6Builder: Instantiator<T6>) {
        self.t3Builder = t3Builder
        self.t6Builder = t6Builder
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T1: Instantiable {
    public init(t4Builder: Instantiator<T4>, t6Builder: Instantiator<T6>, t2: LazilyInstantiated<T2>, alpha: Alpha?) {
        self.t4Builder = t4Builder
        self.t6Builder = t6Builder
        self.t2 = t2
        self.alpha = alpha
    }

    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t2: LazilyInstantiated<T2>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T2: Instantiable {
    public init(t1Builder: Instantiator<T1>, t5: LazilyInstantiated<T5>, t6Builder: Instantiator<T6>) {
        self.t1Builder = t1Builder
        self.t5 = t5
        self.t6Builder = t6Builder
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t5: LazilyInstantiated<T5>
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T3: Instantiable {
    public init(t3Builder: Instantiator<T3>, t6Builder: Instantiator<T6>, t4Builder: Instantiator<T4>, alpha: Alpha) {
        self.t3Builder = t3Builder
        self.t6Builder = t6Builder
        self.t4Builder = t4Builder
        self.alpha = alpha
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t4Builder: Instantiator<T4>
    @Forwarded let alpha: Alpha
}

@Instantiable
public final class T4: Instantiable {
    public init(t6Builder: Instantiator<T6>, t1Builder: Instantiator<T1>, beta: Beta, alpha: Alpha?) {
        self.t6Builder = t6Builder
        self.t1Builder = t1Builder
        self.beta = beta
        self.alpha = alpha
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t1Builder: Instantiator<T1>
    @Forwarded let beta: Beta
    @Received(onlyIfAvailable: true) let alpha: Alpha?
}

@Instantiable
public final class T5: Instantiable {
    public init(t6Builder: Instantiator<T6>, t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>) {
        self.t6Builder = t6Builder
        self.t2Builder = t2Builder
        self.t3Builder = t3Builder
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T6: Instantiable {
    public init(alpha: Alpha, beta: Beta?, t1Builder: Instantiator<T1>) {
        self.alpha = alpha
        self.beta = beta
        self.t1Builder = t1Builder
    }

    @Forwarded let alpha: Alpha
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
