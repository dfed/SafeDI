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

@testable import SafeDIToolTestSupport

/// Apps whose mocks call another module’s public mock (`generateMock: .public`), because the module can’t reach the
/// initializer of the type. The tests of `SafeDIToolMockCallsPublicMockReleasedValueTests` compare them with published
/// SafeDI 2.4.6.
extension MockLibraryTypesApplication {
	/// `Garden`, a type of a loop of builders, builds `Tag` for itself and hands another `Tag` to the public mock of
	/// another module’s `Shelf`, which holds one. Random app 200110 has this shape.
	static let mockBuildsTypeItAlsoFillsPlaceWith = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled, width: Int = 1) {
			        self.label = label
			        self.width = width
			    }
			    @Instantiated let label: any Labeled
			    let width: Int
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(gardenBuilder: Instantiator<Garden>, name: String = "home") {
			        self.gardenBuilder = gardenBuilder
			        self.name = name
			    }
			    @Instantiated let gardenBuilder: Instantiator<Garden>
			    let name: String
			}

			@Instantiable
			public final class Garden: Instantiable {
			    public init(tag: Tag, shelf: Shelf, name: String = "garden") {
			        self.tag = tag
			        self.shelf = shelf
			        self.name = name
			    }
			    @Instantiated let tag: Tag
			    @Instantiated let shelf: Shelf
			    let name: String
			}

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(gardenBuilder: Instantiator<Garden>, ink: Ink, text: String = "tag") {
			        self.gardenBuilder = gardenBuilder
			        self.ink = ink
			        self.text = text
			    }
			    @Instantiated let gardenBuilder: Instantiator<Garden>
			    @Instantiated let ink: Ink
			    let text: String
			}

			@Instantiable
			public final class Ink: Instantiable {
			    public init(color: String = "black") {
			        self.color = color
			    }
			    let color: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Home.mock", Home.mock(), rounds: 2)
		describe("Home.mock, garden G, tag T, its ink red, shelf 5", Home.mock(safeDIOverrides: .init(gardenBuilder: .init(\#(order.arranged(#"tag: .init(ink: .init(color: "red"), text: "T")"#, "shelf: { label in Shelf(label: label(), width: 5) }")), name: "G"))), rounds: 2)
		describe("Home.mock, custom tag", Home.mock(safeDIOverrides: .init(gardenBuilder: .init(tag: .init({ gardenBuilder, ink, text in Tag(gardenBuilder: gardenBuilder, ink: ink, text: text + " custom") })))), rounds: 2)
		"""# },
	)

	/// Only the public mock of another module’s `Ledger` reads the `engine` that nothing above it provides, from a loop and
	/// from a type that builds an engine of its own. Random app 200619 has this shape.
	static let onlyCalledPublicMockReadsValueNobodyProvides = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable
			public final class Engine: Instantiable, Sendable {
			    public init(power: Int = 1) {
			        self.power = power
			    }
			    public let power: Int
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Ledger: Instantiable {
			    init(engine: SendableLazilyInstantiated<Engine>?, page: Page, title: String = "ledger") {
			        self.engine = engine
			        self.page = page
			        self.title = title
			    }
			    @Received(onlyIfAvailable: true) let engine: SendableLazilyInstantiated<Engine>?
			    @Instantiated let page: Page
			    let title: String
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(number: Int = 1) {
			        self.number = number
			    }
			    let number: Int
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: true)
			public final class Office: Instantiable {
			    public init(plannerBuilder: Instantiator<Planner>, panel: Panel) {
			        self.plannerBuilder = plannerBuilder
			        self.panel = panel
			    }
			    @Instantiated let plannerBuilder: Instantiator<Planner>
			    @Instantiated let panel: Panel
			}

			@Instantiable
			public final class Planner: Instantiable {
			    public init(plannerBuilder: Instantiator<Planner>, ledger: Ledger, readerBuilder: Instantiator<Reader>) {
			        self.plannerBuilder = plannerBuilder
			        self.ledger = ledger
			        self.readerBuilder = readerBuilder
			    }
			    @Instantiated let plannerBuilder: Instantiator<Planner>
			    @Instantiated let ledger: Ledger
			    @Instantiated let readerBuilder: Instantiator<Reader>
			}

			@Instantiable
			public final class Panel: Instantiable {
			    public init(engine: SendableLazilyInstantiated<Engine>, readerBuilder: SendableInstantiator<Reader>) {
			        self.engine = engine
			        self.readerBuilder = readerBuilder
			    }
			    @Instantiated let engine: SendableLazilyInstantiated<Engine>
			    @Instantiated let readerBuilder: SendableInstantiator<Reader>
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(ledgerBuilder: Instantiator<Ledger>, name: String = "reader") {
			        self.ledgerBuilder = ledgerBuilder
			        self.name = name
			    }
			    @Instantiated let ledgerBuilder: Instantiator<Ledger>
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		extension SendableLazilyInstantiated: Opened { func opened() -> Any { instance } }
		describe("Office.mock", Office.mock())
		describe("Office.mock, engine 8", Office.mock(safeDIOverrides: .init(engine: Engine(power: 8))))
		describe("Office.mock, planner’s page 7", Office.mock(safeDIOverrides: .init(plannerBuilder: .init(ledger: .init(page: .init(number: 7))))))
		describe("Office.mock, panel’s engine 9, reader R, its page 6", Office.mock(safeDIOverrides: .init(panel: .init(engine: .init(power: 9), readerBuilder: .init(ledgerBuilder: { .init(page: .init(number: 6)) }, name: "R")))))
		"""# },
	)

	/// The public mock of `Lobby` hands `Quill`, a type that builds itself anew through a thread-safe builder, to the public
	/// mock of another module’s `Screen`, and takes a builder to use in its place. Random app 100283 has this shape.
	static let publicMockTakesBuilderInPlaceOfFill = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Writing {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(writerBuilder: ErasedInstantiator<(), any Writing>, lamp: Lamp, frame: Frame) {
			        self.writerBuilder = writerBuilder
			        self.lamp = lamp
			        self.frame = frame
			    }
			    @Instantiated(fulfilledByType: "Quill") let writerBuilder: ErasedInstantiator<(), any Writing>
			    @Received let lamp: Lamp
			    @Instantiated let frame: Frame
			}

			@Instantiable
			public final class Frame: Instantiable {
			    public init(size: Int = 1) {
			        self.size = size
			    }
			    public let size: Int
			}

			@Instantiable
			public final class Lamp: Instantiable {
			    public init(watts: Int = 40) {
			        self.watts = watts
			    }
			    public let watts: Int
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: .public)
			public final class Lobby: Instantiable {
			    public init(lamp: Lamp, screen: Screen) {
			        self.lamp = lamp
			        self.screen = screen
			    }
			    @Instantiated let lamp: Lamp
			    @Instantiated let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Writing.self])
			public final class Quill: Instantiable, Writing, Sendable {
			    public init(quillBuilder: SendableInstantiator<Quill>, tip: String = "fine") {
			        self.quillBuilder = quillBuilder
			        self.tip = tip
			    }
			    @Instantiated let quillBuilder: SendableInstantiator<Quill>
			    let tip: String
			}

			public final class Pencil: Writing {
			    public init() {}
			}
			"""#),
		],
		program: { _ in #"""
		describe("Lobby.mock", Lobby.mock())
		describe("Lobby.mock, pencil passed", Lobby.mock(quill_WritingBuilder: { Pencil() }))
		describe("Lobby.mock, pencil passed, frame 7, lamp 60", Lobby.mock(quill_WritingBuilder: { Pencil() }, safeDIOverrides: .init(lamp: .init(watts: 60), screen: .init(frame: .init(size: 7)))))
		"""# },
	)

	/// The public mock of `Station` can’t build the `Signal` that another module’s `Mixer` holds, so it takes a builder of it
	/// and hands it on through `Track` to the public mock of `Mixer`, which stands in a loop. Random app 200876 has this shape.
	static let publicMockHandsOnPlaceOfCalledPublicMock = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Signal: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Mixer: Instantiable {
			    init(signal: (any Signal)?, volume: Int, mixerBuilder: SendableInstantiator<Mixer>, channel: String) {
			        self.signal = signal
			        self.volume = volume
			        self.mixerBuilder = mixerBuilder
			        self.channel = channel
			    }
			    @Instantiated(onlyIfAvailable: true) let signal: (any Signal)?
			    @Received let volume: Int
			    @Received let mixerBuilder: SendableInstantiator<Mixer>
			    @Forwarded let channel: String
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: .public)
			public final class Station: Instantiable {
			    public init(track: LazilyInstantiated<Track>, name: String = "station") {
			        self.track = track
			        self.name = name
			    }
			    @Instantiated let track: LazilyInstantiated<Track>
			    let name: String
			}

			@Instantiable
			public final class Track: Instantiable {
			    public init(takeBuilder: Instantiator<Take>, title: String = "track") {
			        self.takeBuilder = takeBuilder
			        self.title = title
			    }
			    @Instantiated let takeBuilder: Instantiator<Take>
			    let title: String
			}

			@Instantiable
			public final class Take: Instantiable {
			    public init(volume: Int, mixerBuilder: SendableInstantiator<Mixer>, note: String = "take") {
			        self.volume = volume
			        self.mixerBuilder = mixerBuilder
			        self.note = note
			    }
			    @Forwarded let volume: Int
			    @Instantiated let mixerBuilder: SendableInstantiator<Mixer>
			    let note: String
			}

			public final class Tone: Signal {
			    public init() {}
			}
			"""#),
		],
		program: { _ in #"""
		func mixers(_ title: String, _ station: Station) {
		    let first = station.track.instance.takeBuilder.instantiate(5).mixerBuilder.instantiate("left")
		    let second = first.mixerBuilder.instantiate("right")
		    print("\(title): \(station.name) \(station.track.instance.title) \(station.track.instance.takeBuilder.instantiate(5).note)", [first, second].map { "\($0.channel) \($0.volume) \($0.signal.map { "\(type(of: $0))" } ?? "nil")" })
		}
		mixers("Station.mock", Station.mock())
		mixers("Station.mock, tone passed", Station.mock(signalOptionalSendableBuilder: { Tone() }))
		mixers("Station.mock, tone passed, track T, note N", Station.mock(name: "S", signalOptionalSendableBuilder: { Tone() }, safeDIOverrides: .init(track: .init(takeBuilder: .init(note: "N"), title: "T"))))
		"""# },
	)

	/// A loop runs through two public mocks of another module and their fills, and `Home` also builds the public mock beside it.
	/// The generator’s own random app `reentry-rnd-20112` has this shape: the override of `noteBuilder` was lost.
	static let mockBuildsPublicMockThatStandsInLoop = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Printing {}
			public protocol Binding {}

			@Instantiable(generateMock: .public)
			public final class Page: Instantiable {
			    init(printer: any Printing, number: Int = 1) {
			        self.printer = printer
			        self.number = number
			    }
			    @Instantiated let printer: any Printing
			    let number: Int
			}

			@Instantiable(generateMock: .public)
			public final class Note: Instantiable {
			    init(binder: any Binding, text: String = "note") {
			        self.binder = binder
			        self.text = text
			    }
			    @Instantiated let binder: any Binding
			    let text: String
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Printing.self])
			public final class Press: Instantiable, Printing {
			    public init(noteBuilder: Instantiator<Note>, speed: Int = 1) {
			        self.noteBuilder = noteBuilder
			        self.speed = speed
			    }
			    @Instantiated let noteBuilder: Instantiator<Note>
			    let speed: Int
			}

			@Instantiable(fulfillingAdditionalTypes: [Binding.self])
			public final class Ring: Instantiable, Binding {
			    public init(clipBuilder: Instantiator<Clip>) {
			        self.clipBuilder = clipBuilder
			    }
			    @Instantiated let clipBuilder: Instantiator<Clip>
			}

			@Instantiable
			public final class Clip: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, size: Int = 1) {
			        self.pageBuilder = pageBuilder
			        self.size = size
			    }
			    @Instantiated let pageBuilder: Instantiator<Page>
			    let size: Int
			}

			@Instantiable
			public final class Mark: Instantiable {
			    public init(color: String = "blue") {
			        self.color = color
			    }
			    let color: String
			}

			@Instantiable(generateMock: true)
			public final class Desk: Instantiable {
			    public init(mark: Mark, noteBuilder: Instantiator<Note>) {
			        self.mark = mark
			        self.noteBuilder = noteBuilder
			    }
			    @Instantiated let mark: Mark
			    @Instantiated let noteBuilder: Instantiator<Note>
			}
			"""#),
		],
		program: { order in #"""
		describe("Desk.mock", Desk.mock(), rounds: 5)
		describe("Desk.mock, mark red, note N", Desk.mock(safeDIOverrides: .init(\#(order.arranged(#"mark: .init(color: "red")"#, #"noteBuilder: { binder in Note(binder: binder(), text: "N") }"#)))), rounds: 5)
		"""# },
	)

	/// A type that fills a public mock’s place calls that mock again, beneath a loop of thread-safe builders. A walk of the
	/// mock code this one replaced never ended on this app, but only with `Plug`, whose initializer isn’t public.
	static let fillCallsPublicMockAgainBeneathThreadSafeLoop = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Tint {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    public init(shade: Shade) {
			        self.shade = shade
			    }
			    @Instantiated let shade: Shade
			}

			@Instantiable
			public final class Shade: Instantiable {
			    public init(tint: any Tint) {
			        self.tint = tint
			    }
			    @Instantiated let tint: any Tint
			}

			@Instantiable
			public final class Plug: Instantiable {
			    init() {}
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: .public)
			public final class House: Instantiable {
			    public init(roomBuilder: Instantiator<Room>, name: String = "house") {
			        self.roomBuilder = roomBuilder
			        self.name = name
			    }
			    @Instantiated let roomBuilder: Instantiator<Room>
			    let name: String
			}

			@Instantiable
			public final class Room: Instantiable {
			    public init(lamp: LazilyInstantiated<Lamp>, nextRoomBuilder: SendableInstantiator<Room>, color: String = "white") {
			        self.lamp = lamp
			        self.nextRoomBuilder = nextRoomBuilder
			        self.color = color
			    }
			    @Instantiated let lamp: LazilyInstantiated<Lamp>
			    @Instantiated let nextRoomBuilder: SendableInstantiator<Room>
			    let color: String
			}

			@Instantiable(fulfillingAdditionalTypes: [Tint.self])
			public final class Paint: Instantiable, Tint {
			    public init(lampBuilder: Instantiator<Lamp>, ink: String = "red") {
			        self.lampBuilder = lampBuilder
			        self.ink = ink
			    }
			    @Instantiated let lampBuilder: Instantiator<Lamp>
			    let ink: String
			}
			"""#),
		],
		program: { _ in #"""
		final class Dye: Tint {
		    init(ink: String) { self.ink = ink }
		    let ink: String
		}
		describe("House.mock", House.mock())
		describe("House.mock, blue dye, green rooms", House.mock(tintBuilder: { Dye(ink: "blue") }, tintSendableBuilder: { Dye(ink: "blue in a thread-safe builder") }, safeDIOverrides: .init(roomBuilder: .init(color: "green"))))
		describe("House.mock, blue dye alone", House.mock(tintBuilder: { Dye(ink: "blue") }))
		"""# },
	)

	/// Only the fill of a public mock’s place reads a closure that nothing above it provides, under the closure’s own name.
	/// The generator’s own random app `roots-111` has this shape.
	static let fillReadsClosure = Self(
		modules: [
			fillReadsClosureKit,
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class LocalService: Instantiable, Service {
			    public init(onRefresh: @escaping Refresh) {
			        self.onRefresh = onRefresh
			    }
			    @Received let onRefresh: Refresh
			}

			@Instantiable
			public final class Row: Instantiable {
			    public init(cellBuilder: Instantiator<Cell>) {
			        self.cellBuilder = cellBuilder
			    }
			    @Instantiated let cellBuilder: Instantiator<Cell>
			}

			@Instantiable
			public final class Cell: Instantiable {
			    public init(window: Window) {
			        self.window = window
			    }
			    @Instantiated let window: Window
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(row: LazilyInstantiated<Row>) {
			        self.row = row
			    }
			    @Instantiated let row: LazilyInstantiated<Row>
			}
			"""#),
		],
		program: { _ in #"""
		var refreshes = 0
		let house = House.mock(onRefresh: { refreshes += 1 })
		(house.row.instance.cellBuilder.instantiate().window.service as! LocalService).onRefresh()
		print("House.mock, refreshes:", refreshes)
		"""# },
	)

	/// The same in a loop, where the fill reads the closure under another name. The generator’s own random app `roots-946`
	/// has this shape.
	static let fillReadsRenamedClosureInLoop = Self(
		modules: [
			fillReadsClosureKit,
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class LocalService: Instantiable, Service {
			    public init(onTap: @escaping Refresh, name: String = "local") {
			        self.onTap = onTap
			        self.name = name
			    }
			    @Received(fulfilledByDependencyNamed: "onRefresh", ofType: Refresh.self) let onTap: Refresh
			    let name: String
			}

			@Instantiable
			public final class Row: Instantiable {
			    public init(cellBuilder: Instantiator<Cell>) {
			        self.cellBuilder = cellBuilder
			    }
			    @Instantiated let cellBuilder: Instantiator<Cell>
			}

			@Instantiable
			public final class Cell: Instantiable {
			    public init(window: Window, rowBuilder: Instantiator<Row>) {
			        self.window = window
			        self.rowBuilder = rowBuilder
			    }
			    @Instantiated let window: Window
			    @Instantiated let rowBuilder: Instantiator<Row>
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(cellBuilder: Instantiator<Cell>, row: LazilyInstantiated<Row>) {
			        self.cellBuilder = cellBuilder
			        self.row = row
			    }
			    @Instantiated let cellBuilder: Instantiator<Cell>
			    @Instantiated let row: LazilyInstantiated<Row>
			}
			"""#),
		],
		program: { _ in #"""
		var taps = 0
		let house = House.mock(onRefresh: { taps += 1 })
		(house.cellBuilder.instantiate().window.service as! LocalService).onTap()
		(house.row.instance.cellBuilder.instantiate().rowBuilder.instantiate().cellBuilder.instantiate().window.service as! LocalService).onTap()
		print("House.mock, taps:", taps)
		"""# },
	)

	/// A module with a public mock whose type holds an existential that only the module above builds.
	private static let fillReadsClosureKit = Module(name: "Kit", dependencies: [], types: #"""
	public protocol Service {}
	public typealias Refresh = () -> Void

	@Instantiable(generateDependencyTree: true, generateMock: .public)
	public final class Window: Instantiable {
	    init(service: any Service) {
	        self.service = service
	    }
	    @Instantiated let service: any Service
	}
	"""#)

	/// Nothing fills the places of another module’s `Shelf` and `Rack`, so the mock of `Home` takes their builders, plain,
	/// inside a `Sendable` one, and for a place read only if available.
	static let mockTakesBuilderOfCalledPublicMocksPlaces = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}
			public protocol Shiny: Sendable {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled, polish: (any Shiny)?, width: Int = 1) {
			        self.label = label
			        self.polish = polish
			        self.width = width
			    }
			    @Instantiated let label: any Labeled
			    @Instantiated(onlyIfAvailable: true) let polish: (any Shiny)?
			    let width: Int
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Rack: Instantiable, Sendable {
			    init(polish: any Shiny) {
			        self.polish = polish
			    }
			    @Instantiated let polish: any Shiny
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Tag: Labeled, Shiny { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(garden: Garden, rackBuilder: SendableInstantiator<Rack>, name: String = "home") {
			        self.garden = garden
			        self.rackBuilder = rackBuilder
			        self.name = name
			    }
			    @Instantiated let garden: Garden
			    @Instantiated let rackBuilder: SendableInstantiator<Rack>
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Garden: Instantiable {
			    public init(shelf: Shelf, name: String = "garden") {
			        self.shelf = shelf
			        self.name = name
			    }
			    @Instantiated let shelf: Shelf
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		describe("Garden.mock", Garden.mock(labeledBuilder: { Tag(text: "a") }), rounds: 2)
		describe("Garden.mock, polished", Garden.mock(labeledBuilder: { Tag(text: "a") }, shinyOptionalBuilder: { Tag(text: "p") }), rounds: 2)
		describe("Home.mock", Home.mock(labeledBuilder: { Tag(text: "a") }, shinySendableBuilder: { Tag(text: "s") }), rounds: 2)
		describe("Home.mock, custom", Home.mock(labeledBuilder: { Tag(text: "a") }, shinySendableBuilder: { Tag(text: "s") }, safeDIOverrides: .init(\#(order.arranged("garden: .init(shelf: { label, _ in Shelf(label: label(), polish: nil, width: 9) })", "rackBuilder: { shiny in Rack(polish: Tag(text: (shiny() as! Tag).text + 2.description)) }")))), rounds: 2)
		"""# },
	)

	/// `Card` needs an `ink` that nothing provides, and what fills the place of another module’s `Shelf` reads it only if it
	/// is available, so `mock()` requires it. Random app 201267 has this shape.
	static let fillReadsOnlyIfAvailableWhatAnotherTypeRequires = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Ink { public let color: String }

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(card: Card, shelf: Shelf) {
			        self.card = card
			        self.shelf = shelf
			    }
			    @Instantiated let card: Card
			    @Instantiated let shelf: Shelf
			}

			@Instantiable
			public final class Card: Instantiable {
			    public init(ink: Ink) {
			        self.ink = ink
			    }
			    @Received let ink: Ink
			}

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(ink: Ink?, text: String = "tag") {
			        self.ink = ink
			        self.text = text
			    }
			    @Received(onlyIfAvailable: true) let ink: Ink?
			    let text: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock, ink red", Home.mock(ink: Ink(color: "red")), rounds: 1)
		"""# },
	)

	/// What fills the place of another module’s `Shelf` requires an optional `ink` under another name, which `Home` and `Card`
	/// receive only if available, so `mock()` takes it without a default.
	static let fillRequiresUnderAnotherNameWhatOthersReadOnlyIfAvailable = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Ink { public let color: String }

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(card: Card, ink: Ink?, shelf: Shelf) {
			        self.card = card
			        self.ink = ink
			        self.shelf = shelf
			    }
			    @Instantiated let card: Card
			    @Received(onlyIfAvailable: true) let ink: Ink?
			    @Instantiated let shelf: Shelf
			}

			@Instantiable
			public final class Card: Instantiable {
			    public init(ink: Ink?) {
			        self.ink = ink
			    }
			    @Received(onlyIfAvailable: true) let ink: Ink?
			}

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(color: Ink?, text: String = "tag") {
			        self.color = color
			        self.text = text
			    }
			    @Received(fulfilledByDependencyNamed: "ink", ofType: Ink?.self) let color: Ink?
			    let text: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock, no ink", Home.mock(ink: nil), rounds: 1)
		describe("Home.mock, ink red", Home.mock(ink: Ink(color: "red")), rounds: 1)
		"""# },
	)

	/// What fills the place of another module’s `Shelf` receives an `ink` only if available, and `Home` does too. `Card`
	/// beside it requires an `ink` of another type, for which `Home` gets `nil`, as in an app. The fill still gets the one
	/// `mock()` offers.
	static let fillReadsOnlyIfAvailableBesideOneThatRequiresAnotherForm = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Ink { public let color: String }
			public struct Gloss { public let shine: String }

			@Instantiable(generateMock: .public)
			public final class Home: Instantiable {
			    public init(card: Card, ink: Gloss?, shelf: Shelf) {
			        self.card = card
			        self.ink = ink
			        self.shelf = shelf
			    }
			    @Instantiated let card: Card
			    @Received(onlyIfAvailable: true) let ink: Gloss?
			    @Instantiated let shelf: Shelf
			}

			@Instantiable
			public final class Card: Instantiable {
			    public init(ink: Ink) {
			        self.ink = ink
			    }
			    @Received let ink: Ink
			}

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(ink: Gloss?, text: String = "tag") {
			        self.ink = ink
			        self.text = text
			    }
			    @Received(onlyIfAvailable: true) let ink: Gloss?
			    let text: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock, ink red", Home.mock(ink_Ink: Ink(color: "red")), rounds: 1)
		describe("Home.mock, ink red and gloss", Home.mock(ink_Ink: Ink(color: "red"), ink: Gloss(shine: "high")), rounds: 1)
		"""# },
	)

	/// The actor `Home` hands its initializer what another module’s public mock builds. The override of that mock, and one
	/// for the place it holds, count in a class that is not `Sendable`, so neither entry may ask for a `@Sendable` closure.
	static let actorTakesWhatPublicMockBuilds = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled: Sendable {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable, Sendable {
			    init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public final class Counter { public var count = 0 }

			@Instantiable(generateMock: true)
			public actor Home: Instantiable {
			    public init(shelf: Shelf) {
			        self.shelf = shelf
			    }
			    @Instantiated let shelf: Shelf
			}

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(text: String = "tag") {
			        self.text = text
			    }
			    let text: String
			}
			"""#),
		],
		program: { _ in #"""
		let counter = Counter()
		describe("Home.mock, shelf", Home.mock(safeDIOverrides: .init(shelf: { labelBuilder in
		    counter.count += 1
		    return Shelf.mock(labeledBuilder: { Tag(text: "shelf \(counter.count)") })
		})), rounds: 1)
		"""# },
	)

	/// `Home` calls the public mock of another module’s `Shelf` and builds that of its `Crate` inline, and one type fills the
	/// places of both. The builder that `mock()` takes for `Shelf`’s place builds those of `Crate` and of the `Lid` beneath
	/// it too, and not that of the `Lid` that `Home` holds itself. Random apps 100611 and 200410 have this shape.
	static let mockBuildsPublicMockInlineBesideCall = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled, labelBuilder: ErasedInstantiator<(), any Labeled>) {
			        self.label = label
			        self.labelBuilder = labelBuilder
			    }
			    @Instantiated let label: any Labeled
			    @Instantiated(fulfilledByType: "Tag") let labelBuilder: ErasedInstantiator<(), any Labeled>
			}

			@Instantiable(generateMock: .public)
			public final class Crate: Instantiable {
			    public init(label: any Labeled, lid: Lid, labelBuilder: ErasedInstantiator<(), any Labeled>) {
			        self.label = label
			        self.lid = lid
			        self.labelBuilder = labelBuilder
			    }
			    @Instantiated let label: any Labeled
			    @Instantiated let lid: Lid
			    @Instantiated(fulfilledByType: "Tag") let labelBuilder: ErasedInstantiator<(), any Labeled>
			}

			@Instantiable
			public final class Lid: Instantiable {
			    public init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(text: String = "tag") {
			        self.text = text
			    }
			    let text: String
			}

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(crate: Crate, lid: Lid, shelf: Shelf) {
			        self.crate = crate
			        self.lid = lid
			        self.shelf = shelf
			    }
			    @Instantiated let crate: Crate
			    @Instantiated let lid: Lid
			    @Instantiated let shelf: Shelf
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(), rounds: 1)
		describe("Home.mock, builder", Home.mock(labeledBuilder: { Tag(text: "passed") }, tag_LabeledBuilder: { Tag(text: "erased") }), rounds: 1)
		describe("Home.mock, builder and override", Home.mock(labeledBuilder: { Tag(text: "passed") }, tag_LabeledBuilder: { Tag(text: "erased") }, safeDIOverrides: .init(crate: .init(labelBuilder: .init(text: "own")))), rounds: 1)
		"""# },
	)

	/// The same in the public mock of `Yard`, whose tree builds `Crate` inline because what fills its places receives an
	/// `Ink` of `Crate`’s. Random app 101071 has this shape.
	static let publicMockBuildsPublicMockInlineBesideCall = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled, labelBuilder: ErasedInstantiator<(), any Labeled>) {
			        self.label = label
			        self.labelBuilder = labelBuilder
			    }
			    @Instantiated let label: any Labeled
			    @Instantiated(fulfilledByType: "Tag") let labelBuilder: ErasedInstantiator<(), any Labeled>
			}

			@Instantiable(generateMock: .public)
			public final class Crate: Instantiable {
			    public init(ink: Ink, label: any Labeled, lid: Lid, labelBuilder: ErasedInstantiator<(), any Labeled>) {
			        self.ink = ink
			        self.label = label
			        self.lid = lid
			        self.labelBuilder = labelBuilder
			    }
			    @Instantiated let ink: Ink
			    @Instantiated let label: any Labeled
			    @Instantiated let lid: Lid
			    @Instantiated(fulfilledByType: "Tag") let labelBuilder: ErasedInstantiator<(), any Labeled>
			}

			@Instantiable
			public final class Ink: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Lid: Instantiable {
			    public init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(ink: Ink?, text: String = "tag") {
			        self.ink = ink
			        self.text = text
			    }
			    @Received(onlyIfAvailable: true) let ink: Ink?
			    let text: String
			}

			@Instantiable(generateMock: .public)
			public final class Yard: Instantiable {
			    public init(crate: Crate, lid: Lid, shelf: Shelf) {
			        self.crate = crate
			        self.lid = lid
			        self.shelf = shelf
			    }
			    @Instantiated let crate: Crate
			    @Instantiated let lid: Lid
			    @Instantiated let shelf: Shelf
			}
			"""#),
		],
		program: { _ in #"""
		describe("Yard.mock", Yard.mock(), rounds: 1)
		describe("Yard.mock, builder", Yard.mock(labeledBuilder: { Tag(ink: nil, text: "passed") }, tag_LabeledBuilder: { Tag(ink: nil, text: "erased") }), rounds: 1)
		describe("Yard.mock, builder and override", Yard.mock(labeledBuilder: { Tag(ink: nil, text: "passed") }, tag_LabeledBuilder: { Tag(ink: nil, text: "erased") }, safeDIOverrides: .init(crate: .init(labelBuilder: .init(text: "own")))), rounds: 1)
		"""# },
	)

	/// What fills the place of another module’s `Shelf` instantiates a `polish` and a `gloss` that nothing in the module
	/// can build, in a loop through the called public mock, so the mock of `Home` takes builders of them.
	static let fillInstantiatesWhatNothingFulfills = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}
			public protocol Shiny {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(labelBuilder: ErasedInstantiator<(), any Labeled>) {
			        self.labelBuilder = labelBuilder
			    }
			    @Instantiated(fulfilledByType: "Tag") let labelBuilder: ErasedInstantiator<(), any Labeled>
			}

			@Instantiable
			public final class Ink: Instantiable {
			    public init(glossBuilder: ErasedInstantiator<(), any Shiny>, polish: any Shiny, shelfBuilder: Instantiator<Shelf>, wax: LazilyInstantiated<any Shiny>) {
			        self.glossBuilder = glossBuilder
			        self.polish = polish
			        self.shelfBuilder = shelfBuilder
			        self.wax = wax
			    }
			    @Instantiated(fulfilledByType: "Gloss") let glossBuilder: ErasedInstantiator<(), any Shiny>
			    @Instantiated let polish: any Shiny
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			    @Instantiated let wax: LazilyInstantiated<any Shiny>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Wax: Shiny { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(ink: Ink, text: String = "tag") {
			        self.ink = ink
			        self.text = text
			    }
			    @Instantiated let ink: Ink
			    let text: String
			}

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(shelf: Shelf) {
			        self.shelf = shelf
			    }
			    @Instantiated let shelf: Shelf
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(gloss_ShinyBuilder: { Wax(text: "g") }, shinyBuilder: { Wax(text: "w") }), rounds: 2)
		"""# },
	)

	/// A module’s mock hands a public mock of another module a sibling’s builder, in a loop, and both have an entry for it.
	static let siblingBuilderReachesPublicMockInLoop = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Feed: Instantiable {
			    init(feedBuilder: Instantiator<Feed>, sorterBuilder: Instantiator<Sorter>) {
			        self.feedBuilder = feedBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Received let feedBuilder: Instantiator<Feed>
			    @Received let sorterBuilder: Instantiator<Sorter>
			}

			@Instantiable
			public final class Sorter: Instantiable {
			    public init(feedBuilder: Instantiator<Feed>, name: String = "sorter") {
			        self.feedBuilder = feedBuilder
			        self.name = name
			    }
			    @Received let feedBuilder: Instantiator<Feed>
			    let name: String
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: true)
			public final class Cache: Instantiable {
			    public init(feedBuilder: Instantiator<Feed>, sorterBuilder: Instantiator<Sorter>) {
			        self.feedBuilder = feedBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Instantiated let feedBuilder: Instantiator<Feed>
			    @Instantiated let sorterBuilder: Instantiator<Sorter>
			}
			"""#),
		],
		program: { order in #"""
		describe("Cache.mock", Cache.mock(), rounds: 3)
		describe("Cache.mock, entry of Cache", Cache.mock(safeDIOverrides: .init(sorterBuilder: .init(name: "cache"))), rounds: 3)
		describe("Cache.mock, entry of Feed", Cache.mock(safeDIOverrides: .init(feedBuilder: .init(sorterBuilder: .init(name: "feed")))), rounds: 3)
		describe("Cache.mock, both entries", Cache.mock(safeDIOverrides: .init(\#(order.arranged(#"feedBuilder: .init(sorterBuilder: .init(name: "feed"))"#, #"sorterBuilder: .init(name: "cache")"#)))), rounds: 3)
		"""# },
	)

	/// A test passes a public mock builders in a loop that it also sets the entries of, one of a type that only the module sees.
	static let publicMockIsPassedBuildersItHasEntriesOf = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Feed: Instantiable {
			    init(draftBuilder: Instantiator<Draft>, feedBuilder: Instantiator<Feed>, sorterBuilder: Instantiator<Sorter>) {
			        self.draftBuilder = draftBuilder
			        self.feedBuilder = feedBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Received let draftBuilder: Instantiator<Draft>
			    @Received let feedBuilder: Instantiator<Feed>
			    @Received let sorterBuilder: Instantiator<Sorter>
			}

			@Instantiable
			final class Draft: Instantiable {
			    init(feedBuilder: Instantiator<Feed>, name: String = "draft") {
			        self.feedBuilder = feedBuilder
			        self.name = name
			    }
			    @Received let feedBuilder: Instantiator<Feed>
			    let name: String
			}

			@Instantiable
			public final class Sorter: Instantiable {
			    public init(feedBuilder: Instantiator<Feed>, name: String = "sorter") {
			        self.feedBuilder = feedBuilder
			        self.name = name
			    }
			    @Received let feedBuilder: Instantiator<Feed>
			    let name: String
			}
			"""#),
		],
		program: { order in #"""
		let draft = Instantiator<Draft> { Draft(feedBuilder: Instantiator { fatalError() }, name: "passed") }
		let sorter = Instantiator<Sorter> { Sorter(feedBuilder: Instantiator { fatalError() }, name: "passed") }
		func names(_ feed: Feed) -> String {
		    let next = feed.feedBuilder.instantiate()
		    return [feed, next].map { "\($0.draftBuilder.instantiate().name) \($0.sorterBuilder.instantiate().name)" }.joined(separator: ", ")
		}
		let entries = Feed.SafeDIOverrides(\#(order.arranged(#"draftBuilder: .init(name: "entry")"#, #"sorterBuilder: .init(name: "entry")"#)))
		print("Feed.mock:", names(.mock()))
		print("Feed.mock, passed:", names(.mock(draftBuilder: draft, sorterBuilder: sorter)))
		print("Feed.mock, entries:", names(.mock(safeDIOverrides: entries)))
		print("Feed.mock, sorter passed, entries:", names(.mock(sorterBuilder: sorter, safeDIOverrides: entries)))
		print("Feed.mock, passed, entries:", names(.mock(draftBuilder: draft, sorterBuilder: sorter, safeDIOverrides: entries)))
		"""# },
	)

	/// `Harbor`, which fills places of another module’s `Screen`, has a hand-written mock with a value of its own.
	static let fillHasHandWrittenMock = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Port: AnyObject {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(port: any Port, widget: Widget) {
			        self.port = port
			        self.widget = widget
			    }
			    @Instantiated(fulfilledByType: "Harbor") let port: any Port
			    @Instantiated let widget: Widget
			}

			@Instantiable
			final class Widget: Instantiable {
			    init(port: any Port) {
			        self.port = port
			    }
			    @Instantiated(fulfilledByType: "Harbor") let port: any Port
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [(any Port).self], generateMock: true, customMockName: "customMock")
			public final class Harbor: Port, Instantiable {
			    public init(pier: Pier, hint: String? = nil) {
			        self.hint = hint
			        self.pier = pier
			    }
			    @Instantiated let pier: Pier
			    let hint: String?
			    public static func customMock(pier: Pier, hint: String? = nil) -> Harbor {
			        Harbor(pier: pier, hint: hint ?? "custom")
			    }
			}

			@Instantiable
			public final class Pier: Instantiable {
			    public init(length: Int = 3) {
			        self.length = length
			    }
			    let length: Int
			}

			@Instantiable(generateMock: true)
			public final class Town: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }
			    @Instantiated let screen: Screen
			}
			"""#),
		],
		program: { _ in #"""
		describe("Town.mock", Town.mock())
		"""# },
	)

	/// `Tag`, whose public mock takes a builder for what nothing builds, fills the place of the `Crate` it
	/// calls the public mock of, so the entry that stands in for `Crate` stays although the mock hands a place on.
	static let publicMockWithPlaceCallsMockItFills = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}
			public protocol Shiny: Sendable {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Crate: Instantiable {
			    init(tag: LazilyInstantiated<any Labeled>, width: Int = 1) {
			        self.tag = tag
			        self.width = width
			    }
			    @Instantiated(fulfilledByType: "Tag") let tag: LazilyInstantiated<any Labeled>
			    let width: Int
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Labeled { public let text: String; public init(text: String) { self.text = text } }
			public struct Wax: Shiny { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable
			public final class Badge: Instantiable {
			    public init(gemBuilder: SendableErasedInstantiator<(), any Shiny>) {
			        self.gemBuilder = gemBuilder
			    }
			    @Instantiated(fulfilledByType: "Gem") let gemBuilder: SendableErasedInstantiator<(), any Shiny>
			}

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self], generateMock: .public)
			public final class Tag: Instantiable, Labeled {
			    public init(badgeBuilder: SendableInstantiator<Badge>, crateBuilder: Instantiator<Crate>) {
			        self.badgeBuilder = badgeBuilder
			        self.crateBuilder = crateBuilder
			    }
			    @Instantiated let badgeBuilder: SendableInstantiator<Badge>
			    @Instantiated let crateBuilder: Instantiator<Crate>
			}
			"""#),
		],
		program: { _ in #"""
		describe("Tag.mock", Tag.mock(gem_ShinySendableBuilder: { Wax(text: "wax") }), rounds: 3)
		describe("Tag.mock, custom crate", Tag.mock(gem_ShinySendableBuilder: { Wax(text: "wax") }, safeDIOverrides: .init(crateBuilder: { _ in Crate.mock(tag_LabeledBuilder: { Note(text: "custom") }) })), rounds: 2)
		"""# },
	)

	/// What fills the place of another module’s `Shelf` calls the public mock of `Crate`, whose place nothing in the module
	/// fills, so the mock of `Home` and the public mock of `Yard` take a builder for it.
	static let callInsideFillPassesPlaceUp = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}
			public protocol Shiny {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled, width: Int = 1) {
			        self.label = label
			        self.width = width
			    }
			    @Instantiated(fulfilledByType: "Tag") let label: any Labeled
			    let width: Int
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Crate: Instantiable {
			    init(gem: any Shiny, lid: Lid) {
			        self.gem = gem
			        self.lid = lid
			    }
			    @Instantiated(fulfilledByType: "Gem") let gem: any Shiny
			    @Instantiated let lid: Lid
			}

			@Instantiable
			public final class Lid: Instantiable {
			    init(color: String = "black") {
			        self.color = color
			    }
			    let color: String
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Wax: Shiny { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(crate: Crate, text: String = "tag") {
			        self.crate = crate
			        self.text = text
			    }
			    @Instantiated let crate: Crate
			    let text: String
			}

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(shelf: Shelf) {
			        self.shelf = shelf
			    }
			    @Instantiated let shelf: Shelf
			}

			@Instantiable(generateMock: .public)
			public final class Yard: Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(gem_ShinyBuilder: { Wax(text: "wax") }), rounds: 1)
		describe("Yard.mock", Yard.mock(gem_ShinyBuilder: { Wax(text: "wax") }), rounds: 1)
		"""# },
	)

	/// `Tag` fills the place of the `Shelf` it calls the public mock of, in a loop, and beneath the shelf a place stands open
	/// that is built only if available, which the public mock of `Home` hands on on each way round.
	static let loopThroughCalledMockHoldsOpenPlace = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}
			public protocol Shiny {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(badge: Badge, labelBuilder: ErasedInstantiator<(), any Labeled>) {
			        self.badge = badge
			        self.labelBuilder = labelBuilder
			    }
			    @Instantiated let badge: Badge
			    @Instantiated(fulfilledByType: "Tag") let labelBuilder: ErasedInstantiator<(), any Labeled>
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init(gem: (any Shiny)?, size: Int = 1) {
			        self.gem = gem
			        self.size = size
			    }
			    @Instantiated(onlyIfAvailable: true) let gem: (any Shiny)?
			    let size: Int
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Wax: Shiny { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(badge: Badge, shelfBuilder: Instantiator<Shelf>) {
			        self.badge = badge
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let badge: Badge
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable(generateMock: .public)
			public final class Home: Instantiable {
			    public init(tag: Tag) {
			        self.tag = tag
			    }
			    @Instantiated let tag: Tag
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(), rounds: 4)
		describe("Home.mock, gem", Home.mock(shinyOptionalBuilder: { Wax(text: "wax") }), rounds: 4)
		"""# },
	)

	/// The same loop, closed by the lazy value a `Tag` holds: the types inside the fill of the shelf’s place are built without
	/// what the mock takes for the place, which is built only if available.
	static let lazyLoopThroughCalledMockHoldsOpenPlace = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}
			public protocol Shiny {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(labelBuilder: ErasedInstantiator<(), any Labeled>) {
			        self.labelBuilder = labelBuilder
			    }
			    @Instantiated(fulfilledByType: "Tag") let labelBuilder: ErasedInstantiator<(), any Labeled>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Wax: Shiny { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(lid: LazilyInstantiated<Lid>) {
			        self.lid = lid
			    }
			    @Instantiated let lid: LazilyInstantiated<Lid>
			}

			@Instantiable
			public final class Lid: Instantiable {
			    public init(gem: (any Shiny)?, shelfBuilder: Instantiator<Shelf>) {
			        self.gem = gem
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated(onlyIfAvailable: true) let gem: (any Shiny)?
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable(generateMock: .public)
			public final class Home: Instantiable {
			    public init(tag: Tag) {
			        self.tag = tag
			    }
			    @Instantiated let tag: Tag
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(), rounds: 4)
		describe("Home.mock, gem", Home.mock(shinyOptionalBuilder: { Wax(text: "wax") }), rounds: 4)
		"""# },
	)

	/// A called public mock’s place takes a plain builder and a `Sendable` one apart, and what fills the place calls the
	/// public mock again both ways.
	static let fillCallsPublicMockPlainlyAndSendably = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Crate: Instantiable {
			    init(tag: LazilyInstantiated<any Labeled>, width: Int = 1) {
			        self.tag = tag
			        self.width = width
			    }
			    @Instantiated(fulfilledByType: "Tag") let tag: LazilyInstantiated<any Labeled>
			    let width: Int
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Labeled { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(crateBuilder: Instantiator<Crate>, remoteCrateBuilder: SendableInstantiator<Crate>) {
			        self.crateBuilder = crateBuilder
			        self.remoteCrateBuilder = remoteCrateBuilder
			    }
			    @Instantiated let crateBuilder: Instantiator<Crate>
			    @Instantiated let remoteCrateBuilder: SendableInstantiator<Crate>
			}

			@Instantiable(generateMock: true)
			public final class Shelf: Instantiable {
			    public init(crate: Crate) {
			        self.crate = crate
			    }
			    @Instantiated let crate: Crate
			}
			"""#),
		],
		program: { _ in #"""
		describe("Shelf.mock", Shelf.mock(), rounds: 3)
		describe("Shelf.mock, plain tag", Shelf.mock(tag_LabeledBuilder: { Note(text: "plain") }), rounds: 3)
		describe("Shelf.mock, sendable tag", Shelf.mock(tag_LabeledSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		describe("Shelf.mock, both tags", Shelf.mock(tag_LabeledBuilder: { Note(text: "plain") }, tag_LabeledSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		"""# },
	)

	/// A type of a loop that a `Sendable` builder and a plain one go around calls a public mock, whose place takes a plain
	/// builder and a `Sendable` one apart.
	///
	/// This app and those after it, up to `fillsLoopThroughSendableBuilderOfCalledMock`, each hold one reason for a call to read
	/// either builder or not to. They are written out so that a red test names its reason and prints a whole tree;
	/// `GraphFuzzerSendableBuilderAloneInMockDraw` lists the ways the reasons meet.
	static let loopWithSendableWayCallsPublicMock = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init(againRoomBuilder: Instantiator<Room>) {
			        self.againRoomBuilder = againRoomBuilder
			    }
			    @Instantiated let againRoomBuilder: Instantiator<Room>
			}

			@Instantiable
			public final class Room: Instantiable {
			    public init(hallBuilder: SendableInstantiator<Hall>, lampBuilder: Instantiator<Lamp>) {
			        self.hallBuilder = hallBuilder
			        self.lampBuilder = lampBuilder
			    }
			    @Instantiated let hallBuilder: SendableInstantiator<Hall>
			    @Instantiated let lampBuilder: Instantiator<Lamp>
			}

			@Instantiable
			public final class Hall: Instantiable {
			    public init(roomBuilder: Instantiator<Room>) {
			        self.roomBuilder = roomBuilder
			    }
			    @Instantiated let roomBuilder: Instantiator<Room>
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(entryRoom: Room, entryHallBuilder: Instantiator<Hall>) {
			        self.entryRoom = entryRoom
			        self.entryHallBuilder = entryHallBuilder
			    }
			    @Instantiated let entryRoom: Room
			    @Instantiated let entryHallBuilder: Instantiator<Hall>
			}
			"""#),
		],
		program: { _ in #"""
		describe("House.mock", House.mock(), rounds: 3)
		describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 3)
		describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		describe("House.mock, both shades", House.mock(shadingBuilder: { Note(text: "plain") }, shadingSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		describe("House.mock, sendable shade and an entry for the lamp", House.mock(shadingSendableBuilder: { Note(text: "sendable") }, safeDIOverrides: .init(entryHallBuilder: .init(roomBuilder: .init(lampBuilder: { shade in Lamp(shade: shade()) })))), rounds: 3)
		"""# },
	)

	/// A type of a loop that a `Sendable` builder and a plain one go around builds a `Bracket`, which stands outside the loop and
	/// alone calls the public mock.
	static let typeBeneathLoopWithSendableWayCallsPublicMock = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init() {}
			}

			@Instantiable
			public final class Room: Instantiable {
			    public init(hallBuilder: SendableInstantiator<Hall>, bracket: Bracket) {
			        self.hallBuilder = hallBuilder
			        self.bracket = bracket
			    }
			    @Instantiated let hallBuilder: SendableInstantiator<Hall>
			    @Instantiated let bracket: Bracket
			}

			@Instantiable
			public final class Bracket: Instantiable {
			    public init(lampBuilder: Instantiator<Lamp>) {
			        self.lampBuilder = lampBuilder
			    }
			    @Instantiated let lampBuilder: Instantiator<Lamp>
			}

			@Instantiable
			public final class Hall: Instantiable {
			    public init(roomBuilder: Instantiator<Room>) {
			        self.roomBuilder = roomBuilder
			    }
			    @Instantiated let roomBuilder: Instantiator<Room>
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(entryRoom: Room, entryHallBuilder: Instantiator<Hall>) {
			        self.entryRoom = entryRoom
			        self.entryHallBuilder = entryHallBuilder
			    }
			    @Instantiated let entryRoom: Room
			    @Instantiated let entryHallBuilder: Instantiator<Hall>
			}
			"""#),
		],
		program: { _ in #"""
		describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 3)
		describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		"""# },
	)

	/// The fill of a wall’s place closes a loop through a `Sendable` builder, and a `Bracket` that it builds beside the loop
	/// calls another public mock.
	static let typeBeneathFillsLoopWithSendableWayCallsPublicMock = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}

			public protocol Paint {}

			@Instantiable(generateMock: .public)
			public final class Wall: Instantiable {
			    init(paint: any Paint) {
			        self.paint = paint
			    }
			    @Instantiated let paint: any Paint
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Paint.self])
			public final class Coat: Instantiable, Paint {
			    public init(wallBuilder: SendableInstantiator<Wall>, bracket: Bracket) {
			        self.wallBuilder = wallBuilder
			        self.bracket = bracket
			    }
			    @Instantiated let wallBuilder: SendableInstantiator<Wall>
			    @Instantiated let bracket: Bracket
			}

			@Instantiable
			public final class Bracket: Instantiable {
			    public init(lampBuilder: Instantiator<Lamp>) {
			        self.lampBuilder = lampBuilder
			    }
			    @Instantiated let lampBuilder: Instantiator<Lamp>
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(wall: Wall, lamp: Lamp) {
			        self.wall = wall
			        self.lamp = lamp
			    }
			    @Instantiated let wall: Wall
			    @Instantiated let lamp: Lamp
			}
			"""#),
		],
		program: { _ in #"""
		describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 3)
		describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		"""# },
	)

	/// A public mock is called beside itself, once plainly and once through a `Sendable` builder, and its place’s fill calls it
	/// again plainly, so that only plain rounds follow a plain call.
	static let fillOfPlainCallCallsPublicMockBesideSendableOne = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init(spareLampBuilder: Instantiator<Lamp>) {
			        self.spareLampBuilder = spareLampBuilder
			    }
			    @Instantiated let spareLampBuilder: Instantiator<Lamp>
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(lamp: Lamp, remoteLampBuilder: SendableInstantiator<Lamp>) {
			        self.lamp = lamp
			        self.remoteLampBuilder = remoteLampBuilder
			    }
			    @Instantiated let lamp: Lamp
			    @Instantiated let remoteLampBuilder: SendableInstantiator<Lamp>
			}
			"""#),
		],
		program: { _ in #"""
		describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 3)
		describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		"""# },
	)

	/// A public mock holds one place plainly and one of the same protocol through a `Sendable` builder. Its fills build the same
	/// type, each in a function of its own, and that type calls another public mock.
	static let fillsOfOneCallCallPublicMockPlainlyAndSendably = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}

			public protocol Paint {}

			@Instantiable(generateMock: .public)
			public final class Wall: Instantiable {
			    init(paint: any Paint, sparePaintBuilder: SendableErasedInstantiator<(), any Paint>) {
			        self.paint = paint
			        self.sparePaintBuilder = sparePaintBuilder
			    }
			    @Instantiated let paint: any Paint
			    @Instantiated(fulfilledByType: "Coat") let sparePaintBuilder: SendableErasedInstantiator<(), any Paint>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Paint.self])
			public final class Coat: Instantiable, Paint {
			    public init(lamp: Lamp) {
			        self.lamp = lamp
			    }
			    @Instantiated let lamp: Lamp
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(wall: Wall) {
			        self.wall = wall
			    }
			    @Instantiated let wall: Wall
			}
			"""#),
		],
		program: { _ in #"""
				describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 3)
				describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		"""# },
	)

	/// Two types beneath one public mock each declare a place of the same label and type, one built plainly and one in a
	/// `@Sendable` function. The place’s fills call another public mock.
	static let fillsOfTwoTypesPlacesOfOneLabelCallPublicMock = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}

			public protocol Paint {}

			@Instantiable
			public final class Frame: Instantiable {
			    init(paint: any Paint) {
			        self.paint = paint
			    }
			    @Instantiated let paint: any Paint
			}

			@Instantiable
			public final class Globe: Instantiable {
			    init(paint: any Paint) {
			        self.paint = paint
			    }
			    @Instantiated let paint: any Paint
			}

			@Instantiable(generateMock: .public)
			public final class Wall: Instantiable {
			    init(frame: Frame, globeBuilder: SendableInstantiator<Globe>) {
			        self.frame = frame
			        self.globeBuilder = globeBuilder
			    }
			    @Instantiated let frame: Frame
			    @Instantiated let globeBuilder: SendableInstantiator<Globe>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Paint.self])
			public final class Coat: Instantiable, Paint {
			    public init(lamp: Lamp) {
			        self.lamp = lamp
			    }
			    @Instantiated let lamp: Lamp
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(wall: Wall) {
			        self.wall = wall
			    }
			    @Instantiated let wall: Wall
			}
			"""#),
		],
		program: { _ in #"""
				describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 3)
				describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		"""# },
	)

	/// Two public mocks of two modules each build a type of the name `Frame`, one plainly and one in a `@Sendable` function,
	/// and one of them calls the other. The fills of the place both types declare call another public mock.
	static let fillsOfPlacesOfTwoMocksCallPublicMock = Self(
		modules: [
			Module(name: "Base", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}

			public protocol Paint {}

			@Instantiable
			final class Frame: Instantiable {
			    init(paint: any Paint) {
			        self.paint = paint
			    }
			    @Instantiated let paint: any Paint
			}

			@Instantiable(generateMock: .public)
			public final class Stand: Instantiable {
			    init(frameBuilder: SendableInstantiator<Frame>) {
			        self.frameBuilder = frameBuilder
			    }
			    @Instantiated let frameBuilder: SendableInstantiator<Frame>
			}
			"""#),
			Module(name: "Kit", dependencies: ["Base"], types: #"""
			import Base

			@Instantiable
			public final class Frame: Instantiable {
			    init(paint: any Paint) {
			        self.paint = paint
			    }
			    @Instantiated let paint: any Paint
			}

			@Instantiable(generateMock: .public)
			public final class Wall: Instantiable {
			    init(frame: Frame, stand: Stand) {
			        self.frame = frame
			        self.stand = stand
			    }
			    @Instantiated let frame: Frame
			    @Instantiated let stand: Stand
			}
			"""#),
			Module(name: "Feature", dependencies: ["Base", "Kit"], types: #"""
			import Base
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Paint.self])
			public final class Coat: Instantiable, Paint {
			    public init(lamp: Lamp) {
			        self.lamp = lamp
			    }
			    @Instantiated let lamp: Lamp
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(wall: Wall) {
			        self.wall = wall
			    }
			    @Instantiated let wall: Wall
			}
			"""#),
		],
		program: { _ in #"""
				describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 3)
				describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		"""# },
	)

	/// Two public mocks of two modules each build one type, one plainly and one in a `@Sendable` function, and one of them calls
	/// the other. The fills of the type’s place call another public mock.
	static let fillsOfOnePlaceOfTwoMocksCallPublicMock = Self(
		modules: [
			Module(name: "Base", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}

			public protocol Paint {}

			@Instantiable
			public final class Frame: Instantiable {
			    public init(paint: any Paint) {
			        self.paint = paint
			    }
			    @Instantiated public let paint: any Paint
			}

			@Instantiable(generateMock: .public)
			public final class Stand: Instantiable {
			    init(frameBuilder: SendableInstantiator<Frame>) {
			        self.frameBuilder = frameBuilder
			    }
			    @Instantiated let frameBuilder: SendableInstantiator<Frame>
			}
			"""#),
			Module(name: "Kit", dependencies: ["Base"], types: #"""
			import Base

			@Instantiable(generateMock: .public)
			public final class Wall: Instantiable {
			    init(frame: Frame, stand: Stand) {
			        self.frame = frame
			        self.stand = stand
			    }
			    @Instantiated let frame: Frame
			    @Instantiated let stand: Stand
			}
			"""#),
			Module(name: "Feature", dependencies: ["Base", "Kit"], types: #"""
			import Base
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Paint.self])
			public final class Coat: Instantiable, Paint {
			    public init(lamp: Lamp) {
			        self.lamp = lamp
			    }
			    @Instantiated let lamp: Lamp
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(wall: Wall) {
			        self.wall = wall
			    }
			    @Instantiated let wall: Wall
			}
			"""#),
		],
		program: { _ in #"""
				describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 3)
				describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 3)
		"""# },
	)

	/// A public mock builds itself again through a `Sendable` builder, so it holds its one place both plainly and in a
	/// `@Sendable` function. The place’s fill calls it again plainly.
	static let fillCallsPublicMockWithSendableLoopOfItsOwn = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading, nightLampBuilder: SendableInstantiator<Lamp>) {
			        self.shade = shade
			        self.nightLampBuilder = nightLampBuilder
			    }
			    @Instantiated let shade: any Shading
			    @Instantiated let nightLampBuilder: SendableInstantiator<Lamp>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init(spareLampBuilder: Instantiator<Lamp>) {
			        self.spareLampBuilder = spareLampBuilder
			    }
			    @Instantiated let spareLampBuilder: Instantiator<Lamp>
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(lamp: Lamp) {
			        self.lamp = lamp
			    }
			    @Instantiated let lamp: Lamp
			}
			"""#),
		],
		program: { _ in #"""
		describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 2)
		describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 2)
		"""# },
	)

	/// Two public mocks close a loop through one fill, and its only `Sendable` way round is a builder of the second mock’s own,
	/// which no property of the calling module shows.
	static let fillsLoopThroughSendableBuilderOfCalledMock = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Bulb: Instantiable {
			    init(tint: any Shading) {
			        self.tint = tint
			    }
			    @Instantiated let tint: any Shading
			}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading, bulbBuilder: SendableInstantiator<Bulb>) {
			        self.shade = shade
			        self.bulbBuilder = bulbBuilder
			    }
			    @Instantiated let shade: any Shading
			    @Instantiated let bulbBuilder: SendableInstantiator<Bulb>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init(spareLampBuilder: Instantiator<Lamp>) {
			        self.spareLampBuilder = spareLampBuilder
			    }
			    @Instantiated let spareLampBuilder: Instantiator<Lamp>
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(bulb: Bulb) {
			        self.bulb = bulb
			    }
			    @Instantiated let bulb: Bulb
			}
			"""#),
		],
		program: { _ in #"""
		describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 2)
		describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 2)
		"""# },
	)

	/// The manual’s case for a loop that a `SendableInstantiator` is part of: a page holds a public type with a place, and
	/// builds itself again. The first round builds the place outside every `@Sendable` function, the later ones inside.
	static let pageOpensItselfThroughSendableBuilder = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Shading { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init() {}
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(lamp: Lamp, nextPageBuilder: SendableInstantiator<Page>) {
			        self.lamp = lamp
			        self.nextPageBuilder = nextPageBuilder
			    }
			    @Instantiated let lamp: Lamp
			    @Instantiated let nextPageBuilder: SendableInstantiator<Page>
			}

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(page: Page) {
			        self.page = page
			    }
			    @Instantiated let page: Page
			}
			"""#),
		],
		program: { _ in #"""
		describe("House.mock, sendable shade", House.mock(shadingSendableBuilder: { Note(text: "sendable") }), rounds: 2)
		describe("House.mock, plain shade", House.mock(shadingBuilder: { Note(text: "plain") }), rounds: 2)
		describe("House.mock, both", House.mock(shadingBuilder: { Note(text: "plain") }, shadingSendableBuilder: { Note(text: "sendable") }), rounds: 2)
		"""# },
	)

	/// A module’s mock hands a public mock a sibling’s builder, in a loop that the called mock closes only where a caller
	/// builds both, since its type receives its own builder only if available.
	static let siblingBuilderReachesPublicMockThatReceivesItselfIfAvailable = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Feed: Instantiable {
			    init(feedBuilder: Instantiator<Feed>?, sorterBuilder: Instantiator<Sorter>) {
			        self.feedBuilder = feedBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Received(onlyIfAvailable: true) let feedBuilder: Instantiator<Feed>?
			    @Received let sorterBuilder: Instantiator<Sorter>
			}

			@Instantiable
			public final class Sorter: Instantiable {
			    public init(innerFeedBuilder: Instantiator<Feed>, name: String = "sorter") {
			        self.innerFeedBuilder = innerFeedBuilder
			        self.name = name
			    }
			    @Instantiated let innerFeedBuilder: Instantiator<Feed>
			    let name: String
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: true)
			public final class Cache: Instantiable {
			    public init(feedBuilder: Instantiator<Feed>, sorterBuilder: Instantiator<Sorter>) {
			        self.feedBuilder = feedBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Instantiated let feedBuilder: Instantiator<Feed>
			    @Instantiated let sorterBuilder: Instantiator<Sorter>
			}
			"""#),
		],
		program: { order in #"""
		describe("Cache.mock", Cache.mock(), rounds: 3)
		describe("Cache.mock, entry of Cache", Cache.mock(safeDIOverrides: .init(sorterBuilder: .init(name: "cache"))), rounds: 3)
		describe("Cache.mock, entry of Feed", Cache.mock(safeDIOverrides: .init(feedBuilder: .init(sorterBuilder: .init(name: "feed")))), rounds: 3)
		describe("Cache.mock, both entries", Cache.mock(safeDIOverrides: .init(\#(order.arranged(#"feedBuilder: .init(sorterBuilder: .init(name: "feed"))"#, #"sorterBuilder: .init(name: "cache")"#)))), rounds: 3)
		"""# },
	)

	/// A module’s mock hands a public mock a sibling’s builder, in a loop, and what the sibling builds holds a place that the
	/// mock takes a builder for.
	static let siblingHandedToPublicMockHoldsPlace = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Feed: Instantiable {
			    init(feedBuilder: Instantiator<Feed>, sorterBuilder: Instantiator<Sorter>) {
			        self.feedBuilder = feedBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Received let feedBuilder: Instantiator<Feed>
			    @Received let sorterBuilder: Instantiator<Sorter>
			}

			@Instantiable(generateDependencyTree: true)
			public final class Sorter: Instantiable {
			    public init(feedBuilder: Instantiator<Feed>, tag: LazilyInstantiated<any Labeled>) {
			        self.feedBuilder = feedBuilder
			        self.tag = tag
			    }
			    @Received let feedBuilder: Instantiator<Feed>
			    @Instantiated(fulfilledByType: "Tag") let tag: LazilyInstantiated<any Labeled>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Labeled { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(name: String = "tag") {
			        self.name = name
			    }
			    let name: String
			}

			@Instantiable(generateMock: true)
			public final class Cache: Instantiable {
			    public init(feedBuilder: Instantiator<Feed>, sorterBuilder: Instantiator<Sorter>) {
			        self.feedBuilder = feedBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Instantiated let feedBuilder: Instantiator<Feed>
			    @Instantiated let sorterBuilder: Instantiator<Sorter>
			}
			"""#),
		],
		program: { _ in #"""
		describe("Cache.mock", Cache.mock(), rounds: 3)
		describe("Cache.mock, tag", Cache.mock(tag_LabeledBuilder: { Note(text: "note") }), rounds: 3)
		describe("Cache.mock, entry", Cache.mock(safeDIOverrides: .init(sorterBuilder: .init(tag: .init(name: "entry")))), rounds: 3)
		"""# },
	)

	/// The fill of a called public mock's place builds another public mock inline, which has a place of its own that holds
	/// the value itself. The mock that hands over the fill takes a builder for such a place, since the called mock has one.
	static let fillBuildsPublicMockInline = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}
			public protocol Badged {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(badge: any Badged, label: any Labeled) {
			        self.badge = badge
			        self.label = label
			    }
			    @Instantiated let badge: any Badged
			    @Instantiated let label: any Labeled
			}

			@Instantiable(generateMock: .public)
			public final class Crate: Instantiable {
			    public init(ink: Ink, label: any Labeled) {
			        self.ink = ink
			        self.label = label
			    }
			    @Instantiated let ink: Ink
			    @Instantiated let label: any Labeled
			}

			@Instantiable
			public final class Ink: Instantiable {
			    public init() {}
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Labeled { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(ink: Ink?) {
			        self.ink = ink
			    }
			    @Received(onlyIfAvailable: true) let ink: Ink?
			}

			@Instantiable(fulfillingAdditionalTypes: [Badged.self])
			public final class Pin: Instantiable, Badged {
			    public init(crate: Crate) {
			        self.crate = crate
			    }
			    @Instantiated let crate: Crate
			}

			@Instantiable(generateMock: .public)
			public final class Yard: Instantiable {
			    public init(shelf: Shelf) {
			        self.shelf = shelf
			    }
			    @Instantiated let shelf: Shelf
			}

			@Instantiable(generateMock: true)
			public final class Lane: Instantiable {
			    public init(shelf: Shelf) {
			        self.shelf = shelf
			    }
			    @Instantiated let shelf: Shelf
			}
			"""#),
		],
		program: { _ in #"""
		describe("Yard.mock", Yard.mock())
		describe("Yard.mock, label", Yard.mock(labeledBuilder: { Note(text: "note") }))
		describe("Lane.mock, label", Lane.mock(labeledBuilder: { Note(text: "note") }))
		"""# },
	)

	/// A module’s mock hands a public mock a sibling’s builder, in a loop, and what the sibling builds holds the value
	/// of a place itself, not a wrapper, that the mock takes a builder for. The mock is public.
	static let siblingHandedToPublicMockHoldsValueOfPlace = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Feed: Instantiable {
			    init(feedBuilder: Instantiator<Feed>, sorterBuilder: Instantiator<Sorter>) {
			        self.feedBuilder = feedBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Received let feedBuilder: Instantiator<Feed>
			    @Received let sorterBuilder: Instantiator<Sorter>
			}

			@Instantiable(generateDependencyTree: true)
			public final class Sorter: Instantiable {
			    public init(feedBuilder: Instantiator<Feed>, tag: any Labeled) {
			        self.feedBuilder = feedBuilder
			        self.tag = tag
			    }
			    @Received let feedBuilder: Instantiator<Feed>
			    @Instantiated(fulfilledByType: "Tag") let tag: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Labeled { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(name: String = "tag") {
			        self.name = name
			    }
			    let name: String
			}

			@Instantiable(generateMock: .public)
			public final class Cache: Instantiable {
			    public init(feedBuilder: Instantiator<Feed>, sorterBuilder: Instantiator<Sorter>) {
			        self.feedBuilder = feedBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Instantiated let feedBuilder: Instantiator<Feed>
			    @Instantiated let sorterBuilder: Instantiator<Sorter>
			}
			"""#),
		],
		program: { _ in #"""
		describe("Cache.mock", Cache.mock(), rounds: 3)
		describe("Cache.mock, tag", Cache.mock(tag_LabeledBuilder: { Note(text: "note") }), rounds: 3)
		describe("Cache.mock, entry", Cache.mock(safeDIOverrides: .init(sorterBuilder: .init(tag: .init(name: "entry")))), rounds: 3)
		"""# },
	)

	/// What fills a place of a called public mock builds a type that calls another public mock twice, once lazily. That mock
	/// has a place of the same kind, so the fill leads back to itself.
	static let fillHoldsTwoCallsThatItFills = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Board: Instantiable {
			    init(lid: Lid, boardAgainBuilder: Instantiator<Board>) {
			        self.lid = lid
			        self.boardAgainBuilder = boardAgainBuilder
			    }
			    @Instantiated let lid: Lid
			    @Instantiated let boardAgainBuilder: Instantiator<Board>
			}

			@Instantiable
			public final class Lid: Instantiable {
			    init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}

			@Instantiable(generateMock: .public)
			public final class Rack: Instantiable {
			    init(hook: Hook) {
			        self.hook = hook
			    }
			    @Instantiated let hook: Hook
			}

			@Instantiable
			public final class Hook: Instantiable {
			    init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Labeled { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable
			public final class Case: Instantiable {
			    public init(lazyRack: LazilyInstantiated<Rack>, secondRack: Rack) {
			        self.lazyRack = lazyRack
			        self.secondRack = secondRack
			    }
			    @Instantiated let lazyRack: LazilyInstantiated<Rack>
			    @Instantiated let secondRack: Rack
			}

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled, @unchecked Sendable {
			    public init(caseBuilder: Instantiator<Case>) {
			        self.caseBuilder = caseBuilder
			    }
			    @Instantiated let caseBuilder: Instantiator<Case>
			}

			@Instantiable(generateMock: true)
			public final class Cache: Instantiable {
			    public init(boardBuilder: Instantiator<Board>) {
			        self.boardBuilder = boardBuilder
			    }
			    @Instantiated let boardBuilder: Instantiator<Board>
			}
			"""#),
		],
		program: { _ in #"""
		describe("Cache.mock", Cache.mock(), rounds: 3)
		describe("Cache.mock, label", Cache.mock(labeledBuilder: { Note(text: "note") }), rounds: 3)
		"""# },
	)

	/// What fills a place of a called public mock calls that mock again, and the mock builds the place beneath a
	/// `Sendable` builder and beneath a plain one.
	static let fillCallsPublicMockThatBuildsPlacePlainlyAndSendably = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Home: Instantiable, @unchecked Sendable {
			    init(listBuilder: SendableInstantiator<List>, gridBuilder: Instantiator<Grid>) {
			        self.listBuilder = listBuilder
			        self.gridBuilder = gridBuilder
			    }
			    @Instantiated let listBuilder: SendableInstantiator<List>
			    @Instantiated let gridBuilder: Instantiator<Grid>
			}

			@Instantiable
			public final class List: Instantiable, @unchecked Sendable {
			    init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}

			@Instantiable
			public final class Grid: Instantiable, @unchecked Sendable {
			    init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Note: Labeled { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled, @unchecked Sendable {
			    public init(homeAgainBuilder: Instantiator<Home>) {
			        self.homeAgainBuilder = homeAgainBuilder
			    }
			    @Instantiated let homeAgainBuilder: Instantiator<Home>
			}

			@Instantiable(generateMock: .public)
			public final class Cache: Instantiable, @unchecked Sendable {
			    public init(homeBuilder: Instantiator<Home>) {
			        self.homeBuilder = homeBuilder
			    }
			    @Instantiated let homeBuilder: Instantiator<Home>
			}
			"""#),
		],
		program: { _ in #"""
		describe("Cache.mock", Cache.mock(), rounds: 3)
		describe("Cache.mock, plain label", Cache.mock(labeledBuilder: { Note(text: "note") }), rounds: 3)
		describe("Cache.mock, Sendable label", Cache.mock(labeledSendableBuilder: { Note(text: "note") }), rounds: 3)
		"""# },
	)

	/// What fills the place of another module’s `Shelf` calls the public mock of `Player` without a `volume`, whose type
	/// `Feature` can’t name, beside a type that receives a `volume` of another type.
	static let fillHoldsCallThatOmitsValueBesideItsLabel = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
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
			    init(volume: Volume?, name: String = "player") {
			        self.volume = volume
			        self.name = name
			    }
			    @Received(onlyIfAvailable: true) let volume: Volume?
			    let name: String
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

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
			    public init(volume: Double?, name: String = "knob") {
			        self.volume = volume
			        self.name = name
			    }
			    @Received(onlyIfAvailable: true) let volume: Double?
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(), rounds: 1)
		describe("Home.mock, volume", Home.mock(safeDIOverrides: .init(volume: 2.5)), rounds: 1)
		"""# },
	)

	/// What fills the place of another module’s `Shelf` calls the public mock of `Player` without a `volume`, whose type
	/// `Feature` can’t name, beside a type that receives the
	/// `volume` of `Feature`’s own type of that name under another label.
	static let fillHoldsCallThatOmitsValueBesideRename = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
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
			    init(volume: Volume?, name: String = "player") {
			        self.volume = volume
			        self.name = name
			    }
			    @Received(onlyIfAvailable: true) let volume: Volume?
			    let name: String
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Volume {
			    public init(level: Double) {
			        self.level = level
			    }
			    let level: Double
			}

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
			    public init(loudness: Volume?, name: String = "knob") {
			        self.loudness = loudness
			        self.name = name
			    }
			    @Received(fulfilledByDependencyNamed: "volume", ofType: Volume.self, onlyIfAvailable: true) let loudness: Volume?
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(), rounds: 1)
		describe("Home.mock, volume", Home.mock(safeDIOverrides: .init(volume: Volume(level: 2.5))), rounds: 1)
		"""# },
	)

	/// The public mock of `Monitor` publishes the place of `Cache`, and its `Router` is in a loop through the call of
	/// `Engine`’s public mock, whose place `Router` fills. Random app 131525 has this shape.
	static let publicMockPublishesPlaceOfTypeThatFillsPlaceOfCallInLoop = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Vending: AnyObject {}
			public protocol Detecting {}
			public final class Beacon: Detecting { public init() {} }

			@Instantiable(generateMock: .public)
			public final class Engine: Instantiable {
			    init(vendingBuilder: ErasedInstantiator<(), any Vending>, name: String = "engine") {
			        self.vendingBuilder = vendingBuilder
			        self.name = name
			    }
			    @Instantiated(fulfilledByType: "Router") let vendingBuilder: ErasedInstantiator<(), any Vending>
			    let name: String
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: .public)
			public final class Monitor: Instantiable {
			    init(router: Router) {
			        self.router = router
			    }
			    @Instantiated let router: Router
			}

			@Instantiable
			public final class Router: Instantiable, Vending {
			    public init(engineBuilder: Instantiator<Engine>, spareEngineBuilder: Instantiator<Engine>, cacheBuilder: Instantiator<Cache>) {
			        self.engineBuilder = engineBuilder
			        self.spareEngineBuilder = spareEngineBuilder
			        self.cacheBuilder = cacheBuilder
			    }
			    @Instantiated let engineBuilder: Instantiator<Engine>
			    @Instantiated let spareEngineBuilder: Instantiator<Engine>
			    @Instantiated let cacheBuilder: Instantiator<Cache>
			}

			@Instantiable
			public final class Cache: Instantiable {
			    public init(detecting: any Detecting, name: String = "cache") {
			        self.detecting = detecting
			        self.name = name
			    }
			    @Instantiated let detecting: any Detecting
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Monitor.mock", Monitor.mock(detectingBuilder: { Beacon() }), rounds: 2)
		"""# },
	)

	/// A public mock takes the builder of its own type, erased, for the type in its loop that receives it, and the mocked type
	/// has a hand-written mock and holds that type plainly and lazily. Random app 100224 has this shape.
	static let publicMockIsPassedErasedBuilderOfItsOwnType = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Rowing: Sendable {}

			public struct AnyRowing: Sendable {
			    public init(_ value: any Rowing) {
			        self.value = value
			    }
			    let value: any Rowing
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Rowing).self], generateMock: .public, customMockName: "customMock")
			public final class Parser: Rowing, Instantiable, @unchecked Sendable {
			    init(store: Store, laterStore: LazilyInstantiated<Store>, name: String = "parser") {
			        self.store = store
			        self.laterStore = laterStore
			        self.name = name
			    }
			    public static func customMock(store: Store, laterStore: LazilyInstantiated<Store>) -> Parser {
			        Parser(store: store, laterStore: laterStore)
			    }
			    @Instantiated let store: Store
			    @Instantiated let laterStore: LazilyInstantiated<Store>
			    let name: String
			}

			@Instantiable
			public final class Store: Instantiable {
			    public init(rowingBuilder: SendableErasedInstantiator<(), AnyRowing>, parserBuilder: Instantiator<Parser>, name: String = "store") {
			        self.rowingBuilder = rowingBuilder
			        self.parserBuilder = parserBuilder
			        self.name = name
			    }
			    @Received let rowingBuilder: SendableErasedInstantiator<(), AnyRowing>
			    @Instantiated let parserBuilder: Instantiator<Parser>
			    let name: String
			}

			@Instantiable
			public final class Page: Instantiable {
			    public init(rowingBuilder: SendableErasedInstantiator<(), AnyRowing>, parser: Parser) {
			        self.rowingBuilder = rowingBuilder
			        self.parser = parser
			    }
			    @Instantiated(fulfilledByType: "Parser", erasedToConcreteExistential: true) let rowingBuilder: SendableErasedInstantiator<(), AnyRowing>
			    @Instantiated let parser: Parser
			}
			"""#),
		],
		program: { order in #"""
		struct Guest: Rowing {}
		func name(_ rowing: AnyRowing) -> String {
		    guard let parser = rowing.value as? Parser else { return "passed" }
		    return "\(parser.name) \(parser.store.name) \(parser.laterStore.instance.name)"
		}
		func names(_ parser: Parser) -> String {
		    [parser, parser.store.parserBuilder.instantiate(), parser.laterStore.instance.parserBuilder.instantiate()]
		        .flatMap { [$0.store, $0.laterStore.instance] }
		        .map { "\($0.name)(\(name($0.rowingBuilder.instantiate())))" }
		        .joined(separator: ", ")
		}
		let guest = SendableErasedInstantiator<(), AnyRowing> { AnyRowing(Guest()) }
		let entries = Parser.SafeDIOverrides(
		    rowingBuilder: .init(\#(order.arranged(#"store: .init(name: "a")"#, #"laterStore: .init(name: "b")"#)), { Parser(store: $0, laterStore: $1, name: "own") }),
		    \#(order.arranged(#"store: .init(name: "c")"#, #"laterStore: .init(name: "d")"#))
		)
		print("Parser.mock:", names(.mock()))
		print("Parser.mock, passed:", names(.mock(rowingBuilder: guest)))
		print("Parser.mock, entries:", names(.mock(safeDIOverrides: entries)))
		print("Parser.mock, passed, entries:", names(.mock(rowingBuilder: guest, safeDIOverrides: entries)))
		"""# },
	)

	/// A public mock takes the builder of its own type, which a type beneath its other builder declares again. Random app
	/// 100909 has this shape.
	static let publicMockIsPassedBuilderDeclaredAgainBeneathSibling = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public struct Index: Instantiable, @unchecked Sendable {
			    init(indexBuilder: SendableInstantiator<Index>, storeBuilder: SendableInstantiator<Store>, name: String = "index") {
			        self.indexBuilder = indexBuilder
			        self.storeBuilder = storeBuilder
			        self.name = name
			    }
			    @Received let indexBuilder: SendableInstantiator<Index>
			    @Received let storeBuilder: SendableInstantiator<Store>
			    let name: String
			}

			@Instantiable
			public final class Store: Instantiable, @unchecked Sendable {
			    init(service: Service) {
			        self.service = service
			    }
			    @Instantiated let service: Service
			}

			@Instantiable
			public struct Service: Instantiable, @unchecked Sendable {
			    init(storeBuilder: SendableInstantiator<Store>, indexBuilder: SendableInstantiator<Index>) {
			        self.storeBuilder = storeBuilder
			        self.indexBuilder = indexBuilder
			    }
			    @Received let storeBuilder: SendableInstantiator<Store>
			    @Instantiated let indexBuilder: SendableInstantiator<Index>
			}

			@Instantiable
			public struct Page: Instantiable {
			    init(storeBuilder: SendableInstantiator<Store>) {
			        self.storeBuilder = storeBuilder
			    }
			    @Instantiated let storeBuilder: SendableInstantiator<Store>
			}
			"""#),
		],
		program: { _ in #"""
		func names(_ index: Index) -> String {
		    let service = index.storeBuilder.instantiate().service
		    let beneath = [service, service.storeBuilder.instantiate().service].map { $0.indexBuilder.instantiate() }
		    return ([index.indexBuilder.instantiate().name] + beneath.map { "\($0.name)(\($0.indexBuilder.instantiate().name))" }).joined(separator: ", ")
		}
		let passed = SendableInstantiator<Index> { Index(indexBuilder: SendableInstantiator { fatalError() }, storeBuilder: SendableInstantiator { fatalError() }, name: "passed") }
		let entries = Index.SafeDIOverrides(storeBuilder: .init(service: .init(indexBuilder: .init(name: "beneath"))), indexBuilder: .init(name: "own"))
		print("Index.mock:", names(.mock()))
		print("Index.mock, passed:", names(.mock(indexBuilder: passed)))
		print("Index.mock, entries:", names(.mock(safeDIOverrides: entries)))
		print("Index.mock, passed, entries:", names(.mock(indexBuilder: passed, safeDIOverrides: entries)))
		"""# },
	)

	/// `Home` receives a `brand` of its own type under the label that what fills the place of another module’s `Shelf` reads
	/// as a `Brand` only if available. `Cellar` builds a `Brand` and calls the public mock again.
	static let mockedTypeReceivesLabelFillReadsInAnotherForm = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(shelf: Shelf, brand: String, cellar: Cellar) {
			        self.shelf = shelf
			        self.brand = brand
			        self.cellar = cellar
			    }
			    @Instantiated let shelf: Shelf
			    @Received let brand: String
			    @Instantiated let cellar: Cellar
			}

			@Instantiable
			public final class Cellar: Instantiable {
			    public init(brand: Brand, shelf: Shelf) {
			        self.brand = brand
			        self.shelf = shelf
			    }
			    @Instantiated let brand: Brand
			    @Instantiated let shelf: Shelf
			}

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(brand: Brand?, ink: Ink) {
			        self.brand = brand
			        self.ink = ink
			    }
			    @Received(onlyIfAvailable: true) let brand: Brand?
			    @Instantiated let ink: Ink
			}

			@Instantiable
			public final class Ink: Instantiable {
			    public init(brand: Brand?) {
			        self.brand = brand
			    }
			    @Received(onlyIfAvailable: true) let brand: Brand?
			}

			@Instantiable
			public final class Brand: Instantiable {
			    public init(name: String = "own") {
			        self.name = name
			    }
			    let name: String
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(brand_String: "home"), rounds: 1)
		describe("Home.mock, brand set", Home.mock(brand_String: "home", safeDIOverrides: .init(brand: Brand(name: "set"))), rounds: 1)
		"""# },
	)

	/// `Home`, itself a public mock that publishes the place of `engraving`, builds `Hall`, whose `Room` calls the public mock
	/// of another module’s `Shelf`. What fills the `Sendable` builder of the shelf opens a `Room` again, so the first shelf
	/// stands outside every `@Sendable` function and every later one inside of one.
	static let fillOpensTypeAboveCallAgainInSendableFunction = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Engraving: Sendable {}
			public protocol Colored: Sendable {}
			public protocol Shown {}
			public protocol Stamped: Sendable, AnyObject {}

			public struct AnyShown {
			    public init(_ value: any Shown) { self.value = value }
			    public let value: any Shown
			}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public struct Hall: Instantiable {
			    public init(roomBuilder: ErasedInstantiator<(), AnyShown>) {
			        self.roomBuilder = roomBuilder
			    }
			    @Instantiated(fulfilledByType: "Room", erasedToConcreteExistential: true) private let roomBuilder: ErasedInstantiator<(), AnyShown>
			}

			@Instantiable
			public struct Ink: Colored, Instantiable {
			    public init() {}
			}
			"""#),
			Module(name: "Storage", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: .public)
			public final class Shelf: Instantiable, Sendable {
			    public init(stampBuilder: SendableErasedInstantiator<(), any Stamped>, engraving: (any Engraving)?) {
			        self.stampBuilder = stampBuilder
			        self.engraving = engraving
			    }
			    @Instantiated(fulfilledByType: "Tag") private let stampBuilder: SendableErasedInstantiator<(), any Stamped>
			    @Instantiated(onlyIfAvailable: true) let engraving: (any Engraving)?
			}
			"""#),
			Module(name: "App", dependencies: ["Kit", "Storage"], types: #"""
			import Kit
			import Storage

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable, Sendable {
			    init() {}
			}

			@Instantiable(isRoot: true, generateMock: .public)
			public struct Home: Instantiable {
			    public init(ink: Ink, hall: Hall, colored: (any Colored)?) {
			        self.ink = ink
			        self.colored = colored
			        self.hall = hall
			    }
			    @Instantiated let ink: Ink
			    @Instantiated let hall: Hall
			    @Received(fulfilledByDependencyNamed: "ink", ofType: Ink.self) let colored: (any Colored)?
			}

			@Instantiable
			public final class Room: Shown, Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Stamped).self])
			public final class Tag: Stamped, Instantiable {
			    public init(colored: (any Colored)?, lamp: Lamp, roomBuilder: SendableInstantiator<Room>) {
			        self.colored = colored
			        self.lamp = lamp
			        self.roomBuilder = roomBuilder
			    }
			    @Received let colored: (any Colored)?
			    @Instantiated private let lamp: Lamp
			    @Instantiated let roomBuilder: SendableInstantiator<Room>
			}
			"""#),
		],
		program: { _ in #"""
		struct Named: Engraving {
		    let name: String
		}
		describe("Home.mock", Home.mock(), rounds: 5)
		describe("Home.mock, plain builder", Home.mock(engravingOptionalBuilder: { Named(name: "plain") }), rounds: 5)
		describe("Home.mock, Sendable builder", Home.mock(engravingOptionalSendableBuilder: { Named(name: "sendable") }), rounds: 5)
		describe("Home.mock, both", Home.mock(engravingOptionalBuilder: { Named(name: "plain") }, engravingOptionalSendableBuilder: { Named(name: "sendable") }), rounds: 5)
		"""# },
	)

	/// `Vault` calls another module’s public mock of `Engine`. `Song` fills its place and has a place of its own that nothing in
	/// the module fills, so the public mock of `Player` publishes that place.
	static let fillOfCallTakesPlaceTheMockPublishes = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Track: Sendable { var name: String { get } }
			public protocol Store { var name: String { get } }
			public protocol Cover: Sendable {}

			@Instantiable(fulfillingAdditionalTypes: [Store.self], generateMock: .public)
			public final class Engine: Instantiable, Store {
			    public init(trackBuilder: SendableErasedInstantiator<(), any Track>) {
			        self.trackBuilder = trackBuilder
			    }
			    @Instantiated(fulfilledByType: "Song") let trackBuilder: SendableErasedInstantiator<(), any Track>
			    public var name: String { trackBuilder.instantiate().name }
			}
			"""#),
			Module(name: "Radio", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: .public)
			public final class Player: Instantiable {
			    public init(vaultBuilder: Instantiator<Vault>) {
			        self.vaultBuilder = vaultBuilder
			    }
			    @Instantiated public let vaultBuilder: Instantiator<Vault>
			}

			@Instantiable
			public final class Vault: Instantiable {
			    public init(engineBuilder: ErasedInstantiator<(), any Store>) {
			        self.engineBuilder = engineBuilder
			    }
			    @Instantiated(fulfilledByType: "Engine") public let engineBuilder: ErasedInstantiator<(), any Store>
			}

			@Instantiable
			public final class Song: Instantiable, Track, @unchecked Sendable {
			    package init(coverBuilder: ErasedInstantiator<(), any Cover>) {
			        self.coverBuilder = coverBuilder
			    }
			    @Instantiated(fulfilledByType: "PaperCover") let coverBuilder: ErasedInstantiator<(), any Cover>
			    public var name: String { "song in \(coverBuilder.instantiate())" }
			}
			"""#),
		],
		program: { _ in #"""
		struct TestStore: Store { let name = "the test’s store" }
		struct TestCover: Cover, CustomStringConvertible { let description = "the test’s cover" }
		func name(_ player: Player) -> String { player.vaultBuilder.instantiate().engineBuilder.instantiate().name }
		print("Player.mock:", name(.mock(paperCover_CoverSendableBuilder: { TestCover() })))
		print("Player.mock, engine set:", name(.mock(paperCover_CoverSendableBuilder: { TestCover() }, safeDIOverrides: .init(vaultBuilder: .init(engineBuilder: { _ in TestStore() })))))
		"""# },
	)

	/// The public mock of `Ember` reads `mixerBuilder` only if available. `Ledger` builds one, and the loop from `Store` through
	/// `Feed` comes to the call without passing `Ledger`.
	static let loopHandsValueNobodyProvidesToCallOfPublicMock = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable(generateMock: .public)
			public final class Ember: Instantiable, @unchecked Sendable {
			    init(part: Part, mixerBuilder: SendableInstantiator<Mixer>?) {
			        self.part = part
			        self.mixerBuilder = mixerBuilder
			    }
			    @Instantiated let part: Part
			    @Received(onlyIfAvailable: true) public let mixerBuilder: SendableInstantiator<Mixer>?
			}

			@Instantiable
			public final class Part: Instantiable, @unchecked Sendable {
			    init() {}
			}

			@Instantiable
			public final class Mixer: Instantiable, @unchecked Sendable {
			    public init(name: String = "own") {
			        self.name = name
			    }
			    public let name: String
			}
			"""#),
			Module(name: "App", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: true)
			public final class Page: Instantiable {
			    public init(store: Store) {
			        self.store = store
			    }
			    @Instantiated let store: Store
			}

			@Instantiable
			public final class Store: Instantiable, @unchecked Sendable {
			    public init(ledgerBuilder: SendableInstantiator<Ledger>, feedBuilder: SendableInstantiator<Feed>) {
			        self.ledgerBuilder = ledgerBuilder
			        self.feedBuilder = feedBuilder
			    }
			    @Instantiated let ledgerBuilder: SendableInstantiator<Ledger>
			    @Instantiated let feedBuilder: SendableInstantiator<Feed>
			}

			@Instantiable
			public final class Ledger: Instantiable, @unchecked Sendable {
			    public init(mixerBuilder: SendableInstantiator<Mixer>, spareFeedBuilder: SendableInstantiator<Feed>) {
			        self.mixerBuilder = mixerBuilder
			        self.spareFeedBuilder = spareFeedBuilder
			    }
			    @Instantiated let mixerBuilder: SendableInstantiator<Mixer>
			    @Instantiated let spareFeedBuilder: SendableInstantiator<Feed>
			}

			@Instantiable
			public final class Feed: Instantiable, @unchecked Sendable {
			    public init(ember: Ember, storeBuilder: SendableInstantiator<Store>) {
			        self.ember = ember
			        self.storeBuilder = storeBuilder
			    }
			    @Instantiated let ember: Ember
			    @Instantiated let storeBuilder: SendableInstantiator<Store>
			}
			"""#),
		],
		program: { _ in #"""
		func names(_ page: Page) -> String {
		    let ledger = page.store.ledgerBuilder.instantiate()
		    let feeds = [page.store.feedBuilder.instantiate(), ledger.spareFeedBuilder.instantiate()]
		    return (feeds + feeds.map { $0.storeBuilder.instantiate().feedBuilder.instantiate() }).map { $0.ember.mixerBuilder?.instantiate().name ?? "nil" }.joined(separator: ", ")
		}
		print("Page.mock:", names(.mock()))
		print("Page.mock, mixer set:", names(.mock(safeDIOverrides: .init(mixerBuilder: SendableInstantiator { Mixer(name: "set") }))))
		"""# },
	)

	/// `Queue` fills a place of the public mock of `Courier` and builds a `Courier` in a `@Sendable` function, whose other
	/// place nothing fills. The public mock of `Monitor` comes to the same call.
	static let sendableFillCallsPublicMockAgainBesidePublicMockThatPassesUpItsPlace = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Cover {}
			public protocol Vending: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Courier: Instantiable {
			    init(coverBuilder: ErasedInstantiator<(), any Cover>, queue: any Vending) {
			        self.coverBuilder = coverBuilder
			        self.queue = queue
			    }
			    @Instantiated(fulfilledByType: "PaperCover") public let coverBuilder: ErasedInstantiator<(), any Cover>
			    @Instantiated public let queue: any Vending
			}
			"""#),
			Module(name: "App", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: true)
			public final class Loader: Instantiable {
			    public init(courier: Courier) {
			        self.courier = courier
			    }
			    @Instantiated let courier: Courier
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Vending).self])
			public final class Queue: Instantiable, Vending {
			    public init(courierBuilder: SendableInstantiator<Courier>) {
			        self.courierBuilder = courierBuilder
			    }
			    @Instantiated let courierBuilder: SendableInstantiator<Courier>
			}

			@Instantiable(generateMock: .public)
			public final class Monitor: Instantiable {
			    public init(queueBuilder: SendableInstantiator<Queue>) {
			        self.queueBuilder = queueBuilder
			    }
			    @Instantiated let queueBuilder: SendableInstantiator<Queue>
			}
			"""#),
		],
		program: { _ in #"""
		struct TestCover: Cover, CustomStringConvertible { let description = "the test’s cover" }
		let courier = Loader.mock(paperCover_CoverSendableBuilder: { TestCover() }).courier
		let second = (courier.queue as! Queue).courierBuilder.instantiate()
		let third = (second.queue as! Queue).courierBuilder.instantiate()
		print("Loader.mock:", [courier, second, third].map { "\($0.coverBuilder.instantiate())" }.joined(separator: ", "))
		"""# },
	)

	/// `Zinc`, itself a public mock that publishes the place of `ripple`, builds `Vesper`, which calls the public mock of
	/// another module’s `Vault` and builds `Dune` only when its value is read. What fills the `Sendable` builder of the vault
	/// opens a `Zinc` again, so only the first `Dune` stands outside every `@Sendable` function, and only it reads the place.
	static let fillOpensMockedTypeAgainAboveReaderOfPlace = Self(
		modules: [
			moduleWhoseTypesReadRipple,
			Module(name: "App", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Indigo.self], generateMock: .public)
			public final class Zinc: Instantiable, Indigo {
			    public init(vesperBuilder: Instantiator<Vesper>) {
			        self.vesperBuilder = vesperBuilder
			    }
			    @Instantiated public let vesperBuilder: Instantiator<Vesper>
			}
			"""#),
		],
		program: { _ in #"""
		struct Named: Rippling {
		    let name: String
		}
		describe("Zinc.mock", Zinc.mock(), rounds: 5)
		describe("Zinc.mock, plain builder", Zinc.mock(ripplingOptionalBuilder: { Named(name: "plain") }), rounds: 5)
		"""# },
	)

	/// As above, but each `Zinc` holds a `Drift`, which reads the place too: the later `Zinc`s are built inside `@Sendable`
	/// functions, so their `Drift` and `Dune` read the `@Sendable` builder, and the first ones the plain one.
	static let laterRoundOfMockedTypeReadsPlaceToo = Self(
		modules: [
			moduleWhoseTypesReadRipple,
			Module(name: "App", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Indigo.self], generateMock: .public)
			public final class Zinc: Instantiable, Indigo {
			    public init(drift: Drift, vesperBuilder: Instantiator<Vesper>) {
			        self.drift = drift
			        self.vesperBuilder = vesperBuilder
			    }
			    @Instantiated public let drift: Drift
			    @Instantiated public let vesperBuilder: Instantiator<Vesper>
			}
			"""#),
		],
		program: { _ in #"""
		struct Named: Rippling {
		    let name: String
		}
		describe("Zinc.mock, both builders", Zinc.mock(ripplingOptionalBuilder: { Named(name: "plain") }, ripplingOptionalSendableBuilder: { Named(name: "sendable") }), rounds: 5)
		"""# },
	)

	/// As above, but `Top`, which no fill opens again, holds the `Drift` beside the `Zinc`: nothing inside a `@Sendable`
	/// function reads the place.
	static let mockedTypeOutsideLoopReadsPlaceBesideIt = Self(
		modules: [
			moduleWhoseTypesReadRipple,
			Module(name: "App", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Indigo.self], generateMock: .public)
			public final class Zinc: Instantiable, Indigo {
			    public init(vesperBuilder: Instantiator<Vesper>) {
			        self.vesperBuilder = vesperBuilder
			    }
			    @Instantiated public let vesperBuilder: Instantiator<Vesper>
			}

			@Instantiable(generateMock: .public)
			public final class Top: Instantiable {
			    public init(drift: Drift, zinc: Zinc) {
			        self.drift = drift
			        self.zinc = zinc
			    }
			    @Instantiated public let drift: Drift
			    @Instantiated public let zinc: Zinc
			}
			"""#),
		],
		program: { _ in #"""
		struct Named: Rippling {
		    let name: String
		}
		describe("Top.mock, plain builder", Top.mock(ripplingOptionalBuilder: { Named(name: "plain") }), rounds: 5)
		"""# },
	)

	/// `Dune` and `Drift` read the place of `ripple`, which nothing in the module fills, and `Vesper` calls the public mock of
	/// `Vault`, whose `Sendable` builder another module fills.
	private static let moduleWhoseTypesReadRipple = Module(name: "Kit", dependencies: [], types: #"""
	public protocol Rippling: Sendable {}
	public protocol Indigo {}

	@Instantiable
	public struct Vesper: Instantiable {
	    public init(vault: Vault, dune: LazilyInstantiated<Dune>) {
	        self.vault = vault
	        self.dune = dune
	    }
	    @Instantiated public let vault: Vault
	    @Instantiated public let dune: LazilyInstantiated<Dune>
	}

	@Instantiable(generateMock: .public)
	public struct Vault: Instantiable {
	    init(indigoBuilder: SendableErasedInstantiator<(), any Indigo>) {
	        self.indigoBuilder = indigoBuilder
	    }
	    @Instantiated(fulfilledByType: "Zinc") public let indigoBuilder: SendableErasedInstantiator<(), any Indigo>
	}

	@Instantiable
	public final class Dune: Instantiable {
	    public init(ripple: (any Rippling)?) {
	        self.ripple = ripple
	    }
	    @Instantiated(onlyIfAvailable: true) public let ripple: (any Rippling)?
	}

	@Instantiable
	public final class Drift: Instantiable {
	    public init(ripple: (any Rippling)?) {
	        self.ripple = ripple
	    }
	    @Instantiated(onlyIfAvailable: true) public let ripple: (any Rippling)?
	}
	"""#)

	/// What fills the place of the `Lamp` that `Room` calls the public mock of builds a `Room` again and reads the name of
	/// the `Room` it is built for.
	static let fillBuildsCallerOfPublicMockAgain = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(roomBuilder: Instantiator<Room>) {
			        self.roomBuilder = roomBuilder
			    }
			    @Instantiated let roomBuilder: Instantiator<Room>
			}

			@Instantiable
			public final class Room: Instantiable {
			    public init(name: String, lamp: Lamp, color: String = "white") {
			        self.name = name
			        self.lamp = lamp
			        self.color = color
			    }
			    @Forwarded let name: String
			    @Instantiated let lamp: Lamp
			    let color: String
			}

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init(roomBuilder: Instantiator<Room>, name: String?) {
			        self.roomBuilder = roomBuilder
			        self.name = name
			    }
			    @Instantiated let roomBuilder: Instantiator<Room>
			    @Received(onlyIfAvailable: true) let name: String?
			}
			"""#),
		],
		program: { _ in #"""
		describe("House.mock", House.mock(), rounds: 2)
		// A mock configuration that holds a member for the lamp too makes no function of this type.
		let configuration: (String, ((String, Lamp, String) -> Room)?) -> Room.SafeDIMockConfiguration = Room.SafeDIMockConfiguration.init(color:_:)
		describe("House.mock, green room", House.mock(safeDIOverrides: .init(roomBuilder: configuration("green", nil))), rounds: 2)
		"""# },
	)

	/// What fills the place of the `Lamp` that `Room` calls the public mock of builds a `Room` again. Only another public mock
	/// that it calls, of `Switch`, reads the name of the `Room` it is built for, so a test can put a lamp of its own in place
	/// of the call.
	static let onlyPublicMockReadsNameInFillThatBuildsItsCallerAgain = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}

			@Instantiable(generateMock: .public)
			public final class Switch: Instantiable {
			    init(name: String?) {
			        self.name = name
			    }
			    @Received(onlyIfAvailable: true) let name: String?
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Fixed: Shading { public init() {} }

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(roomBuilder: Instantiator<Room>) {
			        self.roomBuilder = roomBuilder
			    }
			    @Instantiated let roomBuilder: Instantiator<Room>
			}

			@Instantiable
			public final class Room: Instantiable {
			    public init(name: String, lamp: Lamp) {
			        self.name = name
			        self.lamp = lamp
			    }
			    @Forwarded let name: String
			    @Instantiated let lamp: Lamp
			}

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init(roomBuilder: Instantiator<Room>, switchBuilder: Instantiator<Switch>) {
			        self.roomBuilder = roomBuilder
			        self.switchBuilder = switchBuilder
			    }
			    @Instantiated let roomBuilder: Instantiator<Room>
			    @Instantiated let switchBuilder: Instantiator<Switch>
			}
			"""#),
		],
		program: { _ in #"""
		describe("House.mock", House.mock(), rounds: 2)
		describe("House.mock, lamp of the test", House.mock(safeDIOverrides: .init(roomBuilder: .init(lamp: { _ in Lamp.mock(shadingBuilder: { Fixed() }) }))), rounds: 2)
		"""# },
	)

	/// `Screen` hands the public mock of `Panel` that it calls its `Sorter`, whose `Shared` holds a place that `Kit` sees nothing
	/// for. `Header`, beneath no public mock and not handed to one, holds a `Shared` too.
	static let siblingHandedToPublicMockSharesTypeOfPlaceWithAnotherType = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}

			@Instantiable
			public final class Shared: Instantiable {
			    public init(shade: any Shading) {
			        self.shade = shade
			    }
			    @Instantiated let shade: any Shading
			}

			@Instantiable
			final class Secret: Instantiable {
			    init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(secret: Secret, shared: Shared, panelBuilder: Instantiator<Panel>, sorterBuilder: Instantiator<Sorter>) {
			        self.secret = secret
			        self.shared = shared
			        self.panelBuilder = panelBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Instantiated let secret: Secret
			    @Instantiated let shared: Shared
			    @Received let panelBuilder: Instantiator<Panel>
			    @Received let sorterBuilder: Instantiator<Sorter>
			}

			@Instantiable
			public final class Sorter: Instantiable {
			    public init(shared: Shared, panelBuilder: Instantiator<Panel>) {
			        self.shared = shared
			        self.panelBuilder = panelBuilder
			    }
			    @Instantiated let shared: Shared
			    @Received let panelBuilder: Instantiator<Panel>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Fixed: Shading { public init() {} }

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init() {}
			}

			@Instantiable
			public final class Header: Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }
			    @Instantiated let shared: Shared
			}

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(panelBuilder: Instantiator<Panel>, sorterBuilder: Instantiator<Sorter>, header: Header) {
			        self.panelBuilder = panelBuilder
			        self.sorterBuilder = sorterBuilder
			        self.header = header
			    }
			    @Instantiated let panelBuilder: Instantiator<Panel>
			    @Instantiated let sorterBuilder: Instantiator<Sorter>
			    @Instantiated let header: Header
			}
			"""#),
		],
		program: { _ in #"""
		describe("Screen.mock", Screen.mock(shadingBuilder: { Fixed() }), rounds: 1)
		"""# },
	)

	/// `Screen` holds a `Shared` in `Header` and beneath two public mocks that it builds inline. `Kit`, which declares `Plaid`,
	/// sees nothing for either place of `Shared`. `Brand`, which declares `Quilt`, sees `Shade` for one of them.
	static let typeWithPlaceStandsBeneathPublicMocksOfModuleThatSeesFillAndOfOneThatDoesNot = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}
			public protocol Tinted {}

			@Instantiable
			public final class Shared: Instantiable {
			    public init(shade: any Shading, tint: any Tinted) {
			        self.shade = shade
			        self.tint = tint
			    }
			    @Instantiated let shade: any Shading
			    @Instantiated let tint: any Tinted
			}

			@Instantiable
			final class Secret: Instantiable {
			    init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Plaid: Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }
			    @Instantiated let shared: Shared
			}

			@Instantiable(generateMock: .public)
			public final class Rug: Instantiable {
			    init(secret: Secret, shade: any Shading, tint: any Tinted) {
			        self.secret = secret
			        self.shade = shade
			        self.tint = tint
			    }
			    @Instantiated let secret: Secret
			    @Instantiated let shade: any Shading
			    @Instantiated let tint: any Tinted
			}
			"""#),
			Module(name: "Brand", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Quilt: Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }
			    @Instantiated let shared: Shared
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit", "Brand"], types: #"""
			import Brand
			import Kit

			public struct Fixed: Shading, Tinted { public init() {} }

			@Instantiable(fulfillingAdditionalTypes: [Tinted.self])
			public final class Tint: Instantiable, Tinted {
			    public init() {}
			}

			@Instantiable
			public final class Header: Instantiable {
			    public init(shared: Shared) {
			        self.shared = shared
			    }
			    @Instantiated let shared: Shared
			}

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(header: Header, plaid: Plaid, quilt: Quilt, rug: Rug) {
			        self.header = header
			        self.plaid = plaid
			        self.quilt = quilt
			        self.rug = rug
			    }
			    @Instantiated let header: Header
			    @Instantiated let plaid: Plaid
			    @Instantiated let quilt: Quilt
			    @Instantiated let rug: Rug
			}
			"""#),
		],
		program: { _ in #"""
		describe("Screen.mock", Screen.mock(shadingBuilder: { Fixed() }, tintedBuilder: { Fixed() }), rounds: 1)
		"""# },
	)

	/// A module’s public mock builds two siblings with the public mocks of another module, in a loop with its own builder. `Sorter`’s
	/// mock takes overrides, and `Draft`’s takes none, so its entry is a closure in place of the call.
	static let siblingsHandedToPublicMockHavePublicMocksOfTheirOwn = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Feeding {}

			@Instantiable
			public final class Label: Instantiable {
			    public init(name: String = "label") { self.name = name }
			    let name: String
			}

			@Instantiable
			final class Secret: Instantiable {
			    init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Sorter: Instantiable {
			    init(feedBuilder: ErasedInstantiator<(), any Feeding>, label: Label, secret: Secret) {
			        self.feedBuilder = feedBuilder
			        self.label = label
			        self.secret = secret
			    }
			    @Received let feedBuilder: ErasedInstantiator<(), any Feeding>
			    @Instantiated let label: Label
			    @Instantiated let secret: Secret
			}

			@Instantiable(generateMock: .public)
			public final class Draft: Instantiable {
			    init(feedBuilder: ErasedInstantiator<(), any Feeding>, name: String = "draft") {
			        self.feedBuilder = feedBuilder
			        self.name = name
			    }
			    @Received let feedBuilder: ErasedInstantiator<(), any Feeding>
			    let name: String
			}
			"""#),
			Module(name: "Media", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable
			final class Safe: Instantiable {
			    init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Feeding.self], generateMock: .public)
			public final class Feed: Instantiable, Feeding {
			    init(draftBuilder: Instantiator<Draft>, feedBuilder: ErasedInstantiator<(), any Feeding>, safe: Safe, sorterBuilder: Instantiator<Sorter>) {
			        self.draftBuilder = draftBuilder
			        self.feedBuilder = feedBuilder
			        self.safe = safe
			        self.sorterBuilder = sorterBuilder
			    }
			    @Received let draftBuilder: Instantiator<Draft>
			    @Received let feedBuilder: ErasedInstantiator<(), any Feeding>
			    @Instantiated let safe: Safe
			    @Received let sorterBuilder: Instantiator<Sorter>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit", "Media"], types: #"""
			import Kit
			import Media

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(draftBuilder: Instantiator<Draft>, feedBuilder: ErasedInstantiator<(), any Feeding>, sorterBuilder: Instantiator<Sorter>) {
			        self.draftBuilder = draftBuilder
			        self.feedBuilder = feedBuilder
			        self.sorterBuilder = sorterBuilder
			    }
			    @Instantiated let draftBuilder: Instantiator<Draft>
			    @Instantiated(fulfilledByType: "Feed") let feedBuilder: ErasedInstantiator<(), any Feeding>
			    @Instantiated let sorterBuilder: Instantiator<Sorter>
			}
			"""#),
		],
		program: { order in #"""
		func names(_ feeding: any Feeding) -> String {
		    let feed = feeding as! Feed
		    let next = feed.feedBuilder.instantiate() as! Feed
		    return [feed, next].map { "\($0.draftBuilder.instantiate().name) \($0.sorterBuilder.instantiate().label.name)" }.joined(separator: ", ")
		}
		func names(_ screen: Screen) -> String {
		    "\(screen.draftBuilder.instantiate().name) \(screen.sorterBuilder.instantiate().label.name); \(names(screen.feedBuilder.instantiate()))"
		}
		func entries(_ name: String) -> Feed.SafeDIOverrides {
		    Feed.SafeDIOverrides(\#(order.arranged(#"draftBuilder: { Draft(feedBuilder: $0, name: name) }"#, #"sorterBuilder: .init(label: .init(name: name))"#)))
		}
		let draft = Instantiator<Draft> { Draft(feedBuilder: ErasedInstantiator { fatalError() }, name: "passed") }
		let sorter = Instantiator<Sorter> { Sorter(feedBuilder: ErasedInstantiator { fatalError() }, label: Label(name: "passed"), secret: Secret()) }
		print("Screen.mock:", names(Screen.mock()))
		print("Screen.mock, entries of Feed:", names(Screen.mock(safeDIOverrides: .init(feedBuilder: entries("feed")))))
		print("Screen.mock, entries of Screen:", names(Screen.mock(safeDIOverrides: .init(\#(order.arranged(#"draftBuilder: { Draft(feedBuilder: $0, name: "screen") }"#, #"sorterBuilder: .init(label: .init(name: "screen"))"#))))))
		print("Feed.mock, entries:", names(Feed.mock(safeDIOverrides: entries("feed"))))
		print("Feed.mock, passed, entries:", names(Feed.mock(draftBuilder: draft, sorterBuilder: sorter, safeDIOverrides: entries("feed"))))
		"""# },
	)

	/// `Menu`’s public mock builds the loop of `Home` and `Feed` and calls the public mock of `Showcase`, whose place `Player` fills,
	/// which builds the loop again.
	static let fillOfCalledPublicMockBuildsLoopOfPublicMockAgain = Self(
		modules: [
			Module(name: "Library", dependencies: [], types: #"""
			public protocol Screening {}

			public final class Engine: Sendable {
			    public init() {}
			}

			@Instantiable
			public final class Home: Instantiable {
			    public init(menuBuilder: ErasedInstantiator<(), any Screening>, settingsBuilder: ErasedInstantiator<(), any Screening>, feed: Feed) {
			        self.menuBuilder = menuBuilder
			        self.settingsBuilder = settingsBuilder
			        self.feed = feed
			    }

			    @Instantiated(fulfilledByType: "Menu") let menuBuilder: ErasedInstantiator<(), any Screening>
			    @Instantiated(fulfilledByType: "Settings") let settingsBuilder: ErasedInstantiator<(), any Screening>
			    @Instantiated let feed: Feed
			}

			@Instantiable
			public final class Feed: Instantiable {
			    public init(engine: Engine, homeBuilder: Instantiator<Home>) {
			        self.engine = engine
			        self.homeBuilder = homeBuilder
			    }

			    @Instantiated let engine: Engine
			    @Instantiated let homeBuilder: Instantiator<Home>
			}

			@Instantiable(generateMock: .public)
			public struct Showcase: Instantiable {
			    public init(playerBuilder: SendableErasedInstantiator<(), any Sendable>) {
			        self.playerBuilder = playerBuilder
			    }

			    @Instantiated(fulfilledByType: "Player") let playerBuilder: SendableErasedInstantiator<(), any Sendable>
			}
			"""#),
			Module(name: "Media", dependencies: ["Library"], types: #"""
			import Library

			@Instantiable
			public actor Player: Instantiable {
			    public init(feedBuilder: SendableInstantiator<Feed>) {
			        self.feedBuilder = feedBuilder
			    }

			    @Instantiated let feedBuilder: SendableInstantiator<Feed>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Library", "Media"], types: #"""
			import Library
			import Media

			@Instantiable
			public struct Settings: Screening, Instantiable {
			    public init(showcase: Showcase) {
			        self.showcase = showcase
			    }

			    @Instantiated let showcase: Showcase
			}

			@Instantiable(generateMock: .public)
			public struct Menu: Screening, Instantiable, Sendable {
			    init(startBuilder: SendableInstantiator<Home>) {
			        self.startBuilder = startBuilder
			    }

			    @Instantiated let startBuilder: SendableInstantiator<Home>
			}
			"""#),
		],
		program: { _ in #"""
		let outer = Engine()
		func name(_ feed: Feed) -> String {
		    feed.engine === outer ? "passed" : "own"
		}
		let start = Menu.mock(engineSendableBuilder: { outer }).startBuilder.instantiate()
		print("start:", name(start.feed), name(start.feed.homeBuilder.instantiate().feed))
		let settings = start.settingsBuilder.instantiate() as! Settings
		let player = settings.showcase.playerBuilder.instantiate() as! Player
		let filled = await player.feedBuilder.instantiate()
		print("fill:", name(filled), name(filled.homeBuilder.instantiate().feed))
		let menu = filled.homeBuilder.instantiate().menuBuilder.instantiate() as! Menu
		print("menu in fill:", name(menu.startBuilder.instantiate().feed))
		"""# },
	)

	/// What fills the place of the `Lamp` that `Room` calls the public mock of calls it again in a `@Sendable` function, with
	/// the builder that the mock of `Room` takes for the lamp’s other place.
	static let fillCallsPublicMockAgainWithBuilderOfItsOtherPlace = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading {}
			public protocol Tinted {}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(tint: any Tinted, shade: any Shading) {
			        self.tint = tint
			        self.shade = shade
			    }
			    @Instantiated let tint: any Tinted
			    @Instantiated let shade: any Shading
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public struct Tint: Tinted { public let text: String; public init(text: String) { self.text = text } }

			@Instantiable(generateMock: true)
			public final class House: Instantiable {
			    public init(room: Room) {
			        self.room = room
			    }
			    @Instantiated let room: Room
			}

			@Instantiable
			public final class Room: Instantiable {
			    public init(lamp: Lamp, color: String = "white") {
			        self.lamp = lamp
			        self.color = color
			    }
			    @Instantiated let lamp: Lamp
			    let color: String
			}

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public final class Shade: Instantiable, Shading {
			    public init(lampBuilder: SendableInstantiator<Lamp>) {
			        self.lampBuilder = lampBuilder
			    }
			    @Instantiated let lampBuilder: SendableInstantiator<Lamp>
			}
			"""#),
		],
		program: { _ in #"""
		// A mock configuration that holds a member for the lamp too makes no function of this type.
		let configuration: (String, ((Lamp, String) -> Room)?) -> Room.SafeDIMockConfiguration = Room.SafeDIMockConfiguration.init(color:_:)
		describe("House.mock, green room", House.mock(tintedSendableBuilder: { Tint(text: "red") }, safeDIOverrides: .init(room: configuration("green", nil))), rounds: 2)
		"""# },
	)

	/// A closure in place of the call that `Settings` makes is handed a function over a fill that leads back to the call and
	/// reads only a builder for a place that the mock of `Menu` publishes.
	static let fillLeadsBackToCallAndReadsPublishedPlace = Self(
		modules: [
			Module(name: "Feed", dependencies: [], types: #"""
			public protocol Screening {}

			@Instantiable
			public final class Home: Instantiable {
			    public init(feed: Feed, settingsBuilder: ErasedInstantiator<(), any Screening>, menuBuilder: ErasedInstantiator<(), any Screening>) {
			        self.menuBuilder = menuBuilder
			        self.settingsBuilder = settingsBuilder
			        self.feed = feed
			    }
			    @Instantiated let feed: Feed
			    @Instantiated(fulfilledByType: "Settings") let settingsBuilder: ErasedInstantiator<(), any Screening>
			    @Instantiated(fulfilledByType: "Menu") let menuBuilder: ErasedInstantiator<(), any Screening>
			}

			@Instantiable
			public final class Feed: Instantiable {
			    public init(homeBuilder: Instantiator<Home>, engine: Engine) {
			        self.engine = engine
			        self.homeBuilder = homeBuilder
			    }
			    @Instantiated let homeBuilder: Instantiator<Home>
			    @Instantiated let engine: Engine
			}

			public final class Engine: Sendable { public init() {} }

			@Instantiable(generateMock: .public)
			public struct Showcase: Instantiable {
			    public init(playerBuilder: SendableErasedInstantiator<(), any Sendable>) {
			        self.playerBuilder = playerBuilder
			    }
			    @Instantiated(fulfilledByType: "Player") let playerBuilder: SendableErasedInstantiator<(), any Sendable>
			}
			"""#),
			Module(name: "Media", dependencies: ["Feed"], types: #"""
			import Feed

			@Instantiable
			public actor Player: Instantiable {
			    public init(feedBuilder: SendableInstantiator<Feed>) {
			        self.feedBuilder = feedBuilder
			    }
			    @Instantiated let feedBuilder: SendableInstantiator<Feed>
			}
			"""#),
			Module(name: "App", dependencies: ["Feed", "Media"], types: #"""
			import Feed
			import Media

			@Instantiable
			public struct Settings: Screening, Instantiable {
			    public init(showcase: Showcase) {
			        self.showcase = showcase
			    }
			    @Instantiated let showcase: Showcase
			}

			@Instantiable(generateMock: .public)
			public struct Menu: Screening, Instantiable, Sendable {
			    init(startBuilder: SendableInstantiator<Home>) {
			        self.startBuilder = startBuilder
			    }
			    @Instantiated let startBuilder: SendableInstantiator<Home>
			}
			"""#),
		],
		program: { _ in #"""
		struct Clip: Sendable {}
		func shown(_ menu: Menu) -> Bool {
		    let settings = menu.startBuilder.instantiate().settingsBuilder.instantiate() as! Settings
		    return settings.showcase.playerBuilder.instantiate() is Clip
		}
		print("Menu.mock:", shown(.mock(engineSendableBuilder: { Engine() })))
		print("Menu.mock, custom showcase:", shown(.mock(engineSendableBuilder: { Engine() }, safeDIOverrides: .init(startBuilder: .init(settingsBuilder: .init(showcase: { _ in Showcase.mock(player_SendableSendableBuilder: { Clip() }) }))))))
		"""# },
	)

	/// A called public mock’s place takes a value to build, beneath a `Sendable` builder, and what fills the place receives a
	/// value that isn’t `Sendable`.
	static let sendableBuilderCallsPublicMockWithPlaceThatTakesValue = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Lighting { var text: String { get } }
			public struct AnyLighting: Lighting {
			    public init(_ lighting: any Lighting) { self.lighting = lighting }
			    public let lighting: any Lighting
			    public var text: String { lighting.text }
			}
			public final class Fuse { public init() {} }

			@Instantiable(generateMock: .public)
			public final class Lantern: Instantiable {
			    init(fuse: Fuse, lightingBuilder: ErasedInstantiator<Int, AnyLighting>) {
			        self.fuse = fuse
			        self.lightingBuilder = lightingBuilder
			    }
			    @Received public let fuse: Fuse
			    @Instantiated(fulfilledByType: "Candle", erasedToConcreteExistential: true) public let lightingBuilder: ErasedInstantiator<Int, AnyLighting>
			    public static func lit(by fuse: Fuse, _ builder: @escaping (Int) -> AnyLighting) -> Lantern {
			        Lantern(fuse: fuse, lightingBuilder: ErasedInstantiator(builder))
			    }
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable
			public final class Candle: Lighting, Instantiable {
			    public init(height: Int, fuse: Fuse) {
			        self.height = height
			        self.fuse = fuse
			    }
			    @Forwarded let height: Int
			    @Received public let fuse: Fuse
			    public var text: String { "candle \(height)" }
			}

			@Instantiable
			extension Fuse: Instantiable {
			    public static func instantiate() -> Fuse { Fuse() }
			}

			@Instantiable
			public final class Tent: Instantiable {
			    public init(fuse: Fuse, lantern: Lantern) {
			        self.fuse = fuse
			        self.lantern = lantern
			    }
			    @Instantiated let fuse: Fuse
			    @Instantiated let lantern: Lantern
			}

			@Instantiable(generateMock: true)
			public final class Camp: Instantiable {
			    public init(tentBuilder: SendableInstantiator<Tent>) {
			        self.tentBuilder = tentBuilder
			    }
			    @Instantiated let tentBuilder: SendableInstantiator<Tent>
			}
			"""#),
		],
		program: { _ in #"""
		struct Bulb: Lighting { let text: String }
		func shown(_ camp: Camp) -> String {
		    let tent = camp.tentBuilder.instantiate()
		    let lighting = tent.lantern.lightingBuilder.instantiate(3)
		    let candle = lighting.lighting as? Candle
		    return "\(lighting.text), \(candle.map { $0.fuse === tent.fuse ? "the tent’s fuse" : "another fuse" } ?? "no fuse")"
		}
		let entries = Camp.SafeDIOverrides(tentBuilder: .init(lantern: { fuse, builder in Lantern.lit(by: fuse) { builder($0 + 10) } }))
		print("Camp.mock:", shown(.mock()))
		print("Camp.mock, custom lantern:", shown(.mock(safeDIOverrides: entries)))
		print("Camp.mock, bulb:", shown(.mock(candle_AnyLightingSendableBuilder: { AnyLighting(Bulb(text: "bulb \($0)")) })))
		print("Camp.mock, bulb, custom lantern:", shown(.mock(candle_AnyLightingSendableBuilder: { AnyLighting(Bulb(text: "bulb \($0)")) }, safeDIOverrides: entries)))
		"""# },
	)

	/// A type of a library builds an open place and the builder that leads back into the cycle the type is in, and what fills
	/// the place in another module receives that builder.
	static let publicMockBuildsPlaceBesideBuilderThatLeadsBack = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Reading: Sendable {}
			public protocol Marking: Sendable {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable, @unchecked Sendable {
			    public init(bookBuilder: Instantiator<Book>) {
			        self.bookBuilder = bookBuilder
			    }
			    @Instantiated public let bookBuilder: Instantiator<Book>
			}

			@Instantiable
			public final class Book: Instantiable, @unchecked Sendable {
			    public init(readingBuilder: SendableErasedInstantiator<(), any Reading>) {
			        self.readingBuilder = readingBuilder
			    }
			    @Instantiated(fulfilledByType: "Page") public let readingBuilder: SendableErasedInstantiator<(), any Reading>
			}
			"""#),
			Module(name: "Library", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Hall: Instantiable, @unchecked Sendable {
			    public init(bookBuilder: SendableInstantiator<Book>, firstShelfBuilder: SendableInstantiator<Shelf>) {
			        self.bookBuilder = bookBuilder
			        self.firstShelfBuilder = firstShelfBuilder
			    }
			    @Instantiated public let bookBuilder: SendableInstantiator<Book>
			    @Instantiated public let firstShelfBuilder: SendableInstantiator<Shelf>
			}

			@Instantiable
			final class Page: Instantiable, Reading, @unchecked Sendable {
			    init(firstShelfBuilder: SendableInstantiator<Shelf>?, marking: (any Marking)?, shelfBuilder: SendableInstantiator<Shelf>) {
			        self.firstShelfBuilder = firstShelfBuilder
			        self.marking = marking
			        self.shelfBuilder = shelfBuilder
			    }
			    @Received(onlyIfAvailable: true) let firstShelfBuilder: SendableInstantiator<Shelf>?
			    @Instantiated(onlyIfAvailable: true) let marking: (any Marking)?
			    @Instantiated let shelfBuilder: SendableInstantiator<Shelf>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit", "Library"], types: #"""
			import Kit
			import Library

			@Instantiable(fulfillingAdditionalTypes: [Marking.self])
			public final class Ribbon: Instantiable, Marking, @unchecked Sendable {
			    public init(shelfBuilder: SendableInstantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Received public let shelfBuilder: SendableInstantiator<Shelf>
			}

			@Instantiable(generateMock: .public)
			public final class Desk: Instantiable, @unchecked Sendable {
			    public init(hall: Hall) {
			        self.hall = hall
			    }
			    @Instantiated public let hall: Hall
			}
			"""#),
		],
		program: { _ in #"""
		describe("Desk.mock", Desk.mock(), rounds: 5)
		"""# },
	)

	/// The types of a dependency cycle each build an open place of a public mock, or a builder that leads there, beside another
	/// builder of the cycle, and the program reads the fields the mock publishes with that builder.
	static let publicMockPublishesPlaceBesideBuildersOfCycle = Self(
		modules: [
			Module(name: "Library", dependencies: [], types: #"""
			public final class Ledger {
			    public init(title: String) {
			        self.title = title
			    }
			    public let title: String
			}

			@Instantiable(generateMock: .public)
			public final class Kiosk: Instantiable {
			    public init(boothBuilder: Instantiator<Booth>, drawerBuilder: Instantiator<Drawer>, ledger: Ledger) {
			        self.boothBuilder = boothBuilder
			        self.drawerBuilder = drawerBuilder
			        self.ledger = ledger
			    }
			    @Instantiated public let boothBuilder: Instantiator<Booth>
			    @Instantiated public let drawerBuilder: Instantiator<Drawer>
			    @Instantiated public let ledger: Ledger
			}

			@Instantiable
			public final class Booth: Instantiable {
			    public init(clerkBuilder: Instantiator<Clerk>, drawerBuilder: Instantiator<Drawer>) {
			        self.clerkBuilder = clerkBuilder
			        self.drawerBuilder = drawerBuilder
			    }
			    @Instantiated public let clerkBuilder: Instantiator<Clerk>
			    @Instantiated public let drawerBuilder: Instantiator<Drawer>
			}

			@Instantiable
			public final class Clerk: Instantiable {
			    public init(boothBuilder: Instantiator<Booth>, drawerBuilder: Instantiator<Drawer>, ledger: Ledger) {
			        self.boothBuilder = boothBuilder
			        self.drawerBuilder = drawerBuilder
			        self.ledger = ledger
			    }
			    @Instantiated public let boothBuilder: Instantiator<Booth>
			    @Instantiated public let drawerBuilder: Instantiator<Drawer>
			    @Instantiated public let ledger: Ledger
			}

			@Instantiable
			public final class Drawer: Instantiable {
			    public init(boothBuilder: Instantiator<Booth>) {
			        self.boothBuilder = boothBuilder
			    }
			    @Instantiated public let boothBuilder: Instantiator<Booth>
			}
			"""#),
		],
		program: { order in
			let fields = switch order {
			case .declared: #"""
				func field(_ values: Kiosk.SafeDIMockScope_Ledger.Booth_Scope.drawerBuilder_Values) -> Instantiator<Clerk> { values.clerkBuilder }
				func field(_ values: Kiosk.SafeDIMockScope_Ledger.Clerk_Scope.ledger_Values) -> Instantiator<Drawer> { values.drawerBuilder }
				"""#
			case .reversed: #"""
				func field(_ values: Kiosk.SafeDIMockScope_Ledger.Booth_Scope.clerkBuilder_Values) -> Instantiator<Drawer> { values.drawerBuilder }
				func field(_ values: Kiosk.SafeDIMockScope_Ledger.Clerk_Scope.drawerBuilder_Values) -> Ledger { values.ledger }
				"""#
			}
			return fields + "\n" + #"describe("Kiosk.mock", Kiosk.mock(ledgerBuilder: { Ledger(title: "passed") }), rounds: 2)"#
		},
	)

	/// The public mock of `Screen` builds `Panel`, which leaves its `need` open. `receiver`, the type `Header` that `Panel`
	/// builds beside the place or `Panel` itself, receives a lazy `leaf` that nothing declares. `Provider`, which fills the
	/// place, reads the label as a `Badge`.
	static func typeOfPublicMockReceivesLabelFillReadsInAnotherForm(receiver: String) -> Self {
		let isPanel = receiver == "Panel"
		return Self(
			modules: [
				Module(name: "Feature", dependencies: [], types: """
				public protocol Need: Sendable {}

				public protocol Badge: Sendable {}

				@Instantiable
				public final class Leaf: Instantiable, @unchecked Sendable {
				    public init() {}
				}

				@Instantiable
				public final class Header: Instantiable, @unchecked Sendable {
				    public init(\(isPanel ? "" : "leaf: LazilyInstantiated<Leaf>")) {
				\(isPanel ? "" : "        self.leaf = leaf")
				    }
				\(isPanel ? "" : "    @Received public let leaf: LazilyInstantiated<Leaf>")
				}

				@Instantiable
				public final class Panel: Instantiable, @unchecked Sendable {
				    public init(need: (any Need)?, header: Header\(isPanel ? ", leaf: LazilyInstantiated<Leaf>" : "")) {
				        self.need = need
				        self.header = header
				\(isPanel ? "        self.leaf = leaf" : "")
				    }
				    @Instantiated(onlyIfAvailable: true) public let need: (any Need)?
				    @Instantiated public let header: Header
				\(isPanel ? "    @Received public let leaf: LazilyInstantiated<Leaf>" : "")
				}

				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable, @unchecked Sendable {
				    init(panel: Panel) {
				        self.panel = panel
				    }
				    @Instantiated public let panel: Panel
				}
				"""),
				Module(name: "App", dependencies: ["Feature"], types: #"""
				import Feature

				@Instantiable(generateMock: true)
				public final class Home: Instantiable, @unchecked Sendable {
				    public init(screen: Screen) {
				        self.screen = screen
				    }
				    @Instantiated public let screen: Screen
				}

				@Instantiable(fulfillingAdditionalTypes: [Need.self])
				public final class Provider: Instantiable, Need, @unchecked Sendable {
				    public init(leaf: (any Badge)?) {
				        self.leaf = leaf
				    }
				    @Received(onlyIfAvailable: true) public let leaf: (any Badge)?
				}
				"""#),
			],
			program: { _ in #"""
			struct SetBadge: Badge {}
			func printLeaf(of home: Home, named name: String) {
			    let provider = home.screen.panel.need as! Provider
			    print("\(name): \(provider.leaf.map { "\(type(of: $0))" } ?? "nil")")
			}
			printLeaf(of: Home.mock(), named: "Home.mock")
			printLeaf(of: Home.mock(safeDIOverrides: .init(leaf_Badge: SetBadge())), named: "Home.mock, leaf set")
			"""# },
		)
	}

	/// The public mock of `Screen` opens `Panel`, which is forwarded a lazy `leaf` and leaves its `need` open. `Provider`
	/// fills it in a module that doesn’t list the one that declares `Panel`. `Row` reads `leaf` as a `Leaf`, as `Shelf` does
	/// outside `Screen`, and `Cell` as `Panel` is forwarded it.
	static let libraryTypeIsForwardedLabelFillReadsInAnotherForm = Self(
		modules: [
			Module(name: "Base", dependencies: [], types: #"""
			public protocol Need: Sendable {}

			@Instantiable
			public final class Leaf: Instantiable, @unchecked Sendable {
			    public init(name: String = "own") {
			        self.name = name
			    }
			    public let name: String
			}

			@Instantiable
			public final class Panel: Instantiable, @unchecked Sendable {
			    public init(leaf: LazilyInstantiated<Leaf?>, need: any Need) {
			        self.leaf = leaf
			        self.need = need
			    }
			    @Forwarded public let leaf: LazilyInstantiated<Leaf?>
			    @Instantiated public let need: any Need
			}
			"""#),
			Module(name: "Feature", dependencies: ["Base"], types: #"""
			import Base

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Screen: Instantiable, @unchecked Sendable {
			    init(panelBuilder: Instantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }
			    @Instantiated public let panelBuilder: Instantiator<Panel>
			}
			"""#),
			Module(name: "App", dependencies: ["Feature"], types: #"""
			import Base
			import Feature

			@Instantiable(generateMock: true)
			public final class Home: Instantiable, @unchecked Sendable {
			    public init(screen: Screen, shelf: Shelf) {
			        self.screen = screen
			        self.shelf = shelf
			    }
			    @Instantiated public let screen: Screen
			    @Instantiated public let shelf: Shelf
			}

			@Instantiable
			public final class Shelf: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf?) {
			        self.leaf = leaf
			    }
			    @Received(onlyIfAvailable: true) public let leaf: Leaf?
			}

			@Instantiable(fulfillingAdditionalTypes: [Need.self])
			public final class Provider: Instantiable, Need, @unchecked Sendable {
			    public init(row: Row, cell: Cell) {
			        self.row = row
			        self.cell = cell
			    }
			    @Instantiated public let row: Row
			    @Instantiated public let cell: Cell
			}

			@Instantiable
			public final class Row: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf?) {
			        self.leaf = leaf
			    }
			    @Received(onlyIfAvailable: true) public let leaf: Leaf?
			}

			@Instantiable
			public final class Cell: Instantiable, @unchecked Sendable {
			    public init(leaf: LazilyInstantiated<Leaf?>?) {
			        self.leaf = leaf
			    }
			    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf?>?
			}
			"""#),
		],
		program: { _ in #"""
		func printLeaves(of home: Home, named name: String) {
		    let panel = home.screen.panelBuilder.instantiate(LazilyInstantiated { Leaf(name: "forwarded") })
		    let provider = panel.need as! Provider
		    print("\(name): shelf \(home.shelf.leaf?.name ?? "nil"), row \(provider.row.leaf?.name ?? "nil"), cell \(provider.cell.leaf?.instance?.name ?? "nil")")
		}
		printLeaves(of: Home.mock(), named: "Home.mock")
		printLeaves(of: Home.mock(safeDIOverrides: .init(leaf: Leaf(name: "set"))), named: "Home.mock, leaf set")
		"""# },
	)

	/// The public mock of `Screen` opens `Panel`, which is forwarded a lazy `leaf` and builds `Middle`, once itself and once
	/// through a builder. Both leave a place required and one only if available open, and `Provider` fills them in a module that
	/// doesn’t list the one that declares them. `Row` beneath it alone reads `leaf`, as a `Leaf`.
	static let libraryTypeAndTypeItBuildsLeavePlacesOpenBeneathForwardedLabel = Self(
		modules: [
			Module(name: "Base", dependencies: [], types: #"""
			public protocol Need: Sendable {}

			@Instantiable
			public final class Leaf: Instantiable, @unchecked Sendable {
			    public init(name: String = "own") {
			        self.name = name
			    }
			    public let name: String
			}

			@Instantiable
			public final class Middle: Instantiable, @unchecked Sendable {
			    public init(need: any Need, spareNeed: (any Need)?) {
			        self.need = need
			        self.spareNeed = spareNeed
			    }
			    @Instantiated public let need: any Need
			    @Instantiated(onlyIfAvailable: true) public let spareNeed: (any Need)?
			}

			@Instantiable
			public final class Panel: Instantiable, @unchecked Sendable {
			    public init(leaf: LazilyInstantiated<Leaf?>, middle: Middle, middleBuilder: Instantiator<Middle>, need: any Need, spareNeed: (any Need)?) {
			        self.leaf = leaf
			        self.middle = middle
			        self.middleBuilder = middleBuilder
			        self.need = need
			        self.spareNeed = spareNeed
			    }
			    @Forwarded public let leaf: LazilyInstantiated<Leaf?>
			    @Instantiated public let middle: Middle
			    @Instantiated public let middleBuilder: Instantiator<Middle>
			    @Instantiated public let need: any Need
			    @Instantiated(onlyIfAvailable: true) public let spareNeed: (any Need)?
			}
			"""#),
			Module(name: "Feature", dependencies: ["Base"], types: #"""
			import Base

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Screen: Instantiable, @unchecked Sendable {
			    init(panelBuilder: Instantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }
			    @Instantiated public let panelBuilder: Instantiator<Panel>
			}
			"""#),
			Module(name: "App", dependencies: ["Feature"], types: #"""
			import Base
			import Feature

			@Instantiable(generateMock: true)
			public final class Home: Instantiable, @unchecked Sendable {
			    public init(screen: Screen, shelf: Shelf) {
			        self.screen = screen
			        self.shelf = shelf
			    }
			    @Instantiated public let screen: Screen
			    @Instantiated public let shelf: Shelf
			}

			@Instantiable
			public final class Shelf: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf?) {
			        self.leaf = leaf
			    }
			    @Received(onlyIfAvailable: true) public let leaf: Leaf?
			}

			@Instantiable(fulfillingAdditionalTypes: [Need.self])
			public final class Provider: Instantiable, Need, @unchecked Sendable {
			    public init(row: Row) {
			        self.row = row
			    }
			    @Instantiated public let row: Row
			}

			@Instantiable
			public final class Row: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf?) {
			        self.leaf = leaf
			    }
			    @Received(onlyIfAvailable: true) public let leaf: Leaf?
			}
			"""#),
		],
		program: { _ in #"""
		func printLeaves(of home: Home, named name: String) {
		    let panel = home.screen.panelBuilder.instantiate(LazilyInstantiated { Leaf(name: "forwarded") })
		    let built = panel.middleBuilder.instantiate()
		    print("\(name): shelf \(home.shelf.leaf?.name ?? "nil")")
		    for (place, need) in [("Panel", panel.need), ("Panel, only if available", panel.spareNeed), ("Middle", panel.middle.need), ("Middle, only if available", panel.middle.spareNeed), ("built Middle", built.need), ("built Middle, only if available", built.spareNeed)] {
		        print("  \(place): row \((need as! Provider).row.leaf?.name ?? "nil")")
		    }
		}
		printLeaves(of: Home.mock(), named: "Home.mock")
		printLeaves(of: Home.mock(safeDIOverrides: .init(leaf: Leaf(name: "set"))), named: "Home.mock, leaf set")
		"""# },
	)

	/// `Shelf`, `Book` and `Page` form a cycle around the open place of `Book`, whose lazy `shelf` leads back into it, and a
	/// child of `Book` that leads to no place stands beside both.
	static let publicMockBuildsPlaceBesideLazyValueThatLeadsBack = Self(
		modules: [
			Module(name: "Library", dependencies: [], types: #"""
			public final class Ink: Sendable {
			    public init() {}
			}

			public final class AnyShelf: Sendable {
			    public init(_ shelf: Shelf) {
			        self.shelf = shelf
			    }
			    public let shelf: Shelf
			}

			@Instantiable
			public final class Shelf: Instantiable, @unchecked Sendable {
			    public init(renamed: SendableErasedInstantiator<(), AnyShelf>?, bookBuilder: Instantiator<Book>) {
			        self.renamed = renamed
			        self.bookBuilder = bookBuilder
			    }
			    @Received(fulfilledByDependencyNamed: "shelfBuilder", ofType: (SendableErasedInstantiator<(), AnyShelf>).self, onlyIfAvailable: true) public let renamed: SendableErasedInstantiator<(), AnyShelf>?
			    @Instantiated public let bookBuilder: Instantiator<Book>
			}

			@Instantiable
			public final class Book: Instantiable, @unchecked Sendable {
			    public init(ink: Ink, noteBuilder: Instantiator<Note>, shelf: LazilyInstantiated<Shelf>, pageBuilder: Instantiator<Page>) {
			        self.ink = ink
			        self.noteBuilder = noteBuilder
			        self.shelf = shelf
			        self.pageBuilder = pageBuilder
			    }
			    @Instantiated public let ink: Ink
			    @Instantiated public let noteBuilder: Instantiator<Note>
			    @Instantiated public let shelf: LazilyInstantiated<Shelf>
			    @Instantiated public let pageBuilder: Instantiator<Page>
			}

			@Instantiable
			public final class Page: Instantiable, @unchecked Sendable {
			    public init(shelfBuilder: SendableErasedInstantiator<(), AnyShelf>, shelf: LazilyInstantiated<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			        self.shelf = shelf
			    }
			    @Instantiated(fulfilledByType: "Shelf", erasedToConcreteExistential: true) public let shelfBuilder: SendableErasedInstantiator<(), AnyShelf>
			    @Instantiated public let shelf: LazilyInstantiated<Shelf>
			}

			@Instantiable
			public final class Note: Instantiable, @unchecked Sendable {
			    public init(shelfBuilder: SendableErasedInstantiator<(), AnyShelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Received public let shelfBuilder: SendableErasedInstantiator<(), AnyShelf>
			}

			@Instantiable(generateMock: .public)
			public final class Desk: Instantiable, @unchecked Sendable {
			    public init(shelf: Shelf, page: Page) {
			        self.shelf = shelf
			        self.page = page
			    }
			    @Instantiated public let shelf: Shelf
			    @Instantiated public let page: Page
			}
			"""#),
		],
		program: { _ in #"""
		describe("Desk.mock", Desk.mock(inkSendableBuilder: { Ink() }), rounds: 2)
		"""# },
	)

	/// `Station` and what it builds form a loop with one way through a `Sendable` builder, and the loop holds the open places of
	/// `Station` and `Gate`. In declared order a walk from `Station` meets `Gate` on several ways before the one `Station` itself builds.
	static let publicMockEntersLoopWithSendableWayAtLazyValue = Self(
		modules: [
			Module(name: "Library", dependencies: [], types: #"""
			public final class Lamp: Sendable {
			    public init(title: String) {
			        self.title = title
			    }
			    public let title: String
			}

			@Instantiable(generateMock: .public)
			public final class Station: Instantiable, @unchecked Sendable {
			    public init(lamp: Lamp, crewBuilder: SendableInstantiator<Crew>, dock: LazilyInstantiated<Dock>, gate: LazilyInstantiated<Gate>) {
			        self.lamp = lamp
			        self.crewBuilder = crewBuilder
			        self.dock = dock
			        self.gate = gate
			    }
			    @Instantiated public let lamp: Lamp
			    @Instantiated public let crewBuilder: SendableInstantiator<Crew>
			    @Instantiated public let dock: LazilyInstantiated<Dock>
			    @Instantiated public let gate: LazilyInstantiated<Gate>
			}

			@Instantiable
			public final class Crew: Instantiable, @unchecked Sendable {
			    public init(stationBuilder: Instantiator<Station>) {
			        self.stationBuilder = stationBuilder
			    }
			    @Instantiated public let stationBuilder: Instantiator<Station>
			}

			@Instantiable
			public final class Dock: Instantiable, @unchecked Sendable {
			    public init(crewBuilder: Instantiator<Crew>, stationBuilder: Instantiator<Station>) {
			        self.crewBuilder = crewBuilder
			        self.stationBuilder = stationBuilder
			    }
			    @Instantiated public let crewBuilder: Instantiator<Crew>
			    @Instantiated public let stationBuilder: Instantiator<Station>
			}

			@Instantiable
			public final class Gate: Instantiable, @unchecked Sendable {
			    public init(lamp: Lamp, stationBuilder: Instantiator<Station>) {
			        self.lamp = lamp
			        self.stationBuilder = stationBuilder
			    }
			    @Instantiated public let lamp: Lamp
			    @Instantiated public let stationBuilder: Instantiator<Station>
			}
			"""#),
		],
		program: { _ in #"""
		describe("Station.mock", Station.mock(lampBuilder: { Lamp(title: "plain") }, lampSendableBuilder: { Lamp(title: "sendable") }), rounds: 2)
		"""# },
	)

	/// The fills of the two public mocks `Fair` calls form a loop, which `Fair` enters at both. One fill of `Kiosk`’s place serves
	/// every way to it, and one way is inside a `Sendable` builder, so `mock()` takes the `Sendable` builder of a stock alone.
	static let mockTakesBuildersInEitherPropertyOrder = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Stock: Sendable {}
			public protocol Menu: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Kiosk: Instantiable, @unchecked Sendable {
			    init(stock: any Stock) {
			        self.stock = stock
			    }
			    @Instantiated public let stock: any Stock
			}

			@Instantiable(generateMock: .public)
			public final class Booth: Instantiable, @unchecked Sendable {
			    init(menu: any Menu) {
			        self.menu = menu
			    }
			    @Instantiated public let menu: any Menu
			}
			"""#),
			Module(name: "App", dependencies: ["Feature"], types: #"""
			import Feature

			public final class Sample: Stock {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Stock.self])
			public final class Depot: Instantiable, Stock, @unchecked Sendable {
			    public init(boothBuilder: SendableInstantiator<Booth>) {
			        self.boothBuilder = boothBuilder
			    }
			    @Instantiated public let boothBuilder: SendableInstantiator<Booth>
			}

			@Instantiable(fulfillingAdditionalTypes: [Menu.self])
			public final class Pantry: Instantiable, Menu, @unchecked Sendable {
			    public init(kiosk: Kiosk) {
			        self.kiosk = kiosk
			    }
			    @Instantiated public let kiosk: Kiosk
			}

			@Instantiable(generateMock: .public)
			public final class Fair: Instantiable, @unchecked Sendable {
			    public init(kioskBuilder: SendableInstantiator<Kiosk>, booth: Booth) {
			        self.kioskBuilder = kioskBuilder
			        self.booth = booth
			    }
			    @Instantiated public let kioskBuilder: SendableInstantiator<Kiosk>
			    @Instantiated public let booth: Booth
			}
			"""#),
		],
		program: { _ in #"""
		let mock = Fair.mock(menuBuilder:menuSendableBuilder:stockSendableBuilder:safeDIOverrides:)
		describe("Fair.mock", mock(nil, nil, { Sample() }, .init()), rounds: 2)
		"""# },
	)

	/// `Street`’s mock calls that of `House`, which is forwarded its `owner` and calls that of `Panel`, forwarded a `mark`. Neither
	/// `Street` nor `House` has a lamp for the place `Panel` leaves open, so `Main` fills it, with one that reads the `owner` of the
	/// house it hangs in. `Panel` makes the lamp with a builder of `kind`.
	static func fillReadsValueForwardedBetweenTwoCalledMocks(builder kind: String) -> Self {
		Self(
			modules: [
				Module(name: "Core", dependencies: [], types: #"""
				public protocol Lighting: Sendable {}

				@Instantiable(generateMock: .public)
				public final class Panel: Instantiable, @unchecked Sendable {
				    init(mark: String, lightingBuilder: \#(kind)<(), any Lighting>) {
				        self.mark = mark
				        self.lightingBuilder = lightingBuilder
				    }
				    @Forwarded public let mark: String
				    @Instantiated(fulfilledByType: "Lamp") public let lightingBuilder: \#(kind)<(), any Lighting>
				}
				"""#),
				Module(name: "Home", dependencies: ["Core"], types: #"""
				import Core

				@Instantiable(generateMock: .public)
				public final class House: Instantiable, @unchecked Sendable {
				    init(owner: String, panelBuilder: Instantiator<Panel>) {
				        self.owner = owner
				        self.panelBuilder = panelBuilder
				    }
				    @Forwarded public let owner: String
				    @Instantiated public let panelBuilder: Instantiator<Panel>
				}
				"""#),
				Module(name: "Town", dependencies: ["Core", "Home"], types: #"""
				import Core
				import Home

				@Instantiable(generateMock: .public)
				public final class Street: Instantiable, @unchecked Sendable {
				    init(houseBuilder: Instantiator<House>) {
				        self.houseBuilder = houseBuilder
				    }
				    @Instantiated public let houseBuilder: Instantiator<House>
				}
				"""#),
				Module(name: "App", dependencies: ["Core", "Home", "Town"], types: #"""
				import Core
				import Home
				import Town

				@Instantiable
				public final class Lamp: Instantiable, Lighting, @unchecked Sendable {
				    public init(owner: String) {
				        self.owner = owner
				    }
				    @Received public let owner: String
				}

				@Instantiable(generateMock: true)
				public final class Main: Instantiable, @unchecked Sendable {
				    public init(street: Street) {
				        self.street = street
				    }
				    @Instantiated public let street: Street
				}
				"""#),
			],
			program: { _ in #"""
			describe("Main.mock", Main.mock(owner: "of the test"))
			"""# },
		)
	}

	/// `Pier`’s own `Sendable` builder makes a `Ferry`, whose crew is the `Team` that made the `Pier`: the call of `Pier` fills that place
	/// itself, while `Port`’s call of `Ferry` fills a place of the same type above it.
	static let fillOfOtherPublicMocksPlaceClosesLoop = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Cargo: Sendable {}
			public protocol Chart: Sendable {}
			public protocol Crew: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Ferry: Instantiable, @unchecked Sendable {
			    init(cargo: any Cargo, crew: any Crew) {
			        self.cargo = cargo
			        self.crew = crew
			    }
			    @Instantiated public let cargo: any Cargo
			    @Instantiated public let crew: any Crew
			}

			@Instantiable(generateMock: .public)
			public final class Pier: Instantiable, @unchecked Sendable {
			    init(chart: any Chart, ferryBuilder: SendableInstantiator<Ferry>) {
			        self.chart = chart
			        self.ferryBuilder = ferryBuilder
			    }
			    @Instantiated public let chart: any Chart
			    @Instantiated public let ferryBuilder: SendableInstantiator<Ferry>
			}
			"""#),
			Module(name: "App", dependencies: ["Feature"], types: #"""
			import Feature

			public final class Sketch: Chart {
			    public init(ink: String) {
			        self.ink = ink
			    }
			    public let ink: String
			}

			@Instantiable(fulfillingAdditionalTypes: [Cargo.self])
			public final class Crate: Instantiable, Cargo, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Chart.self])
			public final class Map: Instantiable, Chart, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Crew.self])
			public final class Team: Instantiable, Crew, @unchecked Sendable {
			    public init(pierBuilder: Instantiator<Pier>) {
			        self.pierBuilder = pierBuilder
			    }
			    @Instantiated public let pierBuilder: Instantiator<Pier>
			}

			@Instantiable(generateMock: .public)
			public final class Port: Instantiable, @unchecked Sendable {
			    public init(ferry: LazilyInstantiated<Ferry>) {
			        self.ferry = ferry
			    }
			    @Instantiated public let ferry: LazilyInstantiated<Ferry>
			}
			"""#),
		],
		program: { _ in #"""
		describe("Port.mock", Port.mock(chartBuilder: { Sketch(ink: "plain") }, chartSendableBuilder: { Sketch(ink: "sendable") }), rounds: 4)
		"""# },
	)

	/// The loop of `mockTakesBuildersInEitherPropertyOrder`, with a `Lamp` in each fill that nothing builds. Every way to a lamp
	/// goes through a fill that a `Sendable` builder of the loop comes back to, so `mock()` takes the `Sendable` builder alone.
	static let mockTakesSendableBuilderInLoopOfFills = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Stock: Sendable {}
			public protocol Menu: Sendable {}
			public final class Lamp: Sendable { public init(title: String) { self.title = title }; public let title: String }

			@Instantiable(generateMock: .public)
			public final class Kiosk: Instantiable, @unchecked Sendable {
			    init(stock: any Stock) { self.stock = stock }
			    @Instantiated public let stock: any Stock
			}

			@Instantiable(generateMock: .public)
			public final class Booth: Instantiable, @unchecked Sendable {
			    init(menu: any Menu) { self.menu = menu }
			    @Instantiated public let menu: any Menu
			}
			"""#),
			Module(name: "App", dependencies: ["Feature"], types: #"""
			import Feature
			@Instantiable(fulfillingAdditionalTypes: [Stock.self])
			public final class Depot: Instantiable, Stock, @unchecked Sendable {
			    public init(lamp: Lamp, boothBuilder: SendableInstantiator<Booth>) {
			        self.lamp = lamp
			        self.boothBuilder = boothBuilder
			    }
			    @Instantiated public let lamp: Lamp
			    @Instantiated public let boothBuilder: SendableInstantiator<Booth>
			}
			@Instantiable(fulfillingAdditionalTypes: [Menu.self])
			public final class Pantry: Instantiable, Menu, @unchecked Sendable {
			    public init(lamp: Lamp, kiosk: Kiosk) {
			        self.lamp = lamp
			        self.kiosk = kiosk
			    }
			    @Instantiated public let lamp: Lamp
			    @Instantiated public let kiosk: Kiosk
			}
			@Instantiable(generateMock: .public)
			public final class Fair: Instantiable, @unchecked Sendable {
			    public init(kioskBuilder: SendableInstantiator<Kiosk>, booth: Booth) {
			        self.kioskBuilder = kioskBuilder
			        self.booth = booth
			    }
			    @Instantiated public let kioskBuilder: SendableInstantiator<Kiosk>
			    @Instantiated public let booth: Booth
			}
			"""#),
		],
		program: { _ in #"""
		describe("Fair.mock", Fair.mock(lampSendableBuilder: { Lamp(title: "sendable") }), rounds: 2)
		"""# },
	)

	/// The loop of `mockTakesSendableBuilderInLoopOfFills`, closed by `Pantry`’s `Sendable` builder instead. `Fair` and `Depot`
	/// hold a `Booth` alike, so one function builds it for both, and the way from `Fair` enters the loop at that function.
	static let mockEntersLoopOfFillsWhereLoopBuildsAlike = Self(
		modules: [
			Module(name: "Feature", dependencies: [], types: #"""
			public protocol Stock: Sendable {}
			public protocol Menu: Sendable {}
			public final class Lamp: Sendable { public init(title: String) { self.title = title }; public let title: String }

			@Instantiable(generateMock: .public)
			public final class Kiosk: Instantiable, @unchecked Sendable {
			    init(stock: any Stock) { self.stock = stock }
			    @Instantiated public let stock: any Stock
			}

			@Instantiable(generateMock: .public)
			public final class Booth: Instantiable, @unchecked Sendable {
			    init(menu: any Menu) { self.menu = menu }
			    @Instantiated public let menu: any Menu
			}
			"""#),
			Module(name: "App", dependencies: ["Feature"], types: #"""
			import Feature
			@Instantiable(fulfillingAdditionalTypes: [Stock.self])
			public final class Depot: Instantiable, Stock, @unchecked Sendable {
			    public init(lamp: Lamp, booth: Booth) {
			        self.lamp = lamp
			        self.booth = booth
			    }
			    @Instantiated public let lamp: Lamp
			    @Instantiated public let booth: Booth
			}
			@Instantiable(fulfillingAdditionalTypes: [Menu.self])
			public final class Pantry: Instantiable, Menu, @unchecked Sendable {
			    public init(lamp: Lamp, kioskBuilder: SendableInstantiator<Kiosk>) {
			        self.lamp = lamp
			        self.kioskBuilder = kioskBuilder
			    }
			    @Instantiated public let lamp: Lamp
			    @Instantiated public let kioskBuilder: SendableInstantiator<Kiosk>
			}
			@Instantiable(generateMock: .public)
			public final class Fair: Instantiable, @unchecked Sendable {
			    public init(kiosk: Kiosk, booth: Booth) {
			        self.kiosk = kiosk
			        self.booth = booth
			    }
			    @Instantiated public let kiosk: Kiosk
			    @Instantiated public let booth: Booth
			}
			"""#),
		],
		program: { _ in #"""
		describe("Fair.mock", Fair.mock(lampSendableBuilder: { Lamp(title: "sendable") }), rounds: 2)
		"""# },
	)

	/// `Screen` and `Reader` build each other in two ways, one through a `Sendable` builder, so `Screen`’s mock can take the one
	/// lamp of `Reader` from its plain builder and from its `Sendable` one. `Window`’s module can’t build a `Screen` itself.
	/// - Parameter isRequired: Whether `Reader` needs its lamp, rather than taking it only if available.
	static func calledMockTakesOnePlaceFromBothBuilders(isRequired: Bool) -> Self {
		let lampType = isRequired ? "Lamp" : "Lamp?"
		return Self(
			modules: [
				Module(name: "Feature", dependencies: [], types: #"""
				public final class Lamp: Sendable {
				    public init(title: String) {
				        self.title = title
				    }
				    public let title: String
				}

				@Instantiable(generateMock: .public)
				public final class Reader: Instantiable, @unchecked Sendable {
				    init(lamp: \#(lampType), screenBuilder: Instantiator<Screen>) {
				        self.lamp = lamp
				        self.screenBuilder = screenBuilder
				    }
				    \#(isRequired ? "@Instantiated" : "@Instantiated(onlyIfAvailable: true)") public let lamp: \#(lampType)
				    @Instantiated public let screenBuilder: Instantiator<Screen>
				}

				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable, @unchecked Sendable {
				    init(reader: Reader, ownBuilder: SendableInstantiator<Screen>) {
				        self.reader = reader
				        self.ownBuilder = ownBuilder
				    }
				    @Instantiated public let reader: Reader
				    @Instantiated public let ownBuilder: SendableInstantiator<Screen>
				}
				"""#),
				Module(name: "App", dependencies: ["Feature"], types: #"""
				import Feature

				@Instantiable(generateMock: true)
				public final class Window: Instantiable {
				    public init(screen: Screen) {
				        self.screen = screen
				    }
				    @Instantiated public let screen: Screen
				}
				"""#),
			],
			program: { _ in #"""
			describe("Window.mock", Window.mock(\#(isRequired ? "lampSendableBuilder" : "lampOptionalSendableBuilder"): { Lamp(title: "sendable") }), rounds: 2)
			"""# },
		)
	}

	/// The public mock of `Kiosk` leaves its `engine` open and builds `Kiosk` again through a builder. Beneath it `Gauge` reads
	/// `leaf` as a `Label` only if available, as `Motor`, which fills the place, does, and `Shelf` requires the label as a `Leaf`.
	/// `Kiosk` reads `leaf` itself as `Gauge` does where `kioskReadsLeaf` is true.
	/// Where `motorRequiresLeaf` is true, `Motor` requires the label as `Shelf` does. `Kiosk` builds `Shelf` where `hasShelf` is true.
	static func publicMockInLoopHandsPlaceValueTypeBeneathRequiresInAnotherForm(builder: String, kioskReadsLeaf: Bool, motorRequiresLeaf: Bool = false, hasShelf: Bool = true) -> Self {
		Self(
			modules: [
				Module(name: "Feature", dependencies: [], types: """
				public protocol Engine: Sendable {}

				public protocol Label: Sendable {}

				public protocol Leaf: Sendable {}

				@Instantiable
				public final class Shelf: Instantiable, @unchecked Sendable {
				    public init(leaf: any Leaf) { self.leaf = leaf }
				    @Received public let leaf: any Leaf
				}

				@Instantiable
				public final class Gauge: Instantiable, @unchecked Sendable {
				    public init(leaf: (any Label)?) { self.leaf = leaf }
				    @Received(onlyIfAvailable: true) public let leaf: (any Label)?
				}

				@Instantiable(generateMock: .public)
				public final class Kiosk: Instantiable, @unchecked Sendable {
				    init(engine: any Engine, \(kioskReadsLeaf ? "leaf: (any Label)?, " : "")\(hasShelf ? "shelf: Shelf, " : "")gauge: Gauge, kioskBuilder: \(builder)<Kiosk>) {
				        self.engine = engine
				        self.leaf = \(kioskReadsLeaf ? "leaf" : "nil")
				        \(hasShelf ? "self.shelf = shelf" : "")
				        self.gauge = gauge
				        self.kioskBuilder = kioskBuilder
				    }
				    @Instantiated public let engine: any Engine
				    \(kioskReadsLeaf ? "@Received(onlyIfAvailable: true) " : "")public let leaf: (any Label)?
				    \(hasShelf ? "@Instantiated public let shelf: Shelf" : "")
				    @Instantiated public let gauge: Gauge
				    @Instantiated public let kioskBuilder: \(builder)<Kiosk>
				}
				"""),
				Module(name: "App", dependencies: ["Feature"], types: """
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Engine.self])
				public final class Motor: Instantiable, Engine, @unchecked Sendable {
				    public init(leaf: \(motorRequiresLeaf ? "any Leaf" : "(any Label)?")) { self.leaf = leaf }
				    \(motorRequiresLeaf ? "@Received public let leaf: any Leaf" : "@Received(onlyIfAvailable: true) public let leaf: (any Label)?")
				}

				@Instantiable(fulfillingAdditionalTypes: [Leaf.self])
				public final class Oak: Instantiable, Leaf, @unchecked Sendable {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Home: Instantiable, @unchecked Sendable {
				    public init(kiosk: Kiosk) { self.kiosk = kiosk }
				    @Instantiated public let kiosk: Kiosk
				}
				"""),
			],
			program: { _ in
				#"""
				struct SetLabel: Label {}
				func printLeaves(of home: Home, named name: String) {
				    func read(_ leaf: Any?) -> String { leaf.map { "\(type(of: $0))" } ?? "nil" }
				    var kiosk = home.kiosk
				    for round in 1...3 {
				        print("\(name), round \(round): engine \(read((kiosk.engine as! Motor).leaf)), gauge \(read(kiosk.gauge.leaf)), kiosk \(read(kiosk.leaf))")
				        kiosk = kiosk.kioskBuilder.instantiate()
				    }
				}
				printLeaves(of: Home.mock(), named: "Home.mock")

				"""# + "printLeaves(of: Home.mock(safeDIOverrides: .init(\(motorRequiresLeaf ? "leaf_Label" : "leaf"): SetLabel())), named: \"Home.mock, leaf set\")"
			},
		)
	}

	/// Roots that each build a `Log` and, through a builder, a public mock that is forwarded one. The type that fills the
	/// mock’s place reads the `Log` the mock was forwarded. `PlainRoot`’s fill is plain. The others have a `Sendable` place, a
	/// loop or a `Sendable` builder in the fill, a `Sendable` call, and `PlainRoot`’s call beside `SentRoot`’s.
	static let fillsReadWhatCallIsForwarded = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable
			public final class Log: Instantiable, @unchecked Sendable {
			    public init() {}
			}

			public protocol PlainShading {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class PlainLamp: Instantiable {
			    init(shade: any PlainShading) { self.shade = shade }
			    @Instantiated(fulfilledByType: "PlainShade") let shade: any PlainShading
			}

			public protocol SentShading {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class SentLamp: Instantiable {
			    init(shade: SendableErasedInstantiator<(), any SentShading>) { self.shade = shade }
			    @Instantiated(fulfilledByType: "SentShade") let shade: SendableErasedInstantiator<(), any SentShading>
			}

			public protocol LoopedShading {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class LoopedLamp: Instantiable {
			    init(shade: any LoopedShading) { self.shade = shade }
			    @Instantiated(fulfilledByType: "LoopedShade") let shade: any LoopedShading
			}

			public protocol StartingShading {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class StartingLamp: Instantiable {
			    init(shade: any StartingShading) { self.shade = shade }
			    @Instantiated(fulfilledByType: "StartingShade") let shade: any StartingShading
			}
			"""#),
			Module(name: "Homes", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class PlainHouse: Instantiable {
			    init(log: Log, lamp: PlainLamp) { self.log = log; self.lamp = lamp }
			    @Forwarded let log: Log
			    @Instantiated let lamp: PlainLamp
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class SentHouse: Instantiable {
			    init(log: Log, lamp: SentLamp) { self.log = log; self.lamp = lamp }
			    @Forwarded let log: Log
			    @Instantiated let lamp: SentLamp
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class LoopedHouse: Instantiable {
			    init(log: Log, lamp: LoopedLamp) { self.log = log; self.lamp = lamp }
			    @Forwarded let log: Log
			    @Instantiated let lamp: LoopedLamp
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class StartingHouse: Instantiable {
			    init(log: Log, lamp: StartingLamp) { self.log = log; self.lamp = lamp }
			    @Forwarded let log: Log
			    @Instantiated let lamp: StartingLamp
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit", "Homes"], types: #"""
			import Homes
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [(any PlainShading).self])
			public final class PlainShade: Instantiable, PlainShading, @unchecked Sendable {
			    public init(log: Log) { self.log = log }
			    @Received let log: Log
			}

			@Instantiable(fulfillingAdditionalTypes: [(any SentShading).self])
			public final class SentShade: Instantiable, SentShading, @unchecked Sendable {
			    public init(log: Log) { self.log = log }
			    @Received let log: Log
			}

			@Instantiable(fulfillingAdditionalTypes: [(any LoopedShading).self])
			public final class LoopedShade: Instantiable, LoopedShading, @unchecked Sendable {
			    public init(log: Log, ringBuilder: Instantiator<Ring>) { self.log = log; self.ringBuilder = ringBuilder }
			    @Received let log: Log
			    @Instantiated let ringBuilder: Instantiator<Ring>
			}

			@Instantiable(fulfillingAdditionalTypes: [(any StartingShading).self])
			public final class StartingShade: Instantiable, StartingShading, @unchecked Sendable {
			    public init(log: Log, bulbBuilder: SendableInstantiator<Bulb>) { self.log = log; self.bulbBuilder = bulbBuilder }
			    @Received let log: Log
			    @Instantiated let bulbBuilder: SendableInstantiator<Bulb>
			}

			@Instantiable
			public final class Ring: Instantiable {
			    public init(ringBuilder: Instantiator<Ring>) { self.ringBuilder = ringBuilder }
			    @Instantiated let ringBuilder: Instantiator<Ring>
			}

			@Instantiable
			public final class Bulb: Instantiable, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class PlainRoot: Instantiable {
			    public init(plainHouseBuilder: Instantiator<PlainHouse>, log: Log) { self.plainHouseBuilder = plainHouseBuilder; self.log = log }
			    @Instantiated let plainHouseBuilder: Instantiator<PlainHouse>
			    @Instantiated let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class SentRoot: Instantiable {
			    public init(sentHouseBuilder: Instantiator<SentHouse>, log: Log) { self.sentHouseBuilder = sentHouseBuilder; self.log = log }
			    @Instantiated let sentHouseBuilder: Instantiator<SentHouse>
			    @Instantiated let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class LoopedRoot: Instantiable {
			    public init(loopedHouseBuilder: Instantiator<LoopedHouse>, log: Log) { self.loopedHouseBuilder = loopedHouseBuilder; self.log = log }
			    @Instantiated let loopedHouseBuilder: Instantiator<LoopedHouse>
			    @Instantiated let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class StartingRoot: Instantiable {
			    public init(startingHouseBuilder: Instantiator<StartingHouse>, log: Log) { self.startingHouseBuilder = startingHouseBuilder; self.log = log }
			    @Instantiated let startingHouseBuilder: Instantiator<StartingHouse>
			    @Instantiated let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class SendableRoot: Instantiable {
			    public init(plainHouseBuilder: SendableInstantiator<PlainHouse>, log: Log) { self.plainHouseBuilder = plainHouseBuilder; self.log = log }
			    @Instantiated let plainHouseBuilder: SendableInstantiator<PlainHouse>
			    @Instantiated let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class PairRoot: Instantiable {
			    public init(plainHouseBuilder: Instantiator<PlainHouse>, sentHouseBuilder: Instantiator<SentHouse>, log: Log) { self.plainHouseBuilder = plainHouseBuilder; self.sentHouseBuilder = sentHouseBuilder; self.log = log }
			    @Instantiated let plainHouseBuilder: Instantiator<PlainHouse>
			    @Instantiated let sentHouseBuilder: Instantiator<SentHouse>
			    @Instantiated let log: Log
			}
			"""#),
		],
		program: { order in #"""
		let log = Log()
		func reportWhetherLogArrives(at root: Any) {
			print(type(of: root), Mirror(reflecting: root).children.contains { $0.value as? Log === log })
		}
		reportWhetherLogArrives(at: LoopedRoot.mock(safeDIOverrides: .init(\#(order.arranged("loopedHouseBuilder: .init()", "log: { log }")))))
		reportWhetherLogArrives(at: PairRoot.mock(safeDIOverrides: .init(\#(order.arranged("plainHouseBuilder: .init()", "sentHouseBuilder: .init()", "log: { log }")))))
		reportWhetherLogArrives(at: PlainRoot.mock(safeDIOverrides: .init(log: { log }, plainHouseBuilder: .init())))
		reportWhetherLogArrives(at: SendableRoot.mock(safeDIOverrides: .init(\#(order.arranged("plainHouseBuilder: { .init() }", "log: { log }")))))
		reportWhetherLogArrives(at: SentRoot.mock(safeDIOverrides: .init(\#(order.arranged("sentHouseBuilder: .init()", "log: { log }")))))
		reportWhetherLogArrives(at: StartingRoot.mock(safeDIOverrides: .init(\#(order.arranged("startingHouseBuilder: .init()", "log: { log }")))))
		"""# },
	)

	/// Roots that each build a `Log` and, through a builder, a public mock that is forwarded a lazy one. The type that fills
	/// the mock’s place reads the instance of the wrapper the mock was forwarded. `PlainRoot`’s fill and call are plain. The
	/// others have a loop or a `Sendable` builder in the fill, a `Sendable` place, or a `Sendable` call that is forwarded a
	/// plain or a `Sendable` wrapper.
	static let fillsReadInstanceOfLazyValueCallIsForwarded = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable
			public final class Log: Instantiable, @unchecked Sendable {
			    public init() {}
			}

			public protocol Shading {
			    var log: Log { get }
			}

			public protocol PlainShading: Shading {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class PlainLamp: Instantiable {
			    init(shade: any PlainShading) { self.shade = shade }
			    @Instantiated(fulfilledByType: "PlainShade") public let shade: any PlainShading
			}

			public protocol LoopedShading: Shading {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class LoopedLamp: Instantiable {
			    init(shade: any LoopedShading) { self.shade = shade }
			    @Instantiated(fulfilledByType: "LoopedShade") public let shade: any LoopedShading
			}

			public protocol StartedShading: Shading {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class StartedLamp: Instantiable {
			    init(shade: any StartedShading) { self.shade = shade }
			    @Instantiated(fulfilledByType: "StartedShade") public let shade: any StartedShading
			}

			public protocol SentShading: Shading {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class SentLamp: Instantiable {
			    init(shadeBuilder: SendableErasedInstantiator<(), any SentShading>) { self.shadeBuilder = shadeBuilder }
			    @Instantiated(fulfilledByType: "SentShade") public let shadeBuilder: SendableErasedInstantiator<(), any SentShading>
			}
			"""#),
			Module(name: "Homes", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class PlainHouse: Instantiable {
			    init(log: LazilyInstantiated<Log>, lamp: PlainLamp) { self.log = log; self.lamp = lamp }
			    @Forwarded public let log: LazilyInstantiated<Log>
			    @Instantiated public let lamp: PlainLamp
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class LoopedHouse: Instantiable {
			    init(log: LazilyInstantiated<Log>, lamp: LoopedLamp) { self.log = log; self.lamp = lamp }
			    @Forwarded public let log: LazilyInstantiated<Log>
			    @Instantiated public let lamp: LoopedLamp
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class StartedHouse: Instantiable {
			    init(log: LazilyInstantiated<Log>, lamp: StartedLamp) { self.log = log; self.lamp = lamp }
			    @Forwarded public let log: LazilyInstantiated<Log>
			    @Instantiated public let lamp: StartedLamp
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class SendableHouse: Instantiable {
			    init(log: SendableLazilyInstantiated<Log>, lamp: PlainLamp) { self.log = log; self.lamp = lamp }
			    @Forwarded public let log: SendableLazilyInstantiated<Log>
			    @Instantiated public let lamp: PlainLamp
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class SentHouse: Instantiable {
			    init(log: SendableLazilyInstantiated<Log>, lamp: SentLamp) { self.log = log; self.lamp = lamp }
			    @Forwarded public let log: SendableLazilyInstantiated<Log>
			    @Instantiated public let lamp: SentLamp
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit", "Homes"], types: #"""
			import Homes
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [(any PlainShading).self])
			public final class PlainShade: Instantiable, PlainShading, @unchecked Sendable {
			    public init(log: Log) { self.log = log }
			    @Received public let log: Log
			}

			@Instantiable(fulfillingAdditionalTypes: [(any LoopedShading).self])
			public final class LoopedShade: Instantiable, LoopedShading, @unchecked Sendable {
			    public init(log: Log, ringBuilder: Instantiator<Ring>) { self.log = log; self.ringBuilder = ringBuilder }
			    @Received public let log: Log
			    @Instantiated let ringBuilder: Instantiator<Ring>
			}

			@Instantiable(fulfillingAdditionalTypes: [(any StartedShading).self])
			public final class StartedShade: Instantiable, StartedShading, @unchecked Sendable {
			    public init(log: Log, bulbBuilder: SendableInstantiator<Bulb>) { self.log = log; self.bulbBuilder = bulbBuilder }
			    @Received public let log: Log
			    @Instantiated let bulbBuilder: SendableInstantiator<Bulb>
			}

			@Instantiable
			public final class Bulb: Instantiable, @unchecked Sendable {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [(any SentShading).self])
			public final class SentShade: Instantiable, SentShading, @unchecked Sendable {
			    public init(log: Log) { self.log = log }
			    @Received public let log: Log
			}

			@Instantiable
			public final class Ring: Instantiable {
			    public init(ringBuilder: Instantiator<Ring>) { self.ringBuilder = ringBuilder }
			    @Instantiated let ringBuilder: Instantiator<Ring>
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class PlainRoot: Instantiable {
			    public init(houseBuilder: Instantiator<PlainHouse>, log: Log) { self.houseBuilder = houseBuilder; self.log = log }
			    @Instantiated public let houseBuilder: Instantiator<PlainHouse>
			    @Instantiated public let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class LoopedRoot: Instantiable {
			    public init(houseBuilder: Instantiator<LoopedHouse>, log: Log) { self.houseBuilder = houseBuilder; self.log = log }
			    @Instantiated public let houseBuilder: Instantiator<LoopedHouse>
			    @Instantiated public let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class StartedRoot: Instantiable {
			    public init(houseBuilder: Instantiator<StartedHouse>, log: Log) { self.houseBuilder = houseBuilder; self.log = log }
			    @Instantiated public let houseBuilder: Instantiator<StartedHouse>
			    @Instantiated public let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class SendableLazyRoot: Instantiable {
			    public init(houseBuilder: SendableInstantiator<SendableHouse>, log: Log) { self.houseBuilder = houseBuilder; self.log = log }
			    @Instantiated public let houseBuilder: SendableInstantiator<SendableHouse>
			    @Instantiated public let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class SentRoot: Instantiable {
			    public init(houseBuilder: Instantiator<SentHouse>, log: Log) { self.houseBuilder = houseBuilder; self.log = log }
			    @Instantiated public let houseBuilder: Instantiator<SentHouse>
			    @Instantiated public let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class SendableRoot: Instantiable {
			    public init(houseBuilder: SendableInstantiator<PlainHouse>, log: Log) { self.houseBuilder = houseBuilder; self.log = log }
			    @Instantiated public let houseBuilder: SendableInstantiator<PlainHouse>
			    @Instantiated public let log: Log
			}
			"""#),
		],
		program: { order in #"""
		let log = Log()
		let forwarded = Log()
		func report(_ root: Any, log rootsLog: Log, shade: any Shading) {
			print(type(of: root), rootsLog === log, shade.log === forwarded)
		}
		let looped = LoopedRoot.mock(safeDIOverrides: .init(\#(order.arranged("houseBuilder: .init()", "log: { log }"))))
		report(looped, log: looped.log, shade: looped.houseBuilder.instantiate(LazilyInstantiated { forwarded }).lamp.shade)
		let plain = PlainRoot.mock(safeDIOverrides: .init(log: { log }, houseBuilder: .init()))
		report(plain, log: plain.log, shade: plain.houseBuilder.instantiate(LazilyInstantiated { forwarded }).lamp.shade)
		let sendable = SendableRoot.mock(safeDIOverrides: .init(\#(order.arranged("houseBuilder: { .init() }", "log: { log }"))))
		report(sendable, log: sendable.log, shade: sendable.houseBuilder.instantiate(LazilyInstantiated { forwarded }).lamp.shade)
		let sendableLazy = SendableLazyRoot.mock(safeDIOverrides: .init(\#(order.arranged("houseBuilder: { .init() }", "log: { log }"))))
		report(sendableLazy, log: sendableLazy.log, shade: sendableLazy.houseBuilder.instantiate(SendableLazilyInstantiated { forwarded }).lamp.shade)
		let started = StartedRoot.mock(safeDIOverrides: .init(\#(order.arranged("houseBuilder: .init()", "log: { log }"))))
		report(started, log: started.log, shade: started.houseBuilder.instantiate(LazilyInstantiated { forwarded }).lamp.shade)
		let sent = SentRoot.mock(safeDIOverrides: .init(\#(order.arranged("houseBuilder: .init()", "log: { log }"))))
		report(sent, log: sent.log, shade: sent.houseBuilder.instantiate(SendableLazilyInstantiated { forwarded }).lamp.shadeBuilder.instantiate())
		"""# },
	)

	/// Roots that each build a `Log` and, through a builder, a public mock that is forwarded one, by value or lazily. What fills
	/// the place two modules down receives that `Log` only if available.
	static let fillsReadForwardedValueOnlyIfAvailable = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			@Instantiable
			public final class Log: Instantiable {
			    public init() {}
			}

			public protocol Shading {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Lamp: Instantiable {
			    init(shade: any Shading) { self.shade = shade }
			    @Instantiated public let shade: any Shading
			}

			public protocol LazyShading {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class LazyLamp: Instantiable {
			    init(shade: any LazyShading) { self.shade = shade }
			    @Instantiated public let shade: any LazyShading
			}
			"""#),
			Module(name: "Homes", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class House: Instantiable {
			    init(log: Log, lamp: Lamp) { self.log = log; self.lamp = lamp }
			    @Forwarded public let log: Log
			    @Instantiated public let lamp: Lamp
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class LazyHouse: Instantiable {
			    init(log: LazilyInstantiated<Log>, lamp: LazyLamp) { self.log = log; self.lamp = lamp }
			    @Forwarded public let log: LazilyInstantiated<Log>
			    @Instantiated public let lamp: LazyLamp
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit", "Homes"], types: #"""
			import Homes
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])
			public final class Shade: Instantiable, Shading {
			    public init(log: Log?) { self.log = log }
			    @Received(onlyIfAvailable: true) public let log: Log?
			}

			@Instantiable(fulfillingAdditionalTypes: [(any LazyShading).self])
			public final class LazyShade: Instantiable, LazyShading {
			    public init(log: LazilyInstantiated<Log>?) { self.log = log }
			    @Received(onlyIfAvailable: true) public let log: LazilyInstantiated<Log>?
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(houseBuilder: Instantiator<House>, log: Log) { self.houseBuilder = houseBuilder; self.log = log }
			    @Instantiated public let houseBuilder: Instantiator<House>
			    @Instantiated public let log: Log
			}

			@Instantiable(isRoot: true, generateMock: true)
			public final class LazyRoot: Instantiable {
			    public init(houseBuilder: Instantiator<LazyHouse>, log: Log) { self.houseBuilder = houseBuilder; self.log = log }
			    @Instantiated public let houseBuilder: Instantiator<LazyHouse>
			    @Instantiated public let log: Log
			}
			"""#),
		],
		program: { order in #"""
		let log = Log()
		let forwarded = Log()
		let root = Root.mock(safeDIOverrides: .init(\#(order.arranged("houseBuilder: .init()", "log: { log }"))))
		let shade = root.houseBuilder.instantiate(forwarded).lamp.shade as! Shade
		print("Root", root.log === log, shade.log === forwarded)
		let lazyRoot = LazyRoot.mock(safeDIOverrides: .init(\#(order.arranged("houseBuilder: .init()", "log: { log }"))))
		let lazyShade = lazyRoot.houseBuilder.instantiate(LazilyInstantiated { forwarded }).lamp.shade as! LazyShade
		print("LazyRoot", lazyRoot.log === log, lazyShade.log?.instance === forwarded)
		"""# },
	)

	/// `House`’s mock takes the builder of `Kiosk`, which leads back to `House` through its motor, or else builds it. `mock()` also takes a
	/// builder for the kiosk’s door, which nothing fills, so there is no override of the kiosk that could come before the one it is passed.
	/// SafeDI 2.4.6’s code for that mock doesn’t compile.
	static let mockBuildsPassedTypeOnLoopWithPlaceNothingFills = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Hinged {}
			public protocol Driving {}

			@Instantiable(generateMock: .public)
			public final class Kiosk: Instantiable {
			    init(door: (any Hinged)?, motorBuilder: ErasedInstantiator<(), any Driving>) {
			        self.door = door
			        self.motorBuilder = motorBuilder
			    }
			    @Instantiated(onlyIfAvailable: true) let door: (any Hinged)?
			    @Instantiated(fulfilledByType: "Driving") let motorBuilder: ErasedInstantiator<(), any Driving>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public final class TestDoor: Hinged {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Driving.self])
			public final class Engine: Instantiable, Driving {
			    public init(houseBuilder: Instantiator<House>) {
			        self.houseBuilder = houseBuilder
			    }
			    @Received let houseBuilder: Instantiator<House>
			}

			@Instantiable(generateMock: .public)
			public final class House: Instantiable {
			    public init(kioskBuilder: Instantiator<Kiosk>) {
			        self.kioskBuilder = kioskBuilder
			    }
			    @Received let kioskBuilder: Instantiator<Kiosk>
			}

			@Instantiable(generateMock: true)
			public final class Street: Instantiable {
			    public init(kioskBuilder: Instantiator<Kiosk>, houseBuilder: Instantiator<House>) {
			        self.kioskBuilder = kioskBuilder
			        self.houseBuilder = houseBuilder
			    }
			    @Instantiated let kioskBuilder: Instantiator<Kiosk>
			    @Instantiated let houseBuilder: Instantiator<House>
			}
			"""#),
		],
		program: { _ in #"""
		describe("House.mock", House.mock(), rounds: 5)
		describe("Street.mock", Street.mock(), rounds: 5)
		describe("House.mock(hingedOptionalBuilder:)", House.mock(hingedOptionalBuilder: { TestDoor() }), rounds: 5)
		"""# },
	)

	/// Two public mocks lead to each other through what fills their lazy places, `Panel`’s with `Desk`, which holds the other one
	/// twice, plainly and behind a builder, all beneath a `SendableLazilyInstantiated`.
	static let twoPublicMocksLeadToEachOtherBeneathSendableLazyValue = Self(
		modules: [
			Module(name: "Screens", dependencies: [], types: #"""
			public protocol Paneled {}

			@Instantiable
			public final class Panel: Instantiable, @unchecked Sendable {
			    init(content: LazilyInstantiated<any Paneled>) {
			        self.content = content
			    }
			    @Instantiated let content: LazilyInstantiated<any Paneled>
			}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, @unchecked Sendable {
			    init(panelBuilder: Instantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }
			    @Instantiated let panelBuilder: Instantiator<Panel>
			}
			"""#),
			Module(name: "Pages", dependencies: [], types: #"""
			public protocol Lined {}

			@Instantiable
			public final class Margin: Instantiable, @unchecked Sendable {
			    init(line: LazilyInstantiated<any Lined>) {
			        self.line = line
			    }
			    @Instantiated let line: LazilyInstantiated<any Lined>
			}

			@Instantiable(generateMock: .public)
			public final class Page: Instantiable, @unchecked Sendable {
			    init(marginBuilder: Instantiator<Margin>) {
			        self.marginBuilder = marginBuilder
			    }
			    @Instantiated let marginBuilder: Instantiator<Margin>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Screens", "Pages"], types: #"""
			import Pages
			import Screens

			@Instantiable
			public final class Book: Instantiable, @unchecked Sendable {
			    public init(pageBuilder: Instantiator<Page>, cover: Page) {
			        self.pageBuilder = pageBuilder
			        self.cover = cover
			    }
			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Instantiated let cover: Page
			}

			@Instantiable(fulfillingAdditionalTypes: [Paneled.self])
			public final class Desk: Instantiable, Paneled, @unchecked Sendable {
			    public init(bookBuilder: Instantiator<Book>) {
			        self.bookBuilder = bookBuilder
			    }
			    @Instantiated let bookBuilder: Instantiator<Book>
			}

			@Instantiable(fulfillingAdditionalTypes: [Lined.self])
			public final class Notes: Instantiable, Lined, @unchecked Sendable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}

			@Instantiable(generateMock: true)
			public final class Home: Instantiable, @unchecked Sendable {
			    public init(screen: SendableLazilyInstantiated<Screen>) {
			        self.screen = screen
			    }
			    @Instantiated let screen: SendableLazilyInstantiated<Screen>
			}

			public struct TestPanel: Paneled, Sendable {}

			public struct TestLine: Lined, Sendable {}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock().screen.instance, rounds: 7)
		describe("Home.mock(paneledSendableBuilder:)", Home.mock(paneledSendableBuilder: { TestPanel() }).screen.instance, rounds: 7)
		describe("Home.mock(linedSendableBuilder:)", Home.mock(linedSendableBuilder: { TestLine() }).screen.instance, rounds: 7)
		"""# },
	)

	/// A type whose hand-written mock returns another type than the places ask for, so that mocks build it with
	/// `instantiate()`: in the fills of a library type and of a public mock, beneath a fill, and beside them. The default of
	/// its mock’s `name` stands in its configuration alone, which reaches nothing that a fill builds.
	static let fillsBuildTypeWhoseMockReturnsAnotherType = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}
			public protocol Marked {}
			public protocol Hung {}

			@Instantiable(generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled, sign: any Hung) {
			        self.label = label
			        self.sign = sign
			    }
			    @Instantiated let label: any Labeled
			    @Instantiated let sign: any Hung
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Cabinet: Instantiable {
			    init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(shelf: Shelf, cabinet: Cabinet, label: any Labeled) {
			        self.shelf = shelf
			        self.cabinet = cabinet
			        self.label = label
			    }
			    @Instantiated let shelf: Shelf
			    @Instantiated let cabinet: Cabinet
			    @Instantiated let label: any Labeled
			}

			@Instantiable(fulfillingAdditionalTypes: [Hung.self])
			public final class Sign: Instantiable, Hung {
			    public init(label: any Labeled) {
			        self.label = label
			    }
			    @Instantiated let label: any Labeled
			}

			public struct Tag: Labeled, Marked {
			    let name: String
			}

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self, Marked.self])
			extension Tag: Instantiable {
			    public static func instantiate(name: String = "tag") -> Tag {
			        Tag(name: name)
			    }
			    public static func mock(name: String = "mocked tag") -> any Marked {
			        Tag(name: name)
			    }
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(), rounds: 1)
		"""# },
	)

	/// The mock of `Lamp` omits `level`, whose type `Feature` can’t name, and `Reader` receives a value of another module’s type
	/// of the same name under the same label.
	static let mockOmitsValueOfTypeNamedAsAnotherReadersType = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			final class Level: Sendable {
			    init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
			    init(level: Level?) {
			        self.level = level
			    }
			    @Received(onlyIfAvailable: true) let level: Level?
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public final class Level: Sendable {
			    public init() {}
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(level: Level) {
			        self.level = level
			    }
			    @Received let level: Level
			}

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(lamp: Lamp, reader: Reader) {
			        self.lamp = lamp
			        self.reader = reader
			    }
			    @Instantiated let lamp: Lamp
			    @Instantiated let reader: Reader
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(level: Level()), rounds: 1)
		"""# },
	)

	/// `Tag` fills the place of `Shelf`’s mock and builds `Rack`, whose own place nothing fills: `mock()` takes one builder for
	/// both `Rack`s, the one that the mock of `Shelf` builds and the one in its fill.
	static let fillBuildsPublicMockTypeWhosePlaceNothingFills = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Labeled {}
			public protocol Hinged {}

			@Instantiable(generateMock: .public)
			public final class Shelf: Instantiable {
			    init(label: any Labeled, rack: Rack) {
			        self.label = label
			        self.rack = rack
			    }
			    @Instantiated let label: any Labeled
			    @Instantiated let rack: Rack
			}

			@Instantiable(generateMock: .public)
			public final class Rack: Instantiable {
			    public init(door: any Hinged) {
			        self.door = door
			    }
			    @Instantiated let door: any Hinged
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			public final class TestDoor: Hinged {
			    public init() {}
			}

			@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
			public final class Tag: Instantiable, Labeled {
			    public init(rack: Rack) {
			        self.rack = rack
			    }
			    @Instantiated let rack: Rack
			}

			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(shelf: Shelf) {
			        self.shelf = shelf
			    }
			    @Instantiated let shelf: Shelf
			}
			"""#),
		],
		program: { _ in #"""
		describe("Home.mock", Home.mock(hingedBuilder: { TestDoor() }), rounds: 1)
		"""# },
	)

	/// `Harbor` stands in the place of `Queue`’s public mock, so the fill builds the caller’s types again. `Desk` declares a
	/// `window` that nothing in the module builds, and `Peek` beneath it reads that one.
	static func fillBuildsTypeAgainThatDeclaresValueNothingProvides(builder: String) -> Self {
		Self(
			modules: [
				Module(name: "Kit", dependencies: [], types: #"""
				public protocol Beacon: Sendable {}
				public protocol Window: Sendable {}

				@Instantiable(generateMock: .public)
				public final class Queue: Instantiable, Sendable {
				    init(beacon: any Beacon, name: String = "queue") {
				        self.beacon = beacon
				        self.name = name
				    }
				    public static func named(_ name: String, beacon: any Beacon) -> Queue {
				        Queue(beacon: beacon, name: name)
				    }
				    @Instantiated public let beacon: any Beacon
				    let name: String
				}
				"""#),
				Module(name: "App", dependencies: ["Kit"], types: #"""
				import Kit

				@Instantiable(fulfillingAdditionalTypes: [Beacon.self], generateMock: true)
				public final class Harbor: Instantiable, Beacon {
				    public init(desk: Desk) {
				        self.desk = desk
				    }
				    @Instantiated let desk: Desk
				}

				@Instantiable
				public final class Desk: Instantiable, @unchecked Sendable {
				    public init(queueBuilder: \#(builder)<Queue>, window: (any Window)?, peek: Peek) {
				        self.queueBuilder = queueBuilder
				        self.window = window
				        self.peek = peek
				    }
				    @Instantiated let queueBuilder: \#(builder)<Queue>
				    @Instantiated(onlyIfAvailable: true) let window: (any Window)?
				    @Instantiated let peek: Peek
				}

				@Instantiable
				public final class Peek: Instantiable, Sendable {
				    public init(window: (any Window)?) {
				        self.window = window
				    }
				    @Received(onlyIfAvailable: true) let window: (any Window)?
				}
				"""#),
			],
			program: { _ in
				#"""
				describe("Harbor.mock", Harbor.mock())
				describe("Harbor.mock, queue T", Harbor.mock(safeDIOverrides: .init(desk: .init(queueBuilder: { beacon in Queue.named("T", beacon: beacon()) }))))
				"""#
			},
		)
	}
}
