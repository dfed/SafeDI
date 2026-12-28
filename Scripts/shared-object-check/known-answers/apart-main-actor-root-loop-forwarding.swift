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
	public init(badge: any Badge, user: User) { self.badge = badge; self.user = user }
	@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
	@Instantiated public let user: User
}
@Instantiable(generateDependencyTree: true)
public actor Page: Instantiable {
	public init(next: SendableInstantiator<Page>, sheet: LazilyInstantiated<Sheet>) { self.next = next; self.sheet = sheet }
	@Instantiated public let next: SendableInstantiator<Page>
	@Instantiated public let sheet: LazilyInstantiated<Sheet>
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
