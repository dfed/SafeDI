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
	@Instantiated(fulfilledByType: "Tag") public let mark: any Mark
}
// module: Town package: shop
public protocol Badge {}
@Instantiable(fulfillingAdditionalTypes: [(any Mark).self])
public final class Tag: Instantiable, Mark {
	public init(user: User, badge: any Badge, next: SendableInstantiator<Page>) { self.user = user; self.badge = badge; self.next = next }
	@Instantiated public let user: User
	@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
	@Instantiated public let next: SendableInstantiator<Page>
}
@Instantiable(generateDependencyTree: true)
public actor Page: Instantiable {
	public init(frame: Frame) { self.frame = frame }
	@Instantiated public let frame: Frame
}
// module: App package: shop
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public final class Pin: Instantiable, Badge {
	public init(user: User) { self.user = user }
	@Received public let user: User
}
@Instantiable(isRoot: true, generatedInitializerAttributes: "@MainActor")
@MainActor public final class Main: Instantiable {
	public init(page: Page) { self.page = page }
	@Instantiated public let page: Page
}
