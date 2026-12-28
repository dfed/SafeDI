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
@Instantiable(generateDependencyTree: true)
public final class Sheet: Instantiable {
	public init(badge: any Badge) { self.badge = badge }
	@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
}
@Instantiable(generateDependencyTree: true)
public actor Page: Instantiable {
	public init(user: User, sheet: Sheet) { self.user = user; self.sheet = sheet }
	@Received public let user: User
	@Instantiated public let sheet: Sheet
}
// module: App package: shop
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public struct Pin: Instantiable, Badge {
	public init(user: User) { self.user = user }
	@Received public let user: User
}
@Instantiable(isRoot: true, generatedInitializerAttributes: "@MainActor")
@MainActor public final class Main: Instantiable {
	public init(user: User, page: Page) { self.user = user; self.page = page }
	@Instantiated public let user: User
	@Instantiated public let page: Page
}
