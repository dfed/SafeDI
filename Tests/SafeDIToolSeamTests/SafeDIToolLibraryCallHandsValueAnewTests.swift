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

/// A library `Mailbox` holds an account, a header that another module fills, and a builder of a `Message`, whose own library opens a
/// `Mailbox` again. The loop comes back to the header without a level of its own, but the `Mailbox` that each round builds hands the
/// header’s builder its own account, so the app’s `Badge` reads the account of its round. Such an app was stopped.
struct SafeDIToolLibraryCallHandsValueAnewTests: ~Copyable {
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
	mutating func generate_handsEachRoundItsOwnAccount_whenTheLoopComesBackToPlaceOfLibraryTypeItCalls(reversed: Bool) async throws {
		let app = Self.mail()
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			func throughMessage(_ mailbox: Mailbox) -> Mailbox { (mailbox.messageBuilder.instantiate() as! Message).mailboxBuilder.instantiate() as! Mailbox }
			func throughHeader(_ mailbox: Mailbox) -> Mailbox { (mailbox.header as! Header).mailboxBuilder0.instantiate() }
			let first = Root().mail.mailbox
			var mailboxes = [first]
			for _ in 0..<3 {
				mailboxes += mailboxes.flatMap { [throughMessage($0), throughHeader($0)] }
			}
			return [Set(mailboxes.map { ObjectIdentifier($0.account0) }).count == mailboxes.count] + mailboxes.map { (($0.header as! Header).badge as! Badge).account0 === $0.account0 }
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

	/// `Hall` opens a `Room` and holds one more inside its `door`, whose fill stands between that call and the `Room`. Both only open the
	/// loop’s first round. In every later one a `Room`’s own `shelf` opens the next `Room`, which hands its shelf its own `lamp`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundItsOwnLamp_whenOnlyCallsFromOutsideTheLoopComeToThePlacePastItsType(reversed: Bool) async throws {
		let app = Self.roomInsideDoor
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			let hall = Root().house.hall
			var rooms = [hall.roomBuilder.instantiate(), (hall.door as! Door).room]
			for _ in 0..<4 {
				rooms += rooms.suffix(2).map { ($0.shelf as! Shelf).roomBuilder.instantiate() }
			}
			return [Set(rooms.map { ObjectIdentifier($0.lamp) }).count == rooms.count] + rooms.map { (($0.shelf as! Shelf).vase as! Vase).lamp === $0.lamp }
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

	/// `House` can’t fill the `window` of the `Den` that it builds, and passes the place up. Its own code stands between the call and
	/// `Street`’s `Window`, so the builder that `House` hands on gets no `lamp` of a later `Den`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenAnotherLibraryPassesUpThePlaceThatTheLoopComesBackTo(reversed: Bool) async {
		await assertThrowsError(in: Self.placePassedUp, reversed: reversed) { fixtures, modules in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `Den` declares between where `Den` instantiates `window: any Viewing` and where `Den` instantiates it again. Inline, the `Window` built again receives `Den`’s `lamp`, but SafeDI can hand the builder for `Window`’s `pane: any Glazing` (`pane` of `glazingBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `StreetKit` or a module that `StreetKit` lists among its SafeDI dependencies.
			\(fixtures["DenKit"]!.compilerPath(of: "DenKit.swift")):\(Self.line(of: "public let lamp", in: "DenKit", of: modules)):2: note: `Den` declares `lamp: Lamp` here.
			"""
		}
	}

	/// Neither `Hall` nor `Stairs` has a level of its own to give the other in a round, so each round makes one anew, whose builder
	/// of a `window` takes the `lamp` and drops it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenNoCallOfTheLoopHasLevelToGive(reversed: Bool) async {
		await assertThrowsError(in: Self.loopWithoutLevels, reversed: reversed) { fixtures, modules in
			["House", "Stairs"].map { typeEntering in
				"""
				\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `Porch` declares between where `\(typeEntering)` instantiates `hallBuilder: ErasedInstantiator<(), any HallPage>` and where `Stairs` instantiates it again. Inline, the `Hall` built again receives `Porch`’s `lamp`, but SafeDI can hand the builder for `Window`’s `pane: (any Glazing)?` (`pane` of `glazingOptionalBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `StreetKit` or a module that `StreetKit` lists among its SafeDI dependencies.
				\(fixtures["PorchKit"]!.compilerPath(of: "PorchKit.swift")):\(Self.line(of: "public let lamp", in: "PorchKit", of: modules)):2: note: `Porch` declares `lamp: Lamp` here.
				"""
			}.joined(separator: "\n")
		}
	}

	/// `House` passes the places of the loop up, but only from outside it. That alone would do no harm, yet some call round the loop has no
	/// level of its own to give, so the `window` behind it would read the `lamp` of an earlier `Den`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPlaceIsAlsoPassedUpFromOutsideAndSomeCallOfTheLoopHasNoLevelToGive(reversed: Bool) async {
		await assertThrowsError(in: Self.someCallWithoutLevel, reversed: reversed) { fixtures, modules in
			[("Attic", "windowBuilder: ErasedInstantiator<(), any Viewing>"), ("Den", "window: any Viewing")].map { opener, window in
				"""
				\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `Den` declares between where `\(opener)` instantiates `\(window)` and where `Den` instantiates it again. Inline, the `Window` built again receives `Den`’s `lamp`, but SafeDI can hand the builder for `Window`’s `pane: any Glazing` (`pane` of `glazingBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `StreetKit` or a module that `StreetKit` lists among its SafeDI dependencies.
				\(fixtures["DenKit"]!.compilerPath(of: "DenKit.swift")):\(Self.line(of: "public let lamp", in: "DenKit", of: modules)):2: note: `Den` declares `lamp: Lamp` here.
				"""
			}.joined(separator: "\n")
		}
	}

	/// Each further builder of a `Mailbox` that the `Header` holds is one more call that leads to the `header`, and each further account
	/// one more value that the calls hand on. The calls are read once for the place, and the accounts once for each kind of place, so
	/// both grow in proportion. Beside that, each builder is compared with those before it, which was so before the calls were read
	/// at all and is 98 steps in the first row and 1,130 in the last one. These are exact counts.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToCallsAndValues_whenTheLoopComesBackThroughManyCalls() async throws {
		func steps(callCount: Int, accountCount: Int) async throws -> Int {
			let work = GenerationWorkTotals()
			let modules = Self.mail(callCount: callCount, accountCount: accountCount).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &filesToDelete)
			}
			return work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 }
		}
		var stepsByCalls = [Int]()
		var stepsByAccounts = [Int]()
		for count in [8, 16, 32] {
			try await stepsByCalls.append(steps(callCount: count, accountCount: 1))
			try await stepsByAccounts.append(steps(callCount: 1, accountCount: count))
		}
		#expect(stepsByCalls == [1_932, 3_476, 6_948])
		#expect(stepsByAccounts == [1_088, 1_536, 2_432])
	}

	// MARK: Apps

	/// - Parameters:
	///   - callCount: How many builders of a `Mailbox` the `Header` holds.
	///   - accountCount: How many accounts, each of a type of its own, a `Mailbox` makes.
	private static func mail(callCount: Int = 1, accountCount: Int = 1) -> LibraryOwnTreeApp {
		app(named: "call-hands-value-anew", [
			"// module: Kit package: Town\npublic protocol MailboxPage: AnyObject, Sendable {}\npublic protocol MessagePage: AnyObject, Sendable {}",
		] + (0..<accountCount).map { type("Account\($0)", holding: []) } + [
			"// module: MessageKit package: Town\nimport Kit",
			type("Message", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any MessagePage).self]", conformingTo: "MessagePage", holding: ["@Instantiated(fulfilledByType: \"Mailbox\") public let mailboxBuilder: ErasedInstantiator<(), any MailboxPage>"]),
			"// module: MailboxKit package: Town\nimport Kit\npublic protocol Heading: AnyObject, Sendable {}",
			type("Mailbox", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any MailboxPage).self]", conformingTo: "MailboxPage", holding: (0..<accountCount).map { "@Instantiated public let account\($0): Account\($0)" } + [
				"@Instantiated public let header: any Heading",
				"@Instantiated(fulfilledByType: \"Message\") public let messageBuilder: SendableErasedInstantiator<(), any MessagePage>",
			]),
			"// module: MailKit package: Town\nimport Kit\nimport MailboxKit\nimport MessageKit\npublic protocol Marking: AnyObject, Sendable {}",
			type("Header", "fulfillingAdditionalTypes: [(any Heading).self]", conformingTo: "Heading", holding: ["@Instantiated public let badge: any Marking"] + (0..<callCount).map { "@Instantiated public let mailboxBuilder\($0): Instantiator<Mailbox>" }),
			type("Mail", "generateDependencyTree: true", holding: ["@Instantiated public let mailbox: Mailbox"]),
			"// module: App package: Town\nimport Kit\nimport MailKit\nimport MailboxKit\nimport MessageKit",
			type("Badge", "fulfillingAdditionalTypes: [(any Marking).self]", conformingTo: "Marking", holding: ["@Received(onlyIfAvailable: true) public let account0: Account0?"]),
			type("Root", "isRoot: true", holding: ["@Instantiated public let mail: Mail"]),
		])
	}

	private static var roomInsideDoor: LibraryOwnTreeApp {
		app(named: "room-inside-door", [
			"// module: RoomKit package: Town\npublic protocol Entrance: AnyObject, Sendable {}\npublic protocol Shelving: AnyObject, Sendable {}",
			type("Lamp", holding: []),
			type("Room", "generateDependencyTree: true", holding: ["@Instantiated public let lamp: Lamp", "@Instantiated public let shelf: any Shelving"]),
			type("Hall", "generateDependencyTree: true", holding: [
				"@Instantiated public let lamp: Lamp",
				"@Instantiated public let door: any Entrance",
				"@Instantiated public let roomBuilder: SendableInstantiator<Room>",
			]),
			"// module: HouseKit package: Town\nimport RoomKit\npublic protocol Displaying: AnyObject, Sendable {}",
			type("Door", "fulfillingAdditionalTypes: [(any Entrance).self]", conformingTo: "Entrance", holding: ["@Received public let lamp: Lamp", "@Instantiated public let room: Room"]),
			type("Shelf", "fulfillingAdditionalTypes: [(any Shelving).self]", conformingTo: "Shelving", holding: [
				"@Received(onlyIfAvailable: true) public let lamp: Lamp?",
				"@Instantiated public let vase: any Displaying",
				"@Instantiated public let roomBuilder: SendableInstantiator<Room>",
			]),
			type("House", "generateDependencyTree: true", holding: ["@Received(onlyIfAvailable: true) public let lamp: Lamp?", "@Instantiated public let hall: Hall"]),
			"// module: App package: Town\nimport HouseKit\nimport RoomKit",
			type("Vase", "fulfillingAdditionalTypes: [(any Displaying).self]", conformingTo: "Displaying", holding: ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]),
			type("Root", "isRoot: true", holding: ["@Instantiated public let house: House"]),
		])
	}

	private static var placePassedUp: LibraryOwnTreeApp {
		app(named: "place-passed-up-on-the-way-back", [
			"// module: Kit package: Town\npublic protocol DenPage: AnyObject, Sendable {}\npublic protocol AtticPage: AnyObject, Sendable {}\npublic protocol Viewing: AnyObject, Sendable {}",
			type("Lamp", holding: []),
			"// module: AtticKit package: Town\nimport Kit",
			type("Attic", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any AtticPage).self]", conformingTo: "AtticPage", holding: ["@Instantiated(fulfilledByType: \"Den\") public let denBuilder: ErasedInstantiator<(), any DenPage>"]),
			"// module: DenKit package: Town\nimport Kit",
			type("Den", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any DenPage).self]", conformingTo: "DenPage", holding: [
				"@Instantiated(fulfilledByType: \"Attic\") public let atticBuilder: ErasedInstantiator<(), any AtticPage>",
				"@Instantiated public let lamp: Lamp",
				"@Instantiated public let window: any Viewing",
			]),
			"// module: HouseKit package: Town\nimport AtticKit\nimport DenKit\nimport Kit",
			type("House", "generateDependencyTree: true", holding: ["@Instantiated(fulfilledByType: \"Den\") public let denBuilder: ErasedInstantiator<(), any DenPage>"]),
			"// module: StreetKit package: Town\nimport AtticKit\nimport DenKit\nimport HouseKit\nimport Kit\npublic protocol Glazing: AnyObject, Sendable {}",
			type("Window", "fulfillingAdditionalTypes: [(any Viewing).self]", conformingTo: "Viewing", holding: ["@Instantiated public let pane: any Glazing", "@Instantiated(fulfilledByType: \"Den\") public let denBuilder: ErasedInstantiator<(), any DenPage>"]),
			type("Street", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]),
			"// module: App package: Town\nimport AtticKit\nimport DenKit\nimport HouseKit\nimport Kit\nimport StreetKit",
			type("Pane", "fulfillingAdditionalTypes: [(any Glazing).self]", conformingTo: "Glazing", holding: ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]),
			type("Root", "isRoot: true", holding: ["@Instantiated public let street: Street"]),
		])
	}

	private static var loopWithoutLevels: LibraryOwnTreeApp {
		app(named: "loop-without-levels-to-give", [
			"// module: Kit package: Town\npublic protocol HallPage: AnyObject, Sendable {}\npublic protocol PorchPage: AnyObject, Sendable {}\npublic protocol StairsPage: AnyObject, Sendable {}\npublic protocol Viewing: AnyObject, Sendable {}",
			type("Lamp", holding: []),
			"// module: PorchKit package: Town\nimport Kit",
			type("Porch", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any PorchPage).self]", conformingTo: "PorchPage", holding: ["@Instantiated(fulfilledByType: \"Stairs\") public let stairsBuilder: ErasedInstantiator<(), any StairsPage>", "@Instantiated public let lamp: Lamp"]),
			"// module: StairsKit package: Town\nimport Kit",
			type("Stairs", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any StairsPage).self]", conformingTo: "StairsPage", holding: ["@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: ErasedInstantiator<(), any HallPage>", "@Received(onlyIfAvailable: true) public let lamp: Lamp?"]),
			"// module: HallKit package: Town\nimport Kit",
			type("Hall", "fulfillingAdditionalTypes: [(any HallPage).self]", conformingTo: "HallPage", holding: [
				"@Instantiated(fulfilledByType: \"Porch\") public let porchBuilder: ErasedInstantiator<(), any PorchPage>",
				"@Instantiated(onlyIfAvailable: true) public let window: (any Viewing)?",
				"@Received(onlyIfAvailable: true) public let lamp: Lamp?",
			]),
			"// module: StreetKit package: Town\nimport HallKit\nimport Kit\nimport PorchKit\nimport StairsKit\npublic protocol Glazing: AnyObject, Sendable {}",
			type("Window", "fulfillingAdditionalTypes: [(any Viewing).self]", conformingTo: "Viewing", holding: ["@Instantiated(onlyIfAvailable: true) public let pane: (any Glazing)?"]),
			type("House", holding: ["@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: ErasedInstantiator<(), any HallPage>"]),
			type("Street", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]),
			"// module: App package: Town\nimport HallKit\nimport Kit\nimport PorchKit\nimport StairsKit\nimport StreetKit",
			type("Pane", "fulfillingAdditionalTypes: [(any Glazing).self]", conformingTo: "Glazing", holding: ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]),
			type("Root", "isRoot: true", holding: ["@Instantiated public let street: Street"]),
		])
	}

	private static var someCallWithoutLevel: LibraryOwnTreeApp {
		app(named: "some-call-without-level-to-give", [
			"// module: Kit package: Town\npublic protocol AtticPage: AnyObject, Sendable {}\npublic protocol DenPage: AnyObject, Sendable {}\npublic protocol Viewing: AnyObject, Sendable {}",
			type("Lamp", holding: []),
			"// module: DenKit package: Town\nimport Kit",
			type("Den", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any DenPage).self]", conformingTo: "DenPage", holding: [
				"@Instantiated(fulfilledByType: \"Attic\") public let atticBuilder: ErasedInstantiator<(), any AtticPage>",
				"@Instantiated public let window: any Viewing",
				"@Instantiated public let lamp: Lamp",
			]),
			"// module: AtticKit package: Town\nimport Kit",
			type("Attic", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any AtticPage).self]", conformingTo: "AtticPage", holding: [
				"@Instantiated(fulfilledByType: \"Den\") public let denBuilder: ErasedInstantiator<(), any DenPage>",
				"@Instantiated(fulfilledByType: \"Window\") public let windowBuilder: ErasedInstantiator<(), any Viewing>",
				"@Instantiated public let lamp: Lamp",
			]),
			"// module: HouseKit package: Town\nimport AtticKit\nimport DenKit\nimport Kit",
			type("House", "generateDependencyTree: true", holding: ["@Instantiated(fulfilledByType: \"Attic\") public let atticBuilder: ErasedInstantiator<(), any AtticPage>"]),
			"// module: StreetKit package: Town\nimport AtticKit\nimport DenKit\nimport HouseKit\nimport Kit\npublic protocol Glazing: AnyObject, Sendable {}",
			type("Window", "fulfillingAdditionalTypes: [(any Viewing).self]", conformingTo: "Viewing", holding: ["@Instantiated(fulfilledByType: \"Den\") public let denBuilder: ErasedInstantiator<(), any DenPage>", "@Instantiated public let pane: any Glazing"]),
			type("Street", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]),
			"// module: App package: Town\nimport AtticKit\nimport DenKit\nimport HouseKit\nimport Kit\nimport StreetKit",
			type("Pane", "fulfillingAdditionalTypes: [(any Glazing).self]", conformingTo: "Glazing", holding: ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]),
			type("Root", "isRoot: true", holding: ["@Instantiated public let street: Street"]),
		])
	}

	private static func app(named name: String, _ text: [String]) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: name, text: text.joined(separator: "\n"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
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

	private mutating func assertThrowsError(in app: LibraryOwnTreeApp, reversed: Bool, diagnostics: ([String: FixturePaths], [ModuleFixture]) -> String) async {
		let modules = app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { diagnostics($0, modules) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
