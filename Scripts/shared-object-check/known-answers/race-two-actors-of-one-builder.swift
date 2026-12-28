// answer: race
// module: Base package: shop
@Instantiable
public final class Token: Instantiable, Sendable {
	public init() {}
}
public protocol Row: Sendable {}
@Instantiable(generateDependencyTree: true)
public final class List: Instantiable, @unchecked Sendable {
	public init(rowBuilder: ErasedInstantiator<Token, any Row>) { self.rowBuilder = rowBuilder }
	@Instantiated(fulfilledByType: "TitledRow") public let rowBuilder: ErasedInstantiator<Token, any Row>
}
// module: Middle package: shop
public protocol Label: Sendable {}
public protocol Captioning: Sendable {}
@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Row.self])
public final class TitledRow: Instantiable, Row, @unchecked Sendable {
	public init(token: Token, label: any Label, caption: (any Captioning)?) { self.token = token; self.label = label; self.caption = caption }
	@Forwarded public let token: Token
	@Instantiated public let label: any Label
	@Instantiated(onlyIfAvailable: true) public let caption: (any Captioning)?
}
// module: Upper package: shop
public protocol Badging {}
@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Label.self])
public actor BadgedLabel: Instantiable, Label {
	public init(token: Token, badge: (any Badging)?) { self.token = token; self.badge = badge }
	@Received public let token: Token
	@Instantiated(onlyIfAvailable: true) public let badge: (any Badging)?
}
@Instantiable(generateDependencyTree: true)
public final class Home: Instantiable, @unchecked Sendable {
	public init(list: List) { self.list = list }
	@Instantiated public let list: List
}
// module: App package: shop
@Instantiable
public final class Ledger: Instantiable {
	public init() {}
}
@Instantiable(fulfillingAdditionalTypes: [Badging.self])
public final class Badge: Instantiable, Badging {
	public init(ledger: Ledger) { self.ledger = ledger }
	@Received public let ledger: Ledger
}
@Instantiable(fulfillingAdditionalTypes: [Captioning.self])
public final class Caption: Instantiable, Captioning, @unchecked Sendable {
	public init() {}
}
@Instantiable(isRoot: true)
public final class Main: Instantiable, @unchecked Sendable {
	public init(ledger: Ledger, home: Home) { self.ledger = ledger; self.home = home }
	@Instantiated public let ledger: Ledger
	@Instantiated public let home: Home
}
