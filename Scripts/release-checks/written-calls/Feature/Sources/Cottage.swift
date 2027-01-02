// From the manual’s “Generating a dependency tree per module”: a seam that asks for a plain and a `@Sendable` builder of
// places in one loop, which leads through another module’s seam, and keeps an initializer that takes only the `@Sendable`
// one for them both.
import Core
import SafeDI

@Instantiable
public final class Passage: Instantiable, @unchecked Sendable {
	public init(window: (any Window)?, porchBuilder: Instantiator<Porch>) {
		self.window = window
		self.porchBuilder = porchBuilder
	}

	@Instantiated(onlyIfAvailable: true) private let window: (any Window)?
	@Instantiated private let porchBuilder: Instantiator<Porch>
}

@Instantiable
public final class Room: Instantiable, @unchecked Sendable {
	public init(passage: Passage) {
		self.passage = passage
	}

	@Instantiated private let passage: Passage
}

@Instantiable(fulfillingAdditionalTypes: [Post.self])
public final class Pole: Instantiable, Post, @unchecked Sendable {
	public init(passageBuilder: Instantiator<Passage>) {
		self.passageBuilder = passageBuilder
	}

	@Instantiated private let passageBuilder: Instantiator<Passage>
}

@Instantiable(generateDependencyTree: true)
public final class Cottage: Instantiable, @unchecked Sendable {
	public init(passage: Passage, roomBuilder: SendableInstantiator<Room>) {
		self.passage = passage
		self.roomBuilder = roomBuilder
	}

	@Instantiated private let passage: Passage
	@Instantiated private let roomBuilder: SendableInstantiator<Room>
}
