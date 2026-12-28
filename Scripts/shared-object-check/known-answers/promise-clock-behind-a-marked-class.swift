// answer: promise
// module: Porches package: shop
public protocol Post: Sendable {}
@Instantiable(generateDependencyTree: true)
public final class Porch: Instantiable, @unchecked Sendable {
	public init(post: any Post) { self.post = post }
	@Instantiated public let post: any Post
}
// module: Houses package: shop
import Porches
public protocol Window {}
@Instantiable
public final class Room: Instantiable {
	public init(window: (any Window)?, porch: SendableInstantiator<Porch>) { self.window = window; self.porch = porch }
	@Instantiated public let porch: SendableInstantiator<Porch>
	@Instantiated(onlyIfAvailable: true) public let window: (any Window)?
}
@Instantiable(fulfillingAdditionalTypes: [(any Post).self])
public final class Pole: Instantiable, Post, @unchecked Sendable {
	public init(room: Instantiator<Room>) { self.room = room }
	@Instantiated public let room: Instantiator<Room>
}
@Instantiable(generateDependencyTree: true)
public final class House: Instantiable {
	public init(room: Instantiator<Room>) { self.room = room }
	@Instantiated public let room: Instantiator<Room>
}
// module: App package: shop
import Houses
import Porches
@Instantiable
public final class Clock: Instantiable {
	public init() {}
	public var time = 0
}
@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
public final class Pane: Instantiable, Window {
	public init(clock: Clock) { self.clock = clock }
	@Received public let clock: Clock
}
@Instantiable(isRoot: true)
public final class Root: Instantiable {
	public init(clock: Clock, house: House) { self.clock = clock; self.house = house }
	@Instantiated public let house: House
	@Instantiated public let clock: Clock
}
