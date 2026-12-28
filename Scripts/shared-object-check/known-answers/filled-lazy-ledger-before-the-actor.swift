// answer: filled
// module: Frames package: shop
public protocol Content { func open() async }
@Instantiable(generateDependencyTree: true)
public final class Frame: Instantiable {
	@Instantiated public let content: any Content
	public init(content: any Content) { self.content = content }
}
// module: Social package: shop
public protocol Badge { func touch() }
public protocol Panelish { func own() ; func total() -> Int; func inner() -> any Content }
@Instantiable
public final class Ledger: Instantiable, @unchecked Sendable {
	public init() {}
	public var count = 0
	@inline(never) public func add() { count += 1 }
}
@Instantiable(generateDependencyTree: true)
public final class Page: Instantiable {
	@Instantiated public let panelBuilder: SendableInstantiator<Panel>
	public init(panelBuilder: SendableInstantiator<Panel>) { self.panelBuilder = panelBuilder }
}
@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Panelish).self])
public final class Panel: Instantiable, Panelish {
	@Instantiated public let frame: Frame
	@Instantiated public let ledger: LazilyInstantiated<Ledger>
	public init(frame: Frame, ledger: LazilyInstantiated<Ledger>) { self.frame = frame; self.ledger = ledger }
	public func own() { ledger.instance.add() }
	public func total() -> Int { ledger.instance.count }
	public func inner() -> any Content { frame.content }
}
@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Content).self])
public actor Sheet: Instantiable, Content {
	@Received public let ledger: Ledger
	@Instantiated public let badge: LazilyInstantiated<any Badge>
	public init(ledger: Ledger, badge: LazilyInstantiated<any Badge>) { self.ledger = ledger; self.badge = badge }
	public func open() { badge.instance.touch() }
}
// module: App package: shop
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public final class Pin: Instantiable, Badge {
	@Received public let ledger: Ledger
	public init(ledger: Ledger) { self.ledger = ledger }
	public func touch() { ledger.add() }
}
@Instantiable(isRoot: true)
public final class Main: Instantiable {
	@Instantiated public let page: Page
	public init(page: Page) { self.page = page }
}
