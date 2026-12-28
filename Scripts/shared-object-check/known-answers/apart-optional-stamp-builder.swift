// answer: apart
// module: Lists package: shop
public protocol Row { var name: String { get } }
@Instantiable(generateDependencyTree: true)
public actor List: Instantiable {
	public init(row: any Row) { self.row = row }
	@Instantiated public let row: any Row
	public func note() -> String { row.name }
}
// module: Homes package: shop
import Lists
public protocol Badge { var name: String { get } }
@Instantiable
public final class Clock: Instantiable {
	public init() {}
	public var ticks = 0
}
@Instantiable(fulfillingAdditionalTypes: [(any Row).self])
public final class TitledRow: Instantiable, Row {
	public init(badge: (any Badge)?) { self.badge = badge }
	@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
	public var name: String { "row(" + (badge?.name ?? "nil") + ")" }
}
@Instantiable(generateDependencyTree: true)
public final class Home: Instantiable {
	public init(clock: Clock, list: Instantiator<List>) { self.clock = clock; self.list = list }
	@Instantiated public let clock: Clock
	@Instantiated public let list: Instantiator<List>
}
// module: Halls package: shop
import Lists
import Homes
public protocol Stamp { var name: String { get } }
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public final class Seal: Instantiable, Badge {
	public init(stamp: (any Stamp)?) { self.stamp = stamp }
	@Instantiated(onlyIfAvailable: true) public let stamp: (any Stamp)?
	public var name: String { "seal(" + (stamp?.name ?? "nil") + ")" }
}
@Instantiable(generateDependencyTree: true)
public final class Hall: Instantiable {
	public init(home: Home) { self.home = home }
	@Instantiated public let home: Home
}
// module: App package: shop
import Lists
import Homes
import Halls
@Instantiable
public final class Ledger: Instantiable, Sendable {
	public init() {}
}
@Instantiable
public final class Watch: Instantiable {
	public init() {}
	public var ticks = 0
}
@Instantiable(isRoot: true)
public final class Root: Instantiable {
	public init(ledger: Ledger, watch: Watch, hall: Hall) { self.ledger = ledger; self.watch = watch; self.hall = hall }
	@Instantiated public let ledger: Ledger
	@Instantiated public let watch: Watch
	@Instantiated public let hall: Hall
}
