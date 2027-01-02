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

/// Apps with a module that declares a public mock (`generateMock: .public`), which the tests of
/// `SafeDIToolPublicMockReleasedValueTests` compare with published SafeDI 2.4.6.
extension MockLibraryTypesApplication {
	/// One module's ordinary mock and public mock build the same types.
	static let publicMockBesideOrdinaryMock = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Cafe: Instantiable {
			    public init(kitchen: Kitchen, name: String = "cafe") {
			        self.kitchen = kitchen
			        self.name = name
			    }
			    @Instantiated let kitchen: Kitchen
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Truck: Instantiable {
			    public init(kitchen: Kitchen, ovenBuilder: Instantiator<Oven>, name: String = "truck") {
			        self.kitchen = kitchen
			        self.ovenBuilder = ovenBuilder
			        self.name = name
			    }
			    @Instantiated let kitchen: Kitchen
			    @Instantiated let ovenBuilder: Instantiator<Oven>
			    let name: String
			}

			@Instantiable(generateMock: .public)
			public final class Hotel: Instantiable {
			    public init(cafeBuilder: Instantiator<Cafe>, oven: Oven) {
			        self.cafeBuilder = cafeBuilder
			        self.oven = oven
			    }
			    @Instantiated let cafeBuilder: Instantiator<Cafe>
			    @Instantiated let oven: Oven
			}

			@Instantiable
			public final class Kitchen: Instantiable {
			    public init(oven: Oven, name: String = "kitchen") {
			        self.oven = oven
			        self.name = name
			    }
			    @Instantiated let oven: Oven
			    let name: String
			}

			@Instantiable
			public final class Oven: Instantiable {
			    public init(heat: Int = 1) {
			        self.heat = heat
			    }
			    let heat: Int
			}
			"""#),
		],
		program: { order in #"""
		describe("Cafe.mock", Cafe.mock())
		describe("Cafe.mock, name C, kitchen K, oven 5", Cafe.mock(name: "C", safeDIOverrides: .init(kitchen: .init(oven: .init(heat: 5), name: "K"))))
		describe("Truck.mock", Truck.mock())
		describe("Truck.mock, kitchen's oven 6, oven 7", Truck.mock(safeDIOverrides: .init(\#(order.arranged(#"kitchen: .init(oven: .init(heat: 6))"#, #"ovenBuilder: .init(heat: 7)"#)))))
		describe("Hotel.mock", Hotel.mock())
		describe("Hotel.mock, cafe C, its oven 8, oven 9", Hotel.mock(safeDIOverrides: .init(\#(order.arranged(#"cafeBuilder: .init(kitchen: .init(oven: .init(heat: 8)), name: "C")"#, #"oven: .init(heat: 9)"#)))))
		describe("Hotel.mock, cafe's kitchen custom", Hotel.mock(safeDIOverrides: .init(cafeBuilder: .init(kitchen: .init(oven: .init(heat: 2), { oven, name in Kitchen(oven: Oven(heat: oven.heat * 100), name: name + " custom") })))))
		"""# },
	)

	/// A public mock builds the value and the builder its type receives unless they are passed, and its children read them too.
	static let publicMockTakesReceivedValues = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Library: Instantiable {
			    public init(shelf: Shelf, desk: Desk, loanBuilder: Instantiator<Loan>) {
			        self.shelf = shelf
			        self.desk = desk
			        self.loanBuilder = loanBuilder
			    }
			    @Received let shelf: Shelf
			    @Instantiated let desk: Desk
			    @Received let loanBuilder: Instantiator<Loan>
			}

			@Instantiable
			public final class Shelf: Instantiable {
			    public init(book: Book, name: String = "shelf") {
			        self.book = book
			        self.name = name
			    }
			    @Instantiated let book: Book
			    let name: String
			}

			@Instantiable
			public final class Book: Instantiable {
			    public init(title: String = "book") {
			        self.title = title
			        Self.builtCount += 1
			    }
			    let title: String
			    nonisolated(unsafe) static var builtCount = 0
			}

			@Instantiable
			public final class Desk: Instantiable {
			    public init(shelf: Shelf, loanBuilder: Instantiator<Loan>) {
			        self.shelf = shelf
			        self.loanBuilder = loanBuilder
			    }
			    @Received let shelf: Shelf
			    @Received let loanBuilder: Instantiator<Loan>
			}

			@Instantiable
			public final class Loan: Instantiable {
			    public init(shelf: Shelf, days: Int = 14) {
			        self.shelf = shelf
			        self.days = days
			    }
			    @Received let shelf: Shelf
			    let days: Int
			}
			"""#),
		],
		program: { _ in #"""
		describe("Library.mock", Library.mock())
		describe("Library.mock, shelf S, book B, 3 days", Library.mock(safeDIOverrides: .init(shelf: .init(book: .init(title: "B"), name: "S"), loanBuilder: .init(days: 3))))
		let passed = Shelf(book: Book(title: "passed"), name: "passed")
		let before = Book.builtCount
		describe("Library.mock, shelf passed", Library.mock(shelf: passed))
		print("books built for it:", Book.builtCount - before)
		let builder = Instantiator<Loan> { Loan(shelf: passed, days: 99) }
		describe("Library.mock, loan builder passed", Library.mock(loanBuilder: builder))
		describe("Library.mock, shelf passed and overridden", Library.mock(shelf: passed, safeDIOverrides: .init(shelf: .init(name: "overridden"))))
		"""# },
	)

	/// A public mock builds a loop of builders, and each override holds in every round.
	static let publicMockAboveLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Notebook: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, cover: Cover) {
			        self.pageBuilder = pageBuilder
			        self.cover = cover
			    }
			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Instantiated let cover: Cover
			}

			@Instantiable(generateMock: true)
			public final class Page: Instantiable {
			    public init(noteBuilder: Instantiator<Note>, stamp: Stamp, number: Int = 1) {
			        self.noteBuilder = noteBuilder
			        self.stamp = stamp
			        self.number = number
			    }
			    @Instantiated let noteBuilder: Instantiator<Note>
			    @Instantiated let stamp: Stamp
			    let number: Int
			}

			@Instantiable(generateMock: .public)
			public final class Note: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, stamp: Stamp, text: String = "note") {
			        self.pageBuilder = pageBuilder
			        self.stamp = stamp
			        self.text = text
			    }
			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Instantiated let stamp: Stamp
			    let text: String
			}

			@Instantiable
			public final class Cover: Instantiable {
			    public init(stamp: Stamp) {
			        self.stamp = stamp
			    }
			    @Instantiated let stamp: Stamp
			}

			@Instantiable
			public final class Stamp: Instantiable {
			    public init(ink: String = "black") {
			        self.ink = ink
			    }
			    let ink: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Notebook.mock", Notebook.mock(), rounds: 4)
		describe("Notebook.mock, page 7, its stamp red, cover's green", Notebook.mock(safeDIOverrides: .init(\#(order.arranged(#"pageBuilder: .init(stamp: .init(ink: "red"), number: 7)"#, #"cover: .init(stamp: .init(ink: "green"))"#)))), rounds: 4)
		describe("Note.mock", Note.mock(), rounds: 3)
		describe("Note.mock, text N, page 8", Note.mock(text: "N", safeDIOverrides: .init(pageBuilder: .init(number: 8))), rounds: 3)
		describe("Page.mock, note M", Page.mock(safeDIOverrides: .init(noteBuilder: .init(text: "M"))), rounds: 3)
		"""# },
	)

	/// A public mock builds a loop of thread-safe builders, and its overrides are read inside them.
	static let publicMockAboveThreadSafeLoopWithParts = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Harbor: Instantiable, Sendable {
			    public init(boatBuilder: SendableInstantiator<Boat>, flag: Flag) {
			        self.boatBuilder = boatBuilder
			        self.flag = flag
			    }
			    @Instantiated let boatBuilder: SendableInstantiator<Boat>
			    @Received let flag: Flag
			}

			@Instantiable
			public final class Boat: Instantiable, Sendable {
			    public init(sail: Sail, crewBuilder: SendableInstantiator<Crew>, flag: Flag, name: String = "boat") {
			        self.sail = sail
			        self.crewBuilder = crewBuilder
			        self.flag = flag
			        self.name = name
			    }
			    @Instantiated let sail: Sail
			    @Instantiated let crewBuilder: SendableInstantiator<Crew>
			    @Received let flag: Flag
			    let name: String
			}

			@Instantiable
			public final class Crew: Instantiable, Sendable {
			    public init(boatBuilder: SendableInstantiator<Boat>, sail: Sail, size: Int = 2) {
			        self.boatBuilder = boatBuilder
			        self.sail = sail
			        self.size = size
			    }
			    @Instantiated let boatBuilder: SendableInstantiator<Boat>
			    @Received let sail: Sail
			    let size: Int
			}

			@Instantiable
			public final class Sail: Instantiable, Sendable {
			    public init(color: String = "white") {
			        self.color = color
			    }
			    let color: String
			}

			@Instantiable
			public final class Flag: Instantiable, Sendable {
			    public init(country: String = "none") {
			        self.country = country
			    }
			    let country: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Harbor.mock", Harbor.mock(), rounds: 4)
		describe("Harbor.mock, boat B, its sail red, crew 5, flag F", Harbor.mock(safeDIOverrides: .init(flag: .init(country: "F"), boatBuilder: .init(sail: .init(color: "red"), crewBuilder: .init(size: 5), name: "B"))), rounds: 4)
		describe("Harbor.mock, flag passed", Harbor.mock(flag: Flag(country: "passed")), rounds: 2)
		"""# },
	)

	/// A public mock and an ordinary mock of one module build another module's library type.
	static let publicMockBuildsLibraryType = Self(
		modules: [
			Module(name: "Tools", dependencies: [], types: #"""
			@Instantiable(generateDependencyTree: true)
			public final class Drill: Instantiable {
			    public init(motor: Motor, bitBuilder: Instantiator<Bit>, name: String = "drill") {
			        self.motor = motor
			        self.bitBuilder = bitBuilder
			        self.name = name
			    }
			    @Instantiated let motor: Motor
			    @Instantiated let bitBuilder: Instantiator<Bit>
			    let name: String
			}

			@Instantiable
			public final class Motor: Instantiable {
			    public init(power: Int = 10) {
			        self.power = power
			    }
			    let power: Int
			}

			@Instantiable
			public final class Bit: Instantiable {
			    public init(motor: Motor, size: Int = 3) {
			        self.motor = motor
			        self.size = size
			    }
			    @Received let motor: Motor
			    let size: Int
			}
			"""#),
			Module(name: "Feature", dependencies: ["Tools"], types: #"""
			import Tools

			@Instantiable(generateMock: .public)
			public final class Garage: Instantiable {
			    public init(drill: Drill, name: String = "garage") {
			        self.drill = drill
			        self.name = name
			    }
			    @Instantiated let drill: Drill
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Shed: Instantiable {
			    public init(drillBuilder: Instantiator<Drill>, motor: Motor) {
			        self.drillBuilder = drillBuilder
			        self.motor = motor
			    }
			    @Instantiated let drillBuilder: Instantiator<Drill>
			    @Instantiated let motor: Motor
			}
			"""#),
		],
		program: { order in #"""
		describe("Garage.mock", Garage.mock())
		describe("Garage.mock, name G, drill D, motor 20, bit 4", Garage.mock(name: "G", safeDIOverrides: .init(drill: .init(motor: .init(power: 20), bitBuilder: .init(size: 4), name: "D"))))
		describe("Shed.mock", Shed.mock())
		describe("Shed.mock, drill's motor 30, motor 40", Shed.mock(safeDIOverrides: .init(\#(order.arranged(#"drillBuilder: .init(motor: .init(power: 30))"#, #"motor: .init(power: 40)"#)))))
		"""# },
	)

	/// A public mock takes a received value as a lazy wrapper, and a type beneath it reads the value itself.
	static let publicMockTakesLazyWrapper = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Porch: Instantiable {
			    public init(lamp: LazilyInstantiated<Lamp>, bench: Bench) {
			        self.lamp = lamp
			        self.bench = bench
			    }
			    @Received let lamp: LazilyInstantiated<Lamp>
			    @Instantiated let bench: Bench
			}

			@Instantiable
			public final class Bench: Instantiable {
			    public init(lamp: Lamp, chairBuilder: Instantiator<Chair>) {
			        self.lamp = lamp
			        self.chairBuilder = chairBuilder
			    }
			    @Received let lamp: Lamp
			    @Instantiated let chairBuilder: Instantiator<Chair>
			}

			@Instantiable
			public final class Chair: Instantiable {
			    public init(lamp: LazilyInstantiated<Lamp>) {
			        self.lamp = lamp
			    }
			    @Received let lamp: LazilyInstantiated<Lamp>
			}

			@Instantiable
			public final class Lamp: Instantiable {
			    public init(watts: Int = 40) {
			        self.watts = watts
			    }
			    let watts: Int
			}
			"""#),
		],
		program: { _ in #"""
		describe("Porch.mock", Porch.mock())
		describe("Porch.mock, lamp 60", Porch.mock(safeDIOverrides: .init(lamp: .init(watts: 60))))
		describe("Porch.mock, lamp passed", Porch.mock(lamp: LazilyInstantiated { Lamp(watts: 99) }))
		"""# },
	)

	/// A public mock builds a type by its hand-written mock method where another mock of the module does too.
	static let publicMockBuildsHandWrittenMock = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Tower: Instantiable {
			    public init(clock: Clock, bellBuilder: Instantiator<Bell>) {
			        self.clock = clock
			        self.bellBuilder = bellBuilder
			    }
			    @Instantiated let clock: Clock
			    @Instantiated let bellBuilder: Instantiator<Bell>
			}

			@Instantiable(generateMock: true)
			public final class Station: Instantiable {
			    public init(clock: Clock) {
			        self.clock = clock
			    }
			    @Instantiated let clock: Clock
			}

			@Instantiable
			public final class Bell: Instantiable {
			    public init(clock: Clock, tone: String = "low") {
			        self.clock = clock
			        self.tone = tone
			    }
			    @Received let clock: Clock
			    let tone: String
			}

			@Instantiable
			public final class Clock: Instantiable {
			    public init(battery: Battery, name: String = "clock") {
			        self.battery = battery
			        self.name = name
			    }
			    @Instantiated let battery: Battery
			    let name: String
			    #if DEBUG
			    public static func mock(battery: Battery, name: String = "mock clock") -> Clock {
			        Clock(battery: battery, name: "made by mock, " + name)
			    }
			    #endif
			}

			@Instantiable
			public final class Battery: Instantiable {
			    public init(charge: Int = 100) {
			        self.charge = charge
			    }
			    let charge: Int
			}
			"""#),
		],
		program: { _ in #"""
		describe("Tower.mock", Tower.mock())
		describe("Tower.mock, clock N, battery 7, bell high", Tower.mock(safeDIOverrides: .init(clock: .init(battery: .init(charge: 7), name: "N"), bellBuilder: .init(tone: "high"))))
		describe("Station.mock", Station.mock())
		describe("Station.mock, clock K", Station.mock(safeDIOverrides: .init(clock: .init(name: "K"))))
		"""# },
	)

	/// A public mock builds a type as an existential, an actor, and an erased builder's product.
	static let publicMockBuildsErasedTypesAndActor = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Handle: AnyObject {}

			@Instantiable(generateMock: .public)
			public final class Door: Instantiable {
			    public init(handle: any Handle, lock: Lock, keyBuilder: ErasedInstantiator<Key.ForwardedProperties, AnyObject>) {
			        self.handle = handle
			        self.lock = lock
			        self.keyBuilder = keyBuilder
			    }
			    @Instantiated let handle: any Handle
			    @Instantiated let lock: Lock
			    @Instantiated(fulfilledByType: "Key") let keyBuilder: ErasedInstantiator<Key.ForwardedProperties, AnyObject>
			}

			@Instantiable(fulfillingAdditionalTypes: [Handle.self])
			public final class BrassHandle: Handle, Instantiable {
			    public init(screw: Screw, metal: String = "brass") {
			        self.screw = screw
			        self.metal = metal
			    }
			    @Instantiated let screw: Screw
			    let metal: String
			}

			@Instantiable
			public final class Screw: Instantiable {
			    public init(length: Int = 2) {
			        self.length = length
			    }
			    let length: Int
			}

			@Instantiable
			public actor Lock: Instantiable {
			    public init(pins: Int = 5) {
			        self.pins = pins
			    }
			    let pins: Int
			}

			@Instantiable
			public final class Key: Instantiable {
			    public init(owner: String, lock: Lock) {
			        self.owner = owner
			        self.lock = lock
			    }
			    @Forwarded let owner: String
			    @Received let lock: Lock
			}
			"""#),
		],
		program: { order in #"""
		describe("Door.mock", Door.mock())
		describe("Door.mock, handle steel, screw 4, lock 9", Door.mock(safeDIOverrides: .init(\#(order.arranged(#"handle: .init(screw: .init(length: 4), metal: "steel")"#, #"lock: .init(pins: 9)"#)))))
		describe("Door.mock, handle custom", Door.mock(safeDIOverrides: .init(handle: .init(screw: .init(length: 6), { screw, _ in BrassHandle(screw: screw, metal: "custom") }))))
		"""# },
	)

	/// A public mock’s type receives a builder of a loop: the mock builds the loop unless the builder is passed, and the
	/// loop’s other type and a sibling read the builder too.
	static let publicMockReceivesMemberOfLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Relay: Instantiable {
			    public init(runnerBuilder: Instantiator<Runner>, coach: Coach) {
			        self.runnerBuilder = runnerBuilder
			        self.coach = coach
			    }
			    @Received let runnerBuilder: Instantiator<Runner>
			    @Instantiated let coach: Coach
			}

			@Instantiable
			public final class Coach: Instantiable {
			    public init(runnerBuilder: Instantiator<Runner>, voice: String = "loud") {
			        self.runnerBuilder = runnerBuilder
			        self.voice = voice
			    }
			    @Received let runnerBuilder: Instantiator<Runner>
			    let voice: String
			}

			@Instantiable
			public final class Runner: Instantiable {
			    public init(batonBuilder: Instantiator<Baton>, number: Int = 1) {
			        self.batonBuilder = batonBuilder
			        self.number = number
			    }
			    @Instantiated let batonBuilder: Instantiator<Baton>
			    let number: Int
			}

			@Instantiable
			public final class Baton: Instantiable {
			    public init(runnerBuilder: Instantiator<Runner>, color: String = "red") {
			        self.runnerBuilder = runnerBuilder
			        self.color = color
			    }
			    @Received let runnerBuilder: Instantiator<Runner>
			    let color: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Relay.mock", Relay.mock())
		describe("Relay.mock, runner 7, baton blue, coach quiet", Relay.mock(safeDIOverrides: .init(runnerBuilder: .init(batonBuilder: .init(color: "blue"), number: 7), coach: .init(voice: "quiet"))))
		let passed = Instantiator<Runner> { Runner(batonBuilder: Instantiator { fatalError() }, number: 99) }
		describe("Relay.mock, runner builder passed", Relay.mock(runnerBuilder: passed), rounds: 1)
		"""# },
	)

	/// A public mock of a type inside the loop whose builder it receives: `Page` builds both, and each `Note` builds a `Page`.
	static let publicMockInLoopReceivesBuilderOfItsLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Reader: Instantiable {
			    public init(noteBuilder: Instantiator<Note>, zoom: Int = 1) {
			        self.noteBuilder = noteBuilder
			        self.zoom = zoom
			    }
			    @Received let noteBuilder: Instantiator<Note>
			    let zoom: Int
			}

			@Instantiable(generateMock: .public)
			public final class Note: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, text: String = "empty") {
			        self.pageBuilder = pageBuilder
			        self.text = text
			    }
			    @Instantiated let pageBuilder: Instantiator<Page>
			    let text: String
			}

			@Instantiable(generateMock: .public)
			public final class Page: Instantiable {
			    public init(noteBuilder: Instantiator<Note>, readerBuilder: Instantiator<Reader>) {
			        self.noteBuilder = noteBuilder
			        self.readerBuilder = readerBuilder
			    }
			    @Instantiated let noteBuilder: Instantiator<Note>
			    @Instantiated let readerBuilder: Instantiator<Reader>
			}
			"""#),
		],
		program: { _ in #"""
		describe("Reader.mock, note set", Reader.mock(safeDIOverrides: .init(noteBuilder: .init(text: "set"))))
		let passed = Instantiator<Note> { Note(pageBuilder: Instantiator { Page.mock(safeDIOverrides: .init(noteBuilder: .init(text: "inner"))) }, text: "passed") }
		describe("Reader.mock, note builder passed, note set", Reader.mock(noteBuilder: passed, safeDIOverrides: .init(noteBuilder: .init(text: "set"))))
		"""# },
	)

	/// A public mock builds, inside a thread-safe builder and beside it, a type whose initializer takes an autoclosure.
	static let publicMockBuildsTypeThatTakesAutoclosure = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Studio: Instantiable, Sendable {
			    public init(canvasBuilder: SendableInstantiator<Canvas>, canvas: Canvas, limit: @autoclosure () -> Int = 7) {
			        self.canvasBuilder = canvasBuilder
			        self.canvas = canvas
			        self.limit = limit()
			    }
			    @Instantiated let canvasBuilder: SendableInstantiator<Canvas>
			    @Instantiated let canvas: Canvas
			    let limit: Int
			}

			@Instantiable
			public final class Canvas: Instantiable, Sendable {
			    public init(frame: Frame, title: @autoclosure () -> String = "untitled") {
			        self.frame = frame
			        self.title = title()
			    }
			    @Instantiated let frame: Frame
			    let title: String
			}

			@Instantiable
			public final class Frame: Instantiable, Sendable {
			    public init(width: Int = 2) {
			        self.width = width
			    }
			    let width: Int
			}
			"""#),
		],
		program: { order in #"""
		describe("Studio.mock", Studio.mock())
		describe("Studio.mock, limit 8, canvas A in the builder, canvas B beside it", Studio.mock(limit: { 8 }, safeDIOverrides: .init(\#(order.arranged(#"canvasBuilder: .init(title: { "A" })"#, #"canvas: .init(frame: .init(width: 5), title: { "B" })"#)))))
		"""# },
	)

	/// An override of a value declared by an existential’s typealias in a loop, where another type reads the value as its class.
	static let publicMockOverrideOfAliasedExistential = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Shining: AnyObject, Sendable {}

			public typealias AnyShining = any Shining

			@Instantiable(fulfillingAdditionalTypes: [Shining.self, AnyShining.self])
			public final class Lantern: Shining, Instantiable, @unchecked Sendable {
			    public init(wick: Wick, mark: String = "own") {
			        self.wick = wick
			        self.mark = mark
			    }
			    @Received public let wick: Wick
			    let mark: String
			}

			@Instantiable
			public final class Wick: Instantiable, @unchecked Sendable {
			    public init() {
			    }
			}

			public final class AnyAlley: Sendable {
			    public init(_ value: Alley) { self.value = value }
			    public let value: Alley
			}

			@Instantiable
			public final class Alley: Instantiable, @unchecked Sendable {
			    public init(bridgeBuilder: Instantiator<Bridge>) {
			        self.bridgeBuilder = bridgeBuilder
			    }
			    @Instantiated public let bridgeBuilder: Instantiator<Bridge>
			}

			@Instantiable
			public final class Bridge: Instantiable, @unchecked Sendable {
			    public init(wick: Wick, canalBuilder: Instantiator<Canal>, alley: Alley, reader: Reader) {
			        self.wick = wick
			        self.canalBuilder = canalBuilder
			        self.alley = alley
			        self.reader = reader
			    }
			    @Instantiated public let wick: Wick
			    @Instantiated public let canalBuilder: Instantiator<Canal>
			    @Instantiated public let alley: Alley
			    @Instantiated public let reader: Reader
			}

			@Instantiable
			public final class Canal: Instantiable, @unchecked Sendable {
			    public init(lantern: AnyShining, alley: Alley) {
			        self.lantern = lantern
			        self.alley = alley
			    }
			    @Instantiated public let lantern: AnyShining
			    @Instantiated public let alley: Alley
			}

			@Instantiable
			public final class Reader: Instantiable, @unchecked Sendable {
			    public init(lantern: AnyShining) {
			        self.lantern = lantern
			    }
			    @Received public let lantern: AnyShining
			}

			@Instantiable
			public final class Watchman: Instantiable, @unchecked Sendable {
			    public init(lantern: LazilyInstantiated<Lantern>) {
			        self.lantern = lantern
			    }
			    @Received public let lantern: LazilyInstantiated<Lantern>
			}

			@Instantiable(generateMock: .public)
			public final class Town: Instantiable, @unchecked Sendable {
			    public init(wick: Wick, anyAlleyBuilder: SendableErasedInstantiator<(), AnyAlley>, otherAlleyBuilder: Instantiator<Alley>, watchman: Watchman) {
			        self.wick = wick
			        self.anyAlleyBuilder = anyAlleyBuilder
			        self.otherAlleyBuilder = otherAlleyBuilder
			        self.watchman = watchman
			    }
			    @Instantiated public let wick: Wick
			    @Instantiated(fulfilledByType: "Alley", erasedToConcreteExistential: true) public let anyAlleyBuilder: SendableErasedInstantiator<(), AnyAlley>
			    @Instantiated public let otherAlleyBuilder: Instantiator<Alley>
			    @Instantiated public let watchman: Watchman
			}
			"""#),
		],
		program: { order in #"""
		describe("Town.mock", Town.mock(), rounds: 2)
		describe("Town.mock, lantern existential E, lantern class L", Town.mock(safeDIOverrides: .init(\#(order.arranged(#"lantern_AnyShining: .init(mark: "E")"#, #"lantern_Lantern: .init(mark: "L")"#)))), rounds: 2)
		describe("Town.mock, existential passed", Town.mock(lantern_AnyShining: Lantern(wick: Wick(), mark: "passed")), rounds: 2)
		describe("Town.mock, lazy lantern passed", Town.mock(lantern: LazilyInstantiated { Lantern(wick: Wick(), mark: "passed lazily") }), rounds: 2)
		"""# },
	)

	/// A public mock over a loop in which one label is an erased builder at one place and a lazy value at another.
	static let publicMockOverrideOfErasedBuilder = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable
			public final class Parcel: Instantiable, @unchecked Sendable {
			    public init(vanBuilder: Instantiator<Van>, mark: String = "own") {
			        self.vanBuilder = vanBuilder
			        self.mark = mark
			    }
			    @Instantiated public let vanBuilder: Instantiator<Van>
			    let mark: String
			}

			public final class AnyParcel: Sendable {
			    public init(_ value: Parcel) { self.value = value }
			    public let value: Parcel
			}

			@Instantiable
			public final class Van: Instantiable, @unchecked Sendable {
			    public init(bikeBuilder: Instantiator<Bike>, courierBuilder: Instantiator<Courier>) {
			        self.bikeBuilder = bikeBuilder
			        self.courierBuilder = courierBuilder
			    }
			    @Instantiated public let bikeBuilder: Instantiator<Bike>
			    @Instantiated public let courierBuilder: Instantiator<Courier>
			}

			@Instantiable
			public final class Bike: Instantiable, @unchecked Sendable {
			    public init(van: LazilyInstantiated<Van>) {
			        self.van = van
			    }
			    @Instantiated public let van: LazilyInstantiated<Van>
			}

			@Instantiable
			public final class Courier: Instantiable, @unchecked Sendable {
			    public init(parcel: ErasedInstantiator<(), AnyParcel>, van: LazilyInstantiated<Van>) {
			        self.parcel = parcel
			        self.van = van
			    }
			    @Instantiated(fulfilledByType: "Parcel", erasedToConcreteExistential: true) public let parcel: ErasedInstantiator<(), AnyParcel>
			    @Instantiated public let van: LazilyInstantiated<Van>
			}

			@Instantiable
			public final class Clerk: Instantiable, @unchecked Sendable {
			    public init(parcel: ErasedInstantiator<(), AnyParcel>) {
			        self.parcel = parcel
			    }
			    @Received public let parcel: ErasedInstantiator<(), AnyParcel>
			}

			@Instantiable
			public final class Sorter: Instantiable, @unchecked Sendable {
			    public init(parcel: LazilyInstantiated<Parcel>) {
			        self.parcel = parcel
			    }
			    @Received public let parcel: LazilyInstantiated<Parcel>
			}

			@Instantiable(generateMock: .public)
			public final class Depot: Instantiable, @unchecked Sendable {
			    public init(officeBuilder: Instantiator<Office>) {
			        self.officeBuilder = officeBuilder
			    }
			    @Instantiated public let officeBuilder: Instantiator<Office>
			}

			@Instantiable
			public final class Office: Instantiable, @unchecked Sendable {
			    public init(van: SendableLazilyInstantiated<Van>, otherVanBuilder: Instantiator<Van>, clerkBuilder: Instantiator<Clerk>, sorter: Sorter) {
			        self.van = van
			        self.otherVanBuilder = otherVanBuilder
			        self.clerkBuilder = clerkBuilder
			        self.sorter = sorter
			    }
			    @Instantiated public let van: SendableLazilyInstantiated<Van>
			    @Instantiated public let otherVanBuilder: Instantiator<Van>
			    @Instantiated public let clerkBuilder: Instantiator<Clerk>
			    @Instantiated public let sorter: Sorter
			}
			"""#),
		],
		program: { order in #"""
		extension SendableLazilyInstantiated: Opened { func opened() -> Any { instance } }
		describe("Depot.mock", Depot.mock(), rounds: 3)
		describe("Depot.mock, erased parcel E, lazy parcel L", Depot.mock(safeDIOverrides: .init(\#(order.arranged(#"parcel_AnyParcel: .init(mark: "E")"#, #"parcel_Parcel: .init(mark: "L")"#)))), rounds: 3)
		describe("Depot.mock, lazy parcel passed", Depot.mock(parcel: LazilyInstantiated { Parcel(vanBuilder: Instantiator { fatalError() }, mark: "passed") }), rounds: 2)
		"""# },
	)

	/// A public mock over a loop back to itself, in which one label is received in two forms.
	static let publicMockTakesTwoValuesOfOneLabel = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Growing: AnyObject, Sendable {}

			public final class AnyBranch: Sendable {
			    public init(_ value: Branch) { self.value = value }
			    public let value: Branch
			}

			public final class AnyCutting: Sendable {
			    public init(_ value: Cutting) { self.value = value }
			    public let value: Cutting
			}

			public final class AnyIvy: Sendable {
			    public init(_ value: Ivy) { self.value = value }
			    public let value: Ivy
			}

			@Instantiable(fulfillingAdditionalTypes: [Growing.self], generateMock: .public)
			public final class Ivy: Growing, Instantiable, @unchecked Sendable {
			    public init(anyBranchBuilder: ErasedInstantiator<(), AnyBranch>, trellis: Trellis, mark: String = "own") {
			        self.anyBranchBuilder = anyBranchBuilder
			        self.trellis = trellis
			        self.mark = mark
			    }
			    @Instantiated(fulfilledByType: "Branch", erasedToConcreteExistential: true) public let anyBranchBuilder: ErasedInstantiator<(), AnyBranch>
			    @Instantiated public let trellis: Trellis
			    let mark: String
			}

			@Instantiable
			public final class Branch: Instantiable, @unchecked Sendable {
			    public init(anyCuttingBuilder: ErasedInstantiator<(), AnyCutting>, plant: LazilyInstantiated<any Growing>?) {
			        self.anyCuttingBuilder = anyCuttingBuilder
			        self.plant = plant
			    }
			    @Instantiated(fulfilledByType: "Cutting", erasedToConcreteExistential: true) public let anyCuttingBuilder: ErasedInstantiator<(), AnyCutting>
			    @Received(onlyIfAvailable: true) public let plant: LazilyInstantiated<any Growing>?
			}

			@Instantiable
			public final class Cutting: Instantiable, @unchecked Sendable {
			    public init(anyIvyBuilder: ErasedInstantiator<(), AnyIvy>) {
			        self.anyIvyBuilder = anyIvyBuilder
			    }
			    @Instantiated(fulfilledByType: "Ivy", erasedToConcreteExistential: true) public let anyIvyBuilder: ErasedInstantiator<(), AnyIvy>
			}

			@Instantiable
			public final class Trellis: Instantiable, @unchecked Sendable {
			    public init(plant: Instantiator<Ivy>) {
			        self.plant = plant
			    }
			    @Received public let plant: Instantiator<Ivy>
			}

			@Instantiable
			public final class Garden: Instantiable, @unchecked Sendable {
			    public init(plot: Plot, plant: SendableInstantiator<Ivy>) {
			        self.plot = plot
			        self.plant = plant
			    }
			    @Instantiated public let plot: Plot
			    @Instantiated public let plant: SendableInstantiator<Ivy>
			}

			@Instantiable
			public final class Plot: Instantiable, @unchecked Sendable {
			    public init(ivy: SendableLazilyInstantiated<Ivy>, plant: LazilyInstantiated<any Growing>) {
			        self.ivy = ivy
			        self.plant = plant
			    }
			    @Instantiated public let ivy: SendableLazilyInstantiated<Ivy>
			    @Instantiated public let plant: LazilyInstantiated<any Growing>
			}
			"""#),
		],
		program: { _ in #"""
		describe("Ivy.mock", Ivy.mock(), rounds: 2)
		describe("Ivy.mock, mark M, plant P", Ivy.mock(mark: "M", safeDIOverrides: .init(plant: .init(mark: "P"))), rounds: 2)
		let passed = Ivy.mock(mark: "passed")
		describe("Ivy.mock, plant passed", Ivy.mock(plant: Instantiator { passed }), rounds: 1)
		describe("Ivy.mock, lazy plant passed", Ivy.mock(plant_Growing: LazilyInstantiated { passed }), rounds: 1)
		"""# },
	)

	/// all2-2311 of the lost overrides: a mock whose own value `leaf` is a builder offers the plain value that a type beneath
	/// it receives only if available, and hands it to nothing.
	static let mockOffersValueBesideBuilderOfItsLabel = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class AnyBough: Sendable {
			    public init(_ value: Bough) { self.value = value }
			    public let value: Bough
			}

			public final class AnyCane: Sendable {
			    public init(_ value: Cane) { self.value = value }
			    public let value: Cane
			}

			public final class AnyOrchard: Sendable {
			    public init(_ value: Orchard) { self.value = value }
			    public let value: Orchard
			}

			@Instantiable(generateMock: true)
			public final class Orchard: Instantiable, @unchecked Sendable {
			    public init(anyBoughBuilder: ErasedInstantiator<(), AnyBough>, anyCaneBuilder: ErasedInstantiator<(), AnyCane>, pickerBuilder: Instantiator<Picker>, mark: String = "own") {
			        self.anyBoughBuilder = anyBoughBuilder
			        self.anyCaneBuilder = anyCaneBuilder
			        self.pickerBuilder = pickerBuilder
			        self.mark = mark
			    }
			    @Instantiated(fulfilledByType: "Bough", erasedToConcreteExistential: true) public let anyBoughBuilder: ErasedInstantiator<(), AnyBough>
			    @Instantiated(fulfilledByType: "Cane", erasedToConcreteExistential: true) public let anyCaneBuilder: ErasedInstantiator<(), AnyCane>
			    @Instantiated public let pickerBuilder: Instantiator<Picker>
			    let mark: String
			}

			@Instantiable
			public final class Bough: Instantiable, @unchecked Sendable {
			    public init(orchard: Orchard, leaf: Orchard?) {
			        self.orchard = orchard
			        self.leaf = leaf
			    }
			    @Instantiated public let orchard: Orchard
			    @Received(onlyIfAvailable: true) public let leaf: Orchard?
			}

			@Instantiable
			public final class Cane: Instantiable, @unchecked Sendable {
			    public init(orchard: Orchard) {
			        self.orchard = orchard
			    }
			    @Instantiated public let orchard: Orchard
			}

			@Instantiable
			public final class Picker: Instantiable, @unchecked Sendable {
			    public init(leaf: Instantiator<Orchard>) {
			        self.leaf = leaf
			    }
			    @Received public let leaf: Instantiator<Orchard>
			}

			@Instantiable
			public final class Estate: Instantiable, @unchecked Sendable {
			    public init(fieldBuilder: Instantiator<Field>, leaf: SendableErasedInstantiator<(), AnyOrchard>) {
			        self.fieldBuilder = fieldBuilder
			        self.leaf = leaf
			    }
			    @Instantiated public let fieldBuilder: Instantiator<Field>
			    @Instantiated(fulfilledByType: "Orchard", erasedToConcreteExistential: true) public let leaf: SendableErasedInstantiator<(), AnyOrchard>
			}

			@Instantiable
			public final class Field: Instantiable, @unchecked Sendable {
			    public init(anyOrchardBuilder: ErasedInstantiator<(), AnyOrchard>, leaf: Instantiator<Orchard>) {
			        self.anyOrchardBuilder = anyOrchardBuilder
			        self.leaf = leaf
			    }
			    @Instantiated(fulfilledByType: "Orchard", erasedToConcreteExistential: true) public let anyOrchardBuilder: ErasedInstantiator<(), AnyOrchard>
			    @Instantiated public let leaf: Instantiator<Orchard>
			}
			"""#),
		],
		program: { _ in #"""
		let passed = Orchard.mock(mark: "passed")
		describe("Orchard.mock, leaf Orchard passed", Orchard.mock(safeDIOverrides: .init(leaf_Orchard: passed)), rounds: 2)
		"""# },
	)

	/// A mock whose own value `leaf` is a builder offers the plain `leaf` that `Bough` receives only if available, which
	/// nothing reads, and the `tag` that `Bough` receives beside it.
	static let mockOffersValueNothingReadsBesideOneRead = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: true)
			public final class Orchard: Instantiable {
			    public init(boughBuilder: Instantiator<Bough>, pickerBuilder: Instantiator<Picker>, mark: String = "own") {
			        self.boughBuilder = boughBuilder
			        self.pickerBuilder = pickerBuilder
			        self.mark = mark
			    }
			    @Instantiated public let boughBuilder: Instantiator<Bough>
			    @Instantiated public let pickerBuilder: Instantiator<Picker>
			    let mark: String
			}

			@Instantiable
			public final class Bough: Instantiable {
			    public init(orchard: Orchard, leaf: Orchard?, tag: Tag?) {
			        self.orchard = orchard
			        self.leaf = leaf
			        self.tag = tag
			    }
			    @Instantiated public let orchard: Orchard
			    @Received(onlyIfAvailable: true) public let leaf: Orchard?
			    @Received(onlyIfAvailable: true) public let tag: Tag?
			}

			@Instantiable
			public final class Picker: Instantiable {
			    public init(leaf: Instantiator<Orchard>) {
			        self.leaf = leaf
			    }
			    @Received public let leaf: Instantiator<Orchard>
			}

			public final class Tag: Sendable {
			    public init(_ name: String) { self.name = name }
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Orchard.mock", Orchard.mock(), rounds: 1)
		describe("Orchard.mock, tag T", Orchard.mock(safeDIOverrides: .init(tag: Tag("T"))), rounds: 1)
		"""# },
	)

	/// A mock whose builder `leaf` hides the plain `leaf` from `Reader`, which receives it only if available, while `Basket`,
	/// beside that builder, declares it as `attribute` and `type` say.
	/// - Parameters:
	///   - receivedType: What `Reader` receives, without its question mark.
	///   - argument: What the program calls `mock()` with.
	static func mockTakesValueForBasket(declaring attribute: String, type: String, whileReaderReceives receivedType: String = "Tag", passing argument: String) -> Self {
		mockWhoseBuilderHidesValue(
			receivedAs: receivedType,
			fromBuilder: "Instantiator",
			basket: #"""
			    public init(leaf: \#(type)) {
			        self.leaf = leaf
			    }
			    \#(attribute) public let leaf: \#(type)
			"""#,
			program: #"""
			describe("basket", Screen.mock(\#(argument)).basket)
			"""#,
		)
	}

	/// The same mock where `Basket` declares nothing, so nothing reads the plain `leaf`. The program prints whether
	/// `SafeDIOverrides.init` takes the value.
	static func mockOfValueNothingReads(receivedAs receivedType: String, fromBuilder builder: String, beside: BesideUnreadValue = .nothing) -> Self {
		mockWhoseBuilderHidesValue(
			receivedAs: receivedType,
			fromBuilder: builder,
			leafBuildsItself: beside == .loopOfLeaf,
			basket: beside.basket,
			program: #"""
			print("offers a Tag:", "\(type(of: Screen.SafeDIOverrides.init))".contains("Tag"))
			"""#,
		)
	}

	/// What the mock of `mockOfValueNothingReads(receivedAs:fromBuilder:beside:)` holds beside the value.
	enum BesideUnreadValue: CaseIterable {
		case nothing
		/// `Basket` holds a `Leaf` too.
		case secondLeaf
		/// `Basket` builds itself again.
		case loopOfBasket
		/// `Leaf`, the type of the builder that hides the value, builds itself again.
		case loopOfLeaf

		/// What `Basket` declares.
		fileprivate var basket: String {
			switch self {
			case .nothing, .loopOfLeaf:
				"    public init() {}"
			case .secondLeaf:
				#"""
				    public init(basketRow: Leaf) { self.basketRow = basketRow }
				    @Instantiated public let basketRow: Leaf
				"""#
			case .loopOfBasket:
				#"""
				    public init(basketBuilder: Instantiator<Basket>) { self.basketBuilder = basketBuilder }
				    @Instantiated public let basketBuilder: Instantiator<Basket>
				"""#
			}
		}
	}

	private static func mockWhoseBuilderHidesValue(receivedAs receivedType: String, fromBuilder builder: String, leafBuildsItself: Bool = false, basket: String, program: String) -> Self {
		Self(
			modules: [
				Module(name: "Feature", dependencies: [], types: #"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(leafRow: Leaf, basket: Basket) {
				        self.leafRow = leafRow
				        self.basket = basket
				    }
				    @Instantiated public let leafRow: Leaf
				    @Instantiated public let basket: Basket
				}

				@Instantiable
				public final class Leaf: Instantiable {
				    public init(reader: Reader\#(leafBuildsItself ? ", leafAgainBuilder: Instantiator<Leaf>" : "")) {
				        self.reader = reader\#(leafBuildsItself ? "; self.leafAgainBuilder = leafAgainBuilder" : "")
				    }
				    @Instantiated public let reader: Reader
				    \#(leafBuildsItself ? "@Instantiated public let leafAgainBuilder: Instantiator<Leaf>" : "")
				}

				@Instantiable
				public final class Reader: Instantiable {
				    public init(leaf: \#(receivedType)?, sub: Sub) {
				        self.leaf = leaf
				        self.sub = sub
				    }
				    @Received(onlyIfAvailable: true) public let leaf: \#(receivedType)?
				    @Instantiated public let sub: Sub
				}

				@Instantiable
				public final class Sub: Instantiable {
				    public init(leaf: \#(builder)<Leaf>) {
				        self.leaf = leaf
				    }
				    @Received public let leaf: \#(builder)<Leaf>
				}

				@Instantiable
				public final class Basket: Instantiable {
				\#(basket)
				}

				public final class Tag: Sendable {
				    public init(_ name: String) { self.name = name }
				    let name: String
				}
				"""#),
			],
			program: { _ in program },
		)
	}

	/// dflt2-325 of the lost overrides: the type that receives the plain value stands beneath thread-safe builders.
	static let mockOffersValueBesideThreadSafeBuilderOfItsLabel = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class AnyFern: Sendable {
			    public init(_ value: Fern) { self.value = value }
			    public let value: Fern
			}

			public final class AnyTray: Sendable {
			    public init(_ value: Tray) { self.value = value }
			    public let value: Tray
			}

			public final class AnyCrate: Sendable {
			    public init(_ value: Crate) { self.value = value }
			    public let value: Crate
			}

			@Instantiable
			public final class Fern: Instantiable, @unchecked Sendable {
			    public init(potBuilder: Instantiator<Pot>, mark: String = "own") {
			        self.potBuilder = potBuilder
			        self.mark = mark
			    }
			    @Instantiated public let potBuilder: Instantiator<Pot>
			    let mark: String
			}

			@Instantiable(generateMock: true)
			public final class Pot: Instantiable, @unchecked Sendable {
			    public init(anyTrayBuilder: ErasedInstantiator<(), AnyTray>, mark: String = "own") {
			        self.anyTrayBuilder = anyTrayBuilder
			        self.mark = mark
			    }
			    @Instantiated(fulfilledByType: "Tray", erasedToConcreteExistential: true) public let anyTrayBuilder: ErasedInstantiator<(), AnyTray>
			    let mark: String
			}

			@Instantiable
			public final class Tray: Instantiable, @unchecked Sendable {
			    public init(anyCrateBuilder: ErasedInstantiator<(), AnyCrate>, potBuilder: SendableInstantiator<Pot>, tenderBuilder: Instantiator<Tender>, leaf: SendableErasedInstantiator<(), AnyFern>) {
			        self.anyCrateBuilder = anyCrateBuilder
			        self.potBuilder = potBuilder
			        self.tenderBuilder = tenderBuilder
			        self.leaf = leaf
			    }
			    @Instantiated(fulfilledByType: "Crate", erasedToConcreteExistential: true) public let anyCrateBuilder: ErasedInstantiator<(), AnyCrate>
			    @Instantiated public let potBuilder: SendableInstantiator<Pot>
			    @Instantiated public let tenderBuilder: Instantiator<Tender>
			    @Received public let leaf: SendableErasedInstantiator<(), AnyFern>
			}

			@Instantiable
			public final class Crate: Instantiable, @unchecked Sendable {
			    public init(potBuilder: SendableInstantiator<Pot>) {
			        self.potBuilder = potBuilder
			    }
			    @Instantiated public let potBuilder: SendableInstantiator<Pot>
			}

			@Instantiable
			public final class Tender: Instantiable, @unchecked Sendable {
			    public init(leaf: LazilyInstantiated<Fern>?) {
			        self.leaf = leaf
			    }
			    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Fern>?
			}

			@Instantiable
			public final class Nursery: Instantiable, @unchecked Sendable {
			    public init(leaf: SendableErasedInstantiator<(), AnyFern>, pot: SendableLazilyInstantiated<Pot>, tray: SendableLazilyInstantiated<Tray>) {
			        self.leaf = leaf
			        self.pot = pot
			        self.tray = tray
			    }
			    @Instantiated(fulfilledByType: "Fern", erasedToConcreteExistential: true) public let leaf: SendableErasedInstantiator<(), AnyFern>
			    @Instantiated public let pot: SendableLazilyInstantiated<Pot>
			    @Instantiated public let tray: SendableLazilyInstantiated<Tray>
			}
			"""#),
		],
		program: { _ in #"""
		let passed = Fern(potBuilder: Instantiator { Pot.mock() }, mark: "passed")
		describe("Pot.mock, leaf Fern passed", Pot.mock(safeDIOverrides: .init(leaf_Fern: passed)), rounds: 2)
		"""# },
	)

	/// An ordinary mock's type builds itself again through a thread-safe builder and holds a value nothing provides, beside
	/// an unrelated public mock.
	static let ownThreadSafeLoopBesideUnrelatedPublicMock = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Tag: Sendable {}

			public struct Ribbon: Tag {
			    let color: String
			}

			@Instantiable(generateMock: true)
			public final class Page: Instantiable {
			    public init(tag: (any Tag)?, pageBuilder: SendableInstantiator<Page>) {
			        self.tag = tag
			        self.pageBuilder = pageBuilder
			    }
			    @Instantiated(onlyIfAvailable: true) let tag: (any Tag)?
			    @Received let pageBuilder: SendableInstantiator<Page>
			}

			@Instantiable(generateMock: .public)
			public final class Clock: Instantiable {
			    public init() {}
			}
			"""#),
		],
		program: { _ in #"""
		describe("Page.mock", Page.mock())
		describe("Page.mock, tag red", Page.mock(safeDIOverrides: .init(tag: Ribbon(color: "red"))))
		"""# },
	)

	/// A public mock over a loop of `Bay`, `Dock` and `Crane`, in which `Bay` needs an `Engine` that `mock()` asks for. What
	/// the mock publishes with `engine` holds the builders `Bay` declares before it.
	static let publicMockOverLoopAsksForValueDeclaredAfterBuilder = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public final class Engine {
			    public init(power: Int) {
			        self.power = power
			    }
			    let power: Int
			}

			@Instantiable(generateMock: .public)
			public final class Harbor: Instantiable {
			    public init(northCrane: Crane, southDock: Dock) {
			        self.northCrane = northCrane
			        self.southDock = southDock
			    }
			    @Instantiated let northCrane: Crane
			    @Instantiated let southDock: Dock
			}

			@Instantiable
			public final class Crane: Instantiable {
			    public init(bayBuilder: Instantiator<Bay>) {
			        self.bayBuilder = bayBuilder
			    }
			    @Instantiated let bayBuilder: Instantiator<Bay>
			}

			@Instantiable
			public final class Bay: Instantiable {
			    public init(engine: Engine, hookBuilder: Instantiator<Hook>, dockBuilder: Instantiator<Dock>) {
			        self.engine = engine
			        self.hookBuilder = hookBuilder
			        self.dockBuilder = dockBuilder
			    }
			    @Instantiated let engine: Engine
			    @Instantiated let hookBuilder: Instantiator<Hook>
			    @Instantiated let dockBuilder: Instantiator<Dock>
			}

			@Instantiable
			public final class Dock: Instantiable {
			    public init(crane: LazilyInstantiated<Crane>) {
			        self.crane = crane
			    }
			    @Instantiated let crane: LazilyInstantiated<Crane>
			}

			@Instantiable
			public final class Hook: Instantiable {
			    public init() {}
			}
			"""#),
		],
		program: { _ in #"""
		describe("Harbor.mock", Harbor.mock(engineBuilder: { Engine(power: 4) }), rounds: 2)
		"""# },
	)

	/// A public mock builds `lamp` as a builder and as a value, and passes `nil` for the value to `Probe`, since `Gauge` above
	/// it requires the builder. So only `dial` asks for the value to be built before it.
	static let publicMockPassesNilToTypeBuiltBeforeValue = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    public init(gauge: Gauge, dial: Dial) {
			        self.gauge = gauge
			        self.dial = dial
			    }
			    @Instantiated let gauge: Gauge
			    @Instantiated let dial: Dial
			}

			@Instantiable
			public final class Gauge: Instantiable {
			    public init(lamp: Instantiator<Lamp>, probe: Probe, name: String = "gauge") {
			        self.lamp = lamp
			        self.probe = probe
			        self.name = name
			    }
			    @Received let lamp: Instantiator<Lamp>
			    @Instantiated let probe: Probe
			    let name: String
			}

			@Instantiable
			public final class Probe: Instantiable {
			    public init(lamp: Lamp?) {
			        self.lamp = lamp
			    }
			    @Received(onlyIfAvailable: true) let lamp: Lamp?
			}

			@Instantiable
			public final class Dial: Instantiable {
			    public init(lamp: Lamp) {
			        self.lamp = lamp
			    }
			    @Received let lamp: Lamp
			}

			@Instantiable
			public final class Lamp: Instantiable {
			    public init(watts: Int = 1) {
			        self.watts = watts
			    }
			    let watts: Int
			}
			"""#),
		],
		program: { order in #"""
		describe("Screen.mock", Screen.mock())
		describe("Screen.mock, gauge G, lamp 5", Screen.mock(safeDIOverrides: .init(\#(order.arranged(#"gauge: .init(name: "G")"#, #"lamp_Lamp: .init(watts: 5)"#)))))
		"""# },
	)
}
