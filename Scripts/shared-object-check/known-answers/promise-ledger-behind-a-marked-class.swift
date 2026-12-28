// answer: promise
// module: Core package: Shop
public protocol Slot {}
@Instantiable(generateDependencyTree: true)
public final class Panel: Instantiable, @unchecked Sendable {
	public init(slot: any Slot) { self.slot = slot }
	@Instantiated public let slot: any Slot
}
// module: App package: Shop
import Core
@Instantiable
public final class Ledger: Instantiable {
	public init() {}
	public var entries = 0
}
@Instantiable(isRoot: true)
public final class Root: Instantiable {
	public init(screenBuilder: Instantiator<Screen>, serviceBuilder: Instantiator<Service>, home: Home, ledger: Ledger) { self.ledger = ledger; self.home = home; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
	@Instantiated public let screenBuilder: Instantiator<Screen>
	@Instantiated public let serviceBuilder: Instantiator<Service>
	@Instantiated public let home: Home
	@Instantiated public let ledger: Ledger
}
@Instantiable
public final class Home: Instantiable {
	public init(screenBuilder: Instantiator<Screen>, serviceBuilder: Instantiator<Service>) { self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
	@Instantiated public let screenBuilder: Instantiator<Screen>
	@Instantiated public let serviceBuilder: Instantiator<Service>
}
@Instantiable
public final class Service: Instantiable {
	public init(screenBuilder: Instantiator<Screen>, ledger: Ledger) { self.ledger = ledger; self.screenBuilder = screenBuilder }
	@Received public let screenBuilder: Instantiator<Screen>
	@Received public let ledger: Ledger
}
@Instantiable
public actor Screen: Instantiable {
	public init(panel: LazilyInstantiated<Panel>) { self.panel = panel }
	@Instantiated public let panel: LazilyInstantiated<Panel>
}
@Instantiable(fulfillingAdditionalTypes: [(any Slot).self])
public final class Plug: Instantiable, Slot {
	public init(serviceBuilder: Instantiator<Service>) { self.serviceBuilder = serviceBuilder }
	@Received public let serviceBuilder: Instantiator<Service>
}
