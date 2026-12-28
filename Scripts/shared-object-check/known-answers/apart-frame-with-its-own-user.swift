// answer: apart
// module: Home package: shop
public protocol Mark {}
@Instantiable
public final class User: Instantiable {
	public init() {  }
}
@Instantiable(generateDependencyTree: true)
public final class Frame: Instantiable {
	public init(mark: any Mark) { self.mark = mark }
	@Instantiated(fulfilledByType: "Pin") public let mark: any Mark
}
// module: Town package: shop
public protocol Badge {}
@Instantiable(generateDependencyTree: true)
public final class Page: Instantiable {
	public init(next: Instantiator<Page>, frame: Instantiator<Frame>, user: User) { self.next = next; self.frame = frame; self.user = user }
	@Instantiated public let next: Instantiator<Page>
	@Instantiated public let frame: Instantiator<Frame>
	@Received public let user: User
}
// module: App package: shop
@Instantiable(fulfillingAdditionalTypes: [(any Mark).self])
public final class Pin: Instantiable, Mark {
	public init(user: User) { self.user = user }
	@Received public let user: User
}
@Instantiable(isRoot: true)
public final class Main: Instantiable {
	public init(page: Page, user: User) { self.page = page; self.user = user }
	@Instantiated public let page: Page
	@Instantiated public let user: User
}
