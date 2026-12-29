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

import Foundation
import Testing
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// The parameters `MockParameterFacts` works out for `mock()` from the facts of a module, one shape for each rule that
/// names, orders or types them. Each expected line is what SafeDI 2.4.6 generates, so a hand-written call keeps compiling.
struct SafeDIToolMockParameterFactsTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	func mockParameterFacts_namesOneParameterAfterItsLabel_whenRequiredReceiverAboveNeedsAnotherFormThanAnAlias() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		public protocol Parsing {}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(parser: (any Parsing)?, editorBuilder: Instantiator<Editor>) {
		        self.parser = parser
		        self.editorBuilder = editorBuilder
		    }
		    @Received let parser: (any Parsing)?
		    @Instantiated let editorBuilder: Instantiator<Editor>
		}

		@Instantiable
		public final class Editor: Instantiable {
		    public init(parser: (any Parsing)?) {
		        self.parser = parser
		    }
		    @Received(fulfilledByDependencyNamed: "parser", ofType: TextParser.self, onlyIfAvailable: true) let parser: (any Parsing)?
		}

		public final class TextParser: Parsing {}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"parser: (any Parsing)?",
			],
		])
	}

	@Test
	func mockParameterFacts_namesParameterApart_whenASiblingReadsAnotherFormOnlyIfAvailable() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		public protocol Parsing {}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(reader: Reader, editor: Editor) {
		        self.reader = reader
		        self.editor = editor
		    }
		    @Instantiated let reader: Reader
		    @Instantiated let editor: Editor
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(parser: (any Parsing)?) {
		        self.parser = parser
		    }
		    @Received let parser: (any Parsing)?
		}

		@Instantiable
		public final class Editor: Instantiable {
		    public init(parser: (any Parsing)?) {
		        self.parser = parser
		    }
		    @Received(fulfilledByDependencyNamed: "parser", ofType: TextParser.self, onlyIfAvailable: true) let parser: (any Parsing)?
		}

		public final class TextParser: Parsing {}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"parser_Parsing: (any Parsing)?",
			],
		])
	}

	@Test
	func mockParameterFacts_namesParametersApart_whenSiblingsInstantiateOneLabelInTwoTypes() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(title: Title, price: Price) {
		        self.title = title
		        self.price = price
		    }
		    @Instantiated let title: Title
		    @Instantiated let price: Price
		}

		@Instantiable
		public final class Title: Instantiable {
		    public init(value: String) {
		        self.value = value
		    }
		    @Instantiated let value: String
		}

		@Instantiable
		public final class Price: Instantiable {
		    public init(value: Int) {
		        self.value = value
		    }
		    @Instantiated let value: Int
		}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"value_String: String",
				"value_Int: Int",
			],
		])
	}

	@Test
	func mockParameterFacts_takesPlainValue_whenAnInstantiatorClosesACycle() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(pageBuilder: Instantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let pageBuilder: Instantiator<Page>
		}

		@Instantiable
		public final class Page: Instantiable {
		    public init(row: Row) {
		        self.row = row
		    }
		    @Instantiated let row: Row
		}

		@Instantiable
		public final class Row: Instantiable {
		    public init(pageBuilder: Instantiator<Page>, theme: Theme, locale: Locale) {
		        self.pageBuilder = pageBuilder
		        self.theme = theme
		        self.locale = locale
		    }
		    @Instantiated let pageBuilder: Instantiator<Page>
		    @Instantiated let theme: Theme
		    @Received let locale: Locale
		}

		public struct Theme {}

		public struct Locale {}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"locale: Locale",
				"theme: Theme",
			],
		])
	}

	@Test
	func mockParameterFacts_takesSendableClosure_whenASendableInstantiatorClosesACycle() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(pageBuilder: SendableInstantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let pageBuilder: SendableInstantiator<Page>
		}

		@Instantiable
		public final class Page: Instantiable {
		    public init(row: Row) {
		        self.row = row
		    }
		    @Instantiated let row: Row
		}

		@Instantiable
		public final class Row: Instantiable {
		    public init(pageBuilder: SendableInstantiator<Page>, theme: Theme, locale: Locale) {
		        self.pageBuilder = pageBuilder
		        self.theme = theme
		        self.locale = locale
		    }
		    @Instantiated let pageBuilder: SendableInstantiator<Page>
		    @Instantiated let theme: Theme
		    @Received let locale: Locale
		}

		public struct Theme {}

		public struct Locale {}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"locale: Locale",
				"theme: @autoclosure @escaping @Sendable () -> Theme",
			],
		])
	}

	@Test
	func mockParameterFacts_namesParameterApart_whenATypeOnACycleDeclaresItsLabel() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(pageBuilder: Instantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let pageBuilder: Instantiator<Page>
		}

		@Instantiable
		public final class Page: Instantiable {
		    public init(value: Theme, row: Row) {
		        self.value = value
		        self.row = row
		    }
		    @Instantiated let value: Theme
		    @Instantiated let row: Row
		}

		@Instantiable
		public final class Row: Instantiable {
		    public init(value: Locale, pageBuilder: Instantiator<Page>) {
		        self.value = value
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let value: Locale
		    @Received let pageBuilder: Instantiator<Page>
		}

		public struct Locale {}

		@Instantiable
		public struct Theme: Instantiable {
		    public init() {
		    }
		}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"value_Locale: Locale",
			],
		])
	}

	@Test
	func mockParameterFacts_listsDefaultedArgumentsOfMockedTypeFirst_whenItDeclaresThem() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(header: Header, retries: Int = 3) {
		        self.header = header
		    }
		    @Instantiated let header: Header
		}

		@Instantiable
		public final class Header: Instantiable {
		    public init(theme: Theme, animates: Bool = true) {
		        self.theme = theme
		    }
		    @Received let theme: Theme
		}

		public struct Theme {}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"retries: Int = 3",
				"theme: Theme",
			],
		])
	}

	@Test
	func mockParameterFacts_takesValueARenameReads_whenNothingDeclaresIt() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(header: Header) {
		        self.header = header
		    }
		    @Instantiated let header: Header
		}

		@Instantiable
		public final class Header: Instantiable {
		    public init(theme: any Theming) {
		        self.theme = theme
		    }
		    @Received(fulfilledByDependencyNamed: "mainTheme", ofType: Theme.self) let theme: any Theming
		}

		public protocol Theming {}

		public struct Theme: Theming {}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"mainTheme: Theme",
			],
		])
	}

	@Test
	func mockParameterFacts_takesInstance_whenLazyValueIsReceivedBesideIt() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(store: LazilyInstantiated<Store>, header: Header) {
		        self.store = store
		        self.header = header
		    }
		    @Received let store: LazilyInstantiated<Store>
		    @Instantiated let header: Header
		}

		@Instantiable
		public final class Header: Instantiable {
		    public init(store: Store) {
		        self.store = store
		    }
		    @Received let store: Store
		}

		public final class Store {}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"store: Store",
			],
		])
	}

	@Test
	func mockParameterFacts_takesForwardedValueOnce_whenATypeBeneathForwardsItsLabel() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(user: User, profileBuilder: Instantiator<Profile>) {
		        self.user = user
		        self.profileBuilder = profileBuilder
		    }
		    @Forwarded let user: User
		    @Instantiated let profileBuilder: Instantiator<Profile>
		}

		@Instantiable
		public final class Profile: Instantiable {
		    public init(user: User, picture: Picture) {
		        self.user = user
		        self.picture = picture
		    }
		    @Forwarded let user: User
		    @Instantiated let picture: Picture
		}

		public struct User {}

		public final class Picture {}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"user: User",
				"picture: Picture",
			],
		])
	}

	@Test
	func mockParameterFacts_takesValuesInBuildOrder_whenAReceivedDependencyReceivesAnother() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(session: Session) {
		        self.session = session
		    }
		    @Received let session: Session
		}

		@Instantiable
		public final class Session: Instantiable {
		    public init(client: Client, token: Token) {
		        self.client = client
		        self.token = token
		    }
		    @Received let client: Client
		    @Instantiated let token: Token
		}

		@Instantiable
		public final class Client: Instantiable {
		    public init(endpoint: Endpoint) {
		        self.endpoint = endpoint
		    }
		    @Received let endpoint: Endpoint
		}

		public struct Token {}

		public struct Endpoint {}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"endpoint: Endpoint",
				"token: Token",
			],
		])
	}

	@Test
	func mockParameterFacts_namesParameterApart_whenALoopAlsoInstantiatesItOnlyIfAvailable() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(pageBuilder: Instantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let pageBuilder: Instantiator<Page>
		}

		@Instantiable
		public final class Page: Instantiable {
		    public init(badge: Badge?, row: Row) {
		        self.badge = badge
		        self.row = row
		    }
		    @Instantiated(onlyIfAvailable: true) let badge: Badge?
		    @Instantiated let row: Row
		}

		@Instantiable(generateMock: true)
		public final class Row: Instantiable {
		    public init(badge: Badge, pageBuilder: Instantiator<Page>) {
		        self.badge = badge
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let badge: Badge
		    @Instantiated let pageBuilder: Instantiator<Page>
		}

		public struct Badge {}
		""").parameters

		#expect(parameters == [
			"Screen": [
				"badge_Badge: Badge",
			],
			"Row": [
				"badge_Badge: Badge",
			],
		])
	}

	@Test
	func mockParameterFacts_takesOptionalValueLast_whenAPublicMockReceivesItOnlyIfAvailable() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: .public)
		public final class Store: Instantiable {
		    public init(locale: Locale, theme: Theme?, disk: Disk) {
		        self.locale = locale
		        self.theme = theme
		        self.disk = disk
		    }
		    @Received let locale: Locale
		    @Received(onlyIfAvailable: true) let theme: Theme?
		    @Instantiated let disk: Disk
		}

		@Instantiable
		public final class Disk: Instantiable {
		    public init(path: Path) {
		        self.path = path
		    }
		    @Received let path: Path
		}

		public struct Path {}

		public struct Locale {}

		public struct Theme {}
		""").parameters

		#expect(parameters == [
			"Store": [
				"locale: Locale",
				"path: Path",
				"theme: Theme? = nil",
				"safeDIOverrides: SafeDIOverrides = .init()",
			],
		])
	}

	@Test
	func mockParameterFacts_takesNoParameterForARename_whenAChildRequiresItsLabelInAnotherForm() async throws {
		let parameters = try await MockParameterFactsAnswers(ofMocksIn: """
		public protocol Parsing {}

		public final class TextParser: Parsing {}

		@Instantiable(generateMock: .public)
		public final class Cache: Instantiable {
		    public init(parser: (any Parsing)?, loader: Loader) {
		        self.parser = parser
		        self.loader = loader
		    }
		    @Received(fulfilledByDependencyNamed: "parser", ofType: TextParser.self, onlyIfAvailable: true) let parser: (any Parsing)?
		    @Instantiated let loader: Loader
		}

		@Instantiable
		public final class Loader: Instantiable {
		    public init(parser: (any Parsing)?) {
		        self.parser = parser
		    }
		    @Received let parser: (any Parsing)?
		}
		""").parameters

		#expect(parameters == [
			"Cache": [
				"safeDIOverrides: SafeDIOverrides = .init()",
			],
		])
	}

	@Test
	func mockParameterFacts_reportsWhoReceivesEachParameter_whenAPublicMockRequiresValuesOfInternalTypes() async throws {
		let answers = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: .public)
		public final class Store: Instantiable {
		    init(token: Token, disk: Disk, folder: Folder) {
		        self.token = token
		        self.disk = disk
		        self.folder = folder
		    }
		    @Forwarded let token: Token
		    @Instantiated let disk: Disk
		    @Instantiated let folder: Folder
		}

		@Instantiable
		public final class Disk: Instantiable {
		    init(session: Session) {
		        self.session = session
		    }
		    @Received let session: Session
		}

		@Instantiable
		public final class Folder: Instantiable {
		    init(owner: Session, disk: Disk) {
		        self.owner = owner
		        self.disk = disk
		    }
		    @Received(fulfilledByDependencyNamed: "session", ofType: Session.self) let owner: Session
		    @Received let disk: Disk
		}

		struct Token {}

		struct Session {}
		""")

		#expect(answers.findings == [
			"Store": [
				"SafeDI cannot generate the public mock of `Store`: its `public` tier, which `generateMock: .public` requires, cannot take `token: Token`, which `Store` forwards, and cannot pass `nil` for it, since it is required. `Token` is declared `internal`. Declare `Token` `public`; give `Token` a `mockOnly` mock; or use `generateMock: .internal`.",
				"`Token` is declared `internal` here.",
				"SafeDI cannot generate the public mock of `Store`: its `public` tier, which `generateMock: .public` requires, cannot take `session: Session`, which the initializers of `Disk` and `Folder` receive, and cannot pass `nil` for it, since it is required. `Session` is declared `internal`. Declare `Session` `public`; receive it with `onlyIfAvailable: true` and an optional type; or use `generateMock: .internal`.",
				"`Session` is declared `internal` here.",
				"`Disk` receives `session: Session` here.",
				"`Folder` receives `owner: Session` here.",
			],
		])
	}

	@Test
	func mockParameterFacts_storesReceiversInTreeOrder_whenAPublicMockOmitsAValueOfAnInternalType() async throws {
		let answers = try await MockParameterFactsAnswers(ofMocksIn: """
		@Instantiable(generateMock: .public)
		public final class Store: Instantiable {
		    init(disk: Disk, folder: Folder) {
		        self.disk = disk
		        self.folder = folder
		    }
		    @Instantiated let disk: Disk
		    @Instantiated let folder: Folder
		}

		@Instantiable
		public final class Disk: Instantiable {
		    init(cache: Cache?) {
		        self.cache = cache
		    }
		    @Received(onlyIfAvailable: true) let cache: Cache?
		}

		@Instantiable
		public final class Folder: Instantiable {
		    init(cache: Cache?, disk: Disk) {
		        self.cache = cache
		        self.disk = disk
		    }
		    @Received(onlyIfAvailable: true) let cache: Cache?
		    @Received let disk: Disk
		}

		struct Cache {}
		""")

		#expect(answers.parameters == [
			"Store": [
				"cache: Cache? = nil",
				"safeDIOverrides: SafeDIOverrides = .init()",
			],
		])
		#expect(answers.findings == ["Store": []])
		#expect(answers.storedReceivers == ["Store": ["Disk cache: Cache?", "Folder cache: Cache?"]])
	}

	@Test
	func mockParameterFacts_storesValueOnNoTier_whenALibrarysPublicMockOmitsIt() async throws {
		let answers = try await MockParameterFactsAnswers(ofMocksIn: """
		import Library

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(player: Player, title: Title) {
		        self.player = player
		        self.title = title
		    }
		    @Instantiated let player: Player
		    @Instantiated let title: Title
		}

		@Instantiable
		public final class Title: Instantiable {
		    init(track: Track) {
		        self.track = track
		    }
		    @Received let track: Track
		}
		""", importing: """
		@Instantiable(generateMock: .public)
		public final class Player: Instantiable {
		    init(track: Track, volume: Volume?) {
		        self.track = track
		        self.volume = volume
		    }
		    @Received let track: Track
		    @Received(onlyIfAvailable: true) let volume: Volume?
		}

		public struct Track {}

		struct Volume {}
		""")

		#expect(answers.parameters == [
			"Screen": [
				"track: Track",
				"safeDIOverrides: SafeDIOverrides = .init()",
			],
		])
		#expect(answers.findings == ["Screen": []])
		#expect(answers.storedParametersOnNoTier == ["Screen": ["volume"]])
	}

	/// What fills the place of `Shelf` calls the public mock of `Crate`, whose own place nothing fills.
	@Test
	func mockParameterFacts_takesBuilderOfPlace_whenWhatFillsACallCallsAPublicMockThatPassesItUp() async throws {
		let answers = try await MockParameterFactsAnswers(ofMocksIn: """
		import Library

		@Instantiable(generateMock: true)
		public final class Home: Instantiable {
		    public init(shelf: Shelf) {
		        self.shelf = shelf
		    }
		    @Instantiated let shelf: Shelf
		}

		@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
		public final class Tag: Instantiable, Labeled {
		    public init(crate: Crate) {
		        self.crate = crate
		    }
		    @Instantiated let crate: Crate
		}
		""", importing: """
		public protocol Labeled {}
		public protocol Shiny {}

		@Instantiable(generateDependencyTree: true, generateMock: .public)
		public final class Shelf: Instantiable {
		    init(label: any Labeled) {
		        self.label = label
		    }
		    @Instantiated let label: any Labeled
		}

		@Instantiable(generateDependencyTree: true, generateMock: .public)
		public final class Crate: Instantiable {
		    init(gem: any Shiny) {
		        self.gem = gem
		    }
		    @Instantiated let gem: any Shiny
		}
		""")

		#expect(answers.parameters == [
			"Home": [
				"shinyBuilder: @escaping () -> any Shiny",
			],
		])
	}

	/// No override that an internal mock binds could be captured by the function; a parameter of a public mock can.
	@Test
	func mockParameterFacts_keepsValueOfThePublicMockAlone_whenBothMocksPassItToACallInsideASendableFunction() async throws {
		let answers = try await MockParameterFactsAnswers(ofMocksIn: """
		import Library

		@Instantiable(generateMock: true)
		public final class Home: Instantiable {
		    init(playerBuilder: SendableInstantiator<Player>) {
		        self.playerBuilder = playerBuilder
		    }
		    @Instantiated let playerBuilder: SendableInstantiator<Player>
		}

		@Instantiable(generateMock: .public)
		public final class Yard: Instantiable {
		    init(playerBuilder: SendableInstantiator<Player>) {
		        self.playerBuilder = playerBuilder
		    }
		    @Instantiated let playerBuilder: SendableInstantiator<Player>
		}
		""", importing: """
		public struct Volume: Sendable {}

		@Instantiable(generateMock: .public)
		public final class Player: Instantiable, Sendable {
		    init(volume: Volume?) {
		        self.volume = volume
		    }
		    @Received(onlyIfAvailable: true) let volume: Volume?
		}
		""")

		#expect(answers.parameters == [
			"Home": [],
			"Yard": [
				"volume: Volume? = nil",
				"safeDIOverrides: SafeDIOverrides = .init()",
			],
		])
	}

	/// `App` can’t name the `Volume` that `Player` receives.
	@Test
	func mockParameterFacts_leavesValueOut_whenOnlyACallInsideAFillReceivesItAndOmitsIt() async throws {
		let answers = try await MockParameterFactsAnswers(ofMocksIn: """
		import Library

		@Instantiable(generateMock: true)
		public final class Home: Instantiable {
		    public init(shelf: Shelf) {
		        self.shelf = shelf
		    }
		    @Instantiated let shelf: Shelf
		}

		@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
		public final class Tag: Instantiable, Labeled {
		    public init(player: Player) {
		        self.player = player
		    }
		    @Instantiated let player: Player
		}
		""", importing: """
		public protocol Labeled {}
		struct Volume {}

		@Instantiable(generateDependencyTree: true, generateMock: .public)
		public final class Shelf: Instantiable {
		    init(label: any Labeled) {
		        self.label = label
		    }
		    @Instantiated let label: any Labeled
		}

		@Instantiable(generateMock: .public)
		public final class Player: Instantiable {
		    init(volume: Volume?) {
		        self.volume = volume
		    }
		    @Received(onlyIfAvailable: true) let volume: Volume?
		}
		""")

		#expect(answers.parameters == [
			"Home": [],
		])
	}

	/// `App` can’t name the `Volume` that `Player` receives, and its own `Knob` receives a `Double` of that label.
	@Test
	func mockParameterFacts_namesParameterAfterItsLabel_whenACallInsideAFillOmitsAnotherValueOfThatLabel() async throws {
		let answers = try await MockParameterFactsAnswers(ofMocksIn: """
		import Library

		@Instantiable(generateMock: true)
		public final class Home: Instantiable {
		    public init(shelf: Shelf) {
		        self.shelf = shelf
		    }
		    @Instantiated let shelf: Shelf
		}

		@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
		public final class Tag: Instantiable, Labeled {
		    public init(player: Player, knob: Knob) {
		        self.player = player
		        self.knob = knob
		    }
		    @Instantiated let player: Player
		    @Instantiated let knob: Knob
		}

		@Instantiable
		public final class Knob: Instantiable {
		    public init(volume: Double) {
		        self.volume = volume
		    }
		    @Received let volume: Double
		}
		""", importing: """
		public protocol Labeled {}
		struct Volume {}

		@Instantiable(generateDependencyTree: true, generateMock: .public)
		public final class Shelf: Instantiable {
		    init(label: any Labeled) {
		        self.label = label
		    }
		    @Instantiated let label: any Labeled
		}

		@Instantiable(generateMock: .public)
		public final class Player: Instantiable {
		    init(volume: Volume?) {
		        self.volume = volume
		    }
		    @Received(onlyIfAvailable: true) let volume: Volume?
		}
		""")

		#expect(answers.parameters == [
			"Home": [
				"volume: Double",
			],
		])
	}

	/// `App` can’t name the `Mode` that `Player` takes by default.
	@Test
	func mockParameterFacts_takesNoParameter_whenACallOmitsAnArgumentWithADefault() async throws {
		let answers = try await MockParameterFactsAnswers(ofMocksIn: """
		import Library

		@Instantiable(generateMock: true)
		public final class Home: Instantiable {
		    init(playerBuilder: Instantiator<Player>) {
		        self.playerBuilder = playerBuilder
		    }
		    @Instantiated let playerBuilder: Instantiator<Player>
		}

		@Instantiable(generateMock: .public)
		public final class Yard: Instantiable {
		    init(playerBuilder: Instantiator<Player>) {
		        self.playerBuilder = playerBuilder
		    }
		    @Instantiated let playerBuilder: Instantiator<Player>
		}
		""", importing: """
		struct Mode { init() {} }

		@Instantiable(generateMock: .public)
		public final class Player: Instantiable {
		    init(title: String, mode: Mode = .init()) {
		        self.title = title
		        self.mode = mode
		    }
		    @Forwarded let title: String
		    let mode: Mode
		}
		""")

		#expect(answers.parameters == [
			"Home": [],
			"Yard": [
				"safeDIOverrides: SafeDIOverrides = .init()",
			],
		])
		#expect(answers.storedParametersOnNoTier == ["Yard": []])
	}

	/// The ways past each type leave some of these questions to a search of the loop's ways.
	@Test
	func mockParameterFacts_namesParametersApartOnlyBeneathTheirLabels_whenMocksEnterALoopWithShortcuts() async throws {
		let answers = try await MockParameterFactsAnswers(ofMocksIn: Shape.cycleWithShortcutsThatDeclaresEveryLabel.source(size: 6))

		#expect(answers.parameters == [
			"Type0": [
				"value0: Other",
				"value1: Other",
				"value2: Other",
				"value3: Other",
				"value4: Other",
				"value5: Other",
				"value5_Value4: Value4",
				"value3_Value2: Value2",
				"value1_Value0: Value0",
				"value0_Value5: Value5",
				"value4_Value3: Value3",
				"value2_Value1: Value1",
			],
			"Type1": [
				"value0: Other",
				"value1: Other",
				"value2: Other",
				"value3: Other",
				"value4: Other",
				"value5: Other",
				"value0_Value5: Value5",
				"value4_Value3: Value3",
				"value2_Value1: Value1",
				"value5_Value4: Value4",
				"value3_Value2: Value2",
				"value1_Value0: Value0",
			],
			"Type2": [
				"value0: Other",
				"value1_Other: Other",
				"value2: Other",
				"value3: Other",
				"value4: Other",
				"value5: Other",
				"value5_Value4: Value4",
				"value3_Value2: Value2",
				"value0_Value5: Value5",
				"value4_Value3: Value3",
				"value2_Value1: Value1",
				"value1: Value0",
			],
			"Type3": [
				"value0: Other",
				"value1_Other: Other",
				"value2_Other: Other",
				"value3: Other",
				"value4: Other",
				"value5: Other",
				"value0_Value5: Value5",
				"value4_Value3: Value3",
				"value5_Value4: Value4",
				"value3_Value2: Value2",
				"value2: Value1",
				"value1: Value0",
			],
			"Type4": [
				"value0: Other",
				"value1_Other: Other",
				"value2_Other: Other",
				"value3_Other: Other",
				"value4: Other",
				"value5: Other",
				"value5_Value4: Value4",
				"value0_Value5: Value5",
				"value4_Value3: Value3",
				"value3: Value2",
				"value2: Value1",
				"value1: Value0",
			],
			"Type5": [
				"value0: Other",
				"value1_Other: Other",
				"value2_Other: Other",
				"value3_Other: Other",
				"value4_Other: Other",
				"value5: Other",
				"value0_Value5: Value5",
				"value5_Value4: Value4",
				"value4: Value3",
				"value3: Value2",
				"value2: Value1",
				"value1: Value0",
			],
		])
	}

	/// Mocks apart from one another, each of which leaves to its callers a value that a type beneath it instantiates and
	/// nothing fulfills. The module’s values fill one, two and four words of 64, so a mock that set aside a bit for each of
	/// them would take more steps in the larger modules.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_takesAsManyStepsPerMock_whenMoreMocksEachLeaveAValueOfTheirOwn() async throws {
		var counts = [Int]()
		for mockCount in [64, 128, 256] {
			let source = (0..<mockCount).map { mock in
				"""
				@Instantiable
				public final class Leaf\(mock): Instantiable {
				    public init(value\(mock): Value\(mock)) {}
				    @Instantiated let value\(mock): Value\(mock)
				}
				@Instantiable(generateMock: true)
				public final class Screen\(mock): Instantiable {
				    public init(leaf: Leaf\(mock)) {}
				    @Instantiated let leaf: Leaf\(mock)
				}
				"""
			}.joined(separator: "\n")
			let count = GenerationWorkCount(of: [.workingOutMockParameters])
			let parameters = try await GenerationWork.$observer.withValue(count.observer) {
				try await MockParameterFactsAnswers(ofMocksIn: source).parameters
			}
			#expect(parameters["Screen\(mockCount - 1)"] == ["value\(mockCount - 1): Value\(mockCount - 1)"])
			counts.append(count.elementCount)
		}
		#expect(counts == [1_728, 3_456, 6_912])
	}

	/// Each mock writes the loop it enters itself, so its share of the work may grow as those lines do. Mocks that share the
	/// lines have to share the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mockParameterFacts_workGrowsNoFasterThanTheMocksLines_whenEveryLoopTypeLeavesTwoValues() async throws {
		for size in [8, 16, 32] {
			let source = Shape.cycleThatLeavesTwoValues.source(size: size)
			let count = GenerationWorkCount(of: [.workingOutMockParameters])
			_ = try await GenerationWork.$observer.withValue(count.observer) {
				try await MockParameterFactsAnswers(ofMocksIn: source)
			}
			let output = try await executeSafeDIToolTest(
				swiftFileContent: [source],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
			let steps = count.elementCount
			let lines = output.mockFiles.values.reduce(0) { $0 + $1.split(separator: "\n", omittingEmptySubsequences: false).count }
			#expect(steps > 0)
			#expect(steps <= 2 * lines, "size \(size): \(steps) steps, \(lines) lines")
		}
	}

	/// Every type’s ways are searched one type further at a time, so what a short way answers is found although the loop has
	/// far more ways than SafeDI follows.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_findsWhatShortWaysHide_whenALoopHasMoreWaysThanItsSearchesShare() async throws {
		let size = 28
		let count = GenerationWorkCount(of: [.workingOutMockParameters])
		let answers = try await GenerationWork.$observer.withValue(count.observer) {
			try await MockParameterFactsAnswers(ofMocksIn: Shape.cycleWithShortcutsThatDeclaresEveryLabel.source(size: size))
		}

		// No way is longer than the loop.
		#expect(count.elementCount < size << 18, "\(count.elementCount) steps")
		// The names a complete search gives this shape at a size it finishes: a leaf's value takes the plain label where the
		// mock's type stands past the label's declaration.
		let expectedParameters = Dictionary((0..<size).map { type in
			("Type\(type)", Set((0..<size).flatMap { label in
				let value = "Value\((label + size - 1) % size)"
				return if label >= 1, label < type {
					["value\(label): \(value)", "value\(label)_Other: Other"]
				} else {
					["value\(label): Other", "value\(label)_\(value): \(value)"]
				}
			}))
		}, uniquingKeysWith: { first, _ in first })
		#expect(answers.parameters.mapValues(Set.init) == expectedParameters)
	}

	/// Each size doubles the last, and so may the work, give or take what does not grow, but where each type also declares a
	/// label the module's other types read: the work grows with the types times the labels.
	@Test(arguments: Shape.growing)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_workGrowsNoFasterThanTheModule_whenTheModuleDoubles(shape: Shape) async throws {
		var counts = [Int]()
		for size in [32, 64, 128] {
			let count = GenerationWorkCount(of: [.workingOutMockParameters])
			let parameters = try await GenerationWork.$observer.withValue(count.observer) {
				try await MockParameterFactsAnswers(ofMocksIn: shape.source(size: size)).parameters
			}
			#expect(parameters.count == shape.mockCount(size: size))
			counts.append(count.elementCount)
		}
		#expect(counts[0] > 0)
		#expect(counts[1] * 10 <= counts[0] * shape.tenfoldGrowthAllowed, "\(counts)")
		#expect(counts[2] * 10 <= counts[1] * shape.tenfoldGrowthAllowed, "\(counts)")
	}

	/// A module that grows in one dimension.
	enum Shape {
		/// A chain of types that each mock, the last of which leaves a value to every mock above it.
		case chainOfMockedTypes
		/// Mocked types that share one tree.
		case mocksOverOneTree
		/// A cycle of types that each mock, one of which leaves a value to every mock.
		case cycleOfMockedTypes
		/// A cycle of types that each mock, every second of which declares the label of a value the others leave to every mock.
		case cycleThatDeclaresOneLabel
		/// A cycle of types that each mock, with ways past every type, each of which declares a label the next leaves to every
		/// mock.
		case cycleWithShortcutsThatDeclaresEveryLabel
		/// The same with no way past a type.
		case cycleThatDeclaresEveryLabel
		/// A cycle of types that each mock, each of which leaves two values to every mock.
		case cycleThatLeavesTwoValues
		/// A cycle of types that each mock, all but one of which declare the label of the one value the last leaves to every mock.
		case cycleThatDeclaresOneLabelAtEveryTypeButOne
		/// A cycle of types that each mock, two of which declare a label the tree of every other leaves a value of.
		case cycleThatDeclaresOneLabelAtTwoTypes
		/// The same, where one of the two builds the other, so that every way to them passes all the others.
		case cycleThatDeclaresOneLabelAtTwoNeighbors
		/// A cycle of types that each mock, every second of which declares a label the others each leave a value of their own of.
		case cycleThatLeavesManyValuesOfOneLabel
		/// A chain of types beneath one mock, each of which declares a label of its own and leaves a value of another to the mock.
		case chainThatLeavesAValuePerType
		/// One mock that receives many types, each of which receives a value from it.
		case mockThatPromotesManyTypes

		/// The shapes whose work grows with their types, or with their types times their labels.
		static let growing: [Shape] = [.chainOfMockedTypes, .mocksOverOneTree, .cycleOfMockedTypes, .cycleThatDeclaresOneLabel, .cycleThatDeclaresEveryLabel, .cycleThatDeclaresOneLabelAtEveryTypeButOne, .cycleThatDeclaresOneLabelAtTwoTypes, .cycleThatDeclaresOneLabelAtTwoNeighbors, .cycleThatLeavesManyValuesOfOneLabel, .chainThatLeavesAValuePerType, .mockThatPromotesManyTypes]

		/// Ten times what the work may grow by where the size doubles.
		var tenfoldGrowthAllowed: Int {
			switch self {
			case .chainOfMockedTypes, .mocksOverOneTree, .cycleOfMockedTypes, .cycleThatDeclaresOneLabel, .cycleThatLeavesTwoValues, .cycleThatDeclaresOneLabelAtEveryTypeButOne, .cycleThatDeclaresOneLabelAtTwoTypes, .cycleThatDeclaresOneLabelAtTwoNeighbors, .mockThatPromotesManyTypes:
				21
			case .chainThatLeavesAValuePerType:
				// Each row of the values a tree leaves holds a word per 64 of them.
				22
			case .cycleThatDeclaresEveryLabel, .cycleWithShortcutsThatDeclaresEveryLabel, .cycleThatLeavesManyValuesOfOneLabel:
				41
			}
		}

		func mockCount(size: Int) -> Int {
			switch self {
			case .chainOfMockedTypes, .mocksOverOneTree, .cycleOfMockedTypes, .cycleThatDeclaresOneLabel, .cycleWithShortcutsThatDeclaresEveryLabel, .cycleThatDeclaresEveryLabel, .cycleThatLeavesTwoValues, .cycleThatDeclaresOneLabelAtEveryTypeButOne, .cycleThatDeclaresOneLabelAtTwoTypes, .cycleThatDeclaresOneLabelAtTwoNeighbors, .cycleThatLeavesManyValuesOfOneLabel:
				size
			case .chainThatLeavesAValuePerType, .mockThatPromotesManyTypes:
				1
			}
		}

		func source(size: Int) -> String {
			func type(_ index: Int, building child: String?) -> String {
				let name = "Type\(index)"
				let parameters = ["theme: Theme"] + (child.map { ["child: \($0)"] } ?? ["value: Value"])
				return """
				@Instantiable(generateMock: true)
				public final class \(name): Instantiable {
				    public init(\(parameters.joined(separator: ", "))) {}
				    @Received let theme: Theme
				    @Instantiated let \(parameters[1])
				}
				"""
			}
			func cycleType(_ index: Int, of size: Int, declaring declarations: [String]) -> String {
				let next = index + 1 < size ? "@Instantiated let child: Type\(index + 1)" : "@Instantiated let firstBuilder: Instantiator<Type0>"
				let all = [next] + declarations
				let parameters = all.map { $0.split(separator: " ").suffix(2).joined(separator: " ") }
				return """
				@Instantiable(generateMock: true)
				public final class Type\(index): Instantiable {
				    public init(\(parameters.joined(separator: ", "))) {}
				    \(all.joined(separator: "\n    "))
				}
				"""
			}
			func plainType(_ name: String, attribute: String = "@Instantiable", declaring declarations: [String]) -> String {
				let parameters = declarations.map { $0.split(separator: " ").suffix(2).joined(separator: " ") }
				return """
				\(attribute)
				public final class \(name): Instantiable {
				    public init(\(parameters.joined(separator: ", "))) {}
				    \(declarations.joined(separator: "\n    "))
				}
				"""
			}
			switch self {
			case .chainOfMockedTypes:
				return (0..<size).map { type($0, building: $0 + 1 < size ? "Type\($0 + 1)" : nil) }.joined(separator: "\n")
			case .mocksOverOneTree:
				let shared = """
				@Instantiable
				public final class Shared: Instantiable {
				    public init(value: Value) {}
				    @Instantiated let value: Value
				}
				"""
				return ([shared] + (0..<size).map { type($0, building: "Shared") }).joined(separator: "\n")
			case .cycleOfMockedTypes:
				let leaf = """
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(value: Value, firstBuilder: Instantiator<Type0>) {}
				    @Instantiated let value: Value
				    @Instantiated let firstBuilder: Instantiator<Type0>
				}
				"""
				return ([leaf] + (0..<size).map { type($0, building: $0 + 1 < size ? "Type\($0 + 1)" : "Leaf") }).joined(separator: "\n")
			case .cycleThatDeclaresOneLabel:
				let leaf = """
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(value: Value) {}
				    @Instantiated let value: Value
				}
				"""
				return ([leaf] + (0..<size).map { index in
					cycleType(index, of: size, declaring: [index.isMultiple(of: 2) ? "@Received let value: Other" : "@Instantiated let leaf: Leaf"])
				}).joined(separator: "\n")
			case .cycleWithShortcutsThatDeclaresEveryLabel, .cycleThatDeclaresEveryLabel:
				return (0..<size).map { index in
					let shortcut = self == .cycleWithShortcutsThatDeclaresEveryLabel && index + 2 < size ? ["@Instantiated let shortcut: Type\(index + 2)"] : []
					let label = "value\((index + 1) % size)"
					return """
					@Instantiable
					public final class Leaf\(index): Instantiable {
					    public init(\(label): Value\(index)) {}
					    @Instantiated let \(label): Value\(index)
					}
					""" + "\n" + cycleType(index, of: size, declaring: shortcut + ["@Received let value\(index): Other", "@Instantiated let leaf\(index): Leaf\(index)"])
				}.joined(separator: "\n")
			case .cycleThatLeavesTwoValues:
				let leaves = ["First", "Second"].map { name in
					"""
					@Instantiable
					public final class \(name)Leaf: Instantiable {
					    public init(\(name.lowercased())Value: \(name)Value) {}
					    @Instantiated let \(name.lowercased())Value: \(name)Value
					}
					"""
				}
				return (leaves + (0..<size).map { index in
					cycleType(index, of: size, declaring: ["@Instantiated let firstLeaf: FirstLeaf", "@Instantiated let secondLeaf: SecondLeaf"])
				}).joined(separator: "\n")
			case .cycleThatDeclaresOneLabelAtTwoTypes, .cycleThatDeclaresOneLabelAtTwoNeighbors:
				let leaf = plainType("Leaf", declaring: ["@Instantiated let value: Value"])
				let secondDeclarer = self == .cycleThatDeclaresOneLabelAtTwoNeighbors ? 1 : size / 2
				let types = (0..<size).map { index in
					cycleType(index, of: size, declaring: [index == 0 || index == secondDeclarer ? "@Received let value: Other" : "@Instantiated let leaf: Leaf"])
				}
				return ([leaf] + types).joined(separator: "\n")
			case .cycleThatDeclaresOneLabelAtEveryTypeButOne:
				let leaf = plainType("Leaf", declaring: ["@Instantiated let value: Value"])
				let types = (0..<size).map { index in
					cycleType(index, of: size, declaring: [index + 1 < size ? "@Received let value: Other" : "@Instantiated let leaf: Leaf"])
				}
				return ([leaf] + types).joined(separator: "\n")
			case .cycleThatLeavesManyValuesOfOneLabel:
				return (0..<size).map { index in
					let leaf = plainType("Leaf\(index)", declaring: ["@Instantiated let value: Value\(index)"])
					let declaration = index.isMultiple(of: 2) ? "@Received let value: Other" : "@Instantiated let leaf\(index): Leaf\(index)"
					return leaf + "\n" + cycleType(index, of: size, declaring: [declaration])
				}.joined(separator: "\n")
			case .chainThatLeavesAValuePerType:
				return (0..<size).map { index in
					let leaf = plainType("Leaf\(index)", declaring: ["@Instantiated let value\(index): Value\(index)"])
					let own = plainType("Own\(index)", declaring: [])
					var declarations = ["@Instantiated let leaf\(index): Leaf\(index)", "@Instantiated let own\(index): Own\(index)"]
					if index + 1 < size {
						declarations.insert("@Instantiated let child\(index): Type\(index + 1)", at: 0)
					}
					let attribute = index == 0 ? "@Instantiable(generateMock: true)" : "@Instantiable"
					return [leaf, own, plainType("Type\(index)", attribute: attribute, declaring: declarations)].joined(separator: "\n")
				}.joined(separator: "\n")
			case .mockThatPromotesManyTypes:
				let root = plainType("Root", attribute: "@Instantiable(generateMock: true)", declaring: (0..<size).map { "@Received let child\($0): Child\($0)" })
				let children = (0..<size).map { index in
					plainType("Child\(index)", declaring: [index.isMultiple(of: 2) ? "@Received let value: Second" : "@Received(onlyIfAvailable: true) let value: First?"])
				}
				return ([root] + children).joined(separator: "\n")
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
