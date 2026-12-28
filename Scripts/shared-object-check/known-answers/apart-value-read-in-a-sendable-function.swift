// answer: apart
// module: Crates package: shop
@Instantiable public final class Lid: Instantiable { public init() {} }
@Instantiable(generateDependencyTree: true) public final class Crate: Instantiable {
  public init(lid: Lid) { self.lid = lid }
  @Instantiated public let lid: Lid
}
// module: App package: shop
import Crates
@Instantiable public final class Hook: Instantiable {
  public init(onTap: (() -> Void)?) { self.onTap = onTap }
  @Received(onlyIfAvailable: true) public let onTap: (() -> Void)?
}
@Instantiable public final class Shelf: Instantiable {
  public init(onTap: (() -> Void)?, hookBuilder: SendableInstantiator<Hook>) { self.onTap = onTap; self.hookBuilder = hookBuilder }
  @Instantiated(onlyIfAvailable: true) public let onTap: (() -> Void)?
  @Instantiated public let hookBuilder: SendableInstantiator<Hook>
}
@Instantiable(isRoot: true) public final class Root: Instantiable {
  public init(crate: Crate, shelf: Shelf) { self.crate = crate; self.shelf = shelf }
  @Instantiated public let crate: Crate
  @Instantiated public let shelf: Shelf
}
