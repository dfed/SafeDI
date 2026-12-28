// answer: race
// module: Home package: shop
public protocol Badge {}
@Instantiable
public final class Ledger: Instantiable {
	public init() {}
	public var count = 0
}
@Instantiable
public actor Sheet: Instantiable {
	public func next() async { let p = pageBuilder.instantiate(Ledger()); _ = p.sheet.instance }
	public init(pageBuilder: Instantiator<Page>, badge: any Badge) { self.pageBuilder = pageBuilder; self.badge = badge }
	@Instantiated public let pageBuilder: Instantiator<Page>
	@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
}
@Instantiable(generateDependencyTree: true)
public final class Page: Instantiable {
	public init(sheet: LazilyInstantiated<Sheet>, ledger: Ledger) { self.sheet = sheet; self.ledger = ledger }
	@Instantiated public let sheet: LazilyInstantiated<Sheet>
	@Forwarded public let ledger: Ledger
}
// module: App package: shop
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public final class Pin: Instantiable, Badge {
	public init(ledger: Ledger) { self.ledger = ledger }
	@Received public let ledger: Ledger
}
@Instantiable(isRoot: true, generatedInitializerAttributes: "@MainActor")
@MainActor public final class Main: Instantiable {
	public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
	@Instantiated public let pageBuilder: Instantiator<Page>
}
