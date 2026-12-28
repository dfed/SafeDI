// answer: race
// module: Cards package: shop
public protocol Content {}

@Instantiable(generateDependencyTree: true)
public final class Card: Instantiable {
	public init(content: any Content) { self.content = content }
	@Instantiated public let content: any Content
}
// module: Editing package: shop
import Cards
public protocol TextSource { func text() -> String }

@Instantiable
public final class Draft: Instantiable {
	public init() {}
	public var text = ""
}

@Instantiable(generateDependencyTree: true)
public final class Editor: Instantiable {
	public init(draft: Draft, card: Card) { self.draft = draft; self.card = card }
	@Instantiated public let draft: Draft
	@Instantiated public let card: Card
	public func type(_ letters: String) { draft.text += letters }
}

@Instantiable(fulfillingAdditionalTypes: [(any Content).self])
public actor Uploader: Instantiable, Content {
	public init(source: any TextSource) { self.source = source }
	@Instantiated let source: any TextSource
	public func upload() -> Int { source.text().count }
}
// module: App package: shop
import Cards
import Editing
@Instantiable(fulfillingAdditionalTypes: [(any TextSource).self])
public final class DraftText: Instantiable, TextSource {
	public init(draft: Draft) { self.draft = draft }
	@Received let draft: Draft
	public func text() -> String { draft.text }
}

@Instantiable(isRoot: true)
public final class NotesApp: Instantiable {
	public init(editor: Editor) { self.editor = editor }
	@Instantiated public let editor: Editor
}
