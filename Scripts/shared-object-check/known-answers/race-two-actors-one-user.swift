// answer: race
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
	public init(badge: any Badge) { self.badge = badge }
	@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
}
@Instantiable(generateDependencyTree: true)
public actor Page: Instantiable {
	public init(user: User, sheet: LazilyInstantiated<Sheet>) { self.user = user; self.sheet = sheet }
	@Instantiated public let user: User
	@Instantiated public let sheet: LazilyInstantiated<Sheet>
}
// module: App package: shop
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public struct Pin: Instantiable, Badge {
	public init(user: User) { self.user = user }
	@Received public let user: User
}
@Instantiable(isRoot: true)
public final class Main: Instantiable {
	public init(page: Page) { self.page = page }
	@Instantiated public let page: Page
}
