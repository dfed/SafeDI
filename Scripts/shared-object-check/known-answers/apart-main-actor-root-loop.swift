// answer: apart
// module: Home package: shop
public protocol Badge {}
@Instantiable
public final class Ledger: Instantiable {
	public init() {  }
}
@Instantiable
public final class User: Instantiable {
	public init() {  }
}
@Instantiable
public actor Sheet: Instantiable {
	public init(user: User, badge: any Badge) { self.user = user; self.badge = badge }
	@Instantiated public let user: User
	@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
}
@Instantiable(generateDependencyTree: true)
public actor Page: Instantiable {
	public init(sheet: Sheet, next: SendableInstantiator<Page>) { self.sheet = sheet; self.next = next }
	@Instantiated public let sheet: Sheet
	@Instantiated public let next: SendableInstantiator<Page>
}
// module: App package: shop
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public struct Pin: Instantiable, Badge {
	public init(user: User) { self.user = user }
	@Received public let user: User
}
@Instantiable(isRoot: true, generatedInitializerAttributes: "@MainActor")
@MainActor public final class Main: Instantiable {
	public init(page: Page) { self.page = page }
	@Instantiated public let page: Page
}
