// answer: apart
// module: App package: shop
@Instantiable
public final class Ledger: Instantiable, Sendable {
	public init() {  }
}
@Instantiable
public final class Home: Instantiable {
	public init(serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
	@Instantiated public let serviceBuilder: Instantiator<Service>
	@Instantiated public let screenBuilder: Instantiator<Screen>
}
@Instantiable
public final class Service: Instantiable {
	public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
	@Received public let screenBuilder: Instantiator<Screen>
}
@Instantiable
public final class Pair0: Instantiable, @unchecked Sendable {
	public init(screenBuilder: Instantiator<Screen>, serviceBuilder: Instantiator<Service>) { self.screenBuilder = screenBuilder; self.serviceBuilder = serviceBuilder }
	@Received public let screenBuilder: Instantiator<Screen>
	@Received public let serviceBuilder: Instantiator<Service>
}
@Instantiable
public actor Screen: Instantiable {
	public init(ledger: Ledger, pair0: Pair0, clock: Clock) { self.ledger = ledger; self.pair0 = pair0; self.clock = clock }
	@Received public let ledger: Ledger
	@Instantiated public let pair0: Pair0
	@Instantiated public let clock: Clock
}
@Instantiable
public actor Clock: Instantiable {
	public init(pair0: Pair0, screenBuilder: Instantiator<Screen>) { self.pair0 = pair0; self.screenBuilder = screenBuilder }
	@Received public let pair0: Pair0
	@Received public let screenBuilder: Instantiator<Screen>
}
@Instantiable(isRoot: true)
@MainActor public final class Main: Instantiable {
	public init(ledger: Ledger, home: Home, serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.ledger = ledger; self.home = home; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
	@Instantiated public let ledger: Ledger
	@Instantiated public let home: Home
	@Instantiated public let serviceBuilder: Instantiator<Service>
	@Instantiated public let screenBuilder: Instantiator<Screen>
}
