// answer: race
// module: App package: shop
@Instantiable
public final class Ledger: Instantiable {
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
	public init(ledger: Ledger, screenBuilder: Instantiator<Screen>) { self.ledger = ledger; self.screenBuilder = screenBuilder }
	@Received public let ledger: Ledger
	@Received public let screenBuilder: Instantiator<Screen>
}
@Instantiable
public final class Pair0: Instantiable, @unchecked Sendable {
	public init(serviceBuilder: Instantiator<Service>) { self.serviceBuilder = serviceBuilder }
	@Received public let serviceBuilder: Instantiator<Service>
}
@Instantiable
public final class Screen: Instantiable {
	public init(pair0: Pair0, clock: Clock) { self.pair0 = pair0; self.clock = clock }
	@Instantiated public let pair0: Pair0
	@Instantiated public let clock: Clock
}
@Instantiable
public actor Clock: Instantiable {
	public init(pair0: Pair0, serviceBuilder: Instantiator<Service>) { self.pair0 = pair0; self.serviceBuilder = serviceBuilder }
	@Received public let pair0: Pair0
	@Received public let serviceBuilder: Instantiator<Service>
}
@Instantiable(isRoot: true)
public final class Main: Instantiable {
	public init(ledger: Ledger, home: Home, serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.ledger = ledger; self.home = home; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
	@Instantiated public let ledger: Ledger
	@Instantiated public let home: Home
	@Instantiated public let serviceBuilder: Instantiator<Service>
	@Instantiated public let screenBuilder: Instantiator<Screen>
}
