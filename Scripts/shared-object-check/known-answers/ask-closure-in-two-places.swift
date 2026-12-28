// answer: ask
// module: Books package: shop
public typealias Title = () -> String
public protocol Footer: AnyObject, Sendable {}

@Instantiable(generateDependencyTree: true)
public final class Page: Instantiable, @unchecked Sendable {
	public init(title: @escaping Title, footer: SendableLazilyInstantiated<any Footer>) { self.title = title; self.footer = footer }
	@Forwarded public let title: Title
	@Instantiated public let footer: SendableLazilyInstantiated<any Footer>
}

@Instantiable(generateDependencyTree: true)
public final class Book: Instantiable, @unchecked Sendable {
	public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
	@Instantiated public let pageBuilder: Instantiator<Page>
}
// module: App package: shop
import Books
@Instantiable(fulfillingAdditionalTypes: [(any Footer).self])
public final class TitleFooter: Instantiable, Footer, @unchecked Sendable {
	public init(title: Title?) { self.title = title }
	@Received(onlyIfAvailable: true) public let title: Title?
}

@Instantiable(isRoot: true)
public final class ReaderApp: Instantiable, @unchecked Sendable {
	public init(bookBuilder: Instantiator<Book>) { self.bookBuilder = bookBuilder }
	@Instantiated public let bookBuilder: Instantiator<Book>
}
