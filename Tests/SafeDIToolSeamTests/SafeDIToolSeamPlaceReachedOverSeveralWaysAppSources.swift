// Distributed under the MIT License
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

/// The sources of `SafeDIToolSeamPlaceReachedOverSeveralWaysTests`’ apps by name, each module after a
/// `// module: Name package: Package` line, in the order the modules depend on one another. In each, two ways through the
/// tree of a library type lead to one place the app fills, and one thing differs between them. In those named after what is
/// built again, one way there can lead through a library that the tree calls.
let placeReachedOverSeveralWaysAppSources: [String: String] = [
	"values-made-in-two-orders": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Clock: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(session: Session, clock: Clock, api: any Api) {
			self.session = session
			self.clock = clock
			self.api = api
		}

		@Received public let session: Session

		@Received public let clock: Clock

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, clock: Clock, avatar: Avatar) {
			self.session = session
			self.clock = clock
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let clock: Clock

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(clock: Clock, session: Session, avatar: Avatar) {
			self.clock = clock
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let clock: Clock

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session, clock: Clock) {
			self.session = session
			self.clock = clock
		}

		@Received public let session: Session

		@Received public let clock: Clock
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-made-after-the-place-on-one-way": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(avatar: Avatar, session: Session) {
			self.avatar = avatar
			self.session = session
		}

		@Instantiated public let avatar: Avatar

		@Instantiated public let session: Session
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-built-from-another-on-one-way": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Clock: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Session: Instantiable {
		public init(clock: Clock?) {
			self.clock = clock
		}

		@Received(onlyIfAvailable: true) public let clock: Clock?
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(session: Session, api: any Api) {
			self.session = session
			self.api = api
		}

		@Received public let session: Session

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(clock: Clock, session: Session, avatar: Avatar) {
			self.clock = clock
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let clock: Clock

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"optional-value-on-one-way": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session?, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Forwarded public let session: Session?

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Forwarded public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(homeBuilder: Instantiator<Home>, settingsBuilder: Instantiator<Settings>) {
			self.homeBuilder = homeBuilder
			self.settingsBuilder = settingsBuilder
		}

		@Instantiated public let homeBuilder: Instantiator<Home>

		@Instantiated public let settingsBuilder: Instantiator<Settings>
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session?) {
			self.session = session
		}

		@Received(onlyIfAvailable: true) public let session: Session?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-received-only-if-available-on-one-way": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session?, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Received(onlyIfAvailable: true) public let session: Session?

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Received public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(session: Session, screen: Screen) {
			self.session = session
			self.screen = screen
		}

		@Instantiated public let session: Session

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-received-only-if-available-on-every-way-but-declared-on-one": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session?, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Received(onlyIfAvailable: true) public let session: Session?

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session?) {
			self.session = session
		}

		@Received(onlyIfAvailable: true) public let session: Session?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"internal-type-on-one-way-shop": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	final class Settings: Instantiable {
		init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated let session: Session

		@Instantiated let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"internal-type-that-declares-nothing-on-one-way-shop": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	final class Settings: Instantiable {
		init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		init(session: Session, home: Home, settings: Settings) {
			self.session = session
			self.home = home
			self.settings = settings
		}

		@Instantiated public let session: Session

		@Instantiated public let home: Home

		@Instantiated let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"internal-type-on-one-way-other": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	final class Settings: Instantiable {
		init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated let session: Session

		@Instantiated let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated let settings: Settings
	}

	// module: App package: other
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"internal-type-that-declares-nothing-on-one-way-other": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	final class Settings: Instantiable {
		init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		init(session: Session, home: Home, settings: Settings) {
			self.session = session
			self.home = home
			self.settings = settings
		}

		@Instantiated public let session: Session

		@Instantiated public let home: Home

		@Instantiated let settings: Settings
	}

	// module: App package: other
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"sendable-builder-on-one-way": #"""
	// module: Library package: shop

	public protocol Api: AnyObject, Sendable {}

	@Instantiable
	public final class Session: Instantiable, Sendable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable, Sendable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatarBuilder: Instantiator<Avatar>) {
			self.session = session
			self.avatarBuilder = avatarBuilder
		}

		@Instantiated public let session: Session

		@Instantiated public let avatarBuilder: Instantiator<Avatar>
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatarBuilder: SendableInstantiator<Avatar>) {
			self.session = session
			self.avatarBuilder = avatarBuilder
		}

		@Instantiated public let session: Session

		@Instantiated public let avatarBuilder: SendableInstantiator<Avatar>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api, Sendable {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"sendable-builder-beside-plain-value-on-one-way": #"""
	// module: Library package: shop

	public protocol Api: AnyObject, Sendable {}

	@Instantiable
	public final class Session: Instantiable, Sendable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable, Sendable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatarBuilder: SendableInstantiator<Avatar>) {
			self.session = session
			self.avatarBuilder = avatarBuilder
		}

		@Instantiated public let session: Session

		@Instantiated public let avatarBuilder: SendableInstantiator<Avatar>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api, Sendable {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"sendable-builder-on-one-way-above-the-value": #"""
	// module: Library package: shop

	public protocol Api: AnyObject, Sendable {}

	@Instantiable
	public final class Session: Instantiable, Sendable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable, Sendable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Panel: Instantiable, Sendable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(panelBuilder: Instantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(panelBuilder: SendableInstantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: SendableInstantiator<Panel>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api, Sendable {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"sendable-builder-on-one-way-and-value-held-on-the-other": #"""
	// module: Library package: shop

	public protocol Api: AnyObject, Sendable {}

	@Instantiable
	public final class Session: Instantiable, Sendable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable, Sendable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Panel: Instantiable, Sendable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(panel: Panel) {
			self.panel = panel
		}

		@Instantiated public let panel: Panel
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(panelBuilder: SendableInstantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: SendableInstantiator<Panel>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api, Sendable {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-declared-again-on-one-way": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(session: Session, home: Home, settings: Settings) {
			self.session = session
			self.home = home
			self.settings = settings
		}

		@Instantiated public let session: Session

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-declared-again-two-types-above-the-place": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(panel: Panel) {
			self.panel = panel
		}

		@Instantiated public let panel: Panel
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, panel: Panel) {
			self.session = session
			self.panel = panel
		}

		@Instantiated public let session: Session

		@Instantiated public let panel: Panel
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(session: Session, home: Home, settings: Settings) {
			self.session = session
			self.home = home
			self.settings = settings
		}

		@Instantiated public let session: Session

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-declared-again-beneath-builder": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(panelBuilder: Instantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, panelBuilder: Instantiator<Panel>) {
			self.session = session
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let session: Session

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(session: Session, home: Home, settings: Settings) {
			self.session = session
			self.home = home
			self.settings = settings
		}

		@Instantiated public let session: Session

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-missing-on-one-way": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session?) {
			self.session = session
		}

		@Received(onlyIfAvailable: true) public let session: Session?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-missing-two-types-above-the-place": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, panel: Panel) {
			self.session = session
			self.panel = panel
		}

		@Instantiated public let session: Session

		@Instantiated public let panel: Panel
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(panel: Panel) {
			self.panel = panel
		}

		@Instantiated public let panel: Panel
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session?) {
			self.session = session
		}

		@Received(onlyIfAvailable: true) public let session: Session?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-missing-on-one-way-and-declared-by-the-app": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(session: Session, screen: Screen) {
			self.session = session
			self.screen = screen
		}

		@Instantiated public let session: Session

		@Instantiated public let screen: Screen
	}
	"""#,
	"each-way-declares-another-value": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Clock: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(clock: Clock, avatar: Avatar) {
			self.clock = clock
			self.avatar = avatar
		}

		@Instantiated public let clock: Clock

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session?, clock: Clock?) {
			self.session = session
			self.clock = clock
		}

		@Received(onlyIfAvailable: true) public let session: Session?

		@Received(onlyIfAvailable: true) public let clock: Clock?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"lazy-value-beside-sendable-lazy-value": #"""
	// module: Feature package: Shop
	public protocol UserService {}

	@Instantiable
	public final class Session: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable
	public struct Avatar: Instantiable {
	    public init(userService: any UserService) {
	        self.userService = userService
	    }

	    @Instantiated let userService: any UserService
	}

	@Instantiable
	public struct Home: Instantiable {
	    public init(session: LazilyInstantiated<Session>, avatar: Avatar) {
	        self.session = session
	        self.avatar = avatar
	    }

	    @Instantiated let session: LazilyInstantiated<Session>
	    @Instantiated let avatar: Avatar
	}

	@Instantiable
	public struct Settings: Instantiable {
	    public init(session: SendableLazilyInstantiated<Session>, avatar: Avatar) {
	        self.session = session
	        self.avatar = avatar
	    }

	    @Instantiated let session: SendableLazilyInstantiated<Session>
	    @Instantiated let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public struct Service: Instantiable {
	    public init(home: Home, settings: Settings) {
	        self.home = home
	        self.settings = settings
	    }

	    @Instantiated let home: Home
	    @Instantiated let settings: Settings
	}

	// module: App package: Other
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [UserService.self])
	public struct DefaultUserService: Instantiable, UserService {
	    public init(session: Session) {
	        self.session = session
	    }

	    @Received let session: Session
	}

	import Feature

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(service: Service) {
	        self.service = service
	    }

	    @Instantiated let service: Service
	}
	"""#,
	"lazy-value-beside-plain-value-read-only-if-available": #"""
	// module: Feature package: Shop
	public protocol UserService {}

	@Instantiable
	public final class Session: Instantiable {
	    public init() {}
	}

	@Instantiable
	public struct Avatar: Instantiable {
	    public init(userService: any UserService) {
	        self.userService = userService
	    }

	    @Instantiated let userService: any UserService
	}

	@Instantiable
	public struct Home: Instantiable {
	    public init(session: LazilyInstantiated<Session>, avatar: Avatar) {
	        self.session = session
	        self.avatar = avatar
	    }

	    @Instantiated let session: LazilyInstantiated<Session>
	    @Instantiated let avatar: Avatar
	}

	@Instantiable
	public struct Settings: Instantiable {
	    public init(session: Session, avatar: Avatar) {
	        self.session = session
	        self.avatar = avatar
	    }

	    @Instantiated let session: Session
	    @Instantiated let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public struct Service: Instantiable {
	    public init(home: Home, settings: Settings) {
	        self.home = home
	        self.settings = settings
	    }

	    @Instantiated let home: Home
	    @Instantiated let settings: Settings
	}

	// module: App package: Other
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [UserService.self])
	public struct DefaultUserService: Instantiable, UserService {
	    public init(session: Session?) {
	        self.session = session
	    }

	    @Received(onlyIfAvailable: true) let session: Session?
	}

	import Feature

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(service: Service) {
	        self.service = service
	    }

	    @Instantiated let service: Service
	}
	"""#,
	"two-libraries-read-value-in-forms-that-do-not-fit": #"""
	// module: Core package: Min

	@Instantiable
	public final class ChainToken: Instantiable, Sendable {
		public init() {}
	}

	@Instantiable
	public final class ChainLeaf: Instantiable, Sendable {
		public init(chainToken: ChainToken) { self.chainToken = chainToken }
		@Received let chainToken: ChainToken
	}

	public protocol HoleService: Sendable {}
	public protocol ThingService: Sendable {}

	// module: Feature package: Min
	import Core

	@Instantiable(generateDependencyTree: true)
	public final class Seam: Instantiable, @unchecked Sendable {
		public init(leafBuilder: Instantiator<ChainLeaf>, holeService: any HoleService) {
			self.leafBuilder = leafBuilder
			self.holeService = holeService
		}
		@Instantiated public let leafBuilder: Instantiator<ChainLeaf>
		@Instantiated public let holeService: any HoleService
	}

	@Instantiable(generateDependencyTree: true)
	public final class Outer: Instantiable, @unchecked Sendable {
		public init(seam: Seam, seamB: SeamB) { self.seam = seam; self.seamB = seamB }
		@Instantiated public let seamB: SeamB
		@Instantiated public let seam: Seam
	}

	@Instantiable(generateDependencyTree: true)
	public final class SeamB: Instantiable, @unchecked Sendable {
		public init(leafBuilder: Instantiator<ChainLeaf>, holeService: any HoleService) {
			self.leafBuilder = leafBuilder
			self.holeService = holeService
		}
		@Instantiated public let leafBuilder: Instantiator<ChainLeaf>
		@Instantiated public let holeService: any HoleService
	}

	// module: Other package: Min
	import Core
	import Feature

	@Instantiable
	public final class Worker: Instantiable, Sendable {
		public init(thing: any ThingService) { self.thing = thing }
		@Instantiated let thing: any ThingService
	}

	@Instantiable(fulfillingAdditionalTypes: [HoleService.self])
	public final class HoleImpl: Instantiable, HoleService, @unchecked Sendable {
		public init(workerBuilder: Instantiator<Worker>) { self.workerBuilder = workerBuilder }
		@Instantiated public let workerBuilder: Instantiator<Worker>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Mid: Instantiable {
		public init(outer: Outer) { self.outer = outer }
		@Instantiated public let outer: Outer
	}

	// module: Top package: Min
	import Core
	import Feature
	import Other

	@Instantiable(fulfillingAdditionalTypes: [ThingService.self])
	public final class ThingImpl: Instantiable, ThingService {
		public init(chainToken: ChainToken, reader: WrapperReader) {
			self.chainToken = chainToken
			self.reader = reader
		}
		@Received let chainToken: ChainToken
		@Instantiated let reader: WrapperReader
	}

	@Instantiable
	public final class WrapperReader: Instantiable, Sendable {
		public init(chainToken: SendableLazilyInstantiated<ChainToken>?) { self.chainToken = chainToken }
		@Received(onlyIfAvailable: true) let chainToken: SendableLazilyInstantiated<ChainToken>?
	}

	@Instantiable(isRoot: true)
	public final class TopRoot: Instantiable {
		public init(chainToken: SendableLazilyInstantiated<ChainToken>, mid: Mid) { self.chainToken = chainToken; self.mid = mid }
		@Instantiated let chainToken: SendableLazilyInstantiated<ChainToken>
		@Instantiated public let mid: Mid
	}
	"""#,
	"two-libraries-read-value-in-forms-that-do-not-fit-beside-sendable-builder": #"""
	// module: Core package: Min

	@Instantiable
	public final class ChainToken: Instantiable, Sendable {
		public init() {}
	}

	@Instantiable
	public final class ChainLeaf: Instantiable, Sendable {
		public init(chainToken: ChainToken) { self.chainToken = chainToken }
		@Received let chainToken: ChainToken
	}

	public protocol HoleService: Sendable {}
	public protocol ThingService: Sendable {}

	// module: Feature package: Min
	import Core

	@Instantiable(generateDependencyTree: true)
	public final class Seam: Instantiable, @unchecked Sendable {
		public init(leafBuilder: Instantiator<ChainLeaf>, holeService: any HoleService) {
			self.leafBuilder = leafBuilder
			self.holeService = holeService
		}
		@Instantiated public let leafBuilder: Instantiator<ChainLeaf>
		@Instantiated public let holeService: any HoleService
	}

	@Instantiable(generateDependencyTree: true)
	public final class Outer: Instantiable, @unchecked Sendable {
		public init(seam: Seam, seamB: SeamB) { self.seam = seam; self.seamB = seamB }
		@Instantiated public let seamB: SeamB
		@Instantiated public let seam: Seam
	}

	@Instantiable(generateDependencyTree: true)
	public final class SeamB: Instantiable, @unchecked Sendable {
		public init(leafBuilder: SendableInstantiator<ChainLeaf>, holeService: any HoleService) {
			self.leafBuilder = leafBuilder
			self.holeService = holeService
		}
		@Instantiated public let leafBuilder: SendableInstantiator<ChainLeaf>
		@Instantiated public let holeService: any HoleService
	}

	// module: Other package: Min
	import Core
	import Feature

	@Instantiable
	public final class Worker: Instantiable, Sendable {
		public init(thing: any ThingService) { self.thing = thing }
		@Instantiated let thing: any ThingService
	}

	@Instantiable(fulfillingAdditionalTypes: [HoleService.self])
	public final class HoleImpl: Instantiable, HoleService, @unchecked Sendable {
		public init(workerBuilder: Instantiator<Worker>) { self.workerBuilder = workerBuilder }
		@Instantiated public let workerBuilder: Instantiator<Worker>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Mid: Instantiable {
		public init(outer: Outer) { self.outer = outer }
		@Instantiated public let outer: Outer
	}

	// module: Top package: Min
	import Core
	import Feature
	import Other

	@Instantiable(fulfillingAdditionalTypes: [ThingService.self])
	public final class ThingImpl: Instantiable, ThingService {
		public init(chainToken: ChainToken, reader: WrapperReader) {
			self.chainToken = chainToken
			self.reader = reader
		}
		@Received let chainToken: ChainToken
		@Instantiated let reader: WrapperReader
	}

	@Instantiable
	public final class WrapperReader: Instantiable, Sendable {
		public init(chainToken: SendableLazilyInstantiated<ChainToken>?) { self.chainToken = chainToken }
		@Received(onlyIfAvailable: true) let chainToken: SendableLazilyInstantiated<ChainToken>?
	}

	@Instantiable(isRoot: true)
	public final class TopRoot: Instantiable {
		public init(chainToken: SendableLazilyInstantiated<ChainToken>, mid: Mid) { self.chainToken = chainToken; self.mid = mid }
		@Instantiated let chainToken: SendableLazilyInstantiated<ChainToken>
		@Instantiated public let mid: Mid
	}
	"""#,
	"library-built-again-beneath-itself-and-by-the-fill": #"""
	// module: Lib package: Shop
	public protocol Prop: AnyObject, Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class L: Instantiable, @unchecked Sendable {
		public init(xBuilder: Instantiator<X>, prop: any Prop) {
			self.xBuilder = xBuilder
			self.prop = prop
		}

		@Instantiated public let xBuilder: Instantiator<X>

		@Instantiated(fulfilledByType: "Fill") public let prop: any Prop
	}

	@Instantiable
	public final class X: Instantiable, @unchecked Sendable {
		public init(lBuilder: Instantiator<L>) {
			self.lBuilder = lBuilder
		}

		@Instantiated public let lBuilder: Instantiator<L>
	}

	// module: App package: Shop
	import Lib

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(l: L) {
			self.l = l
		}

		@Instantiated public let l: L
	}

	@Instantiable
	public final class Fill: Instantiable, Prop, @unchecked Sendable {
		public init(lBuilder: Instantiator<L>) {
			self.lBuilder = lBuilder
		}

		@Instantiated public let lBuilder: Instantiator<L>
	}
	"""#,
	"owner-of-the-place-built-again-by-the-fill": #"""
	// module: Lib package: Shop
	public protocol Prop: AnyObject, Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class L: Instantiable, @unchecked Sendable {
		public init(xBuilder: Instantiator<X>) {
			self.xBuilder = xBuilder
		}

		@Instantiated public let xBuilder: Instantiator<X>
	}

	@Instantiable
	public final class X: Instantiable, @unchecked Sendable {
		public init(lBuilder: Instantiator<L>, prop: any Prop) {
			self.lBuilder = lBuilder
			self.prop = prop
		}

		@Instantiated public let lBuilder: Instantiator<L>

		@Instantiated(fulfilledByType: "Fill") public let prop: any Prop
	}

	// module: App package: Shop
	import Lib

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(l: L) {
			self.l = l
		}

		@Instantiated public let l: L
	}

	@Instantiable
	public final class Fill: Instantiable, Prop, @unchecked Sendable {
		public init(xBuilder: SendableInstantiator<X>) {
			self.xBuilder = xBuilder
		}

		@Instantiated public let xBuilder: SendableInstantiator<X>
	}
	"""#,
	"middle-library-values-made-in-two-orders": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Clock: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(session: Session, clock: Clock, api: any Api) {
			self.session = session
			self.clock = clock
			self.api = api
		}

		@Received public let session: Session

		@Received public let clock: Clock

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, clock: Clock, avatar: Avatar) {
			self.session = session
			self.clock = clock
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let clock: Clock

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(clock: Clock, session: Session, avatar: Avatar) {
			self.clock = clock
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let clock: Clock

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session, clock: Clock) {
			self.session = session
			self.clock = clock
		}

		@Received public let session: Session

		@Received public let clock: Clock
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-value-made-after-the-place-on-one-way": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(avatar: Avatar, session: Session) {
			self.avatar = avatar
			self.session = session
		}

		@Instantiated public let avatar: Avatar

		@Instantiated public let session: Session
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-value-built-from-another-on-one-way": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Clock: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Session: Instantiable {
		public init(clock: Clock?) {
			self.clock = clock
		}

		@Received(onlyIfAvailable: true) public let clock: Clock?
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(session: Session, api: any Api) {
			self.session = session
			self.api = api
		}

		@Received public let session: Session

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(clock: Clock, session: Session, avatar: Avatar) {
			self.clock = clock
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let clock: Clock

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-optional-value-on-one-way": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session?, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Forwarded public let session: Session?

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Forwarded public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(homeBuilder: Instantiator<Home>, settingsBuilder: Instantiator<Settings>) {
			self.homeBuilder = homeBuilder
			self.settingsBuilder = settingsBuilder
		}

		@Instantiated public let homeBuilder: Instantiator<Home>

		@Instantiated public let settingsBuilder: Instantiator<Settings>
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session?) {
			self.session = session
		}

		@Received(onlyIfAvailable: true) public let session: Session?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-value-received-only-if-available-on-one-way": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session?, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Received(onlyIfAvailable: true) public let session: Session?

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Received public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(session: Session, shell: Shell) {
			self.session = session
			self.shell = shell
		}

		@Instantiated public let session: Session

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-value-received-only-if-available-on-every-way-but-declared-on-one": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session?, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Received(onlyIfAvailable: true) public let session: Session?

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session?) {
			self.session = session
		}

		@Received(onlyIfAvailable: true) public let session: Session?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-internal-type-on-one-way-shop": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	final class Settings: Instantiable {
		init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated let session: Session

		@Instantiated let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-internal-type-that-declares-nothing-on-one-way-shop": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	final class Settings: Instantiable {
		init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		init(session: Session, home: Home, settings: Settings) {
			self.session = session
			self.home = home
			self.settings = settings
		}

		@Instantiated public let session: Session

		@Instantiated public let home: Home

		@Instantiated let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-internal-type-on-one-way-other": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	final class Settings: Instantiable {
		init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated let session: Session

		@Instantiated let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: other
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-internal-type-that-declares-nothing-on-one-way-other": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	final class Settings: Instantiable {
		init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		init(session: Session, home: Home, settings: Settings) {
			self.session = session
			self.home = home
			self.settings = settings
		}

		@Instantiated public let session: Session

		@Instantiated public let home: Home

		@Instantiated let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: other
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-value-declared-again-on-one-way": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(session: Session, home: Home, settings: Settings) {
			self.session = session
			self.home = home
			self.settings = settings
		}

		@Instantiated public let session: Session

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-value-declared-again-two-types-above-the-place": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(panel: Panel) {
			self.panel = panel
		}

		@Instantiated public let panel: Panel
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, panel: Panel) {
			self.session = session
			self.panel = panel
		}

		@Instantiated public let session: Session

		@Instantiated public let panel: Panel
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(session: Session, home: Home, settings: Settings) {
			self.session = session
			self.home = home
			self.settings = settings
		}

		@Instantiated public let session: Session

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-value-declared-again-beneath-builder": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(panelBuilder: Instantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, panelBuilder: Instantiator<Panel>) {
			self.session = session
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let session: Session

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(session: Session, home: Home, settings: Settings) {
			self.session = session
			self.home = home
			self.settings = settings
		}

		@Instantiated public let session: Session

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-value-missing-on-one-way": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session?) {
			self.session = session
		}

		@Received(onlyIfAvailable: true) public let session: Session?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-value-missing-two-types-above-the-place": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, panel: Panel) {
			self.session = session
			self.panel = panel
		}

		@Instantiated public let session: Session

		@Instantiated public let panel: Panel
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(panel: Panel) {
			self.panel = panel
		}

		@Instantiated public let panel: Panel
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session?) {
			self.session = session
		}

		@Received(onlyIfAvailable: true) public let session: Session?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-value-missing-on-one-way-and-declared-by-the-app": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(session: Session, shell: Shell) {
			self.session = session
			self.shell = shell
		}

		@Instantiated public let session: Session

		@Instantiated public let shell: Shell
	}
	"""#,
	"middle-library-each-way-declares-another-value": #"""
	// module: Library package: shop
	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Clock: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Home: Instantiable {
		public init(session: Session, avatar: Avatar) {
			self.session = session
			self.avatar = avatar
		}

		@Instantiated public let session: Session

		@Instantiated public let avatar: Avatar
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(clock: Clock, avatar: Avatar) {
			self.clock = clock
			self.avatar = avatar
		}

		@Instantiated public let clock: Clock

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(home: Home, settings: Settings) {
			self.home = home
			self.settings = settings
		}

		@Instantiated public let home: Home

		@Instantiated public let settings: Settings
	}

	// module: Middle package: shop
	import Library

	public protocol Deep: AnyObject {}

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(deep: any Deep) {
			self.deep = deep
		}

		@Instantiated(fulfilledByType: "LiveDeep") public let deep: any Deep
	}

	@Instantiable(generateDependencyTree: true)
	public final class Shell: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable
	public final class LiveDeep: Instantiable, Deep {
		public init(session: Session?, clock: Clock?) {
			self.session = session
			self.clock = clock
		}

		@Received(onlyIfAvailable: true) public let session: Session?

		@Received(onlyIfAvailable: true) public let clock: Clock?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shell: Shell) {
			self.shell = shell
		}

		@Instantiated public let shell: Shell
	}
	"""#,
	"value-built-after-the-place-leads-back-to-it": #"""
	// module: Library package: shop
	public protocol Uploader {}

	@Instantiable
	public final class Clock: Instantiable {
		public init(nextMenuBuilder: Instantiator<Menu>) {
			self.nextMenuBuilder = nextMenuBuilder
		}

		@Instantiated public let nextMenuBuilder: Instantiator<Menu>
	}

	@Instantiable
	public final class Menu: Instantiable {
		public init(uploader: any Uploader, clock: Clock) {
			self.uploader = uploader
			self.clock = clock
		}

		@Instantiated public let uploader: any Uploader

		@Instantiated public let clock: Clock
	}

	@Instantiable(generateDependencyTree: true)
	public final class Feature: Instantiable {
		public init(menuBuilder: Instantiator<Menu>) {
			self.menuBuilder = menuBuilder
		}

		@Instantiated public let menuBuilder: Instantiator<Menu>
	}

	// module: App package: shop
	import Library

	@Instantiable(fulfillingAdditionalTypes: [Uploader.self])
	public final class LiveUploader: Instantiable, Uploader {
		public init(clock: Clock) {
			self.clock = clock
		}

		@Received public let clock: Clock
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(feature: Feature) {
			self.feature = feature
		}

		@Instantiated public let feature: Feature
	}
	"""#,
	"middle-library-fill-opens-loop-that-declares-value-again": #"""
	// module: Library package: shop
	public protocol Uploader {}

	@Instantiable(generateDependencyTree: true)
	public final class Feature: Instantiable {
		public init(uploader: any Uploader) {
			self.uploader = uploader
		}

		@Instantiated public let uploader: any Uploader
	}

	// module: Middle package: shop
	import Library

	public protocol Logger {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable(fulfillingAdditionalTypes: [Uploader.self])
	public final class LiveUploader: Instantiable, Uploader {
		public init(session: Session, pageBuilder: Instantiator<Page>) {
			self.session = session
			self.pageBuilder = pageBuilder
		}

		@Instantiated public let session: Session

		@Instantiated public let pageBuilder: Instantiator<Page>
	}

	@Instantiable
	public final class Page: Instantiable {
		public init(session: Session, header: Header, title: Title, link: Link) {
			self.session = session
			self.header = header
			self.title = title
			self.link = link
		}

		@Received public let session: Session

		@Instantiated public let header: Header

		@Instantiated public let title: Title

		@Instantiated public let link: Link
	}

	@Instantiable
	public final class Header: Instantiable {
		public init(title: Title) {
			self.title = title
		}

		@Instantiated public let title: Title
	}

	@Instantiable
	public final class Title: Instantiable {
		public init(logger: any Logger) {
			self.logger = logger
		}

		@Instantiated public let logger: any Logger
	}

	@Instantiable
	public final class Link: Instantiable {
		public init(session: Session, pageBuilder: Instantiator<Page>) {
			self.session = session
			self.pageBuilder = pageBuilder
		}

		@Instantiated public let session: Session

		@Instantiated public let pageBuilder: Instantiator<Page>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(feature: Feature) {
			self.feature = feature
		}

		@Instantiated public let feature: Feature
	}

	// module: App package: shop
	import Library
	import Middle

	@Instantiable(fulfillingAdditionalTypes: [Logger.self])
	public final class LiveLogger: Instantiable, Logger {
		public init(session: Session) {
			self.session = session
		}

		@Received public let session: Session
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"builder-declared-after-the-first-two-ways": #"""
	// module: Library package: shop
	public protocol Logger: AnyObject {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(header: Header, footer: Footer, menuBuilder: Instantiator<Menu>) {
			self.header = header
			self.footer = footer
			self.menuBuilder = menuBuilder
		}

		@Instantiated public let header: Header

		@Instantiated public let footer: Footer

		@Instantiated public let menuBuilder: Instantiator<Menu>
	}

	@Instantiable
	public final class Header: Instantiable {
		public init(badge: Badge) {
			self.badge = badge
		}

		@Instantiated public let badge: Badge
	}

	@Instantiable
	public final class Footer: Instantiable {
		public init(badge: Badge) {
			self.badge = badge
		}

		@Instantiated public let badge: Badge
	}

	@Instantiable
	public final class Menu: Instantiable {
		public init(badge: Badge) {
			self.badge = badge
		}

		@Instantiated public let badge: Badge
	}

	@Instantiable
	public final class Badge: Instantiable {
		public init(logger: any Logger) {
			self.logger = logger
		}

		@Instantiated public let logger: any Logger
	}

	// module: App package: shop
	import Library

	@Instantiable(fulfillingAdditionalTypes: [Logger.self])
	public final class LiveLogger: Instantiable, Logger {
		public init(menuBuilder: Instantiator<Menu>) {
			self.menuBuilder = menuBuilder
		}

		@Received public let menuBuilder: Instantiator<Menu>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"builder-and-its-siblings-built-by-the-app": #"""
	// module: Library package: shop
	public protocol Logger: AnyObject {}

	public protocol Tabs: AnyObject {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(title: Title, tabs: any Tabs) {
			self.title = title
			self.tabs = tabs
		}

		@Instantiated public let title: Title

		@Instantiated public let tabs: any Tabs
	}

	@Instantiable
	public final class Header: Instantiable {
		public init(badge: Badge) {
			self.badge = badge
		}

		@Instantiated public let badge: Badge
	}

	@Instantiable
	public final class Footer: Instantiable {
		public init(badge: Badge) {
			self.badge = badge
		}

		@Instantiated public let badge: Badge
	}

	@Instantiable
	public final class Title: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Menu: Instantiable {
		public init(title: Title, badge: Badge) {
			self.title = title
			self.badge = badge
		}

		@Received public let title: Title

		@Instantiated public let badge: Badge
	}

	@Instantiable
	public final class Badge: Instantiable {
		public init(logger: any Logger) {
			self.logger = logger
		}

		@Instantiated public let logger: any Logger
	}

	// module: App package: shop
	import Library

	@Instantiable(fulfillingAdditionalTypes: [Tabs.self])
	public final class LiveTabs: Instantiable, Tabs {
		public init(menuBuilder: Instantiator<Menu>, header: Header, footer: Footer) {
			self.menuBuilder = menuBuilder
			self.header = header
			self.footer = footer
		}

		@Instantiated public let menuBuilder: Instantiator<Menu>

		@Instantiated public let header: Header

		@Instantiated public let footer: Footer
	}

	@Instantiable(fulfillingAdditionalTypes: [Logger.self])
	public final class LiveLogger: Instantiable, Logger {
		public init(menuBuilder: Instantiator<Menu>) {
			self.menuBuilder = menuBuilder
		}

		@Received public let menuBuilder: Instantiator<Menu>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"value-declared-outside-sendable-builder-on-the-way-that-meets-the-loop-last": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	@Instantiable
	public final class Session: Instantiable {
		public init() {}
	}

	@Instantiable
	public final class Avatar: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated(fulfilledByType: "LiveApi") public let api: any Api
	}

	@Instantiable
	public final class Album: Instantiable {
		public init(avatar: Avatar, photoBuilder: SendableInstantiator<Photo>) {
			self.avatar = avatar
			self.photoBuilder = photoBuilder
		}

		@Instantiated public let avatar: Avatar

		@Instantiated public let photoBuilder: SendableInstantiator<Photo>
	}

	@Instantiable
	public final class Photo: Instantiable {
		public init(albumBuilder: Instantiator<Album>) {
			self.albumBuilder = albumBuilder
		}

		@Instantiated public let albumBuilder: Instantiator<Album>
	}

	@Instantiable
	public final class Settings: Instantiable {
		public init(session: Session, photoBuilder: SendableInstantiator<Photo>) {
			self.session = session
			self.photoBuilder = photoBuilder
		}

		@Instantiated public let session: Session

		@Instantiated public let photoBuilder: SendableInstantiator<Photo>
	}

	@Instantiable
	public final class Widget: Instantiable {
		public init(avatar: Avatar) {
			self.avatar = avatar
		}

		@Instantiated public let avatar: Avatar
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(albumBuilder: Instantiator<Album>, settings: Settings, widgetBuilder: SendableInstantiator<Widget>) {
			self.albumBuilder = albumBuilder
			self.settings = settings
			self.widgetBuilder = widgetBuilder
		}

		@Instantiated public let albumBuilder: Instantiator<Album>

		@Instantiated public let settings: Settings

		@Instantiated public let widgetBuilder: SendableInstantiator<Widget>
	}

	// module: App package: shop
	import Library

	@Instantiable
	public final class LiveApi: Instantiable, Api {
		public init(session: Session?) {
			self.session = session
		}

		@Received(onlyIfAvailable: true) public let session: Session?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"called-library-built-again-beneath-its-fill": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	public protocol Tokens: AnyObject {}

	@Instantiable(generateDependencyTree: true)
	public final class Store: Instantiable {
		public init(shelfBuilder: Instantiator<Shelf>) {
			self.shelfBuilder = shelfBuilder
		}

		@Instantiated public let shelfBuilder: Instantiator<Shelf>
	}

	@Instantiable
	public final class Shelf: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated public let api: any Api
	}

	// module: Feature package: shop
	import Library

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(panelBuilder: Instantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(storeBuilder: Instantiator<Store>) {
			self.storeBuilder = storeBuilder
		}

		@Instantiated public let storeBuilder: Instantiator<Store>
	}

	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
		public init(tokens: any Tokens) {
			self.tokens = tokens
		}

		@Instantiated public let tokens: any Tokens
	}

	// module: App package: shop
	import Library
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Tokens.self])
	public final class LiveTokens: Instantiable, Tokens {
		public init(storeBuilder: Instantiator<Store>) {
			self.storeBuilder = storeBuilder
		}

		@Instantiated public let storeBuilder: Instantiator<Store>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"caller-of-the-library-built-again-beneath-its-fill": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	public protocol Tokens: AnyObject {}

	@Instantiable(generateDependencyTree: true)
	public final class Store: Instantiable {
		public init(shelfBuilder: Instantiator<Shelf>, rackBuilder: Instantiator<Rack>) {
			self.shelfBuilder = shelfBuilder
			self.rackBuilder = rackBuilder
		}

		@Instantiated public let shelfBuilder: Instantiator<Shelf>

		@Instantiated public let rackBuilder: Instantiator<Rack>
	}

	@Instantiable
	public final class Rack: Instantiable {
		public init(shelfBuilder: Instantiator<Shelf>) {
			self.shelfBuilder = shelfBuilder
		}

		@Instantiated public let shelfBuilder: Instantiator<Shelf>
	}

	@Instantiable
	public final class Shelf: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated public let api: any Api
	}

	// module: Feature package: shop
	import Library

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(panelBuilder: Instantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(storeBuilder: Instantiator<Store>) {
			self.storeBuilder = storeBuilder
		}

		@Instantiated public let storeBuilder: Instantiator<Store>
	}

	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
		public init(tokens: any Tokens) {
			self.tokens = tokens
		}

		@Instantiated public let tokens: any Tokens
	}

	// module: App package: shop
	import Library
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Tokens.self])
	public final class LiveTokens: Instantiable, Tokens {
		public init(panelBuilder: Instantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"library-called-by-a-middle-one-built-again-beneath-its-fill": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	public protocol Tokens: AnyObject {}

	@Instantiable(generateDependencyTree: true)
	public final class Store: Instantiable {
		public init(shelfBuilder: Instantiator<Shelf>) {
			self.shelfBuilder = shelfBuilder
		}

		@Instantiated public let shelfBuilder: Instantiator<Shelf>
	}

	@Instantiable
	public final class Shelf: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated public let api: any Api
	}

	// module: Middle package: shop
	import Library

	@Instantiable(generateDependencyTree: true)
	public final class Mall: Instantiable {
		public init(floorBuilder: Instantiator<Floor>) {
			self.floorBuilder = floorBuilder
		}

		@Instantiated public let floorBuilder: Instantiator<Floor>
	}

	@Instantiable
	public final class Floor: Instantiable {
		public init(storeBuilder: Instantiator<Store>) {
			self.storeBuilder = storeBuilder
		}

		@Instantiated public let storeBuilder: Instantiator<Store>
	}

	// module: Feature package: shop
	import Library
	import Middle

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(mallBuilder: Instantiator<Mall>) {
			self.mallBuilder = mallBuilder
		}

		@Instantiated public let mallBuilder: Instantiator<Mall>
	}

	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
		public init(tokens: any Tokens) {
			self.tokens = tokens
		}

		@Instantiated public let tokens: any Tokens
	}

	// module: App package: shop
	import Library
	import Middle
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Tokens.self])
	public final class LiveTokens: Instantiable, Tokens {
		public init(storeBuilder: Instantiator<Store>) {
			self.storeBuilder = storeBuilder
		}

		@Instantiated public let storeBuilder: Instantiator<Store>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"caller-in-a-middle-library-built-again-beneath-the-fill": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	public protocol Tokens: AnyObject {}

	@Instantiable(generateDependencyTree: true)
	public final class Store: Instantiable {
		public init(shelfBuilder: Instantiator<Shelf>) {
			self.shelfBuilder = shelfBuilder
		}

		@Instantiated public let shelfBuilder: Instantiator<Shelf>
	}

	@Instantiable
	public final class Shelf: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated public let api: any Api
	}

	// module: Middle package: shop
	import Library

	@Instantiable(generateDependencyTree: true)
	public final class Mall: Instantiable {
		public init(floorBuilder: Instantiator<Floor>) {
			self.floorBuilder = floorBuilder
		}

		@Instantiated public let floorBuilder: Instantiator<Floor>
	}

	@Instantiable
	public final class Floor: Instantiable {
		public init(storeBuilder: Instantiator<Store>) {
			self.storeBuilder = storeBuilder
		}

		@Instantiated public let storeBuilder: Instantiator<Store>
	}

	// module: Feature package: shop
	import Library
	import Middle

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(mallBuilder: Instantiator<Mall>) {
			self.mallBuilder = mallBuilder
		}

		@Instantiated public let mallBuilder: Instantiator<Mall>
	}

	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
		public init(tokens: any Tokens) {
			self.tokens = tokens
		}

		@Instantiated public let tokens: any Tokens
	}

	// module: App package: shop
	import Library
	import Middle
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Tokens.self])
	public final class LiveTokens: Instantiable, Tokens {
		public init(floorBuilder: Instantiator<Floor>) {
			self.floorBuilder = floorBuilder
		}

		@Instantiated public let floorBuilder: Instantiator<Floor>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"called-library-type-on-another-way-built-again-beneath-its-fill": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	public protocol Tokens: AnyObject {}

	@Instantiable(generateDependencyTree: true)
	public final class Store: Instantiable {
		public init(shelfBuilder: Instantiator<Shelf>, rackBuilder: Instantiator<Rack>) {
			self.shelfBuilder = shelfBuilder
			self.rackBuilder = rackBuilder
		}

		@Instantiated public let shelfBuilder: Instantiator<Shelf>

		@Instantiated public let rackBuilder: Instantiator<Rack>
	}

	@Instantiable
	public final class Rack: Instantiable {
		public init(shelfBuilder: Instantiator<Shelf>) {
			self.shelfBuilder = shelfBuilder
		}

		@Instantiated public let shelfBuilder: Instantiator<Shelf>
	}

	@Instantiable
	public final class Shelf: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated public let api: any Api
	}

	// module: Feature package: shop
	import Library

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(panelBuilder: Instantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(storeBuilder: Instantiator<Store>, cornerBuilder: Instantiator<Corner>) {
			self.storeBuilder = storeBuilder
			self.cornerBuilder = cornerBuilder
		}

		@Instantiated public let storeBuilder: Instantiator<Store>

		@Instantiated public let cornerBuilder: Instantiator<Corner>
	}

	@Instantiable
	public final class Corner: Instantiable {
		public init(hallBuilder: Instantiator<Hall>) {
			self.hallBuilder = hallBuilder
		}

		@Instantiated public let hallBuilder: Instantiator<Hall>
	}

	@Instantiable
	public final class Hall: Instantiable {
		public init(ledgeBuilder: Instantiator<Ledge>) {
			self.ledgeBuilder = ledgeBuilder
		}

		@Instantiated public let ledgeBuilder: Instantiator<Ledge>
	}

	@Instantiable
	public final class Ledge: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated public let api: any Api
	}

	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
		public init(tokens: any Tokens) {
			self.tokens = tokens
		}

		@Instantiated public let tokens: any Tokens
	}

	// module: App package: shop
	import Library
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Tokens.self])
	public final class LiveTokens: Instantiable, Tokens {
		public init(rackBuilder: Instantiator<Rack>) {
			self.rackBuilder = rackBuilder
		}

		@Instantiated public let rackBuilder: Instantiator<Rack>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
	"caller-built-again-beneath-a-fill-one-way-builds-in-its-own-tree": #"""
	// module: Library package: shop

	public protocol Api: AnyObject {}

	public protocol Tokens: AnyObject {}

	@Instantiable(generateDependencyTree: true)
	public final class Store: Instantiable {
		public init(shelfBuilder: Instantiator<Shelf>) {
			self.shelfBuilder = shelfBuilder
		}

		@Instantiated public let shelfBuilder: Instantiator<Shelf>
	}

	@Instantiable
	public final class Shelf: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated public let api: any Api
	}

	// module: Feature package: shop
	import Library

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
		public init(panelBuilder: Instantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(storeBuilder: Instantiator<Store>, cornerBuilder: Instantiator<Corner>) {
			self.storeBuilder = storeBuilder
			self.cornerBuilder = cornerBuilder
		}

		@Instantiated public let storeBuilder: Instantiator<Store>

		@Instantiated public let cornerBuilder: Instantiator<Corner>
	}

	@Instantiable
	public final class Corner: Instantiable {
		public init(hallBuilder: Instantiator<Hall>) {
			self.hallBuilder = hallBuilder
		}

		@Instantiated public let hallBuilder: Instantiator<Hall>
	}

	@Instantiable
	public final class Hall: Instantiable {
		public init(ledgeBuilder: Instantiator<Ledge>) {
			self.ledgeBuilder = ledgeBuilder
		}

		@Instantiated public let ledgeBuilder: Instantiator<Ledge>
	}

	@Instantiable
	public final class Ledge: Instantiable {
		public init(api: any Api) {
			self.api = api
		}

		@Instantiated public let api: any Api
	}

	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
		public init(tokens: any Tokens) {
			self.tokens = tokens
		}

		@Instantiated public let tokens: any Tokens
	}

	// module: App package: shop
	import Library
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Tokens.self])
	public final class LiveTokens: Instantiable, Tokens {
		public init(panelBuilder: Instantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}

		@Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(screen: Screen) {
			self.screen = screen
		}

		@Instantiated public let screen: Screen
	}
	"""#,
]
