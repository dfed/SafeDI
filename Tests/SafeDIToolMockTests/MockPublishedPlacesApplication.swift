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
		describe("Baker.mock, flour 5", Baker.mock(flourBuilder: { Rye(5) }))
		describe("Baker.mock, flour 6, oven 2, cart 3, its baker B, that baker's oven 7", Baker.mock(flourBuilder: { Rye(6) }, safeDIOverrides: .init(\#(order.arranged(#"ovenBuilder: .init(heat: 2)"#, #"cartBuilder: .init(bakerBuilder: .init(ovenBuilder: .init(heat: 7), name: "B"), wheels: 3)"#)))))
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
		describe("Depot.mock, tokens 5, stamps blue", Depot.mock(stampBuilder: { Seal("blue") }, tokenBuilder: { Coin(5) }))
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
		describe("Desk.mock, spelling 6, width 9", Desk.mock(spellingOptionalBuilder: { Dictionary(6) }, width: 9))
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
		program: { order in #"""
		final class Dye: Ink { init(_ shade: Int) { self.shade = shade }; let shade: Int }
		var shade = 0
		describe("Press.mock, a new shade each time", Press.mock(inkBuilder: { shade += 1; return Dye(shade) }))
		describe("Press.mock, shade 9, cover 5, front 6", Press.mock(inkBuilder: { Dye(9) }, safeDIOverrides: .init(\#(order.arranged(#"cover: .init(margin: 5)"#, #"sheetBuilder: .init(front: .init(margin: 6))"#)))))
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
}
