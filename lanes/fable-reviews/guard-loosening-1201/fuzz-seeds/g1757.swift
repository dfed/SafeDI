import SafeDI

@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(beta: Beta, t1: T1, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>, t6Builder: Instantiator<T6>, t3: T3, t7: T7) {
        self.beta = beta
        self.t1 = t1
        self.t5Builder = t5Builder
        self.t2Builder = t2Builder
        self.t6Builder = t6Builder
        self.t3 = t3
        self.t7 = t7
    }

    @Instantiated let beta: Beta
    @Instantiated let t1: T1
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t2Builder: Instantiator<T2>
    @Instantiated let t6Builder: Instantiator<T6>
    @Instantiated let t3: T3
    @Instantiated let t7: T7
}

@Instantiable
public final class T1: Instantiable {
    public init(t1Builder: Instantiator<T1>, t5Builder: Instantiator<T5>, beta: Beta?) {
        self.t1Builder = t1Builder
        self.t5Builder = t5Builder
        self.beta = beta
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t5Builder: Instantiator<T5>
    @Received(onlyIfAvailable: true) let beta: Beta?
}

@Instantiable
public final class T2: Instantiable {
    public init(beta: Beta, t3: T3, t5Builder: Instantiator<T5>, t6Builder: Instantiator<T6>) {
        self.beta = beta
        self.t3 = t3
        self.t5Builder = t5Builder
        self.t6Builder = t6Builder
    }

    @Forwarded let beta: Beta
    @Instantiated let t3: T3
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T3: Instantiable {
    public init(t7: LazilyInstantiated<T7>, t4: T4, t6Builder: Instantiator<T6>) {
        self.t7 = t7
        self.t4 = t4
        self.t6Builder = t6Builder
    }

    @Instantiated let t7: LazilyInstantiated<T7>
    @Instantiated let t4: T4
    @Instantiated let t6Builder: Instantiator<T6>
}

@Instantiable
public final class T4: Instantiable {
    public init(beta: Beta?, t1Builder: Instantiator<T1>, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>) {
        self.beta = beta
        self.t1Builder = t1Builder
        self.t5Builder = t5Builder
        self.t2Builder = t2Builder
    }

    @Received(onlyIfAvailable: true) let beta: Beta?
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t2Builder: Instantiator<T2>
}

@Instantiable
public final class T5: Instantiable {
    public init(t1Builder: Instantiator<T1>, beta: Beta, alpha: Alpha) {
        self.t1Builder = t1Builder
        self.beta = beta
        self.alpha = alpha
    }

    @Instantiated let t1Builder: Instantiator<T1>
    @Forwarded let beta: Beta
    @Instantiated let alpha: Alpha
}

@Instantiable
public final class T6: Instantiable {
    public init(beta: Beta, t1Builder: Instantiator<T1>, t5Builder: Instantiator<T5>, t7Builder: Instantiator<T7>) {
        self.beta = beta
        self.t1Builder = t1Builder
        self.t5Builder = t5Builder
        self.t7Builder = t7Builder
    }

    @Forwarded let beta: Beta
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t5Builder: Instantiator<T5>
    @Instantiated let t7Builder: Instantiator<T7>
}

@Instantiable
public final class T7: Instantiable {
    public init(t4Builder: Instantiator<T4>, t1Builder: Instantiator<T1>, t6Builder: Instantiator<T6>, alpha: Alpha?, beta: Beta?) {
        self.t4Builder = t4Builder
        self.t1Builder = t1Builder
        self.t6Builder = t6Builder
        self.alpha = alpha
        self.beta = beta
    }

    @Instantiated let t4Builder: Instantiator<T4>
    @Instantiated let t1Builder: Instantiator<T1>
    @Instantiated let t6Builder: Instantiator<T6>
    @Received(onlyIfAvailable: true) let alpha: Alpha?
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
