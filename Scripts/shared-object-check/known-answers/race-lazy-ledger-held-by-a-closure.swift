// answer: race
// module: Frames package: shop
public protocol Content: AnyObject, Sendable { func open() async }
@Instantiable(generateDependencyTree: true)
public final class Frame: Instantiable {
	@Instantiated public let content: any Content
	public init(content: any Content) { self.content = content }
}
// module: Pages package: shop
import Frames
public protocol Badge: AnyObject { func touch() }
@Instantiable
@MainActor public final class Ledger: Instantiable {
	nonisolated public init() {}
}
@Instantiable(fulfillingAdditionalTypes: [(any Content).self])
public actor Sheet: Instantiable, Content {
	@Instantiated public let tile: Tile
	public init(tile: Tile) { self.tile = tile }
	public func open() { tile.badge.touch() }
}
@Instantiable
public final class Tile: Instantiable {
	@Instantiated public let badge: any Badge
	public init(badge: any Badge) { self.badge = badge }
}
@Instantiable
public final class Shelf: Instantiable {
	@Instantiated public let frame: Frame
	public init(frame: Frame) { self.frame = frame }
}
@Instantiable
public final class Panel: Instantiable {
	@Instantiated public let ledger: LazilyInstantiated<Ledger>
	@Instantiated public let shelf: Shelf
	public init(ledger: LazilyInstantiated<Ledger>, shelf: Shelf) { self.ledger = ledger; self.shelf = shelf }
}
@Instantiable(generateDependencyTree: true)
public final class Page: Instantiable {
	@Instantiated public let panelBuilder: Instantiator<Panel>
	public init(panelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder }
}
// module: App package: shop
import Pages
@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
public final class Pin: Instantiable, Badge {
	@Instantiated public let note: LazilyInstantiated<Note>
	public init(note: LazilyInstantiated<Note>) { self.note = note }
	public func touch() { _ = note.instance.ledger }
}
@Instantiable
public final class Note: Instantiable {
	@Received public let ledger: Ledger
	public init(ledger: Ledger) { self.ledger = ledger }
}
@Instantiable(isRoot: true)

public final class Main: Instantiable {
	@Instantiated public let page: Page
	public init(page: Page) { self.page = page }
}
