// answer: race
// module: Home package: shop
public protocol Mark {}
@Instantiable
public final class User: Instantiable {
	public init() {  }
}
@Instantiable(generateDependencyTree: true)
public actor Frame: Instantiable {
	public init(mark: any Mark) { self.mark = mark }
	@Instantiated(fulfilledByType: "Tag") public let mark: any Mark
}
// module: Town package: shop
public protocol Badge {}
@Instantiable(fulfillingAdditionalTypes: [(any Mark).self])
public final class Tag: Instantiable, Mark {
	public init(badge: any Badge) { self.badge = badge }
	@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
}
@Instantiable(generateDependencyTree: true)
public actor Page: Instantiable {
	public init(frame: Frame, user: User) { self.frame = frame; self.user = user }
	@Instantiated public let frame: Frame
	@Instantiated public let user: User
}
// module: App package: shop
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public final class Pin: Instantiable, Badge {
	public init(user: User) { self.user = user }
	@Received public let user: User
}
@Instantiable(isRoot: true)
public final class Main: Instantiable {
	public init(page: Page) { self.page = page }
	@Instantiated public let page: Page
}
