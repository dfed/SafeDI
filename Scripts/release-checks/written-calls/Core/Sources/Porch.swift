// From the manual’s “Generating a dependency tree per module”: a seam whose place `Feature` fills with a type of its loop.
import SafeDI

public protocol Post: AnyObject, Sendable {}

public protocol Window: AnyObject, Sendable {}

@Instantiable(generateDependencyTree: true)
public final class Porch: Instantiable, @unchecked Sendable {
	public init(post: any Post) {
		self.post = post
	}

	@Instantiated private let post: any Post
}
