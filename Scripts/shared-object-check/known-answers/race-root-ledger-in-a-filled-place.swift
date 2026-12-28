// answer: race
// module: Frames package: shop
public protocol Content {}
@Instantiable(generateDependencyTree: true)
public final class Frame: Instantiable {
	public init(content: any Content) { self.content = content }
	@Instantiated public let content: any Content
}
// module: Sheets package: shop
import Frames
public protocol Item {}
@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Content).self])
public actor Sheet: Instantiable, Content {
	public init(item: any Item) { self.item = item }
	@Instantiated(fulfilledByType: "Tab") public let item: any Item
}
// module: Social package: shop
import Frames
import Sheets
public protocol Badge {}
@Instantiable(generateDependencyTree: true)
public final class Page: Instantiable {
	public init(frame: Frame) { self.frame = frame }
	@Instantiated public let frame: Frame
}
@Instantiable(fulfillingAdditionalTypes: [(any Item).self])
public final class Tab: Instantiable, Item {
	public init(badge: (any Badge)?) { self.badge = badge }
	@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
}
// module: App package: shop
import Frames
import Social
@Instantiable
public final class Ledger: Instantiable {
	public init() {}
	public var entries = 0
}
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public final class Pin: Instantiable, Badge {
	public init(ledger: Ledger) { self.ledger = ledger }
	@Received public let ledger: Ledger
}
@Instantiable(isRoot: true)
public final class Root: Instantiable {
	public init(ledger: Ledger, page: Page) { self.ledger = ledger; self.page = page }
	@Instantiated public let ledger: Ledger
	@Instantiated public let page: Page
}
