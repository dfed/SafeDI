// answer: race
// module: Frames package: shop
public protocol Content { func open() async }
@Instantiable(generateDependencyTree: true)
public final class Frame: Instantiable {
	@Instantiated public let content: LazilyInstantiated<any Content>
	public init(content: LazilyInstantiated<any Content>) { self.content = content }
}
// module: Social package: shop
public protocol Badge { func touch() }
public protocol Panelish { func own() ; func total() -> Int; func inner() -> any Content }
@Instantiable
public final class Ledger: Instantiable {
	public init() {}
	public var count = 0
	@inline(never) public func add() { count += 1 }
}
@Instantiable(generateDependencyTree: true)
public final class Page: Instantiable {
	@Instantiated public let panelBuilder: Instantiator<Panel>
	public init(panelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder }
}
@Instantiable(fulfillingAdditionalTypes: [(any Panelish).self])
public final class Panel: Instantiable, Panelish {
	@Instantiated public let frame: Frame
	@Instantiated public let ledger: Ledger
	public init(frame: Frame, ledger: Ledger) { self.frame = frame; self.ledger = ledger }
	public func own() { ledger.add() }
	public func total() -> Int { ledger.count }
	public func inner() -> any Content { frame.content.instance }
}
@Instantiable(fulfillingAdditionalTypes: [(any Content).self])
public actor Sheet: Instantiable, Content {
	@Instantiated public let badge: any Badge
	public init(badge: any Badge) { self.badge = badge }
	public func open() { badge.touch() }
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
