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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// What a public mock (`generateMock: .public`) holds, and an ordinary mock beside it, compared with what published SafeDI
/// 2.4.6 built from the same app, for the mock code of 2.4.7. Each app is compiled in Swift 6 mode with its generated code
/// and a program that goes through what each mock built, and the print is compared with 2.4.6's, which is written in the
/// test and is the same in both orders of each type's properties. No test reads the generator's own text. Under
/// `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and no test runs.
@Suite(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"))
struct SafeDIToolPublicMockReleasedValueTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	/// Public and ordinary mocks of one module build the same types, each with the configuration its caller passed.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicAndOrdinaryMocksOfOneModuleBuildSameTypes(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockBesideOrdinaryMock,
			order: order,
			printed: #"""
			Cafe.mock: Cafe 1 name=cafe
			  kitchen: Kitchen 2 name=kitchen
			    oven: Oven 3 heat=1
			Cafe.mock, name C, kitchen K, oven 5: Cafe 1 name=C
			  kitchen: Kitchen 2 name=K
			    oven: Oven 3 heat=5
			Truck.mock: Truck 1 name=truck
			  kitchen: Kitchen 2 name=kitchen
			    oven: Oven 3 heat=1
			  ovenBuilder(): Oven 4 heat=1
			Truck.mock, kitchen's oven 6, oven 7: Truck 1 name=truck
			  kitchen: Kitchen 2 name=kitchen
			    oven: Oven 3 heat=6
			  ovenBuilder(): Oven 4 heat=7
			Hotel.mock: Hotel 1
			  cafeBuilder(): Cafe 2 name=cafe
			    kitchen: Kitchen 3 name=kitchen
			      oven: Oven 4 heat=1
			  oven: Oven 5 heat=1
			Hotel.mock, cafe C, its oven 8, oven 9: Hotel 1
			  cafeBuilder(): Cafe 2 name=C
			    kitchen: Kitchen 3 name=kitchen
			      oven: Oven 4 heat=8
			  oven: Oven 5 heat=9
			Hotel.mock, cafe's kitchen custom: Hotel 1
			  cafeBuilder(): Cafe 2 name=cafe
			    kitchen: Kitchen 3 name=kitchen custom
			      oven: Oven 4 heat=200
			  oven: Oven 5 heat=1
			"""#,
		)
	}

	/// A public mock builds the value and the builder its type receives. One that is passed is read by the type and its children instead, nothing beneath it is built, and it wins over an override.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockIsPassedReceivedValueOrBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockTakesReceivedValues,
			order: order,
			printed: #"""
			Library.mock: Library 1
			  desk: Desk 2
			    loanBuilder(): Loan 3 days=14
			      shelf: Shelf 4 name=shelf
			        book: Book 5 title=book
			    shelf: Shelf 4 again
			  loanBuilder(): Loan 6 days=14
			    shelf: Shelf 4 again
			  shelf: Shelf 4 again
			Library.mock, shelf S, book B, 3 days: Library 1
			  desk: Desk 2
			    loanBuilder(): Loan 3 days=3
			      shelf: Shelf 4 name=S
			        book: Book 5 title=B
			    shelf: Shelf 4 again
			  loanBuilder(): Loan 6 days=3
			    shelf: Shelf 4 again
			  shelf: Shelf 4 again
			Library.mock, shelf passed: Library 1
			  desk: Desk 2
			    loanBuilder(): Loan 3 days=14
			      shelf: Shelf 4 name=passed
			        book: Book 5 title=passed
			    shelf: Shelf 4 again
			  loanBuilder(): Loan 6 days=14
			    shelf: Shelf 4 again
			  shelf: Shelf 4 again
			books built for it: 0
			Library.mock, loan builder passed: Library 1
			  desk: Desk 2
			    loanBuilder(): Loan 3 days=99
			      shelf: Shelf 4 name=passed
			        book: Book 5 title=passed
			    shelf: Shelf 6 name=shelf
			      book: Book 7 title=book
			  loanBuilder(): Loan 8 days=99
			    shelf: Shelf 4 again
			  shelf: Shelf 6 again
			Library.mock, shelf passed and overridden: Library 1
			  desk: Desk 2
			    loanBuilder(): Loan 3 days=14
			      shelf: Shelf 4 name=passed
			        book: Book 5 title=passed
			    shelf: Shelf 4 again
			  loanBuilder(): Loan 6 days=14
			    shelf: Shelf 4 again
			  shelf: Shelf 4 again
			"""#,
		)
	}

	/// A public mock builds a loop of builders, whether its type stands above the loop or in it. An override holds in every round.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockBuildsLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockAboveLoop,
			order: order,
			printed: #"""
			Notebook.mock: Notebook 1
			  cover: Cover 2
			    stamp: Stamp 3 ink=black
			  pageBuilder(): Page 4 number=1
			    noteBuilder(): Note 5 text=note
			      pageBuilder(): Page 6 number=1
			        noteBuilder(): Note 7 text=note
			          stamp: Stamp 8 ink=black
			        stamp: Stamp 9 ink=black
			      stamp: Stamp 10 ink=black
			    stamp: Stamp 11 ink=black
			Notebook.mock, page 7, its stamp red, cover's green: Notebook 1
			  cover: Cover 2
			    stamp: Stamp 3 ink=green
			  pageBuilder(): Page 4 number=7
			    noteBuilder(): Note 5 text=note
			      pageBuilder(): Page 6 number=7
			        noteBuilder(): Note 7 text=note
			          stamp: Stamp 8 ink=black
			        stamp: Stamp 9 ink=red
			      stamp: Stamp 10 ink=black
			    stamp: Stamp 11 ink=red
			Note.mock: Note 1 text=note
			  pageBuilder(): Page 2 number=1
			    noteBuilder(): Note 3 text=note
			      pageBuilder(): Page 4 number=1
			        stamp: Stamp 5 ink=black
			      stamp: Stamp 6 ink=black
			    stamp: Stamp 7 ink=black
			  stamp: Stamp 8 ink=black
			Note.mock, text N, page 8: Note 1 text=N
			  pageBuilder(): Page 2 number=8
			    noteBuilder(): Note 3 text=note
			      pageBuilder(): Page 4 number=8
			        stamp: Stamp 5 ink=black
			      stamp: Stamp 6 ink=black
			    stamp: Stamp 7 ink=black
			  stamp: Stamp 8 ink=black
			Page.mock, note M: Page 1 number=1
			  noteBuilder(): Note 2 text=M
			    pageBuilder(): Page 3 number=1
			      noteBuilder(): Note 4 text=M
			        stamp: Stamp 5 ink=black
			      stamp: Stamp 6 ink=black
			    stamp: Stamp 7 ink=black
			  stamp: Stamp 8 ink=black
			"""#,
		)
	}

	/// A public mock builds a loop of thread-safe builders. The overrides of what a builder’s type holds are read inside the builder.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockBuildsThreadSafeLoopWithParts(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockAboveThreadSafeLoopWithParts,
			order: order,
			printed: #"""
			Harbor.mock: Harbor 1
			  boatBuilder(): Boat 2 name=boat
			    crewBuilder(): Crew 3 size=2
			      boatBuilder(): Boat 4 name=boat
			        crewBuilder(): Crew 5 size=2
			          sail: Sail 6 color=white
			        flag: Flag 7 country=none
			        sail: Sail 6 again
			      sail: Sail 8 color=white
			    flag: Flag 7 again
			    sail: Sail 8 again
			  flag: Flag 7 again
			Harbor.mock, boat B, its sail red, crew 5, flag F: Harbor 1
			  boatBuilder(): Boat 2 name=B
			    crewBuilder(): Crew 3 size=5
			      boatBuilder(): Boat 4 name=B
			        crewBuilder(): Crew 5 size=5
			          sail: Sail 6 color=red
			        flag: Flag 7 country=F
			        sail: Sail 6 again
			      sail: Sail 8 color=red
			    flag: Flag 7 again
			    sail: Sail 8 again
			  flag: Flag 7 again
			Harbor.mock, flag passed: Harbor 1
			  boatBuilder(): Boat 2 name=boat
			    crewBuilder(): Crew 3 size=2
			      sail: Sail 4 color=white
			    flag: Flag 5 country=passed
			    sail: Sail 4 again
			  flag: Flag 5 again
			"""#,
		)
	}

	/// A public mock and an ordinary mock of one module build another module’s library type inline.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockBuildsOtherModulesLibraryType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockBuildsLibraryType,
			order: order,
			printed: #"""
			Garage.mock: Garage 1 name=garage
			  drill: Drill 2 name=drill
			    bitBuilder(): Bit 3 size=3
			      motor: Motor 4 power=10
			    motor: Motor 4 again
			Garage.mock, name G, drill D, motor 20, bit 4: Garage 1 name=G
			  drill: Drill 2 name=D
			    bitBuilder(): Bit 3 size=4
			      motor: Motor 4 power=20
			    motor: Motor 4 again
			Shed.mock: Shed 1
			  drillBuilder(): Drill 2 name=drill
			    bitBuilder(): Bit 3 size=3
			      motor: Motor 4 power=10
			    motor: Motor 4 again
			  motor: Motor 5 power=10
			Shed.mock, drill's motor 30, motor 40: Shed 1
			  drillBuilder(): Drill 2 name=drill
			    bitBuilder(): Bit 3 size=3
			      motor: Motor 4 power=30
			    motor: Motor 4 again
			  motor: Motor 5 power=40
			"""#,
		)
	}

	/// A public mock’s type receives a lazy wrapper, and a type beneath it reads the wrapped value.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockTakesLazyWrapperOfValueItsChildReads(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockTakesLazyWrapper,
			order: order,
			printed: #"""
			Porch.mock: Porch 1
			  bench: Bench 2
			    chairBuilder(): Chair 3
			      lamp(): Lamp 4 watts=40
			    lamp: Lamp 4 again
			  lamp(): Lamp 4 again
			Porch.mock, lamp 60: Porch 1
			  bench: Bench 2
			    chairBuilder(): Chair 3
			      lamp(): Lamp 4 watts=60
			    lamp: Lamp 4 again
			  lamp(): Lamp 4 again
			Porch.mock, lamp passed: Porch 1
			  bench: Bench 2
			    chairBuilder(): Chair 3
			      lamp(): Lamp 4 watts=99
			    lamp: Lamp 4 again
			  lamp(): Lamp 4 again
			"""#,
		)
	}

	/// A public mock builds a type by the mock method its author wrote.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockBuildsTypeByItsHandWrittenMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockBuildsHandWrittenMock,
			order: order,
			printed: #"""
			Tower.mock: Tower 1
			  bellBuilder(): Bell 2 tone=low
			    clock: Clock 3 name=made by mock, mock clock
			      battery: Battery 4 charge=100
			  clock: Clock 3 again
			Tower.mock, clock N, battery 7, bell high: Tower 1
			  bellBuilder(): Bell 2 tone=high
			    clock: Clock 3 name=made by mock, N
			      battery: Battery 4 charge=7
			  clock: Clock 3 again
			Station.mock: Station 1
			  clock: Clock 2 name=made by mock, mock clock
			    battery: Battery 3 charge=100
			Station.mock, clock K: Station 1
			  clock: Clock 2 name=made by mock, K
			    battery: Battery 3 charge=100
			"""#,
		)
	}

	/// A public mock builds a type as an existential, an actor, and the product of an erased builder.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockBuildsExistentialActorAndErasedBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockBuildsErasedTypesAndActor,
			order: order,
			printed: #"""
			Door.mock: Door 1
			  handle: BrassHandle 2 metal=brass
			    screw: Screw 3 length=2
			  keyBuilder(): Key 4 owner=forwarded
			    lock: Lock 5 pins=5
			  lock: Lock 5 again
			Door.mock, handle steel, screw 4, lock 9: Door 1
			  handle: BrassHandle 2 metal=steel
			    screw: Screw 3 length=4
			  keyBuilder(): Key 4 owner=forwarded
			    lock: Lock 5 pins=9
			  lock: Lock 5 again
			Door.mock, handle custom: Door 1
			  handle: BrassHandle 2 metal=custom
			    screw: Screw 3 length=6
			  keyBuilder(): Key 4 owner=forwarded
			    lock: Lock 5 pins=5
			  lock: Lock 5 again
			"""#,
		)
	}

	/// A public mock builds the loop whose builder its type receives, unless that builder is passed.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockIsPassedBuilderOfLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockReceivesMemberOfLoop,
			order: order,
			printed: #"""
			Relay.mock: Relay 1
			  coach: Coach 2 voice=loud
			    runnerBuilder(): Runner 3 number=1
			      batonBuilder(): Baton 4 color=red
			        runnerBuilder(): Runner 5 number=1
			  runnerBuilder(): Runner 6 number=1
			    batonBuilder(): Baton 7 color=red
			      runnerBuilder(): Runner 8 number=1
			Relay.mock, runner 7, baton blue, coach quiet: Relay 1
			  coach: Coach 2 voice=quiet
			    runnerBuilder(): Runner 3 number=7
			      batonBuilder(): Baton 4 color=blue
			        runnerBuilder(): Runner 5 number=7
			  runnerBuilder(): Runner 6 number=7
			    batonBuilder(): Baton 7 color=blue
			      runnerBuilder(): Runner 8 number=7
			Relay.mock, runner builder passed: Relay 1
			  coach: Coach 2 voice=loud
			    runnerBuilder(): Runner 3 number=99
			  runnerBuilder(): Runner 4 number=99
			"""#,
		)
	}

	/// The builder that a test passes is read by the type itself. Its loop builds a `Reader` of its own, which reads the loop’s builder. An override reaches every round, but not the passed builder.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockInLoopIsPassedBuilderOfItsLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockInLoopReceivesBuilderOfItsLoop,
			order: order,
			printed: #"""
			Reader.mock, note set: Reader 1 zoom=1
			  noteBuilder(): Note 2 text=set
			    pageBuilder(): Page 3
			      noteBuilder(): Note 4 text=set
			      readerBuilder(): Reader 5 zoom=1
			Reader.mock, note builder passed, note set: Reader 1 zoom=1
			  noteBuilder(): Note 2 text=passed
			    pageBuilder(): Page 3
			      noteBuilder(): Note 4 text=inner
			      readerBuilder(): Reader 5 zoom=1
			"""#,
		)
	}

	/// A public mock hands an autoclosure on, from its own parameter and from an override, inside a thread-safe builder and beside it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockBuildsTypeThatTakesAutoclosure(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockBuildsTypeThatTakesAutoclosure,
			order: order,
			printed: #"""
			Studio.mock: Studio 1 limit=7
			  canvas: Canvas 2 title=untitled
			    frame: Frame 3 width=2
			  canvasBuilder(): Canvas 4 title=untitled
			    frame: Frame 5 width=2
			Studio.mock, limit 8, canvas A in the builder, canvas B beside it: Studio 1 limit=8
			  canvas: Canvas 2 title=B
			    frame: Frame 3 width=5
			  canvasBuilder(): Canvas 4 title=A
			    frame: Frame 5 width=2
			"""#,
		)
	}

	/// A public mock’s overrides tell the same type apart where a loop reads it through an existential’s alias and a sibling reads it as its class.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockOverridesExistentialByAliasAndClass(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockOverrideOfAliasedExistential,
			order: order,
			printed: #"""
			Town.mock: Town 1
			  anyAlleyBuilder(): AnyAlley 2
			    value: Alley 3
			      bridgeBuilder(): Bridge 4
			        alley: Alley 5
			        reader: Reader 6
			          lantern: Lantern 7 mark=own
			            wick: Wick 8
			        wick: Wick 9
			  otherAlleyBuilder(): Alley 10
			    bridgeBuilder(): Bridge 11
			      alley: Alley 12
			      reader: Reader 13
			        lantern: Lantern 7 again
			      wick: Wick 14
			  watchman: Watchman 15
			    lantern(): Lantern 16 mark=own
			      wick: Wick 8 again
			  wick: Wick 8 again
			Town.mock, lantern existential E, lantern class L: Town 1
			  anyAlleyBuilder(): AnyAlley 2
			    value: Alley 3
			      bridgeBuilder(): Bridge 4
			        alley: Alley 5
			        reader: Reader 6
			          lantern: Lantern 7 mark=E
			            wick: Wick 8
			        wick: Wick 9
			  otherAlleyBuilder(): Alley 10
			    bridgeBuilder(): Bridge 11
			      alley: Alley 12
			      reader: Reader 13
			        lantern: Lantern 7 again
			      wick: Wick 14
			  watchman: Watchman 15
			    lantern(): Lantern 16 mark=L
			      wick: Wick 8 again
			  wick: Wick 8 again
			Town.mock, existential passed: Town 1
			  anyAlleyBuilder(): AnyAlley 2
			    value: Alley 3
			      bridgeBuilder(): Bridge 4
			        alley: Alley 5
			        reader: Reader 6
			          lantern: Lantern 7 mark=passed
			            wick: Wick 8
			        wick: Wick 9
			  otherAlleyBuilder(): Alley 10
			    bridgeBuilder(): Bridge 11
			      alley: Alley 12
			      reader: Reader 13
			        lantern: Lantern 7 again
			      wick: Wick 14
			  watchman: Watchman 15
			    lantern(): Lantern 16 mark=own
			      wick: Wick 17
			  wick: Wick 17 again
			Town.mock, lazy lantern passed: Town 1
			  anyAlleyBuilder(): AnyAlley 2
			    value: Alley 3
			      bridgeBuilder(): Bridge 4
			        alley: Alley 5
			        reader: Reader 6
			          lantern: Lantern 7 mark=own
			            wick: Wick 8
			        wick: Wick 9
			  otherAlleyBuilder(): Alley 10
			    bridgeBuilder(): Bridge 11
			      alley: Alley 12
			      reader: Reader 13
			        lantern: Lantern 7 again
			      wick: Wick 14
			  watchman: Watchman 15
			    lantern(): Lantern 16 mark=passed lazily
			      wick: Wick 17
			  wick: Wick 8 again
			"""#,
		)
	}

	/// A public mock’s overrides tell the same type apart where one label is an erased builder at one place and a lazy value at another.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockOverridesErasedBuilderAndLazyValueOfOneLabel(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockOverrideOfErasedBuilder,
			order: order,
			printed: #"""
			Depot.mock: Depot 1
			  officeBuilder(): Office 2
			    clerkBuilder(): Clerk 3
			      parcel(): AnyParcel 4
			        value: Parcel 5 mark=own
			    otherVanBuilder(): Van 6
			      bikeBuilder(): Bike 7
			      courierBuilder(): Courier 8
			    sorter: Sorter 9
			      parcel(): Parcel 10 mark=own
			        vanBuilder(): Van 11
			    van(): Van 12
			      bikeBuilder(): Bike 13
			      courierBuilder(): Courier 14
			Depot.mock, erased parcel E, lazy parcel L: Depot 1
			  officeBuilder(): Office 2
			    clerkBuilder(): Clerk 3
			      parcel(): AnyParcel 4
			        value: Parcel 5 mark=E
			    otherVanBuilder(): Van 6
			      bikeBuilder(): Bike 7
			      courierBuilder(): Courier 8
			    sorter: Sorter 9
			      parcel(): Parcel 10 mark=L
			        vanBuilder(): Van 11
			    van(): Van 12
			      bikeBuilder(): Bike 13
			      courierBuilder(): Courier 14
			Depot.mock, lazy parcel passed: Depot 1
			  officeBuilder(): Office 2
			    clerkBuilder(): Clerk 3
			    otherVanBuilder(): Van 4
			    sorter: Sorter 5
			      parcel(): Parcel 6 mark=passed
			    van(): Van 7
			"""#,
		)
	}

	/// A public mock takes both values of one label its loop receives in two forms.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockTakesTwoValuesOfOneLabel(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockTakesTwoValuesOfOneLabel,
			order: order,
			printed: #"""
			Ivy.mock: Ivy 1 mark=own
			  anyBranchBuilder(): AnyBranch 2
			    value: Branch 3 plant=nil
			      anyCuttingBuilder(): AnyCutting 4
			        value: Cutting 5
			  trellis: Trellis 6
			    plant(): Ivy 7 mark=own
			      anyBranchBuilder(): AnyBranch 8
			        value: Branch 9 plant=nil
			      trellis: Trellis 10
			        plant(): Ivy 11 mark=own
			          trellis: Trellis 12
			Ivy.mock, mark M, plant P: Ivy 1 mark=M
			  anyBranchBuilder(): AnyBranch 2
			    value: Branch 3 plant=nil
			      anyCuttingBuilder(): AnyCutting 4
			        value: Cutting 5
			  trellis: Trellis 6
			    plant(): Ivy 7 mark=P
			      anyBranchBuilder(): AnyBranch 8
			        value: Branch 9 plant=nil
			      trellis: Trellis 10
			        plant(): Ivy 11 mark=P
			          trellis: Trellis 12
			Ivy.mock, plant passed: Ivy 1 mark=own
			  anyBranchBuilder(): AnyBranch 2
			    value: Branch 3 plant=nil
			  trellis: Trellis 4
			    plant(): Ivy 5 mark=passed
			      trellis: Trellis 6
			Ivy.mock, lazy plant passed: Ivy 1 mark=own
			  anyBranchBuilder(): AnyBranch 2
			    value: Branch 3 plant=nil
			  trellis: Trellis 4
			    plant(): Ivy 5 mark=own
			      trellis: Trellis 6
			"""#,
		)
	}

	/// An ordinary mock binds a builder under a label that a type beneath it receives only if available as a plain value. The
	/// overrides offer that value too, and no type is handed it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNothingOverrideOfPlainValue_whenItsLabelIsBuilderInMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockOffersValueBesideBuilderOfItsLabel,
			order: order,
			printed: #"""
			Orchard.mock, leaf Orchard passed: Orchard 1 mark=own
			  anyBoughBuilder(): AnyBough 2
			    value: Bough 3 leaf=nil
			      orchard: Orchard 4 mark=own
			        anyBoughBuilder(): AnyBough 5
			          value: Bough 6 leaf=nil
			            orchard: Orchard 7 mark=own
			        anyCaneBuilder(): AnyCane 8
			          value: Cane 9
			            orchard: Orchard 10 mark=own
			        pickerBuilder(): Picker 11
			  anyCaneBuilder(): AnyCane 12
			    value: Cane 13
			      orchard: Orchard 14 mark=own
			        anyBoughBuilder(): AnyBough 15
			          value: Bough 16 leaf=nil
			            orchard: Orchard 17 mark=own
			        anyCaneBuilder(): AnyCane 18
			          value: Cane 19
			            orchard: Orchard 20 mark=own
			        pickerBuilder(): Picker 21
			  pickerBuilder(): Picker 22
			    leaf(): Orchard 23 mark=own
			"""#,
		)
	}

	/// An ordinary mock offers one value that nothing reads and another that a type beneath it reads: the second reaches its
	/// reader.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToItsReader_whenMockAlsoOffersValueUnderItsBuildersLabel(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockOffersValueNothingReadsBesideOneRead,
			order: order,
			printed: #"""
			Orchard.mock: Orchard 1 mark=own
			  boughBuilder(): Bough 2 leaf=nil tag=nil
			    orchard: Orchard 3 mark=own
			  pickerBuilder(): Picker 4
			Orchard.mock, tag T: Orchard 1 mark=own
			  boughBuilder(): Bough 2 leaf=nil
			    orchard: Orchard 3 mark=own
			    tag: Tag 4 name=T
			  pickerBuilder(): Picker 5
			"""#,
		)
	}

	/// No type that receives the value only if available gets it, but one that instantiates it only if available does.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatInstantiatesValueOnlyIfAvailable_whenEachReceiverOfValueGetsNil(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockTakesValueForBasket(declaring: "@Instantiated(onlyIfAvailable: true)", type: "Tag?", passing: #"safeDIOverrides: .init(leaf_Tag: Tag("T"))"#),
			order: order,
			printed: #"""
			basket: Basket 1
			  leaf: Tag 2 name=T
			"""#,
		)
	}

	/// No type that receives the value only if available gets it, but one that requires it does.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsParameterToTypeThatReceivesValue_whenEachOtherReceiverOfValueGetsNil(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockTakesValueForBasket(declaring: "@Received", type: "Tag", passing: #"leaf_Tag: Tag("T")"#),
			order: order,
			printed: #"""
			basket: Basket 1
			  leaf: Tag 2 name=T
			"""#,
		)
	}

	/// No type that receives the value only if available gets it, but one that instantiates it does.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsParameterToTypeThatInstantiatesValue_whenEachReceiverOfValueGetsNil(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockTakesValueForBasket(declaring: "@Instantiated", type: "Tag", passing: #"leaf_Tag: Tag("T")"#),
			order: order,
			printed: #"""
			basket: Basket 1
			  leaf: Tag 2 name=T
			"""#,
		)
	}

	/// No type that receives the lazy value only if available gets it, but one that requires it does.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsLazyParameterToTypeThatReceivesValue_whenEachOtherReceiverOfValueGetsNil(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockTakesValueForBasket(declaring: "@Received", type: "LazilyInstantiated<Tag>", whileReaderReceives: "LazilyInstantiated<Tag>", passing: #"leaf_Tag: Tag("T")"#),
			order: order,
			printed: #"""
			basket: Basket 1
			  leaf(): Tag 2 name=T
			"""#,
		)
	}

	/// 2.4.6 offers no such value.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersNoOverrideOfValue_whenEachReceiverOfValueGetsNil(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockOfValueNothingReads(receivedAs: "Tag", fromBuilder: "Instantiator"),
			order: order,
			printed: "offers a Tag: false",
		)
	}

	/// 2.4.6 offers such a value where it is lazy and the builder of its label is thread-safe, so a test may set it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersOverrideOfLazyValue_whenThreadSafeBuilderOfItsLabelHidesItFromEachReceiver(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockOfValueNothingReads(receivedAs: "LazilyInstantiated<Tag>", fromBuilder: "SendableInstantiator"),
			order: order,
			printed: "offers a Tag: true",
		)
	}

	/// A loop decides whether 2.4.6 offers such a value: any loop of the mock where the builder of its label is thread-safe,
	/// and one that builds the builder's type again where it isn't. How many types hold that type decides nothing.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases, [
		(builder: "Instantiator", beside: MockLibraryTypesApplication.BesideUnreadValue.secondLeaf, isOffered: false),
		(builder: "Instantiator", beside: .loopOfBasket, isOffered: false),
		(builder: "Instantiator", beside: .loopOfLeaf, isOffered: true),
		(builder: "SendableInstantiator", beside: .nothing, isOffered: false),
		(builder: "SendableInstantiator", beside: .secondLeaf, isOffered: false),
		(builder: "SendableInstantiator", beside: .loopOfBasket, isOffered: true),
		(builder: "SendableInstantiator", beside: .loopOfLeaf, isOffered: true),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersOverrideOfUnreadValueAsReleased_whenLoopStandsBesideIt(order: MockLibraryTypesApplication.PropertyOrder, app: (builder: String, beside: MockLibraryTypesApplication.BesideUnreadValue, isOffered: Bool)) async throws {
		try await expectReleasedPrint(
			of: .mockOfValueNothingReads(receivedAs: "Tag", fromBuilder: app.builder, beside: app.beside),
			order: order,
			printed: "offers a Tag: \(app.isOffered)",
		)
	}

	/// The same where the type that receives the value stands beneath thread-safe builders.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNothingOverrideOfLazyValue_whenItsLabelIsThreadSafeBuilderInMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockOffersValueBesideThreadSafeBuilderOfItsLabel,
			order: order,
			printed: #"""
			Pot.mock, leaf Fern passed: Pot 1 mark=own
			  anyTrayBuilder(): AnyTray 2
			    value: Tray 3
			      anyCrateBuilder(): AnyCrate 4
			        value: Crate 5
			      leaf(): AnyFern 6
			        value: Fern 7 mark=own
			      potBuilder(): Pot 8 mark=own
			      tenderBuilder(): Tender 9 leaf=nil
			"""#,
		)
	}

	/// A value a test hands in for what a type declares only if available reaches the type in every round of its own loop, also where the module holds a public mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideInEveryRound_whenTypeBuildsItselfBesideUnrelatedPublicMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .ownThreadSafeLoopBesideUnrelatedPublicMock,
			order: order,
			printed: #"""
			Page.mock: Page 1 tag=nil
			  pageBuilder(): Page 2 tag=nil
			    pageBuilder(): Page 3 tag=nil
			      pageBuilder(): Page 4 tag=nil
			Page.mock, tag red: Page 1
			  pageBuilder(): Page 2
			    pageBuilder(): Page 3
			      pageBuilder(): Page 4
			        tag: Ribbon 5 color=red
			      tag: Ribbon 6 color=red
			    tag: Ribbon 7 color=red
			  tag: Ribbon 8 color=red
			"""#,
		)
	}

	/// The mock builds what stands before `engine` in the order in which it publishes it. It once built `engine` first and wrote
	/// `nil` for a builder published with it, which didn’t compile.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsValueAfterBuildersPublishedWithIt_whenTypeOfLoopAsksForValueBesideBuilders(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockOverLoopAsksForValueDeclaredAfterBuilder,
			order: order,
			printed: #"""
			Harbor.mock: Harbor 1
			  northCrane: Crane 2
			    bayBuilder(): Bay 3
			      dockBuilder(): Dock 4
			      engine: Engine 5 power=4
			      hookBuilder(): Hook 6
			  southDock: Dock 7
			    crane(): Crane 8
			      bayBuilder(): Bay 9
			        engine: Engine 10 power=4
			"""#,
		)
	}

	/// `SafeDIOverrides.init` takes a value's override right before that of the first child that takes the value. A child that is passed `nil` for it stands before both, and the calls here compile only in that order.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOverridesInReleasedOrder_whenPublicMockPassesNilToTypeBuiltBeforeValue(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockPassesNilToTypeBuiltBeforeValue,
			order: order,
			printed: #"""
			Screen.mock: Screen 1
			  dial: Dial 2
			    lamp: Lamp 3 watts=1
			  gauge: Gauge 4 name=gauge
			    lamp(): Lamp 5 watts=1
			    probe: Probe 6 lamp=nil
			Screen.mock, gauge G, lamp 5: Screen 1
			  dial: Dial 2
			    lamp: Lamp 3 watts=5
			  gauge: Gauge 4 name=G
			    lamp(): Lamp 5 watts=1
			    probe: Probe 6 lamp=nil
			"""#,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `application`, with each type's properties in `order`, to print `expected`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectReleasedPrint(of application: MockLibraryTypesApplication, order: MockLibraryTypesApplication.PropertyOrder, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let modules = application.moduleFixtures(order: order)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: application.program(order: order),
			filesToDelete: &filesToDelete,
		)
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}
}
