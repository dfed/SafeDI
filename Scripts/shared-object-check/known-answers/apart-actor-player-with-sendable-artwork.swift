// answer: apart
// module: App package: podcasts
public protocol ArtworkView {}
@Instantiable
public actor Player: Instantiable {
	public init(artworkBuilder: ErasedInstantiator<(), any ArtworkView>) { self.artworkBuilder = artworkBuilder }
	@Instantiated(fulfilledByType: "CoverView") public let artworkBuilder: ErasedInstantiator<(), any ArtworkView>
	public func playNext() { _ = artworkBuilder.instantiate() }
}
@Instantiable
public final class History: Instantiable, @unchecked Sendable {
	public init() {}
}
@Instantiable(fulfillingAdditionalTypes: [(any ArtworkView).self])
public final class CoverView: Instantiable, ArtworkView {
	public init(history: History) { self.history = history }
	@Received public let history: History
}
@Instantiable(isRoot: true)
public final class PodcastApp: Instantiable {
	public init(player: Player, history: History) { self.player = player; self.history = history }
	@Instantiated public let player: Player
	@Instantiated public let history: History
}
