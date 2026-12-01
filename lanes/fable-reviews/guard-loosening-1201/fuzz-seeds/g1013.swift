import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(t1: T1, t5: T5, t6Builder: Instantiator<T6>, t2: LazilyInstantiated<T2>, alpha: Alpha) {
        self.t1 = t1
        self.t5 = t5
        self.t6Builder = t6Builder
        self.t2 = t2
        self.alpha = alpha
    }

    @Instantiated let t1: T1
    @Instantiated let t5: T5
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t2: LazilyInstantiated<T2>
    @Instantiated let alpha: Alpha
}

@Instantiable
public final class T1: Instantiable {
    public init(t4Builder: Instantiator<T4>, t6Builder: Instantiator<T6>, t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>) {
        self.t4Builder = t4Builder
        self.t6Builder = t6Builder
        self.t1Builder = t1Builder
        self.t3Builder = t3Builder
    }

    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t3Builder: Instantiator<T3>
}

@Instantiable
public final class T2: Instantiable {
    public init(t3Builder: Instantiator<T3>, t6Builder: Instantiator<T6>, t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>) {
        self.t3Builder = t3Builder
        self.t6Builder = t6Builder
        self.t4Builder = t4Builder
        self.t5Builder = t5Builder
    }

    @Instantiated let t3Builder: Instantiator<T3>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t5Builder: Instantiator<T5>
}

@Instantiable
public final class T3: Instantiable {
    public init(t6Builder: Instantiator<T6>, t4: T4, t5Builder: Instantiator<T5>, beta: Beta) {
        self.t6Builder = t6Builder
        self.t4 = t4
        self.t5Builder = t5Builder
        self.beta = beta
    }

    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t4: T4
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let beta: Beta
}

@Instantiable
public final class T4: Instantiable {
    public init(t5: T5, alpha: Alpha?, beta: Beta?) {
        self.t5 = t5
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t5: T5
    @Received(onlyIfAvailable: true) let alpha: Alpha?
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T5: Instantiable {
    public init(beta: Beta?, t1Builder: Instantiator<T1>) {
        self.beta = beta
        self.t1Builder = t1Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t1Builder: Instantiator<T1>
}

@Instantiable
public final class T6: Instantiable {
    public init(t2Builder: Instantiator<T2>, alpha: Alpha, beta: Beta?) {
        self.t2Builder = t2Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t2Builder: Instantiator<T2>
    @Forwarded let alpha: Alpha
    @Received(onlyIfAvailable: true) let beta: Beta?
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
