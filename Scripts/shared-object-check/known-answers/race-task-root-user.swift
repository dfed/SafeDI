// answer: race-task
// module: Home package: shop
public protocol Mark {}
@Instantiable
public final class User: Instantiable {
	public init() {  }
}
@Instantiable(generateDependencyTree: true)
public final class Frame: Instantiable {
	public init(mark: any Mark, more: Instantiator<Frame>) { self.mark = mark; self.more = more }
	@Instantiated(fulfilledByType: "Pin") public let mark: any Mark
	@Instantiated public let more: Instantiator<Frame>
}
// module: Town package: shop
public protocol Badge {}
@Instantiable(generateDependencyTree: true)
public final class Page: Instantiable {
	public init(user: User, frame: Frame, next: SendableInstantiator<Page>) { self.user = user; self.frame = frame; self.next = next }
	@Received public let user: User
	@Instantiated public let frame: Frame
	@Instantiated public let next: SendableInstantiator<Page>
}
// module: App package: shop
@Instantiable(fulfillingAdditionalTypes: [(any Mark).self])
public final class Pin: Instantiable, Mark {
	public init(user: User) { self.user = user }
	@Received public let user: User
}
@Instantiable(isRoot: true, generatedInitializerAttributes: "@MainActor")
@MainActor public final class Main: Instantiable {
	public init(user: User, page: Page) { self.user = user; self.page = page }
	@Instantiated public let user: User
	@Instantiated public let page: Page
}
