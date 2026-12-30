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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A library `Fair` holds a `Gate` that another module fills, and a `Ride`, whose `Seat` a further type of that module fills with a
/// builder of a `Ride` of its own. The type at the `Gate` makes a `Ticket` and holds a `Ride` too, whose place the same fill takes, so
/// one builder serves both. Where the seat’s builder is a `Sendable` one, its function takes no ticket along, and the app’s `Poster`
/// silently got `nil` in every later round.
struct SafeDIToolLibraryValueLostBehindSendableLevelTests: ~Copyable {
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenOneFillServesTwoEntriesAndLeadsBackThroughSendableBuilder(reversed: Bool) async {
		let modules = Self.app(rideBuilder: "SendableInstantiator").modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let ticket: Ticket?", in: "App", of: modules)):2: error: `Poster` receives `ticket: Ticket?`, which `Booth` declares outside the `@Sendable` function that builds `seat: any Seat`, and SafeDI hands the builder for `Bench`’s `picture: any Picture` (`picture` of `pictureSendableBuilder`) only what that function binds. Move `Poster` to module `Feature` or a module that `Feature` lists among its SafeDI dependencies.
			\(fixtures["Feature"]!.compilerPath(of: "Feature.swift")):\(Self.line(of: "public let ticket: Ticket", in: "Feature", of: modules)):2: note: `Booth` declares `ticket: Ticket` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheTicketOneModuleDoes_whenOneFillServesTwoEntriesAndLeadsBackThroughPlainBuilder(reversed: Bool) async throws {
		let app = Self.app(rideBuilder: "Instantiator")
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			func next(_ ride: Ride) -> Ride { (ride.seat as! Bench).rideBuilder.instantiate() }
			func ticket(in ride: Ride) -> Ticket? { ((ride.seat as! Bench).picture as! Poster).ticket }
			let fair = Root().park.fair
			let booth = fair.gate as! Booth
			let second = next(booth.ride)
			let third = next(second)
			return [ticket(in: fair.ride) == nil, ticket(in: next(fair.ride)) == nil, ticket(in: booth.ride) === booth.ticket, ticket(in: second) === booth.ticket, ticket(in: third) === booth.ticket]
		}()
		"""
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe,
			splitProbe: probe,
			filesToDelete: &files,
		)
	}

	/// The one ticket of the app reaches each round, since the `Booth` only receives it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheOneTicket_whenTheTypeAboveTheSendableBuilderOnlyReceivesIt(reversed: Bool) async throws {
		let app = Self.app(rideBuilder: "SendableInstantiator", ticketMaker: .root)
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			func next(_ ride: Ride) -> Ride { (ride.seat as! Bench).rideBuilder.instantiate() }
			func ticket(in ride: Ride) -> Ticket? { ((ride.seat as! Bench).picture as! Poster).ticket }
			let root = Root()
			let fair = root.park.fair
			let booth = fair.gate as! Booth
			let second = next(booth.ride)
			let third = next(second)
			return [booth.ticket === root.ticket] + [fair.ride, next(fair.ride), booth.ride, second, third].map { ticket(in: $0) === root.ticket }
		}()
		"""
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe,
			splitProbe: probe,
			filesToDelete: &files,
		)
	}

	/// The `Booth` receives the ticket as its `pass`, and its `Clerk` as `ticket`, so the plain level of the `Booth` hands a `ticket` on.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheOneTicket_whenTheTypeAboveTheSendableBuilderReceivesItUnderAnotherName(reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(
			name: "value-received-under-another-name",
			text: [
				"// module: Session package: Town\npublic protocol Seat: AnyObject, Sendable {}",
				Self.type("Ticket", holding: []),
				Self.type("Ride", holding: ["@Instantiated public let seat: any Seat", "@Instantiated public let booth: Booth"]),
				Self.type("Clerk", holding: ["@Received(onlyIfAvailable: true) public let ticket: Ticket?"]),
				Self.type("Booth", holding: [
					"@Received(fulfilledByDependencyNamed: \"ticket\", ofType: Ticket?.self, onlyIfAvailable: true) public let pass: Ticket?",
					"@Instantiated public let clerkBuilder: Instantiator<Clerk>",
					"@Instantiated public let rideBuilder: SendableInstantiator<Ride>",
				]),
				Self.type("Park", "generateDependencyTree: true", holding: ["@Instantiated public let booth: Booth", "@Instantiated public let ride: Ride"]),
				"// module: App package: Town\nimport Session",
				Self.type("Bench", "fulfillingAdditionalTypes: [(any Seat).self]", conformingTo: "Seat", holding: ["@Received(onlyIfAvailable: true) public let ticket: Ticket?"]),
				Self.type("Root", "isRoot: true", holding: ["@Instantiated public let ticket: Ticket", "@Instantiated public let park: Park"]),
			].joined(separator: "\n"),
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			dependsOnlyOnImports: true,
		)
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			let root = Root()
			let first = root.park.booth.rideBuilder.instantiate()
			let second = first.booth.rideBuilder.instantiate()
			return [root.park.ride, first, second].flatMap { ride in
				[(ride.seat as! Bench).ticket === root.ticket, ride.booth.pass === root.ticket, ride.booth.clerkBuilder.instantiate().ticket === root.ticket]
			}
		}()
		"""
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe,
			splitProbe: probe,
			filesToDelete: &files,
		)
	}

	/// The `Hall` makes a `Lock` above a `Barn`, whose `Porch` makes one of its own on the way back, behind a `Sendable` builder. Each
	/// `Shade` gets the nearest `Lock`, so no round loses the one of the `Hall`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheNearestLock_whenALibraryInBetweenMakesOneOfItsOwnOnTheWayBack(reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(
			name: "value-made-anew-in-between",
			text: [
				"// module: Kit package: Town\npublic protocol Light: AnyObject, Sendable {}",
				Self.type("Lock", holding: []),
				Self.type("Shelf", holding: ["@Instantiated(fulfilledByType: \"Lamp\") public let lightBuilder: ErasedInstantiator<(), any Light>"]),
				Self.type("House", "generateDependencyTree: true", holding: ["@Instantiated public let shelf: Shelf"]),
				"// module: Shed package: Town\nimport Kit\npublic protocol Glow: AnyObject, Sendable {}",
				Self.type("Cubby", holding: ["@Instantiated(fulfilledByType: \"Glower\") public let glowBuilder: ErasedInstantiator<(), any Glow>"]),
				Self.type("Nook", holding: ["@Received(onlyIfAvailable: true) public let lock: Lock?", "@Instantiated public let cubbyBuilder: Instantiator<Cubby>"]),
				Self.type("Porch", holding: ["@Instantiated public let lock: Lock", "@Instantiated(fulfilledByType: \"Glower\") public let glowBuilder: ErasedInstantiator<(), any Glow>"]),
				Self.type("Barn", "generateDependencyTree: true", holding: ["@Instantiated public let nookBuilder: Instantiator<Nook>", "@Instantiated public let porchBuilder: SendableInstantiator<Porch>"]),
				"// module: Feature package: Town\nimport Kit\nimport Shed\npublic protocol Shading: AnyObject, Sendable {}",
				Self.type("Lamp", "fulfillingAdditionalTypes: [(any Light).self]", conformingTo: "Light", holding: ["@Instantiated public let hallBuilder: SendableInstantiator<Hall>", "@Instantiated public let shade: any Shading"]),
				Self.type("Hall", holding: ["@Instantiated public let lock: Lock", "@Instantiated public let barnBuilder: Instantiator<Barn>"]),
				Self.type("Glower", "fulfillingAdditionalTypes: [(any Glow).self]", conformingTo: "Glow", holding: ["@Instantiated public let houseBuilder: Instantiator<House>"]),
				Self.type("Shop", "generateDependencyTree: true", holding: ["@Instantiated public let houseBuilder: Instantiator<House>"]),
				"// module: App package: Town\nimport Feature\nimport Kit\nimport Shed",
				Self.type("Shade", "fulfillingAdditionalTypes: [(any Shading).self]", conformingTo: "Shading", holding: ["@Received(onlyIfAvailable: true) public let lock: Lock?"]),
				Self.type("Root", "isRoot: true", holding: ["@Instantiated public let shop: Shop"]),
			].joined(separator: "\n"),
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			dependsOnlyOnImports: true,
		)
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			func lamp(in house: House) -> Lamp { house.shelf.lightBuilder.instantiate() as! Lamp }
			func lock(in lamp: Lamp) -> Lock? { (lamp.shade as! Shade).lock }
			let first = lamp(in: Root().shop.houseBuilder.instantiate())
			let hall = first.hallBuilder.instantiate()
			let nook = hall.barnBuilder.instantiate().nookBuilder.instantiate()
			let second = lamp(in: (nook.cubbyBuilder.instantiate().glowBuilder.instantiate() as! Glower).houseBuilder.instantiate())
			let porch = hall.barnBuilder.instantiate().porchBuilder.instantiate()
			let third = lamp(in: (porch.glowBuilder.instantiate() as! Glower).houseBuilder.instantiate())
			let laterHall = third.hallBuilder.instantiate()
			let laterPorch = laterHall.barnBuilder.instantiate().porchBuilder.instantiate()
			let fourth = lamp(in: (laterPorch.glowBuilder.instantiate() as! Glower).houseBuilder.instantiate())
			return [lock(in: first) == nil, nook.lock === hall.lock, lock(in: second) === hall.lock, lock(in: third) === porch.lock, lock(in: fourth) === laterPorch.lock]
		}()
		"""
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe,
			splitProbe: probe,
			filesToDelete: &files,
		)
	}

	/// Each `Ticket` that the `Booth` makes is one more value that its plain level hands on and its `Sendable` one doesn’t.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValuesLostBehindSendableLevelsInProportionToThem_whenOneFillServesTwoEntries() async throws {
		var counts = [Int]()
		for ticketCount in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(rideBuilder: "SendableInstantiator", ticketCount: ticketCount, readsTicket: false).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .findingValuesLostInSendableLevels }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11, "\(counts)")
	}

	// MARK: Apps

	/// The type that makes the tickets.
	private enum TicketMaker {
		case booth
		case root
	}

	/// - Parameters:
	///   - rideBuilder: The builder of a `Ride` that the `Bench` holds.
	///   - ticketMaker: The type that makes the tickets. The `Booth` receives them where it doesn’t make them.
	///   - ticketCount: How many tickets, each of a type of its own, are made.
	///   - readsTicket: Whether the app’s `Poster` receives the first one.
	private static func app(rideBuilder: String, ticketMaker: TicketMaker = .booth, ticketCount: Int = 1, readsTicket: Bool = true) -> LibraryOwnTreeApp {
		let suffixes = (0..<ticketCount).map { $0 == 0 ? "" : "\($0)" }
		let madeTickets = suffixes.map { "@Instantiated public let ticket\($0): Ticket\($0)" }
		let (ticketsOfBooth, ticketsOfRoot) = switch ticketMaker {
		case .booth: (madeTickets, [String]())
		case .root: (suffixes.map { "@Received public let ticket\($0): Ticket\($0)" }, madeTickets)
		}
		var lines = ["// module: Session package: Town"]
		lines += suffixes.map { type("Ticket\($0)", holding: []) }
		lines += ["Gate", "Seat"].map { "public protocol \($0): AnyObject, Sendable {}" }
		lines.append(type("Ride", "generateDependencyTree: true", holding: ["@Instantiated public let seat: any Seat"]))
		lines.append(type("Fair", "generateDependencyTree: true", holding: ["@Instantiated public let gate: any Gate", "@Instantiated public let ride: Ride"]))
		lines.append("// module: Feature package: Town\nimport Session\npublic protocol Picture: AnyObject, Sendable {}")
		lines.append(type("Booth", "fulfillingAdditionalTypes: [(any Gate).self]", conformingTo: "Gate", holding: ticketsOfBooth + ["@Instantiated public let ride: Ride"]))
		lines.append(type("Bench", "fulfillingAdditionalTypes: [(any Seat).self]", conformingTo: "Seat", holding: ["@Instantiated public let picture: any Picture", "@Instantiated public let rideBuilder: \(rideBuilder)<Ride>"]))
		lines.append(type("Park", "generateDependencyTree: true", holding: ["@Instantiated public let fair: Fair"]))
		lines.append("// module: App package: Town\nimport Feature\nimport Session")
		lines.append(type("Poster", "fulfillingAdditionalTypes: [(any Picture).self]", conformingTo: "Picture", holding: readsTicket ? ["@Received(onlyIfAvailable: true) public let ticket: Ticket?"] : []))
		lines.append(type("Root", "isRoot: true", holding: ticketsOfRoot + ["@Instantiated public let park: Park"]))
		return LibraryOwnTreeApp(name: "value-lost-behind-sendable-level-\(rideBuilder)-\(ticketMaker)", text: lines.joined(separator: "\n"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	private static func type(_ name: String, _ arguments: String = "", conformingTo protocols: String = "", holding declarations: [String]) -> String {
		let properties = declarations.map { $0.split(separator: " let ", maxSplits: 1)[1].split(separator: ": ", maxSplits: 1) }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable\(protocols.isEmpty ? "" : ", \(protocols)"), @unchecked Sendable {
			public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
