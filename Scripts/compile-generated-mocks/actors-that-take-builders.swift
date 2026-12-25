// module: App
import SafeDI
@Instantiable(isRoot: true)
public final class Root: Instantiable {
    public init(homeBuilder: Instantiator<Home>, guest: Guest, pageBuilder: Instantiator<Page>, screenBuilder: Instantiator<Screen>) { self.homeBuilder = homeBuilder; self.guest = guest; self.pageBuilder = pageBuilder; self.screenBuilder = screenBuilder }
    @Instantiated let homeBuilder: Instantiator<Home>
    @Instantiated let guest: Guest
    @Instantiated let pageBuilder: Instantiator<Page>
    @Instantiated let screenBuilder: Instantiator<Screen>
}
@Instantiable
public final class Home: Instantiable {
    public init(detailBuilder: Instantiator<Detail>, vault: Vault) { self.detailBuilder = detailBuilder; self.vault = vault }
    @Instantiated let detailBuilder: Instantiator<Detail>
    @Instantiated let vault: Vault
}
@Instantiable
public actor Vault: Instantiable {
    public init(store: Store) { self.store = store }
    @Instantiated let store: Store
}
@Instantiable
public actor Store: Instantiable {
    public init(detailBuilder: Instantiator<Detail>, pageBuilder: Instantiator<Page>, settings: Settings) { self.detailBuilder = detailBuilder; self.pageBuilder = pageBuilder; self.settings = settings }
    @Received let detailBuilder: Instantiator<Detail>
    @Received let pageBuilder: Instantiator<Page>
    @Instantiated let settings: Settings
}
@Instantiable
public final class Detail: Instantiable {
    public init(detailBuilder: Instantiator<Detail>) { self.detailBuilder = detailBuilder }
    @Received let detailBuilder: Instantiator<Detail>
}
@Instantiable
public final class Guest: Instantiable {
    public init(pageBuilder: Instantiator<Page>, screenBuilder: Instantiator<Screen>) { self.pageBuilder = pageBuilder; self.screenBuilder = screenBuilder }
    @Instantiated let pageBuilder: Instantiator<Page>
    @Instantiated let screenBuilder: Instantiator<Screen>
}
@Instantiable
public final class Page: Instantiable {
    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
    @Received let screenBuilder: Instantiator<Screen>
}
@Instantiable
public final class Screen: Instantiable {
    public init(session: Session) { self.session = session }
    @Instantiated let session: Session
}
@Instantiable
public actor Session: Instantiable {
    public init(cache: Cache) { self.cache = cache }
    @Instantiated let cache: Cache
}
@Instantiable
public actor Cache: Instantiable {
    public init(pageBuilder: Instantiator<Page>, settings: Settings) { self.pageBuilder = pageBuilder; self.settings = settings }
    @Received let pageBuilder: Instantiator<Page>
    @Instantiated let settings: Settings
}
@Instantiable
public final class Settings: Instantiable {
    public init() {}
}
