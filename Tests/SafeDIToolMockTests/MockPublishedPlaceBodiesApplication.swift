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

extension MockLibraryTypesApplication {
	/// A public mock whose type receives a thread-safe builder of itself, which a type of its loop instantiates under the
	/// same label beside a place.
	static let publishedPlaceBesideReceivedBuilderOfMockedType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Cloud: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Field: Instantiable, Sendable {
			    public init(name: String, nextFieldBuilder: SendableInstantiator<Field>, cloud: (any Cloud)?, tractorBuilder: SendableInstantiator<Tractor>) {
			        self.name = name
			        self.nextFieldBuilder = nextFieldBuilder
			        self.cloud = cloud
			        self.tractorBuilder = tractorBuilder
			    }
			    @Forwarded let name: String
			    @Received let nextFieldBuilder: SendableInstantiator<Field>
			    @Received let cloud: (any Cloud)?
			    @Instantiated let tractorBuilder: SendableInstantiator<Tractor>
			}

			@Instantiable
			public final class Tractor: Instantiable, Sendable {
			    public init(cloud: (any Cloud)?, nextFieldBuilder: SendableInstantiator<Field>, gears: Int = 6) {
			        self.cloud = cloud
			        self.nextFieldBuilder = nextFieldBuilder
			        self.gears = gears
			    }
			    @Instantiated(onlyIfAvailable: true) let cloud: (any Cloud)?
			    @Instantiated let nextFieldBuilder: SendableInstantiator<Field>
			    let gears: Int
			}
			"""#),
		],
		program: { _ in #"""
		final class Fog: Cloud { init(_ height: Int) { self.height = height }; let height: Int }
		describe("Field.mock, cloud 1, 2 in a plain builder, 3 in a thread-safe one", Field.mock(name: "own", cloud: Fog(1), cloudOptionalBuilder: { Fog(2) }, cloudOptionalSendableBuilder: { Fog(3) }))
		"""# },
	)

	/// A public mock whose type a thread-safe builder builds again, and whose child holds a place beside such a builder, so
	/// the place is one of both builders `mock()` takes.
	static let publishedPlaceOfBothBuildersInChildOfMockedType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Gnome: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Garden: Instantiable {
			    public init(shedBuilder: SendableInstantiator<Shed>, bench: Bench) {
			        self.shedBuilder = shedBuilder
			        self.bench = bench
			    }
			    @Instantiated let shedBuilder: SendableInstantiator<Shed>
			    @Instantiated let bench: Bench
			}

			@Instantiable
			public final class Shed: Instantiable {
			    public init(garden: Garden, shelves: Int = 3) {
			        self.garden = garden
			        self.shelves = shelves
			    }
			    @Instantiated let garden: Garden
			    let shelves: Int
			}

			@Instantiable
			public final class Bench: Instantiable {
			    public init(gnome: (any Gnome)?, annexBuilder: SendableInstantiator<Shed>, seats: Int = 2) {
			        self.gnome = gnome
			        self.annexBuilder = annexBuilder
			        self.seats = seats
			    }
			    @Instantiated(onlyIfAvailable: true) let gnome: (any Gnome)?
			    @Instantiated let annexBuilder: SendableInstantiator<Shed>
			    let seats: Int
			}
			"""#),
		],
		program: { _ in #"""
		final class Statue: Gnome { init(_ height: Int) { self.height = height }; let height: Int }
		describe("Garden.mock, gnome 1 in a plain builder", Garden.mock(gnomeOptionalBuilder: { Statue(1) }))
		describe("Garden.mock, gnome 2 in a thread-safe builder", Garden.mock(gnomeOptionalSendableBuilder: { Statue(2) }))
		describe("Garden.mock, gnome 1 in a plain builder, 2 in a thread-safe one", Garden.mock(gnomeOptionalBuilder: { Statue(1) }, gnomeOptionalSendableBuilder: { Statue(2) }))
		"""# },
	)

	/// A public mock whose type holds a place of its own beside both types of a loop, which a thread-safe builder closes. The
	/// loop's type that holds a place too is built inside and outside a thread-safe function.
	static let publishedPlacesOfMockedTypeAndOfChildInThreadSafeLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Gnome: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Estate: Instantiable {
			    public init(garden: Garden, shed: Shed, mascot: (any Gnome)?, acres: Int = 5) {
			        self.garden = garden
			        self.shed = shed
			        self.mascot = mascot
			        self.acres = acres
			    }
			    @Instantiated let garden: Garden
			    @Instantiated let shed: Shed
			    @Instantiated(onlyIfAvailable: true) let mascot: (any Gnome)?
			    let acres: Int
			}

			@Instantiable
			public final class Garden: Instantiable {
			    public init(shedBuilder: SendableInstantiator<Shed>, gnome: (any Gnome)?, beds: Int = 4) {
			        self.shedBuilder = shedBuilder
			        self.gnome = gnome
			        self.beds = beds
			    }
			    @Instantiated let shedBuilder: SendableInstantiator<Shed>
			    @Instantiated(onlyIfAvailable: true) let gnome: (any Gnome)?
			    let beds: Int
			}

			@Instantiable
			public final class Shed: Instantiable {
			    public init(gardenBuilder: Instantiator<Garden>, shelves: Int = 3) {
			        self.gardenBuilder = gardenBuilder
			        self.shelves = shelves
			    }
			    @Instantiated let gardenBuilder: Instantiator<Garden>
			    let shelves: Int
			}
			"""#),
		],
		program: { _ in #"""
		final class Statue: Gnome { init(_ height: Int) { self.height = height }; let height: Int }
		describe("Estate.mock, statue 1 in a plain builder", Estate.mock(gnomeOptionalBuilder: { Statue(1) }))
		describe("Estate.mock, statue 2 in a thread-safe builder", Estate.mock(gnomeOptionalSendableBuilder: { Statue(2) }))
		describe("Estate.mock, statue 1 in a plain builder, 2 in a thread-safe one", Estate.mock(gnomeOptionalBuilder: { Statue(1) }, gnomeOptionalSendableBuilder: { Statue(2) }))
		"""# },
	)

	/// A public mock whose type is in a loop itself: thread-safe builders lead from each of its children back to a type that
	/// holds the mocked type as a value. The child behind a plain builder leads to the place, so the loop builds that child
	/// again in a thread-safe function, and the mocked type's `Sendable` level leads to it in its `Sendable` form alone.
	static let publishedPlaceBeneathChildOfMockedTypeInThreadSafeLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Prop: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Theater: Instantiable {
			    public init(stage: Stage, balcony: Balcony, actBuilder: Instantiator<Act>) {
			        self.stage = stage
			        self.balcony = balcony
			        self.actBuilder = actBuilder
			    }
			    @Instantiated public let stage: Stage
			    @Instantiated public let balcony: Balcony
			    @Instantiated public let actBuilder: Instantiator<Act>
			}

			@Instantiable
			public final class Act: Instantiable {
			    public init(prop: (any Prop)?, curtainBuilder: SendableInstantiator<Curtain>) {
			        self.prop = prop
			        self.curtainBuilder = curtainBuilder
			    }
			    @Instantiated(onlyIfAvailable: true) public let prop: (any Prop)?
			    @Instantiated public let curtainBuilder: SendableInstantiator<Curtain>
			}

			@Instantiable
			public final class Curtain: Instantiable {
			    public init(tourBuilder: SendableInstantiator<Tour>) {
			        self.tourBuilder = tourBuilder
			    }
			    @Instantiated public let tourBuilder: SendableInstantiator<Tour>
			}

			@Instantiable
			public final class Stage: Instantiable {
			    public init(tourBuilder: SendableInstantiator<Tour>) {
			        self.tourBuilder = tourBuilder
			    }
			    @Instantiated public let tourBuilder: SendableInstantiator<Tour>
			}

			@Instantiable
			public final class Balcony: Instantiable {
			    public init(tourBuilder: SendableInstantiator<Tour>) {
			        self.tourBuilder = tourBuilder
			    }
			    @Instantiated public let tourBuilder: SendableInstantiator<Tour>
			}

			@Instantiable
			public final class Tour: Instantiable {
			    public init(theater: Theater) {
			        self.theater = theater
			    }
			    @Instantiated public let theater: Theater
			}
			"""#),
		],
		program: { _ in #"""
		final class Lantern: Prop {
		    init(_ name: String) { self.name = name }
		    let name: String
		}
		func prop(ofActIn theater: Theater) -> String {
		    (theater.actBuilder.instantiate().prop as? Lantern)?.name ?? "nil"
		}
		func printProps(of theater: Theater, named name: String) {
		    let curtain = theater.actBuilder.instantiate().curtainBuilder.instantiate()
		    let laterRounds = [curtain.tourBuilder, theater.stage.tourBuilder, theater.balcony.tourBuilder].map { prop(ofActIn: $0.instantiate().theater) }
		    print("\(name): \(prop(ofActIn: theater)), then \(laterRounds.joined(separator: ", "))")
		}
		printProps(of: Theater.mock(), named: "neither")
		printProps(of: Theater.mock(propOptionalBuilder: { Lantern("plain") }), named: "plain alone")
		printProps(of: Theater.mock(propOptionalSendableBuilder: { Lantern("thread-safe") }), named: "thread-safe alone")
		printProps(of: Theater.mock(propOptionalBuilder: { Lantern("plain") }, propOptionalSendableBuilder: { Lantern("thread-safe") }), named: "both")
		"""# },
	)

	/// A public mock of a type outside the loop its child is in: the child holds a place, a thread-safe builder of itself and
	/// a type whose plain builder builds the child again, so the place is one of both builders `mock()` takes.
	static let publishedPlaceOfBothBuildersBeneathChildOfMockedType = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Gnome: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Estate: Instantiable {
			    public init(garden: Garden) {
			        self.garden = garden
			    }
			    @Instantiated let garden: Garden
			}

			@Instantiable
			public final class Garden: Instantiable {
			    public init(gnome: (any Gnome)?, bench: Bench, gardenBuilder: SendableInstantiator<Garden>) {
			        self.gnome = gnome
			        self.bench = bench
			        self.gardenBuilder = gardenBuilder
			    }
			    @Instantiated(onlyIfAvailable: true) let gnome: (any Gnome)?
			    @Instantiated let bench: Bench
			    @Instantiated let gardenBuilder: SendableInstantiator<Garden>
			}

			@Instantiable
			public final class Bench: Instantiable {
			    public init(annexBuilder: Instantiator<Garden>, seats: Int = 2) {
			        self.annexBuilder = annexBuilder
			        self.seats = seats
			    }
			    @Instantiated let annexBuilder: Instantiator<Garden>
			    let seats: Int
			}
			"""#),
		],
		program: { _ in #"""
		final class Statue: Gnome { init(_ height: Int) { self.height = height }; let height: Int }
		describe("Estate.mock, gnome in a thread-safe builder", Estate.mock(gnomeOptionalSendableBuilder: { Statue(2) }))
		"""# },
	)

	/// A library type that leaves open a value, a value beneath a thread-safe builder, a builder and a lazy value, mocked in
	/// its own module and built by a public mock and an ordinary mock of another module, which reads one of its values.
	static let publishedPlacesOfLibraryTypeInEachForm = Self(
		modules: [
			Module(name: "Core", dependencies: [], types: #"""
			public protocol Lamp: Sendable {}
			public protocol Rug: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Clock: Instantiable, Sendable {
			    public init(hour: Int = 12) { self.hour = hour }
			    let hour: Int
			}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Room: Instantiable {
			    public init(clock: Clock, lamp: any Lamp, rugBuilder: ErasedInstantiator<(), any Rug>, shelfBuilder: SendableInstantiator<Shelf>, name: String = "room") {
			        self.clock = clock
			        self.lamp = lamp
			        self.rugBuilder = rugBuilder
			        self.shelfBuilder = shelfBuilder
			        self.name = name
			    }
			    @Instantiated let clock: Clock
			    @Instantiated(fulfilledByType: "Lantern") let lamp: any Lamp
			    @Instantiated(fulfilledByType: "Carpet") let rugBuilder: ErasedInstantiator<(), any Rug>
			    @Instantiated let shelfBuilder: SendableInstantiator<Shelf>
			    let name: String
			}

			@Instantiable
			public final class Shelf: Instantiable, Sendable {
			    public init(clock: Clock, lamp: any Lamp, boards: Int = 3) {
			        self.clock = clock
			        self.lamp = lamp
			        self.boards = boards
			    }
			    @Received let clock: Clock
			    @Instantiated(fulfilledByType: "Lantern") let lamp: any Lamp
			    let boards: Int
			}
			"""#),
			Module(name: "Feature", dependencies: ["Core"], types: #"""
			import Core

			@Instantiable(generateMock: .public)
			public final class House: Instantiable {
			    public init(clock: Clock, room: Room, spareRoomBuilder: Instantiator<Room>) {
			        self.clock = clock
			        self.room = room
			        self.spareRoomBuilder = spareRoomBuilder
			    }
			    @Instantiated let clock: Clock
			    @Instantiated let room: Room
			    @Instantiated let spareRoomBuilder: Instantiator<Room>
			}
			"""#),
		],
		program: { _ in #"""
		final class Bulb: Lamp { init(_ watts: Int) { self.watts = watts }; let watts: Int }
		final class Mat: Rug { init(_ width: Int) { self.width = width }; let width: Int }
		describe("Room.mock, rug 1, lamp 2", Room.mock(carpet_RugBuilder: { Mat(1) }, lantern_LampSendableBuilder: { Bulb(2) }))
		describe("Room.mock, clock 3, boards 4", Room.mock(name: "den", carpet_RugBuilder: { Mat(1) }, lantern_LampSendableBuilder: { Bulb(2) }, safeDIOverrides: .init(clock: .init(hour: 3), shelfBuilder: .init(boards: 4))))
		describe("House.mock, rug 5, lamp 6, 7 in a thread-safe builder", House.mock(carpet_RugBuilder: { Mat(5) }, lantern_LampBuilder: { Bulb(6) }, lantern_LampSendableBuilder: { Bulb(7) }))
		"""# },
	)

	/// A public mock that builds a library type of its own module through a lazy value, whose two open places are filled by
	/// types that build the library type again, one of them erased, beside a value read only if available.
	static let publishedPlaceOfLibraryTypeItsFillsBuildAgain = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Cover: Sendable {}
			public protocol Lining: Sendable {}
			public protocol Ribbon: Sendable {}

			public final class AnyShelf: Sendable {
			    public init(_ value: Shelf) { self.value = value }
			    public let value: Shelf
			}

			@Instantiable(generateMock: .public)
			public final class Board: Instantiable, Sendable {
			    public init(width: Int = 2) { self.width = width }
			    let width: Int
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable, Sendable {
			    public init(board: Board, cover: any Cover, liningBuilder: SendableErasedInstantiator<(), any Lining>, ribbon: (any Ribbon)?) {
			        self.board = board
			        self.cover = cover
			        self.liningBuilder = liningBuilder
			        self.ribbon = ribbon
			    }
			    @Instantiated let board: Board
			    @Instantiated(fulfilledByType: "LiveCover") let cover: any Cover
			    @Instantiated(fulfilledByType: "LiveLining") let liningBuilder: SendableErasedInstantiator<(), any Lining>
			    @Instantiated(onlyIfAvailable: true) let ribbon: (any Ribbon)?
			}
			"""#),
			Module(name: "App", dependencies: ["Feature"], types: #"""
			import Feature

			@Instantiable(generateMock: .public)
			public final class LiveCover: Cover, Instantiable, Sendable {
			    public init(shelfBuilder: SendableErasedInstantiator<(), AnyShelf>) { self.shelfBuilder = shelfBuilder }
			    @Instantiated(fulfilledByType: "Shelf", erasedToConcreteExistential: true) let shelfBuilder: SendableErasedInstantiator<(), AnyShelf>
			}

			@Instantiable(generateMock: .public)
			public final class LiveLining: Lining, Instantiable, Sendable {
			    public init(innerShelfBuilder: SendableInstantiator<Shelf>) { self.innerShelfBuilder = innerShelfBuilder }
			    @Instantiated let innerShelfBuilder: SendableInstantiator<Shelf>
			}

			@Instantiable(generateMock: .public)
			public final class Cabinet: Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>, doors: Int = 1) {
			        self.shelfBuilder = shelfBuilder
			        self.doors = doors
			    }
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			    let doors: Int
			}
			"""#),
		],
		program: { _ in #"""
		final class Silk: Ribbon { init(_ length: Int) { self.length = length }; let length: Int }
		describe("Cabinet.mock", Cabinet.mock())
		describe("Cabinet.mock, ribbon 4, 5 in a thread-safe builder, doors 2", Cabinet.mock(doors: 2, ribbonOptionalBuilder: { Silk(4) }, ribbonOptionalSendableBuilder: { Silk(5) }))
		"""# },
	)

	/// A public mock whose type and the type beneath it receive a value only if available, which the mock builds itself where
	/// no caller passes one, beside a place.
	static let publishedPlaceBesideValueMockBuildsWhereNonePassed = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Glue {}

			@Instantiable
			public final class Ruler: Instantiable {
			    public init(length: Int = 30) { self.length = length }
			    let length: Int
			}

			@Instantiable(generateMock: .public)
			public final class Bench: Instantiable {
			    public init(ruler: Ruler?, drawerBuilder: Instantiator<Drawer>, tray: Tray) {
			        self.ruler = ruler
			        self.drawerBuilder = drawerBuilder
			        self.tray = tray
			    }
			    @Received(onlyIfAvailable: true) let ruler: Ruler?
			    @Instantiated let drawerBuilder: Instantiator<Drawer>
			    @Instantiated let tray: Tray
			}

			@Instantiable
			public final class Drawer: Instantiable {
			    public init(ruler: Ruler?, glue: any Glue, tray: Tray) {
			        self.ruler = ruler
			        self.glue = glue
			        self.tray = tray
			    }
			    @Received(onlyIfAvailable: true) let ruler: Ruler?
			    @Instantiated let glue: any Glue
			    @Received let tray: Tray
			}

			@Instantiable
			public final class Tray: Instantiable {
			    public init(ruler: Ruler, glue: any Glue, slots: Int = 5) {
			        self.ruler = ruler
			        self.glue = glue
			        self.slots = slots
			    }
			    @Received let ruler: Ruler
			    @Instantiated let glue: any Glue
			    let slots: Int
			}
			"""#),
		],
		program: { _ in #"""
		final class Paste: Glue { init(_ grams: Int) { self.grams = grams }; let grams: Int }
		describe("Bench.mock, glue 1", Bench.mock(glueBuilder: { Paste(1) }))
		describe("Bench.mock, glue 2, ruler 40 passed", Bench.mock(glueBuilder: { Paste(2) }, ruler: Ruler(length: 40)))
		"""# },
	)

	/// A public mock that enters a loop at two of its types, once in a thread-safe builder and once in a plain one, with a
	/// place in the loop: which types the loop builds in thread-safe functions, and so the form of the levels of their
	/// places, must not follow which way in the mocked type declares first.
	static let publishedPlaceInLoopEnteredAtTwoTypes = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Moss: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Garden: Instantiable {
			    public init(pathBuilder: SendableInstantiator<Path>, lakeBuilder: Instantiator<Pond>) {
			        self.pathBuilder = pathBuilder
			        self.lakeBuilder = lakeBuilder
			    }
			    @Instantiated let pathBuilder: SendableInstantiator<Path>
			    @Instantiated let lakeBuilder: Instantiator<Pond>
			}

			@Instantiable
			public final class Path: Instantiable {
			    public init(benchBuilder: SendableInstantiator<Bench>) {
			        self.benchBuilder = benchBuilder
			    }
			    @Instantiated let benchBuilder: SendableInstantiator<Bench>
			}

			@Instantiable
			public final class Bench: Instantiable {
			    public init(fern: Fern) {
			        self.fern = fern
			    }
			    @Instantiated let fern: Fern
			}

			@Instantiable
			public final class Fern: Instantiable {
			    public init(pondBuilder: Instantiator<Pond>) {
			        self.pondBuilder = pondBuilder
			    }
			    @Instantiated let pondBuilder: Instantiator<Pond>
			}

			@Instantiable
			public final class Pond: Instantiable, Sendable {
			    public init(moss: (any Moss)?, fernBuilder: SendableInstantiator<Fern>) {
			        self.moss = moss
			        self.fernBuilder = fernBuilder
			    }
			    @Instantiated(onlyIfAvailable: true) let moss: (any Moss)?
			    @Instantiated let fernBuilder: SendableInstantiator<Fern>
			}
			"""#),
		],
		program: { order in #"""
		final class Tuft: Moss { init(_ height: Int) { self.height = height }; let height: Int }
		describe("Garden.mock, moss 1 in a plain builder, 2 in a thread-safe one", Garden.mock(mossOptionalBuilder: { Tuft(1) }, mossOptionalSendableBuilder: { Tuft(2) }))
		typealias Levels = Garden.SafeDISendableMockScope_MossOptional
		@Sendable func pondLevel() -> Levels.Pond_Scope.__safeDI_Builder<(any Moss)?> {
		    .init(fernBuilder: { _ in .init(__safeDI_noScope: { Tuft(3) }) }, fernBuilder_Sendable: { _ in fernLevel() })
		}
		@Sendable func fernLevel() -> Levels.Fern_Scope.__safeDI_Builder<(any Moss)?> {
		    .init(pondBuilder: { _ in .init(__safeDI_noScope: { Tuft(3) }) }, pondBuilder_Sendable: { _ in pondLevel() })
		}
		let path = { @Sendable (_: Levels.pathBuilder_Sendable_Values) in
		    Levels.Path_Scope.__safeDI_Builder<(any Moss)?>(benchBuilder_Sendable: { _ in .init(fern_Sendable: { _ in fernLevel() }) })
		}
		let lake = { @Sendable (_: Levels.lakeBuilder_Sendable_Values) in pondLevel() }
		describe("Garden.mock, moss 3 from the levels a caller hands", Garden.__safeDI_mock(mossOptionalSendableBuilder: \#(order == .declared ? ".init(pathBuilder_Sendable: path, lakeBuilder_Sendable: lake)" : ".init(lakeBuilder_Sendable: lake, pathBuilder_Sendable: path)")))
		"""# },
	)

	/// A loop of plain builders that the mocked type enters through thread-safe lazy values, one at each of its types. A type
	/// inside the loop holds the place, and a type beside it reads one of the loop's types lazily.
	static let publishedPlaceInPlainLoopEnteredLazily = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Lamp: Sendable {
			    public init(name: String) {
			        self.name = name
			    }
			    public let name: String
			}

			@Instantiable(generateMock: .public)
			public final class Harbor: Instantiable, @unchecked Sendable {
			    public init(pier: SendableLazilyInstantiated<Pier>, crane: SendableLazilyInstantiated<Crane>, clerkBuilder: Instantiator<Clerk>) {
			        self.pier = pier
			        self.crane = crane
			        self.clerkBuilder = clerkBuilder
			    }
			    @Instantiated let pier: SendableLazilyInstantiated<Pier>
			    @Instantiated let crane: SendableLazilyInstantiated<Crane>
			    @Instantiated let clerkBuilder: Instantiator<Clerk>
			}

			@Instantiable
			public final class Pier: Instantiable, @unchecked Sendable {
			    public init(craneBuilder: Instantiator<Crane>, cabin: Cabin) {
			        self.craneBuilder = craneBuilder
			        self.cabin = cabin
			    }
			    @Instantiated let craneBuilder: Instantiator<Crane>
			    @Instantiated let cabin: Cabin
			}

			@Instantiable
			public final class Crane: Instantiable, @unchecked Sendable {
			    public init(pierBuilder: Instantiator<Pier>) {
			        self.pierBuilder = pierBuilder
			    }
			    @Instantiated let pierBuilder: Instantiator<Pier>
			}

			@Instantiable
			public final class Clerk: Instantiable, @unchecked Sendable {
			    public init(tower: LazilyInstantiated<Crane>) {
			        self.tower = tower
			    }
			    @Received let tower: LazilyInstantiated<Crane>
			}

			@Instantiable
			public final class Cabin: Instantiable, @unchecked Sendable {
			    public init(lamp: Lamp) {
			        self.lamp = lamp
			    }
			    @Instantiated let lamp: Lamp
			}
			"""#),
		],
		program: { _ in #"""
		let harbor = Harbor.mock(lampBuilder: { Lamp(name: "plain") }, lampSendableBuilder: { Lamp(name: "thread-safe") })
		func printLamps(from pier: Pier) {
		    let second = pier.craneBuilder.instantiate().pierBuilder.instantiate()
		    let third = second.craneBuilder.instantiate().pierBuilder.instantiate()
		    print(pier.cabin.lamp.name, second.cabin.lamp.name, third.cabin.lamp.name)
		}
		printLamps(from: harbor.pier.instance)
		printLamps(from: harbor.crane.instance.pierBuilder.instantiate())
		printLamps(from: harbor.clerkBuilder.instantiate().tower.instance.pierBuilder.instantiate())
		"""# },
	)

	/// A loop of plain builders whose mocked type builds an object that the loop's other type hands nobody, beside a place that
	/// each round opens again.
	static let publishedPlaceInLoopBesideValueOfFirstRound = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Lantern: AnyObject {}

			public protocol Harbor {}

			@Instantiable(generateMock: .public)
			public final class Store: Instantiable {
			    public init(lantern: any Lantern, cacheBuilder: Instantiator<Cache>) {
			        self.lantern = lantern
			        self.cacheBuilder = cacheBuilder
			    }
			    @Instantiated let lantern: any Lantern
			    @Instantiated let cacheBuilder: Instantiator<Cache>
			}

			@Instantiable
			public final class Cache: Instantiable {
			    public init(harbor: LazilyInstantiated<any Harbor>, storeBuilder: Instantiator<Store>) {
			        self.harbor = harbor
			        self.storeBuilder = storeBuilder
			    }
			    @Instantiated let harbor: LazilyInstantiated<any Harbor>
			    @Instantiated let storeBuilder: Instantiator<Store>
			}
			"""#),
		],
		program: { _ in #"""
		final class Lamp: Lantern {}
		final class Dock: Harbor {}
		weak var firstLantern: (any Lantern)?
		@MainActor func laterRounds() -> Instantiator<Store> {
		    let store = Store.mock(harborBuilder: { Dock() }, lanternBuilder: { Lamp() })
		    firstLantern = store.lantern
		    return store.cacheBuilder.instantiate().storeBuilder
		}
		let storeBuilder = laterRounds()
		print("first round’s lantern: \(firstLantern == nil ? "released" : "kept")")
		print("later round’s harbor: \(type(of: storeBuilder.instantiate().cacheBuilder.instantiate().harbor.instance))")
		"""# },
	)
}
