// answer: struct
// module: Frames package: shop
public protocol Content {}
@Instantiable(generateDependencyTree: true)
public final class Frame: Instantiable {
	public init(content: ErasedInstantiator<(), any Content>) { self.content = content }
	@Instantiated(fulfilledByType: "Sheet") public let content: ErasedInstantiator<(), any Content>
}
// module: Sheets package: shop
import Frames
public protocol Item {}
public protocol Badge {}
@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Content).self])
public actor Sheet: Instantiable, Content {
	public init(item: any Item, badge: (any Badge)?) { self.item = item; self.badge = badge }
	@Instantiated(fulfilledByType: "Tab") public let item: any Item
	@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
}
// module: Social package: shop
import Frames
import Sheets
@Instantiable(fulfillingAdditionalTypes: [(any Item).self])
public final class Tab: Instantiable, Item {
	public init(badge: (any Badge)?) { self.badge = badge }
	@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
}
@Instantiable(generateDependencyTree: true)
public final class Page: Instantiable {
	public init(frame: Frame) { self.frame = frame }
	@Instantiated public let frame: Frame
}
// module: App package: shop
import Frames
import Sheets
import Social
@Instantiable
public struct Theme: Instantiable {
	public init() {}
	public var size = 1
}
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public final class Pin: Instantiable, Badge {
	public init(theme: Theme) { self.theme = theme }
	@Received public let theme: Theme
}
@Instantiable(isRoot: true)
public final class Root: Instantiable {
	public init(theme: Theme, page: Page) { self.theme = theme; self.page = page }
	@Instantiated public let theme: Theme
	@Instantiated public let page: Page
}
