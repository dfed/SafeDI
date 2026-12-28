// answer: apart
// module: Home package: shop
public protocol Badge {}
@Instantiable
public actor Sheet: Instantiable {
	public func next() async { let p = pageBuilder.instantiate(); _ = p.sheet.instance }
	public init(badge: any Badge, pageBuilder: Instantiator<Page>) { self.badge = badge; self.pageBuilder = pageBuilder }
	@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
	@Instantiated public let pageBuilder: Instantiator<Page>
}
@Instantiable(generateDependencyTree: true)
public final class Page: Instantiable {
	public init(sheet: LazilyInstantiated<Sheet>) { self.sheet = sheet }
	@Instantiated public let sheet: LazilyInstantiated<Sheet>
}
// module: App package: shop
@Instantiable
public final class Ledger: Instantiable {
	public init() {}
	public var count = 0
}
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public final class Pin: Instantiable, Badge {
	public init(ledger: Ledger) { self.ledger = ledger }
	@Instantiated public let ledger: Ledger
}
@Instantiable(isRoot: true, generatedInitializerAttributes: "@MainActor")
@MainActor public final class Main: Instantiable {
	public init(page: Page) { self.page = page }
	@Instantiated public let page: Page
}
