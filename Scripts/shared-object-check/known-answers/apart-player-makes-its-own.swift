// answer: apart
// module: Kit package: shop
public protocol Cover {}
public protocol Badge {}
@Instantiable
public final class Note: Instantiable, Sendable {
	public init() {  }
}
@Instantiable(generateDependencyTree: true)
public final class Screen: Instantiable {
	@Instantiated public let player: Player
	@Instantiated public let note: Note
	public init(player: Player, note: Note) { self.player = player; self.note = note }
}
@Instantiable
public actor Player: Instantiable {
	@Instantiated(fulfilledByType: "BadgeView") public let badge: any Badge
	@Instantiated public let deckBuilder: Instantiator<Deck>
	@Received public let note: Note
	public init(badge: any Badge, deckBuilder: Instantiator<Deck>, note: Note) { self.badge = badge; self.deckBuilder = deckBuilder; self.note = note }
	public func open() { _ = deckBuilder.instantiate().cover.instance }
}
@Instantiable
public final class Deck: Instantiable {
	@Instantiated(fulfilledByType: "CoverView") public let cover: LazilyInstantiated<any Cover>
	@Received public let note: Note
	public init(cover: LazilyInstantiated<any Cover>, note: Note) { self.cover = cover; self.note = note }
}
// module: App package: shop
@Instantiable
public final class Ink: Instantiable {
	public init() {  }
}
@Instantiable
public final class Ledger: Instantiable {
	public init() {  }
}
@Instantiable(fulfillingAdditionalTypes: [(any Cover).self])
public final class CoverView: Instantiable, Cover {
	@Instantiated public let ink: Ink
	public init(ink: Ink) { self.ink = ink }
}
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public final class BadgeView: Instantiable, Badge {
	public init() {  }
}
@MainActor
@Instantiable(isRoot: true, generatedInitializerAttributes: "@MainActor")
public final class Main: Instantiable {
	@Instantiated public let screen: Screen
	public init(screen: Screen) { self.screen = screen }
}
public enum Go { @MainActor public static func go() async { let m = Main(); let p = m.screen.player; await p.open(); print("opened") } }
