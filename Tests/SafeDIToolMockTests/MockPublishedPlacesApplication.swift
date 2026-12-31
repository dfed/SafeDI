@testable import SafeDIToolTestSupport

/// Apps with a public mock (`generateMock: .public`) that publishes a place: a value its module can't build, which the
/// caller of `mock()` builds. The tests of `SafeDIToolPublicMockPublishedPlaceReleasedValueTests` compare what these mocks
/// build with published SafeDI 2.4.6.
extension MockLibraryTypesApplication {
	/// A place beneath a loop of thread-safe builders that the public mock's own type is part of.
	static let publishedPlaceInThreadSafeLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Flour: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Baker: Instantiable, Sendable {
			    public init(ovenBuilder: SendableInstantiator<Oven>, cartBuilder: SendableErasedInstantiator<(), Cart>, name: String = "baker") {
			        self.ovenBuilder = ovenBuilder
			        self.cartBuilder = cartBuilder
			        self.name = name
			    }
			    @Instantiated let ovenBuilder: SendableInstantiator<Oven>
			    @Instantiated(fulfilledByType: "Cart") let cartBuilder: SendableErasedInstantiator<(), Cart>
			    let name: String
			}

			@Instantiable
			public final class Oven: Instantiable, Sendable {
			    public init(flour: any Flour, heat: Int = 1) {
			        self.flour = flour
			        self.heat = heat
			    }
			    @Instantiated let flour: any Flour
			    let heat: Int
			}

			@Instantiable
			public final class Cart: Instantiable, Sendable {
			    public init(bakerBuilder: SendableInstantiator<Baker>, wheels: Int = 4) {
			        self.bakerBuilder = bakerBuilder
			        self.wheels = wheels
			    }
			    @Instantiated let bakerBuilder: SendableInstantiator<Baker>
			    let wheels: Int
			}
			"""#),
		],
		program: { order in #"""
		final class Rye: Flour { init(_ grade: Int) { self.grade = grade }; let grade: Int }
		describe("Baker.mock, flour 5", Baker.mock(flourSendableBuilder: { Rye(5) }))
		describe("Baker.mock, flour 6, oven 2, cart 3", Baker.mock(flourSendableBuilder: { Rye(6) }, safeDIOverrides: .init(\#(order.arranged(#"ovenBuilder: .init(heat: 2)"#, #"cartBuilder: .init(wheels: 3)"#)))))
		"""# },
	)

	/// Two types that build each other, one through a plain builder and one through a thread-safe one, each with a place.
	static let publishedPlacesInPlainAndThreadSafeLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Token: Sendable {}
			public protocol Stamp: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Depot: Instantiable {
			    public init(routerBuilder: Instantiator<Router>, nightRouterBuilder: SendableInstantiator<Router>) {
			        self.routerBuilder = routerBuilder
			        self.nightRouterBuilder = nightRouterBuilder
			    }
			    @Instantiated let routerBuilder: Instantiator<Router>
			    @Instantiated let nightRouterBuilder: SendableInstantiator<Router>
			}

			@Instantiable
			public final class Router: Instantiable {
			    public init(token: any Token, sorterBuilder: SendableInstantiator<Sorter>, name: String = "router") {
			        self.token = token
			        self.sorterBuilder = sorterBuilder
			        self.name = name
			    }
			    @Instantiated let token: any Token
			    @Instantiated let sorterBuilder: SendableInstantiator<Sorter>
			    let name: String
			}

			@Instantiable
			public final class Sorter: Instantiable {
			    public init(stamp: any Stamp, innerRouterBuilder: Instantiator<Router>, lanes: Int = 2) {
			        self.stamp = stamp
			        self.innerRouterBuilder = innerRouterBuilder
			        self.lanes = lanes
			    }
			    @Instantiated let stamp: any Stamp
			    @Instantiated let innerRouterBuilder: Instantiator<Router>
			    let lanes: Int
			}
			"""#),
		],
		program: { _ in #"""
		final class Coin: Token { init(_ worth: Int) { self.worth = worth }; let worth: Int }
		final class Seal: Stamp { init(_ ink: String) { self.ink = ink }; let ink: String }
		describe("Depot.mock, token 5, token 6 in a thread-safe builder, stamps blue", Depot.mock(stampSendableBuilder: { Seal("blue") }, tokenBuilder: { Coin(5) }, tokenSendableBuilder: { Coin(6) }))
		"""# },
	)

	/// A mock whose type builds itself again through a thread-safe builder and holds a value nothing provides, in a module with
	/// a public mock that publishes a place of that type.
	static let overrideOfUnprovidedValueBesidePublishedPlace = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Spelling: Sendable {}

			@Instantiable(generateMock: true)
			public final class Editor: Instantiable, Sendable {
			    public init(title: String, spelling: (any Spelling)?, editorBuilder: SendableInstantiator<Editor>) {
			        self.title = title
			        self.spelling = spelling
			        self.editorBuilder = editorBuilder
			    }
			    @Forwarded let title: String
			    @Instantiated(onlyIfAvailable: true) let spelling: (any Spelling)?
			    @Instantiated let editorBuilder: SendableInstantiator<Editor>
			}

			@Instantiable(generateMock: .public)
			public final class Desk: Instantiable, Sendable {
			    public init(editorBuilder: SendableInstantiator<Editor>, width: Int = 3) {
			        self.editorBuilder = editorBuilder
			        self.width = width
			    }
			    @Instantiated let editorBuilder: SendableInstantiator<Editor>
			    let width: Int
			}
			"""#),
		],
		program: { _ in #"""
		final class Dictionary: Spelling { init(_ words: Int) { self.words = words }; let words: Int }
		describe("Editor.mock", Editor.mock(title: "own"))
		describe("Editor.mock, spelling 5", Editor.mock(title: "own", safeDIOverrides: .init(spelling: Dictionary(5))))
		describe("Desk.mock", Desk.mock())
		describe("Desk.mock, spelling 6, width 9", Desk.mock(width: 9, spellingOptionalSendableBuilder: { Dictionary(6) }))
		"""# },
	)

	/// A public mock takes a value under the label of a place it publishes, and one type stands beside each.
	static let publishedPlaceBesideValueOfItsLabel = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Weather {}

			@Instantiable(generateMock: .public)
			public final class Tracker: Instantiable {
			    public init(stationBuilder: Instantiator<Station>, reader: Reader) {
			        self.stationBuilder = stationBuilder
			        self.reader = reader
			    }
			    @Instantiated let stationBuilder: Instantiator<Station>
			    @Instantiated let reader: Reader
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(weather: (any Weather)?, lines: Int = 1) {
			        self.weather = weather
			        self.lines = lines
			    }
			    @Received(onlyIfAvailable: true) let weather: (any Weather)?
			    let lines: Int
			}

			@Instantiable
			public final class Station: Instantiable {
			    public init(weather: (any Weather)?, stationReader: Reader) {
			        self.weather = weather
			        self.stationReader = stationReader
			    }
			    @Instantiated(onlyIfAvailable: true) let weather: (any Weather)?
			    @Instantiated let stationReader: Reader
			}
			"""#),
		],
		program: { order in #"""
		final class Rain: Weather { init(_ drops: Int) { self.drops = drops }; let drops: Int }
		describe("Tracker.mock", Tracker.mock())
		describe("Tracker.mock, weather 5 at the place", Tracker.mock(weatherOptionalBuilder: { Rain(5) }))
		describe("Tracker.mock, weather 6 passed", Tracker.mock(weather: Rain(6)))
		describe("Tracker.mock, 5 at the place, 6 passed, readers 7 and 8", Tracker.mock(weatherOptionalBuilder: { Rain(5) }, weather: Rain(6), safeDIOverrides: .init(\#(order.arranged(#"stationBuilder: .init(stationReader: .init(lines: 7))"#, #"reader: .init(lines: 8)"#)))))
		"""# },
	)

	/// A place in a type that a public mock builds twice, at a plain place and in a builder that forwards a value.
	static let publishedPlaceInTypeBuiltTwice = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Ink {}

			@Instantiable(generateMock: .public)
			public final class Press: Instantiable {
			    public init(cover: Page, sheetBuilder: Instantiator<Sheet>) {
			        self.cover = cover
			        self.sheetBuilder = sheetBuilder
			    }
			    @Instantiated let cover: Page
			    @Instantiated let sheetBuilder: Instantiator<Sheet>
			}

			@Instantiable
			public final class Sheet: Instantiable {
			    public init(number: String, front: Page, cover: Page) {
			        self.number = number
			        self.front = front
			        self.cover = cover
			    }
			    @Forwarded let number: String
			    @Instantiated let front: Page
			    @Received let cover: Page
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(ink: any Ink, margin: Int = 2) {
			        self.ink = ink
			        self.margin = margin
			    }
			    @Instantiated let ink: any Ink
			    let margin: Int
			}
			"""#),
		],
		program: { _ in #"""
		final class Dye: Ink { init(_ shade: Int) { self.shade = shade }; let shade: Int }
		var shade = 0
		describe("Press.mock, a new shade each time", Press.mock(inkBuilder: { shade += 1; return Dye(shade) }))
		describe("Press.mock, shade 9, cover 5, front 6", Press.mock(inkBuilder: { Dye(9) }, safeDIOverrides: .init(cover: .init(margin: 5), sheetBuilder: .init(front: .init(margin: 6)))))
		"""# },
	)

	/// A public mock above two loops. One loop holds a place in both of its types, and the other has two ways around it that
	/// meet in one type.
	static let publishedPlaceTwiceInLoopBesideLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Signaling: AnyObject {}

			@Instantiable
			public final class Memos: Instantiable {
			    public init(listBuilder: Instantiator<MemoList>) {
			        self.listBuilder = listBuilder
			    }

			    @Instantiated public let listBuilder: Instantiator<MemoList>
			}

			@Instantiable
			public final class MemoList: Instantiable {
			    public init(editorBuilder: Instantiator<MemoEditor>, detailBuilder: Instantiator<MemoDetail>) {
			        self.editorBuilder = editorBuilder
			        self.detailBuilder = detailBuilder
			    }

			    @Instantiated public let editorBuilder: Instantiator<MemoEditor>
			    @Instantiated public let detailBuilder: Instantiator<MemoDetail>
			}

			@Instantiable
			public final class MemoSummary: Instantiable {
			    public init(backBuilder: Instantiator<MemoList>) {
			        self.backBuilder = backBuilder
			    }

			    @Instantiated public let backBuilder: Instantiator<MemoList>
			}

			@Instantiable
			public final class MemoEditor: Instantiable {
			    public init(summaryBuilder: Instantiator<MemoSummary>) {
			        self.summaryBuilder = summaryBuilder
			    }

			    @Instantiated public let summaryBuilder: Instantiator<MemoSummary>
			}

			@Instantiable
			public final class MemoDetail: Instantiable {
			    public init(summaryBuilder: Instantiator<MemoSummary>) {
			        self.summaryBuilder = summaryBuilder
			    }

			    @Instantiated public let summaryBuilder: Instantiator<MemoSummary>
			}

			@Instantiable
			public final class Crew: Instantiable {
			    public init(listBuilder: Instantiator<SailorList>) {
			        self.listBuilder = listBuilder
			    }

			    @Instantiated public let listBuilder: Instantiator<SailorList>
			}

			@Instantiable
			public final class SailorList: Instantiable {
			    public init(signaling: any Signaling, sailorBuilder: Instantiator<Sailor>) {
			        self.signaling = signaling
			        self.sailorBuilder = sailorBuilder
			    }

			    @Instantiated public let signaling: any Signaling
			    @Instantiated public let sailorBuilder: Instantiator<Sailor>
			}

			@Instantiable
			public final class Sailor: Instantiable {
			    public init(id: String, signaling: any Signaling, backBuilder: Instantiator<SailorList>) {
			        self.id = id
			        self.signaling = signaling
			        self.backBuilder = backBuilder
			    }

			    @Forwarded public let id: String
			    @Instantiated public let signaling: any Signaling
			    @Instantiated public let backBuilder: Instantiator<SailorList>
			}

			@Instantiable(generateMock: .public)
			public final class Lobby: Instantiable {
			    public init(memosBuilder: Instantiator<Memos>, crewBuilder: Instantiator<Crew>) {
			        self.memosBuilder = memosBuilder
			        self.crewBuilder = crewBuilder
			    }

			    @Instantiated let memosBuilder: Instantiator<Memos>
			    @Instantiated let crewBuilder: Instantiator<Crew>
			}
			"""#),
		],
		program: { _ in #"""
		final class Flag: Signaling { init(_ height: Int) { self.height = height }; let height: Int }
		var height = 0
		describe("Lobby.mock, a new height each time", Lobby.mock(signalingBuilder: { height += 1; return Flag(height) }))
		let lobby = Lobby.mock(signalingBuilder: { height += 1; return Flag(height) })
		let list = lobby.crewBuilder.instantiate().listBuilder.instantiate()
		describe("the list a sailor of the list leads back to", list.sailorBuilder.instantiate("bow").backBuilder.instantiate())
		"""# },
	)

	/// The same types, with a builder per position handed to the mock, as a mock of another module does. Each position's
	/// builder counts the rounds of the loop above it, and the value it builds holds that count, so a round that takes the
	/// builder of an earlier one shows.
	static let publishedPlaceTwiceInLoopWithBuilderPerRound = Self(
		modules: publishedPlaceTwiceInLoopBesideLoop.modules,
		program: { order in #"""
		final class Flag: Signaling { init(_ height: Int) { self.height = height }; let height: Int }
		typealias Scope = Lobby.SafeDIMockScope_Signaling
		func sailor(_ round: Int) -> Scope.Sailor_Scope.__safeDI_Builder<any Signaling> {
		    .init(\#(order.arranged("signaling: { _ in Flag(100 + round) }", "backBuilder: { _ in list(round + 1) }")))
		}
		func list(_ round: Int) -> Scope.SailorList_Scope.__safeDI_Builder<any Signaling> {
		    .init(\#(order.arranged("signaling: { _ in Flag(round) }", "sailorBuilder: { _ in sailor(round) }")))
		}
		let first = Lobby.__safeDI_mock(signalingBuilder: .init(crewBuilder: { _ in .init(listBuilder: { _ in list(1) }) })).crewBuilder.instantiate().listBuilder.instantiate()
		let third = first.sailorBuilder.instantiate("bow").backBuilder.instantiate().sailorBuilder.instantiate("bow").backBuilder.instantiate()
		describe("the list of the first round", first)
		describe("the list of the third round", third)
		"""# },
	)

	/// A library type's place whose other builder leads back to the public mock's own type, called by another module whose
	/// value at the place receives that builder. `otherMock` names a second public mock of the module that builds the library
	/// type.
	static func publishedPlaceBesideLoopClosingBuilder(otherMock: String) -> Self {
		Self(
			modules: [
				Module(name: "Core", dependencies: [], types: #"""
				public protocol Lamp {}
				public protocol Vending {}

				@Instantiable(generateDependencyTree: true)
				public final class Writer: Instantiable {
				    public init(lampBuilder: ErasedInstantiator<(), any Lamp>, vendingBuilder: ErasedInstantiator<(), any Vending>, name: String = "writer") {
				        self.lampBuilder = lampBuilder
				        self.vendingBuilder = vendingBuilder
				        self.name = name
				    }
				    @Instantiated(fulfilledByType: "Lantern") let lampBuilder: ErasedInstantiator<(), any Lamp>
				    @Instantiated(fulfilledByType: "Badge") let vendingBuilder: ErasedInstantiator<(), any Vending>
				    let name: String
				}
				"""#),
				Module(name: "Feature", dependencies: ["Core"], types: #"""
				import Core

				@Instantiable(generateMock: .public)
				public final class Badge: Vending, Instantiable {
				    public init(innerWriterBuilder: Instantiator<Writer>, number: Int = 1) {
				        self.innerWriterBuilder = innerWriterBuilder
				        self.number = number
				    }
				    @Instantiated let innerWriterBuilder: Instantiator<Writer>
				    let number: Int
				}

				@Instantiable(generateMock: .public)
				public final class \#(otherMock): Instantiable {
				    public init(outerWriterBuilder: Instantiator<Writer>) {
				        self.outerWriterBuilder = outerWriterBuilder
				    }
				    @Instantiated let outerWriterBuilder: Instantiator<Writer>
				}
				"""#),
				Module(name: "App", dependencies: ["Core", "Feature"], types: #"""
				import Core
				import Feature

				@Instantiable(generateMock: true)
				public final class Office: Instantiable {
				    public init(badge: Badge) {
				        self.badge = badge
				    }
				    @Instantiated let badge: Badge
				}

				@Instantiable
				public final class Lantern: Lamp, Instantiable {
				    public init(vendingBuilder: ErasedInstantiator<(), any Vending>, watts: Int = 40) {
				        self.vendingBuilder = vendingBuilder
				        self.watts = watts
				    }
				    @Received let vendingBuilder: ErasedInstantiator<(), any Vending>
				    let watts: Int
				}
				"""#),
			],
			program: { _ in #"""
			describe("Office.mock", Office.mock())
			"""# },
		)
	}

	/// A loop of a plain value and a plain builder holds a place. The mocked type holds a type of the loop, and beside it a
	/// thread-safe builder of the other type.
	static let publishedPlaceInPlainLoopBesideThreadSafeBuilder = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Badge: Sendable {
			    public init(name: String) { self.name = name }
			    public let name: String
			}

			@Instantiable(generateMock: .public)
			public final class Studio: Instantiable {
			    public init(previewBuilder: SendableInstantiator<Page>, loader: Loader) {
			        self.previewBuilder = previewBuilder
			        self.loader = loader
			    }
			    @Instantiated public let previewBuilder: SendableInstantiator<Page>
			    @Instantiated public let loader: Loader
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(loader: Loader) { self.loader = loader }
			    @Instantiated public let loader: Loader
			}

			@Instantiable
			public final class Loader: Instantiable {
			    public init(nextBuilder: Instantiator<Page>, badge: Badge?) {
			        self.nextBuilder = nextBuilder
			        self.badge = badge
			    }
			    @Instantiated public let nextBuilder: Instantiator<Page>
			    @Instantiated(onlyIfAvailable: true) public let badge: Badge?
			}
			"""#),
		],
		program: { _ in #"""
		func names(_ loader: Loader) -> String {
		    var names = [String]()
		    var loader = loader
		    for _ in 0..<4 {
		        names.append(loader.badge?.name ?? "nil")
		        loader = loader.nextBuilder.instantiate().loader
		    }
		    return names.joined(separator: " ")
		}
		func show(_ title: String, _ studio: Studio) {
		    print("\(title), loader:", names(studio.loader))
		    print("\(title), preview:", names(studio.previewBuilder.instantiate().loader))
		}
		show("plain", Studio.mock(badgeOptionalBuilder: { Badge(name: "plain") }))
		show("thread-safe", Studio.mock(badgeOptionalSendableBuilder: { Badge(name: "thread-safe") }))
		show("both", Studio.mock(badgeOptionalBuilder: { Badge(name: "plain") }, badgeOptionalSendableBuilder: { Badge(name: "thread-safe") }))
		"""# },
	)

	/// As `publishedPlaceInPlainLoopBesideThreadSafeBuilder`, with one value that the mocked type instantiates and hands down
	/// the loop, and one that it receives.
	static let publishedPlaceInPlainLoopBesideThreadSafeBuilderAndValues = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Badge: Sendable {
			    public init(name: String) { self.name = name }
			    public let name: String
			}

			@Instantiable
			public final class Title: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable
			public final class Theme: Instantiable, Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Studio: Instantiable {
			    public init(previewBuilder: SendableInstantiator<Page>, loader: Loader, title: Title, theme: Theme) {
			        self.previewBuilder = previewBuilder
			        self.loader = loader
			        self.title = title
			        self.theme = theme
			    }
			    @Instantiated public let previewBuilder: SendableInstantiator<Page>
			    @Instantiated public let loader: Loader
			    @Instantiated public let title: Title
			    @Received public let theme: Theme
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(loader: Loader, title: Title) {
			        self.loader = loader
			        self.title = title
			    }
			    @Instantiated public let loader: Loader
			    @Received public let title: Title
			}

			@Instantiable
			public final class Loader: Instantiable {
			    public init(nextBuilder: Instantiator<Page>, badge: Badge?, title: Title) {
			        self.nextBuilder = nextBuilder
			        self.badge = badge
			        self.title = title
			    }
			    @Instantiated public let nextBuilder: Instantiator<Page>
			    @Instantiated(onlyIfAvailable: true) public let badge: Badge?
			    @Received public let title: Title
			}
			"""#),
		],
		program: { _ in #"""
		func names(_ loader: Loader) -> String {
		    var names = [String]()
		    var loader = loader
		    for _ in 0..<4 {
		        names.append(loader.badge?.name ?? "nil")
		        loader = loader.nextBuilder.instantiate().loader
		    }
		    return names.joined(separator: " ")
		}
		func show(_ title: String, _ studio: Studio) {
		    print("\(title), loader:", names(studio.loader))
		    print("\(title), preview:", names(studio.previewBuilder.instantiate().loader))
		}
		show("plain", Studio.mock(badgeOptionalBuilder: { Badge(name: "plain") }))
		show("thread-safe", Studio.mock(badgeOptionalSendableBuilder: { Badge(name: "thread-safe") }))
		show("both", Studio.mock(badgeOptionalBuilder: { Badge(name: "plain") }, badgeOptionalSendableBuilder: { Badge(name: "thread-safe") }))
		"""# },
	)

	/// A loop of a thread-safe builder and a plain one holds a place, and the mocked type enters it by a value and by a plain
	/// builder that only the loop’s thread-safe functions build beneath.
	static let publishedPlaceInLoopClosedByThreadSafeBuilder = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Badge: Sendable {
			    public init(name: String) { self.name = name }
			    public let name: String
			}

			@Instantiable(generateMock: .public)
			public final class Studio: Instantiable {
			    public init(cover: Page, loaderBuilder: Instantiator<Loader>) {
			        self.cover = cover
			        self.loaderBuilder = loaderBuilder
			    }
			    @Instantiated public let cover: Page
			    @Instantiated public let loaderBuilder: Instantiator<Loader>
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(loadedBuilder: SendableInstantiator<Loader>, badge: Badge) {
			        self.loadedBuilder = loadedBuilder
			        self.badge = badge
			    }
			    @Instantiated public let loadedBuilder: SendableInstantiator<Loader>
			    @Instantiated public let badge: Badge
			}

			@Instantiable
			public final class Loader: Instantiable {
			    public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
			    @Instantiated public let pageBuilder: Instantiator<Page>
			}
			"""#),
		],
		program: { _ in #"""
		func names(_ page: Page) -> String {
		    var names = [String]()
		    var page = page
		    for _ in 0..<4 {
		        names.append(page.badge.name)
		        page = page.loadedBuilder.instantiate().pageBuilder.instantiate()
		    }
		    return names.joined(separator: " ")
		}
		let studio = Studio.mock(badgeBuilder: { Badge(name: "plain") }, badgeSendableBuilder: { Badge(name: "thread-safe") })
		print("cover:", names(studio.cover))
		print("loader:", names(studio.loaderBuilder.instantiate().pageBuilder.instantiate()))
		"""# },
	)

	/// A type holds a place and leads back to itself by a plain builder and by a thread-safe one. The mocked type builds it
	/// lazily, outside the loop.
	static let publishedPlaceInLoopWithPlainAndThreadSafeWay = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Badge: Sendable {
			    public init(name: String) { self.name = name }
			    public let name: String
			}

			@Instantiable(generateMock: .public)
			public final class Studio: Instantiable {
			    public init(previewBuilder: Instantiator<Page>, archive: LazilyInstantiated<Loader>) {
			        self.previewBuilder = previewBuilder
			        self.archive = archive
			    }
			    @Instantiated public let previewBuilder: Instantiator<Page>
			    @Instantiated public let archive: LazilyInstantiated<Loader>
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(loader: Loader) { self.loader = loader }
			    @Instantiated public let loader: Loader
			}

			@Instantiable
			public final class Loader: Instantiable {
			    public init(nextBuilder: Instantiator<Page>, badge: Badge, pageBuilder: SendableInstantiator<Page>) {
			        self.nextBuilder = nextBuilder
			        self.badge = badge
			        self.pageBuilder = pageBuilder
			    }
			    @Instantiated public let nextBuilder: Instantiator<Page>
			    @Instantiated public let badge: Badge
			    @Instantiated public let pageBuilder: SendableInstantiator<Page>
			}
			"""#),
		],
		program: { _ in #"""
		func names(_ loader: Loader) -> String {
		    var names = [String]()
		    var loader = loader
		    for _ in 0..<4 {
		        names.append(loader.badge.name)
		        loader = loader.nextBuilder.instantiate().loader
		    }
		    return names.joined(separator: " ")
		}
		let studio = Studio.mock(badgeBuilder: { Badge(name: "plain") }, badgeSendableBuilder: { Badge(name: "thread-safe") })
		print("archive:", names(studio.archive.instance))
		print("preview:", names(studio.previewBuilder.instantiate().loader))
		"""# },
	)

	/// Booths open one another through a lazy desk and its lazy drawer, and the mocked type opens the loop at a booth and at a
	/// desk. The program hands over levels that each tell the round they stand in.
	static let publishedPlaceInLoopOfBoothsEnteredAtTwoTypes = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Badge: Sendable {
			    public init(place: String) { self.place = place }
			    public let place: String
			}

			@Instantiable
			public final class Booth: Instantiable, @unchecked Sendable {
			    public init(badge: Badge, desk: SendableLazilyInstantiated<Desk>) {
			        self.badge = badge
			        self.desk = desk
			    }
			    @Instantiated public let badge: Badge
			    @Instantiated public let desk: SendableLazilyInstantiated<Desk>
			}

			@Instantiable
			public final class Desk: Instantiable, @unchecked Sendable {
			    public init(drawer: SendableLazilyInstantiated<Drawer>) {
			        self.drawer = drawer
			    }
			    @Instantiated public let drawer: SendableLazilyInstantiated<Drawer>
			}

			@Instantiable
			public final class Drawer: Instantiable, @unchecked Sendable {
			    public init(boothBuilder: Instantiator<Booth>) {
			        self.boothBuilder = boothBuilder
			    }
			    @Instantiated public let boothBuilder: Instantiator<Booth>
			}

			@Instantiable(generateMock: .public)
			public final class Fair: Instantiable, @unchecked Sendable {
			    public init(boothBuilder: Instantiator<Booth>, deskBuilder: Instantiator<Desk>) {
			        self.boothBuilder = boothBuilder
			        self.deskBuilder = deskBuilder
			    }
			    @Instantiated public let boothBuilder: Instantiator<Booth>
			    @Instantiated public let deskBuilder: Instantiator<Desk>
			}
			"""#),
		],
		program: { order in #"""
		typealias Plain = Fair.SafeDIMockScope_Badge
		typealias Safe = Fair.SafeDISendableMockScope_Badge
		@Sendable func plainBooth(_ round: Int) -> Plain.Booth_Scope.__safeDI_Builder<Badge> { .init(badge: { _ in Badge(place: "round \(round)") }) }
		@Sendable func plainDesk(_ round: Int) -> Plain.Desk_Scope.__safeDI_Builder<Badge> { .init(drawer: { _ in plainDrawer(round) }) }
		@Sendable func plainDrawer(_ round: Int) -> Plain.Drawer_Scope.__safeDI_Builder<Badge> { .init(boothBuilder: { _ in plainBooth(round + 1) }) }
		@Sendable func safeBooth(_ round: Int) -> Safe.Booth_Scope.__safeDI_Builder<Badge> { .init(desk: { _ in plainDesk(round) }, desk_Sendable: { _ in safeDesk(round) }) }
		@Sendable func safeDesk(_ round: Int) -> Safe.Desk_Scope.__safeDI_Builder<Badge> { .init(drawer: { _ in plainDrawer(round) }, drawer_Sendable: { _ in safeDrawer(round) }) }
		@Sendable func safeDrawer(_ round: Int) -> Safe.Drawer_Scope.__safeDI_Builder<Badge> { .init(boothBuilder_Sendable: { _ in safeBooth(round + 1) }) }
		let fair = Fair.__safeDI_mock(badgeSendableBuilder: .init(\#(order.arranged("boothBuilder: { _ in plainBooth(1) }, boothBuilder_Sendable: { _ in safeBooth(1) }", "deskBuilder_Sendable: { _ in safeDesk(0) }"))))
		func rounds(from first: Booth) -> String {
		    var booth = first
		    return (1 ... 4).map { _ in
		        defer { booth = booth.desk.instance.drawer.instance.boothBuilder.instantiate() }
		        return booth.badge.place
		    }.joined(separator: ", ")
		}
		print("booths:", rounds(from: fair.boothBuilder.instantiate()))
		print("desks:", rounds(from: fair.deskBuilder.instantiate().drawer.instance.boothBuilder.instantiate()))
		"""# },
	)

	/// A type builds a value again for itself, only if available, inside a loop beneath a mocked type that receives it, and a
	/// place beneath both is told that value.
	static let publishedPlaceBeneathValueBuiltAgainOnlyIfAvailable = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Bulb: Sendable {
			    public init(_ watts: Int) { self.watts = watts }
			    let watts: Int
			}

			@Instantiable(generateMock: .public)
			public final class Stage: Instantiable, @unchecked Sendable {
			    public init(crew: Crew?, crewBuilder: SendableInstantiator<Crew>, spotlight: Spotlight) {
			        self.crew = crew
			        self.crewBuilder = crewBuilder
			        self.spotlight = spotlight
			    }
			    @Received(fulfilledByDependencyNamed: "hands", ofType: Crew?.self) let crew: Crew?
			    @Instantiated let crewBuilder: SendableInstantiator<Crew>
			    @Instantiated let spotlight: Spotlight
			}

			@Instantiable
			public final class Crew: Instantiable, @unchecked Sendable {
			    public init(tourBuilder: SendableInstantiator<Tour>) {
			        self.tourBuilder = tourBuilder
			    }
			    @Instantiated let tourBuilder: SendableInstantiator<Tour>
			}

			@Instantiable
			public final class Tour: Instantiable, @unchecked Sendable {
			    public init(hands: Crew?, stage: Stage) {
			        self.hands = hands
			        self.stage = stage
			    }
			    @Instantiated(onlyIfAvailable: true) let hands: Crew?
			    @Instantiated let stage: Stage
			}

			@Instantiable
			public final class Spotlight: Instantiable, @unchecked Sendable {
			    public init(bulb: Bulb) {
			        self.bulb = bulb
			    }
			    @Instantiated let bulb: Bulb
			}
			"""#),
		],
		program: { _ in #"""
		describe("Stage.mock, bulbs 5 and 6", Stage.mock(bulbBuilder: { Bulb(5) }, bulbSendableBuilder: { Bulb(6) }))
		"""# },
	)

	/// A mocked type builds itself again by a thread-safe builder, and through a child by plain ones. It and the child hold a
	/// place each.
	static let publishedPlaceInPlainAndThreadSafeWayAroundMockedType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Badge: Sendable {
			    public init(name: String) { self.name = name }
			    public let name: String
			}

			@Instantiable(generateMock: .public)
			public final class Booth: Instantiable {
			    public init(badge: Badge, deskBuilder: Instantiator<Desk>, twinBuilder: SendableInstantiator<Booth>) {
			        self.badge = badge
			        self.deskBuilder = deskBuilder
			        self.twinBuilder = twinBuilder
			    }
			    @Instantiated public let badge: Badge
			    @Instantiated public let deskBuilder: Instantiator<Desk>
			    @Instantiated public let twinBuilder: SendableInstantiator<Booth>
			}

			@Instantiable
			public final class Desk: Instantiable {
			    public init(badge: Badge, boothBuilder: Instantiator<Booth>) {
			        self.badge = badge
			        self.boothBuilder = boothBuilder
			    }
			    @Instantiated public let badge: Badge
			    @Instantiated public let boothBuilder: Instantiator<Booth>
			}
			"""#),
		],
		program: { _ in #"""
		let mock = Booth.mock(badgeBuilder: { Badge(name: "plain") }, badgeSendableBuilder: { Badge(name: "thread-safe") })
		var names = [String]()
		var booth = mock
		for _ in 0..<3 {
		    let desk = booth.deskBuilder.instantiate()
		    names += [booth.badge.name, desk.badge.name]
		    booth = desk.boothBuilder.instantiate()
		}
		print("desks:", names.joined(separator: " "))
		names = []
		booth = mock
		for _ in 0..<4 {
		    names.append(booth.badge.name)
		    booth = booth.twinBuilder.instantiate()
		}
		print("twins:", names.joined(separator: " "))
		"""# },
	)

	/// Two types of a thread-safe loop each hold the mocked type, which holds the place. The mock is handed a builder per
	/// position, as a mock of another module does, and what each builds is named after its position. `builder` opens the loop.
	static func publishedPlaceOfMockedTypeHeldByTwoTypesOfItsLoop(builder: String) -> Self {
		Self(
			modules: [
				Module(name: "Feature", dependencies: [], types: #"""
				public final class Badge: Sendable {
				    public init(name: String) { self.name = name }
				    public let name: String
				}

				@Instantiable(generateMock: .public)
				public final class Hall: Instantiable {
				    public init(badge: Badge, roomBuilder: \#(builder)<Room>) {
				        self.badge = badge
				        self.roomBuilder = roomBuilder
				    }
				    @Instantiated public let badge: Badge
				    @Instantiated public let roomBuilder: \#(builder)<Room>
				}

				@Instantiable
				public final class Room: Instantiable {
				    public init(nookBuilder: SendableInstantiator<Nook>, hall: Hall) {
				        self.nookBuilder = nookBuilder
				        self.hall = hall
				    }
				    @Instantiated public let nookBuilder: SendableInstantiator<Nook>
				    @Instantiated public let hall: Hall
				}

				@Instantiable
				public final class Nook: Instantiable {
				    public init(hall: Hall) {
				        self.hall = hall
				    }
				    @Instantiated public let hall: Hall
				}
				"""#),
			],
			program: { _ in #"""
			let mock = Hall.__safeDI_mock(
			    badgeBuilder: .init(badge: { _ in Badge(name: "the mock’s") }),
			    badgeSendableBuilder: .init(
			        roomBuilder: { _ in .init(hall: { _ in .init(badge: { _ in Badge(name: "a room’s hall’s") }) }) },
			        roomBuilder_Sendable: { _ in .init(nookBuilder: { _ in .init(hall: { _ in .init(badge: { _ in Badge(name: "a nook’s hall’s") }) }) }) },
			    ),
			)
			print("mock:", mock.badge.name)
			var hall = mock
			for round in 1...3 {
			    let room = hall.roomBuilder.instantiate()
			    let nook = room.nookBuilder.instantiate()
			    print("round \(round):", room.hall.badge.name, "and", nook.hall.badge.name)
			    hall = round.isMultiple(of: 2) ? room.hall : nook.hall
			}
			"""# },
		)
	}

	/// A mocked type is in thread-safe loops with a type it builds by value, with that type’s child, which holds a place, and with
	/// another type beside them.
	static let publishedPlaceTwoTypesBeneathMockedTypeInThreadSafeLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Badge: Sendable {
			    public init(name: String) { self.name = name }
			    public let name: String
			}

			@Instantiable(generateMock: .public)
			public final class House: Instantiable {
			    public init(hall: Hall, wing: Wing) {
			        self.hall = hall
			        self.wing = wing
			    }
			    @Instantiated public let hall: Hall
			    @Instantiated public let wing: Wing
			}

			@Instantiable
			public final class Hall: Instantiable {
			    public init(room: Room, tourBuilder: SendableInstantiator<Tour>) {
			        self.room = room
			        self.tourBuilder = tourBuilder
			    }
			    @Instantiated public let room: Room
			    @Instantiated public let tourBuilder: SendableInstantiator<Tour>
			}

			@Instantiable
			public final class Room: Instantiable {
			    public init(badge: Badge?, tourBuilder: SendableInstantiator<Tour>) {
			        self.badge = badge
			        self.tourBuilder = tourBuilder
			    }
			    @Instantiated(onlyIfAvailable: true) public let badge: Badge?
			    @Instantiated public let tourBuilder: SendableInstantiator<Tour>
			}

			@Instantiable
			public final class Wing: Instantiable {
			    public init(tourBuilder: SendableInstantiator<Tour>) { self.tourBuilder = tourBuilder }
			    @Instantiated public let tourBuilder: SendableInstantiator<Tour>
			}

			@Instantiable
			public final class Tour: Instantiable {
			    public init(house: House) { self.house = house }
			    @Instantiated public let house: House
			}
			"""#),
		],
		program: { _ in #"""
		func rounds(_ house: House) -> String {
		    var names = [String]()
		    var round = house
		    for _ in 0..<3 {
		        names.append(round.hall.room.badge?.name ?? "nil")
		        round = round.hall.tourBuilder.instantiate().house
		    }
		    return names.joined(separator: " ")
		}
		let plain = { Badge(name: "plain") }
		let threadSafe: @Sendable () -> Badge? = { Badge(name: "thread-safe") }
		print("neither:", rounds(.mock()))
		print("plain alone:", rounds(.mock(badgeOptionalBuilder: plain)))
		print("thread-safe alone:", rounds(.mock(badgeOptionalSendableBuilder: threadSafe)))
		print("both:", rounds(.mock(badgeOptionalBuilder: plain, badgeOptionalSendableBuilder: threadSafe)))
		"""# },
	)

	/// A mocked type opens the type whose child holds a place by a thread-safe builder alone. The loop leads back to the mocked
	/// type by value, by a plain builder and, beside them, by a thread-safe one.
	static let publishedPlaceInTypeReachedByThreadSafeBuilderAlone = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Badge: Sendable {
			    public init(name: String) { self.name = name }
			    public let name: String
			}

			@Instantiable(generateMock: .public)
			public final class House: Instantiable {
			    public init(hallBuilder: SendableInstantiator<Hall>, wing: Wing) {
			        self.hallBuilder = hallBuilder
			        self.wing = wing
			    }
			    @Instantiated public let hallBuilder: SendableInstantiator<Hall>
			    @Instantiated public let wing: Wing
			}

			@Instantiable
			public final class Hall: Instantiable {
			    public init(room: Room, porch: Porch) {
			        self.room = room
			        self.porch = porch
			    }
			    @Instantiated public let room: Room
			    @Instantiated public let porch: Porch
			}

			@Instantiable
			public final class Room: Instantiable {
			    public init(badge: Badge?, tour: Tour) {
			        self.badge = badge
			        self.tour = tour
			    }
			    @Instantiated(onlyIfAvailable: true) public let badge: Badge?
			    @Instantiated public let tour: Tour
			}

			@Instantiable
			public final class Porch: Instantiable {
			    public init(tourBuilder: Instantiator<Tour>) { self.tourBuilder = tourBuilder }
			    @Instantiated public let tourBuilder: Instantiator<Tour>
			}

			@Instantiable
			public final class Wing: Instantiable {
			    public init(tourBuilder: SendableInstantiator<Tour>) { self.tourBuilder = tourBuilder }
			    @Instantiated public let tourBuilder: SendableInstantiator<Tour>
			}

			@Instantiable
			public final class Tour: Instantiable {
			    public init(house: House) { self.house = house }
			    @Instantiated public let house: House
			}
			"""#),
		],
		program: { _ in #"""
		func rounds(_ house: House) -> String {
		    var names = [String]()
		    var round = house
		    for _ in 0..<3 {
		        names.append(round.hallBuilder.instantiate().room.badge?.name ?? "nil")
		        round = round.wing.tourBuilder.instantiate().house
		    }
		    return names.joined(separator: " ")
		}
		let plain = { Badge(name: "plain") }
		let threadSafe: @Sendable () -> Badge? = { Badge(name: "thread-safe") }
		print("neither:", rounds(.mock()))
		print("plain alone:", rounds(.mock(badgeOptionalBuilder: plain)))
		print("thread-safe alone:", rounds(.mock(badgeOptionalSendableBuilder: threadSafe)))
		print("both:", rounds(.mock(badgeOptionalBuilder: plain, badgeOptionalSendableBuilder: threadSafe)))
		"""# },
	)

	/// As `publishedPlaceInPlainLoopBeneathTypeBesideThreadSafeBuilder`, with the loop entered at its other type too: that
	/// entry’s own member already leads to the level that the loop closes on, with no value handed in.
	static let publishedPlaceInPlainLoopEnteredAtBothTypesBeneathMockedType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Badge: Sendable {
			    public init(name: String) { self.name = name }
			    public let name: String
			}

			@Instantiable(generateMock: .public)
			public final class Studio: Instantiable {
			    public init(desk: Desk) { self.desk = desk }
			    @Instantiated public let desk: Desk
			}

			@Instantiable
			public final class Desk: Instantiable {
			    public init(page: Page, previewBuilder: SendableInstantiator<Page>, loader: Loader) {
			        self.page = page
			        self.previewBuilder = previewBuilder
			        self.loader = loader
			    }
			    @Instantiated public let page: Page
			    @Instantiated public let previewBuilder: SendableInstantiator<Page>
			    @Instantiated public let loader: Loader
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(loader: Loader) { self.loader = loader }
			    @Instantiated public let loader: Loader
			}

			@Instantiable
			public final class Loader: Instantiable {
			    public init(nextBuilder: Instantiator<Page>, badge: Badge?) {
			        self.nextBuilder = nextBuilder
			        self.badge = badge
			    }
			    @Instantiated public let nextBuilder: Instantiator<Page>
			    @Instantiated(onlyIfAvailable: true) public let badge: Badge?
			}
			"""#),
		],
		program: { _ in #"""
		func names(_ loader: Loader) -> String {
		    var names = [String]()
		    var loader = loader
		    for _ in 0..<4 {
		        names.append(loader.badge?.name ?? "nil")
		        loader = loader.nextBuilder.instantiate().loader
		    }
		    return names.joined(separator: " ")
		}
		func show(_ title: String, _ studio: Studio) {
		    print("\(title), page:", names(studio.desk.page.loader))
		    print("\(title), loader:", names(studio.desk.loader))
		    print("\(title), preview:", names(studio.desk.previewBuilder.instantiate().loader))
		}
		show("plain", Studio.mock(badgeOptionalBuilder: { Badge(name: "plain") }))
		show("thread-safe", Studio.mock(badgeOptionalSendableBuilder: { Badge(name: "thread-safe") }))
		show("both", Studio.mock(badgeOptionalBuilder: { Badge(name: "plain") }, badgeOptionalSendableBuilder: { Badge(name: "thread-safe") }))
		"""# },
	)

	/// As `publishedPlaceInPlainLoopBesideThreadSafeBuilder`, with a type between the mocked type and the loop, so that what
	/// the place of the loop's type is handed beneath that type is a value of the type's own.
	static let publishedPlaceInPlainLoopBeneathTypeBesideThreadSafeBuilder = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Badge: Sendable {
			    public init(name: String) { self.name = name }
			    public let name: String
			}

			@Instantiable(generateMock: .public)
			public final class Studio: Instantiable {
			    public init(desk: Desk) { self.desk = desk }
			    @Instantiated public let desk: Desk
			}

			@Instantiable
			public final class Desk: Instantiable {
			    public init(previewBuilder: SendableInstantiator<Page>, loader: Loader) {
			        self.previewBuilder = previewBuilder
			        self.loader = loader
			    }
			    @Instantiated public let previewBuilder: SendableInstantiator<Page>
			    @Instantiated public let loader: Loader
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(loader: Loader) { self.loader = loader }
			    @Instantiated public let loader: Loader
			}

			@Instantiable
			public final class Loader: Instantiable {
			    public init(nextBuilder: Instantiator<Page>, badge: Badge?) {
			        self.nextBuilder = nextBuilder
			        self.badge = badge
			    }
			    @Instantiated public let nextBuilder: Instantiator<Page>
			    @Instantiated(onlyIfAvailable: true) public let badge: Badge?
			}
			"""#),
		],
		program: { _ in #"""
		func names(_ loader: Loader) -> String {
		    var names = [String]()
		    var loader = loader
		    for _ in 0..<4 {
		        names.append(loader.badge?.name ?? "nil")
		        loader = loader.nextBuilder.instantiate().loader
		    }
		    return names.joined(separator: " ")
		}
		func show(_ title: String, _ studio: Studio) {
		    print("\(title), loader:", names(studio.desk.loader))
		    print("\(title), preview:", names(studio.desk.previewBuilder.instantiate().loader))
		}
		show("plain", Studio.mock(badgeOptionalBuilder: { Badge(name: "plain") }))
		show("thread-safe", Studio.mock(badgeOptionalSendableBuilder: { Badge(name: "thread-safe") }))
		show("both", Studio.mock(badgeOptionalBuilder: { Badge(name: "plain") }, badgeOptionalSendableBuilder: { Badge(name: "thread-safe") }))
		"""# },
	)

	/// Two public mocks of another module fill each other's places in a loop, and one of the fills reads a value only if
	/// available. The mocked type holds a type that calls one of them beside a value of its own, and calls the other itself.
	/// - Parameter mockedTypeBuildsValue: Whether the mocked type builds the value the fill reads.
	static func publicMocksFillingEachOtherAroundRead(mockedTypeBuildsValue: Bool) -> Self {
		Self(
			modules: [
				Module(name: "Kit", dependencies: [], types: #"""
				public protocol Glass {}
				public protocol Handle {}

				@Instantiable(generateMock: .public)
				public final class Window: Instantiable {
				    init(glass: any Glass) { self.glass = glass }
				    @Instantiated public let glass: any Glass
				}

				@Instantiable(generateMock: .public)
				public final class Door: Instantiable {
				    init(handle: any Handle) { self.handle = handle }
				    @Instantiated public let handle: any Handle
				}
				"""#),
				Module(name: "Feature", dependencies: ["Kit"], types: """
				import Kit

				@Instantiable
				public final class Key: Instantiable {
				    public init(teeth: Int = 1) { self.teeth = teeth }
				    public let teeth: Int
				}

				@Instantiable(generateMock: .public)
				public final class House: Instantiable {
				    public init(room: Room, window: Window\(mockedTypeBuildsValue ? ", key: Key" : "")) {
				        self.room = room
				        self.window = window
				        \(mockedTypeBuildsValue ? "self.key = key" : "")
				    }
				    @Instantiated public let room: Room
				    @Instantiated public let window: Window
				    \(mockedTypeBuildsValue ? "@Instantiated public let key: Key" : "")
				}

				@Instantiable
				public final class Room: Instantiable {
				    public init(key: Key, door: Door) {
				        self.key = key
				        self.door = door
				    }
				    @Instantiated public let key: Key
				    @Instantiated public let door: Door
				}

				@Instantiable(fulfillingAdditionalTypes: [Glass.self])
				public final class Pane: Instantiable, Glass {
				    public init(sideDoor: Door) { self.sideDoor = sideDoor }
				    @Instantiated public let sideDoor: Door
				}

				@Instantiable(fulfillingAdditionalTypes: [Handle.self])
				public final class Lock: Instantiable, Handle {
				    public init(key: Key?, peepholeBuilder: Instantiator<Window>) {
				        self.key = key
				        self.peepholeBuilder = peepholeBuilder
				    }
				    @Received(onlyIfAvailable: true) public let key: Key?
				    @Instantiated public let peepholeBuilder: Instantiator<Window>
				}
				"""),
			],
			program: { _ in #"""
			func teeth(_ door: Door) -> String {
			    var teeth = [String]()
			    var door = door
			    for _ in 0..<3 {
			        guard let lock = door.handle as? Lock else { break }
			        teeth.append(lock.key.map { "\($0.teeth)" } ?? "nil")
			        guard let pane = lock.peepholeBuilder.instantiate().glass as? Pane else { break }
			        door = pane.sideDoor
			    }
			    return teeth.joined(separator: " ")
			}
			func show(_ title: String, _ house: House) {
			    print("\(title), room:", teeth(house.room.door))
			    print("\(title), window:", (house.window.glass as? Pane).map { teeth($0.sideDoor) } ?? "none")
			}
			show("nothing set", House.mock())
			show("set", \#(mockedTypeBuildsValue ? "House.mock(safeDIOverrides: .init(key: .init(teeth: 5)))" : "House.mock(key: Key(teeth: 5))"))
			"""# },
		)
	}

	/// Two public mocks of another module build a type with two places. The mocked type fills one place with a type that calls
	/// the second mock again, and publishes the other place.
	/// - Parameter hasTwoPlacesPerCall: Whether each call has the filled place twice, in a loop of the type that holds it, and
	///   the mocked type calls both mocks itself.
	static func publishedPlaceBesideFillCallingAnotherPublicMock(hasTwoPlacesPerCall: Bool) -> Self {
		Self(
			modules: [
				Module(name: "Kit", dependencies: [], types: """
				public protocol Shade { var name: String { get } }
				public protocol Cover {}

				@Instantiable
				public final class Socket: Instantiable {
				    init(shade: any Shade, cover: any Cover\(hasTwoPlacesPerCall ? ", spareBuilder: Instantiator<Socket>" : "")) {
				        self.shade = shade
				        self.cover = cover
				        \(hasTwoPlacesPerCall ? "self.spareBuilder = spareBuilder" : "")
				    }
				    @Instantiated public let shade: any Shade
				    @Instantiated public let cover: any Cover
				    \(hasTwoPlacesPerCall ? "@Instantiated public let spareBuilder: Instantiator<Socket>" : "")
				}

				@Instantiable(generateMock: .public)
				public final class Lamp: Instantiable {
				    init(socketBuilder: Instantiator<Socket>) { self.socketBuilder = socketBuilder }
				    @Instantiated public let socketBuilder: Instantiator<Socket>
				}

				@Instantiable(generateMock: .public)
				public final class Desk: Instantiable {
				    init(socketBuilder: Instantiator<Socket>) { self.socketBuilder = socketBuilder }
				    @Instantiated public let socketBuilder: Instantiator<Socket>
				}
				"""),
				Module(name: "Feature", dependencies: ["Kit"], types: """
				import Kit

				@Instantiable(generateMock: .public)
				public final class House: Instantiable {
				    public init(lamp: Lamp\(hasTwoPlacesPerCall ? ", desk: Desk" : "")) {
				        self.lamp = lamp
				        \(hasTwoPlacesPerCall ? "self.desk = desk" : "")
				    }
				    @Instantiated public let lamp: Lamp
				    \(hasTwoPlacesPerCall ? "@Instantiated public let desk: Desk" : "")
				}

				@Instantiable(fulfillingAdditionalTypes: [Cover.self])
				public final class Lid: Instantiable, Cover {
				    public init(deskBuilder: Instantiator<Desk>) { self.deskBuilder = deskBuilder }
				    @Instantiated public let deskBuilder: Instantiator<Desk>
				}
				"""),
			],
			program: { _ in #"""
			final class Paper: Shade {
			    init(number: Int) { name = "\(number)" }
			    let name: String
			}
			func shades(_ socket: Socket) -> String {
			    var names = [String]()
			    var socket = socket
			    for _ in 0..<3 {
			        names.append(socket.shade.name)
			        \#(hasTwoPlacesPerCall ? "socket = socket.spareBuilder.instantiate()\n        names.append(socket.shade.name)" : "")
			        guard let lid = socket.cover as? Lid else { break }
			        socket = lid.deskBuilder.instantiate().socketBuilder.instantiate()
			    }
			    return names.joined(separator: " ")
			}
			var count = 0
			let house = House.mock(shadeBuilder: { count += 1; return Paper(number: count) })
			print("lamp:", shades(house.lamp.socketBuilder.instantiate()))
			\#(hasTwoPlacesPerCall ? #"print("desk:", shades(house.desk.socketBuilder.instantiate()))"# : "")
			"""# },
		)
	}

	/// A mocked type receives a label only if available in another form than a type beneath it does, beside a type that nothing
	/// provides, whose builder the mock hands the value made for the type beneath. Another module's mock calls the mock, and
	/// fills the place with a type that reads the label.
	/// - Parameters:
	///   - receivedType: The type the mocked type receives the label as.
	///   - readType: The type the type beneath receives the label as.
	///   - lampRead: How the type beneath reads the lamp from what it received.
	static func publishedPlaceBesideLabelReceivedInTwoForms(receivedType: String, readType: String, lampRead: String) -> Self {
		Self(
			modules: [
				Module(name: "Kit", dependencies: [], types: """
				public protocol Motor { var number: Int { get } }

				@Instantiable
				public final class Lamp: Instantiable, Sendable {
				    public init() { number = 7 }
				    public init(number: Int) { self.number = number }
				    public let number: Int
				}

				@Instantiable
				public final class Candle: Instantiable, Sendable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Porch: Instantiable {
				    init(motor: any Motor, lamp: \(receivedType), room: Room) {
				        self.motor = motor
				        self.lamp = lamp
				        self.room = room
				    }
				    @Instantiated public let motor: any Motor
				    @Received(onlyIfAvailable: true) public let lamp: \(receivedType)
				    @Instantiated public let room: Room
				}

				@Instantiable
				public final class Room: Instantiable {
				    public init(lamp: \(readType)) {
				        self.lamp = lamp
				    }
				    @Received let lamp: \(readType)
				    public var number: Int { \(lampRead) ?? 0 }
				}
				"""),
				Module(name: "Feature", dependencies: ["Kit"], types: """
				import Kit

				@Instantiable(generateMock: true)
				public final class House: Instantiable {
				    public init(porch: Porch) {
				        self.porch = porch
				    }
				    @Instantiated public let porch: Porch
				}

				@Instantiable(fulfillingAdditionalTypes: [Motor.self])
				public final class Fan: Instantiable, Motor {
				    public init(lamp: Lamp?) {
				        self.lamp = lamp
				    }
				    @Received let lamp: Lamp?
				    public var number: Int { lamp?.number ?? 0 }
				}
				"""),
			],
			program: { _ in #"""
			struct Toy: Motor { let number = 1 }
			func report(_ name: String, _ porch: Porch) {
			    print("\(name): room \(porch.room.number), motor \(porch.motor.number), porch’s own \(porch.lamp == nil ? "nil" : "set")")
			}
			report("Porch.mock", Porch.mock(motorBuilder: { Toy() }))
			report("Porch.mock, lamp 5", Porch.mock(motorBuilder: { Toy() }, safeDIOverrides: .init(lamp: { Lamp(number: 5) })))
			report("House.mock", House.mock().porch)
			report("House.mock, lamp 6", House.mock(safeDIOverrides: .init(lamp: { Lamp(number: 6) })).porch)
			"""# },
		)
	}

	/// `publishedPlaceBesideLabelReceivedInTwoForms(receivedType:readType:lampRead:)`, whose program sets each override of the
	/// two mocks alone, and then all at once.
	static var publishedPlaceBesideLabelReceivedInTwoFormsWithEachOverride: Self {
		Self(
			modules: publishedPlaceBesideLabelReceivedInTwoForms(receivedType: "Instantiator<Lamp>?", readType: "Lamp?", lampRead: "lamp?.number").modules,
			program: { _ in #"""
			struct Toy: Motor { let number: Int }
			func report(_ name: String, _ porch: Porch) {
			    print("\(name): room \(porch.room.number), motor \(porch.motor.number)")
			}
			report("Porch.mock, lamp", Porch.mock(motorBuilder: { Toy(number: 1) }, safeDIOverrides: .init(lamp: { Lamp(number: 5) })))
			report("Porch.mock, room", Porch.mock(motorBuilder: { Toy(number: 1) }, safeDIOverrides: .init(room: { _ in Room(lamp: Lamp(number: 8)) })))
			report("Porch.mock, all", Porch.mock(motorBuilder: { Toy(number: 1) }, safeDIOverrides: .init(lamp: { Lamp(number: 5) }, room: { _ in Room(lamp: Lamp(number: 8)) })))
			report("House.mock, lamp", House.mock(safeDIOverrides: .init(lamp: { Lamp(number: 5) })).porch)
			report("House.mock, room", House.mock(safeDIOverrides: .init(porch: .init(room: { _ in Room(lamp: Lamp(number: 8)) }))).porch)
			report("House.mock, motor", House.mock(motorBuilder: { Toy(number: 9) }).porch)
			report("House.mock, lamp and room", House.mock(safeDIOverrides: .init(lamp: { Lamp(number: 5) }, porch: .init(room: { _ in Room(lamp: Lamp(number: 8)) }))).porch)
			report("House.mock, all", House.mock(motorBuilder: { Toy(number: 9) }, safeDIOverrides: .init(lamp: { Lamp(number: 5) }, porch: .init(room: { _ in Room(lamp: Lamp(number: 8)) }))).porch)
			"""# },
		)
	}

	/// Like `publishedPlaceBesideLabelReceivedInTwoForms(receivedType:readType:lampRead:)`, with two labels that the mocked type
	/// receives in another form than the type beneath it, which reads both by value.
	static var publishedPlaceBesideTwoLabelsReceivedInTwoForms: Self {
		Self(
			modules: [
				Module(name: "Kit", dependencies: [], types: """
				public protocol Motor { var numbers: [Int] { get } }

				@Instantiable
				public final class Lamp: Instantiable, Sendable {
				    public init() { number = 7 }
				    public init(number: Int) { self.number = number }
				    public let number: Int
				}

				@Instantiable
				public final class Wick: Instantiable, Sendable {
				    public init() { number = 8 }
				    public init(number: Int) { self.number = number }
				    public let number: Int
				}

				@Instantiable
				public final class Candle: Instantiable, Sendable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Porch: Instantiable {
				    init(motor: any Motor, lamp: Candle?, wick: Instantiator<Wick>?, room: Room) {
				        self.motor = motor
				        self.lamp = lamp
				        self.wick = wick
				        self.room = room
				    }
				    @Instantiated public let motor: any Motor
				    @Received(onlyIfAvailable: true) public let lamp: Candle?
				    @Received(onlyIfAvailable: true) public let wick: Instantiator<Wick>?
				    @Instantiated public let room: Room
				}

				@Instantiable
				public final class Room: Instantiable {
				    init(lamp: Lamp?, wick: Wick?) {
				        self.lamp = lamp
				        self.wick = wick
				    }
				    @Received let lamp: Lamp?
				    @Received let wick: Wick?
				    public var numbers: [Int] { [lamp?.number ?? 0, wick?.number ?? 0] }
				}
				"""),
				Module(name: "Feature", dependencies: ["Kit"], types: """
				import Kit

				@Instantiable(generateMock: true)
				public final class House: Instantiable {
				    public init(porch: Porch) {
				        self.porch = porch
				    }
				    @Instantiated public let porch: Porch
				}

				@Instantiable(fulfillingAdditionalTypes: [Motor.self])
				public final class Fan: Instantiable, Motor {
				    public init(lamp: Lamp?, wick: Wick?) {
				        self.lamp = lamp
				        self.wick = wick
				    }
				    @Received let lamp: Lamp?
				    @Received let wick: Wick?
				    public var numbers: [Int] { [lamp?.number ?? 0, wick?.number ?? 0] }
				}
				"""),
			],
			program: { _ in #"""
			struct Toy: Motor { let numbers = [1] }
			func report(_ name: String, _ porch: Porch) {
			    print("\(name): room \(porch.room.numbers), motor \(porch.motor.numbers), porch’s own \(porch.lamp == nil ? "nil" : "set") \(porch.wick == nil ? "nil" : "set")")
			}
			report("Porch.mock", Porch.mock(motorBuilder: { Toy() }))
			report("Porch.mock, wick 5", Porch.mock(motorBuilder: { Toy() }, safeDIOverrides: .init(wick: { Wick(number: 5) })))
			report("House.mock", House.mock().porch)
			report("House.mock, lamp 6", House.mock(safeDIOverrides: .init(lamp: { Lamp(number: 6) })).porch)
			"""# },
		)
	}

	/// Who reads the lamp by value beneath the mocked type of `publishedPlaceBesideLazyValueThatMayBeMissing(readBy:)`.
	enum LampReader {
		/// The mocked type’s own property.
		case mockedType
		/// A type that the mocked type builds.
		case typeBeneath
		/// A type that the mocked type builds, beside a type that requires the lazy lamp in its thread-safe form.
		case typeBeneathBesideThreadSafeLazyValue
		/// A type that the mocked type builds, where the type that nothing provides is built beneath a candle labeled `lamp`.
		case typeBeneathBesidePlaceUnderCandle
		/// A type that the mocked type builds, where another requires a builder of the lamp too, and a second label, `wick`, which
		/// the mocked type receives in another form too.
		case typeBeneathBesideSecondLabel
		/// A type that the mocked type builds, where another requires a builder of the lamp too. The place is handed neither, as
		/// one name can’t stand for both.
		case typeBeneathBesideBuilder

		/// Whether an app can build the mocked type. One label has one type in a branch of an app, so none can hand on both the
		/// lazy lamp and a builder of it.
		var canBeBuiltByApp: Bool {
			switch self {
			case .mockedType, .typeBeneath, .typeBeneathBesideThreadSafeLazyValue, .typeBeneathBesidePlaceUnderCandle: true
			case .typeBeneathBesideSecondLabel, .typeBeneathBesideBuilder: false
			}
		}
	}

	/// A type beneath the mocked type requires a lazy lamp that may be missing, beside a type that nothing provides. The mocked
	/// type receives the label only if available in another form. `Home` builds the same types as an app, where one can.
	static func publishedPlaceBesideLazyValueThatMayBeMissing(readBy reader: LampReader) -> Self {
		let motor = "motor: any Motor"
		let room = "room: Room"
		let nook = "nook: Nook"
		let cellar = "cellar: Cellar"
		let (received, instantiated) = switch reader {
		case .mockedType: (["lamp: Lamp?"], [motor, room])
		case .typeBeneath, .typeBeneathBesideThreadSafeLazyValue: (["lamp: Instantiator<Lamp>?"], [motor, room, nook])
		case .typeBeneathBesidePlaceUnderCandle: (["lamp: Instantiator<Lamp>?"], [room, nook, cellar])
		case .typeBeneathBesideSecondLabel: (["lamp: Candle?", "wick: Candle?"], [motor, room, "hall: Hall", nook])
		case .typeBeneathBesideBuilder: (["lamp: Candle?"], [motor, room, "attic: Attic", nook])
		}
		let lazyLamp = switch reader {
		case .typeBeneathBesideThreadSafeLazyValue: "SendableLazilyInstantiated<Lamp>?"
		case .mockedType, .typeBeneath, .typeBeneathBesidePlaceUnderCandle, .typeBeneathBesideSecondLabel, .typeBeneathBesideBuilder: "LazilyInstantiated<Lamp>?"
		}
		// What the program looks at: the mocked type, then the types it builds that receive the lamp.
		let lampsRead = ["porch"] + instantiated.compactMap { $0.split(separator: ":").first }.filter { ["room", "attic", "nook"].contains($0) }.map { "porch.\($0)" }
		func declaration(of name: String, attribute: String = "@Instantiable", receiving received: [String], instantiating instantiated: [String]) -> String {
			let dependencies = received.map { "@Received(onlyIfAvailable: true) let \($0)" } + instantiated.map { "@Instantiated let \($0)" }
			let parameters = received + instantiated
			return """
			\(attribute)
			public final class \(name): Instantiable {
			    public init(\(parameters.joined(separator: ", "))) {
			\(parameters.map { "        self.\($0.prefix { $0 != ":" }) = \($0.prefix { $0 != ":" })" }.joined(separator: "\n"))
			    }
			\(dependencies.map { "    \($0)" }.joined(separator: "\n"))
			}
			"""
		}
		return Self(
			modules: [
				Module(name: "Kit", dependencies: [], types: """
				public protocol Motor {}

				@Instantiable
				public final class Lamp: Instantiable, Sendable {
				    public init() {}
				}

				@Instantiable
				public final class Candle: Instantiable {
				    public init() {}
				}

				\(declaration(of: "Porch", attribute: "@Instantiable(generateMock: .public)", receiving: received, instantiating: instantiated))

				@Instantiable
				public final class Room: Instantiable {
				    public init(lamp: \(lazyLamp)) {
				        self.lamp = lamp
				    }
				    @Received let lamp: \(lazyLamp)
				}

				\(declaration(of: "Nook", receiving: ["lamp: Lamp?"], instantiating: []))

				\(declaration(of: "Cellar", receiving: [], instantiating: ["lamp: Candle", motor]))

				@Instantiable
				public final class Hall: Instantiable {
				    public init(lamp: Instantiator<Lamp>?, wick: Wick?) {
				        self.lamp = lamp
				        self.wick = wick
				    }
				    @Received let lamp: Instantiator<Lamp>?
				    @Received let wick: Wick?
				}

				@Instantiable
				public final class Attic: Instantiable {
				    public init(lamp: Instantiator<Lamp>?) {
				        self.lamp = lamp
				    }
				    @Received let lamp: Instantiator<Lamp>?
				}

				@Instantiable
				public final class Wick: Instantiable {
				    public init() {}
				}
				"""),
			] + (reader.canBeBuiltByApp ? [
				Module(name: "App", dependencies: ["Kit"], types: """
				import Kit

				@Instantiable(fulfillingAdditionalTypes: [Motor.self])
				public final class Fan: Motor, Instantiable {
				    public init() {}
				}

				@Instantiable
				public final class Yard: Instantiable {
				    public init(lamp: \(lazyLamp), porch: Porch) {
				        self.lamp = lamp
				        self.porch = porch
				    }
				    @Received(fulfilledByDependencyNamed: "source", ofType: \(lazyLamp.dropLast()).self) public let lamp: \(lazyLamp)
				    @Instantiated public let porch: Porch
				}

				@Instantiable(isRoot: true)
				public final class Home: Instantiable {
				    public init(source: \(lazyLamp.dropLast()), yard: Yard) {
				        self.source = source
				        self.yard = yard
				    }
				    @Instantiated public let source: \(lazyLamp.dropLast())
				    @Instantiated public let yard: Yard
				}
				"""),
			] : []),
			program: { _ in """
			struct Toy: Motor {}
			func report(_ name: String, _ porch: Porch) {
			    let lamps: [(String, Any?)] = [\(lampsRead.map { "(\"\($0)\", \($0).lamp)" }.joined(separator: ", "))]
			    print("\\(name): \\(lamps.map { "\\($0.0) \\($0.1 == nil ? "nil" : "lamp")" }.joined(separator: ", "))")
			}
			report("mock", Porch.mock(motorBuilder: { Toy() }))
			\(reader.canBeBuiltByApp ? #"report("app", Home().yard.porch)"# : "")
			""" },
		)
	}
}
