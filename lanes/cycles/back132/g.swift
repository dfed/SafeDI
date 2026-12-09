import SafeDI

@Instantiable(isRoot: true)
public final class Top: Instantiable {
	public init(left: Left, right: Right) {
		self.left = left
		self.right = right
	}

	@Instantiated let left: Left
	@Instantiated let right: Right
}

@Instantiable
public final class Left: Instantiable {
	public init(hub: Hub, topBuilder: Instantiator<Top>) {
		self.hub = hub
		self.topBuilder = topBuilder
	}

	@Instantiated let hub: Hub
	@Instantiated let topBuilder: Instantiator<Top>
}

@Instantiable
public final class Right: Instantiable {
	public init(hub: Hub, topBuilder: Instantiator<Top>) {
		self.hub = hub
		self.topBuilder = topBuilder
	}

	@Instantiated let hub: Hub
	@Instantiated let topBuilder: Instantiator<Top>
}

@Instantiable
public final class Hub: Instantiable {
	public init(leafBuilder: Instantiator<Leaf>, holder: Holder, looperBuilder: Instantiator<Looper>) {
		self.leafBuilder = leafBuilder
		self.holder = holder
		self.looperBuilder = looperBuilder
	}

	@Instantiated let leafBuilder: Instantiator<Leaf>
	@Instantiated let holder: Holder
	@Instantiated let looperBuilder: Instantiator<Looper>
}

@Instantiable
public final class Holder: Instantiable {
	public init(leafBuilder: Instantiator<Leaf>) {
		self.leafBuilder = leafBuilder
	}

	@Received let leafBuilder: Instantiator<Leaf>
}

@Instantiable
public final class Looper: Instantiable {
	public init(leafBuilder: Instantiator<Leaf>, looperBuilder: Instantiator<Looper>) {
		self.leafBuilder = leafBuilder
		self.looperBuilder = looperBuilder
	}

	@Instantiated let leafBuilder: Instantiator<Leaf>
	@Instantiated let looperBuilder: Instantiator<Looper>
}

@Instantiable
public final class Leaf: Instantiable {
	public init(holder: Holder?) {
		self.holder = holder
	}

	@Received(onlyIfAvailable: true) let holder: Holder?
}
