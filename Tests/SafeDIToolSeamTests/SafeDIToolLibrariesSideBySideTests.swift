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
@testable import SafeDIToolTestSupport

/// Feature modules that stand side by side over a shared `Base` and open one another in a loop, each through a protocol, so that
/// none sees another. The module above them all is the first that can lead from one round of the loop to the next.
struct SafeDIToolLibrariesSideBySideTests: ~Copyable {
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

	/// `Street` builds `Lobby`, a library type of a module that sees `Hall` alone. `Hall` stands behind `Lobby` in the first round and
	/// behind `Cellar` in each later one. What `Street` handed `Lobby` for the later rounds held the first round’s level in place of
	/// the second’s, which Swift refused.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryRoundAsOneModuleDoes_whenModuleBetweenOpensLoop(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.appOpeningLoopFromModuleBetween, reversed: reversed)
	}

	/// `Attic`’s builder is called with a value, by which the test tells the rounds apart. The level of the later rounds was made
	/// around that builder in place of what it returns, where `Hall` declared its place after the builder.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryRoundAsOneModuleDoes_whenBuilderOfLoopForwardsValue(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.appForwardingValueInLoop, reversed: reversed)
	}

	/// `Hall` and `Attic` open each other, with no value and with an optional place beside `Hall`’s builder that nobody fills. The
	/// level that `Street` starts the loop at was made of what a builder of the loop returns, without calling the builder, so
	/// Swift refused the code.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryRoundAsOneModuleDoes_whenTwoScreensOpenEachOtherBesideUnfilledPlace(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.appOfTwoScreensThatOpenEachOther, reversed: reversed)
	}

	/// `Hall` opens `Attic` in a `Sendable` builder and `Lobby` in a plain one, and both lead back to `Hall`. The first level that
	/// holds `Hall`’s place is behind a builder of `Attic`’s, which `Street` handed on without calling it, so Swift refused the
	/// code.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryRoundAsOneModuleDoes_whenTwoLoopsLeadBackThroughSendableAndPlainBuilder(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.appLeadingBackThroughTwoLoops, reversed: reversed)
	}

	/// `Attic` opens `Hall` in a `Sendable` builder and holds `Cellar`, which opens `Hall` in one too and `Attic` in a plain one. The
	/// first level that holds `Attic`’s place is behind the builder of `Hall`’s, which `Street` handed on without calling it, so
	/// Swift refused the code.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryRoundAsOneModuleDoes_whenTypeHeldInLoopLeadsBackThroughSendableAndPlainBuilder(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.appHoldingTypeThatLeadsBack, reversed: reversed)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			filesToDelete: &files,
		)
	}

	private static let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
	private static let hall = #"@Instantiated(fulfilledByType: "HallPage") let hallBuilder: ErasedInstantiator<(), any Hall>"#

	private static let lobby = #"@Instantiated(fulfilledByType: "LobbyPage") let lobbyBuilder: ErasedInstantiator<(), any Lobby>"#
	private static let attic = #"@Instantiated(fulfilledByType: "AtticPage") let atticBuilder: ErasedInstantiator<(), any Attic>"#
	private static let sendableHall = #"@Instantiated(fulfilledByType: "HallPage") let hallBuilder: SendableErasedInstantiator<(), any Hall>"#

	/// The app’s own module, which leaves the features’ place out. Where an app fills it, SafeDI 2.4.6 leaves the place empty
	/// from the second round on, and this version does so from the third round on where the loop’s builder takes a value.
	private static let appModule = """
	// module: App package: shop
	import Base
	import Top
	\(type("Root", isRoot: true, ["@Instantiated let street: Street"]))
	"""

	private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, fulfilling type: String? = nil, _ declarations: [String]) -> String {
		SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: type, declarations)
	}

	private static let appOpeningLoopFromModuleBetween = LibraryOwnTreeApp(name: "side-by-side-opened-from-module-between", text: """
	// module: Base package: shop
	public protocol Hall: Sendable {}
	public protocol Attic: Sendable {}
	public protocol Cellar: Sendable {}
	public protocol Window: Sendable {}
	// module: Halls package: shop
	import Base
	\(type("HallPage", isLibraryType: true, conformance: "Hall", fulfilling: "(any Hall)", [#"@Instantiated(fulfilledByType: "AtticPage") let atticBuilder: ErasedInstantiator<(), any Attic>"#]))
	// module: Attics package: shop
	import Base
	\(type("AtticPage", isLibraryType: true, conformance: "Attic", fulfilling: "(any Attic)", [#"@Instantiated(fulfilledByType: "CellarPage") let cellarBuilder: ErasedInstantiator<(), any Cellar>"#]))
	// module: Cellars package: shop
	import Base
	\(type("CellarPage", isLibraryType: true, conformance: "Cellar", fulfilling: "(any Cellar)", [hall, window]))
	// module: Lobbies package: shop
	import Base
	import Halls
	\(type("Lobby", isLibraryType: true, [hall]))
	// module: Top package: shop
	import Attics
	import Base
	import Cellars
	import Halls
	import Lobbies
	\(type("Street", isLibraryType: true, ["@Instantiated let lobby: Lobby"]))
	\(appModule)
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)

	private static let appForwardingValueInLoop = LibraryOwnTreeApp(name: "side-by-side-forwarding-value", text: """
	// module: Base package: shop
	public protocol Hall: Sendable { func attic(number: Int) -> any Attic }
	public protocol Attic: Sendable { func hall() -> any Hall }
	public protocol Window: Sendable {}
	// module: Halls package: shop
	import Base
	\(type("HallPage", isLibraryType: true, conformance: "Hall", fulfilling: "(any Hall)", [#"@Instantiated(fulfilledByType: "AtticPage") let atticBuilder: ErasedInstantiator<Int, any Attic>"#, window]))
	extension HallPage {
		public func attic(number: Int) -> any Attic { atticBuilder.instantiate(number) }
	}
	// module: Attics package: shop
	import Base
	\(type("AtticPage", isLibraryType: true, conformance: "Attic", fulfilling: "(any Attic)", [hall, "@Forwarded let number: Int"]))
	extension AtticPage {
		public func hall() -> any Hall { hallBuilder.instantiate() }
	}
	// module: Top package: shop
	import Attics
	import Base
	import Halls
	\(type("Street", isLibraryType: true, [hall]))
	\(appModule)
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: """
	{ let hall1 = Root().street.hallBuilder.instantiate(); let attic1 = hall1.attic(number: 1); let hall2 = attic1.hall(); \
	let attic2 = hall2.attic(number: 2); let hall3 = attic2.hall(); return [hall1, attic1, hall2, attic2, hall3] as [any Sendable] }()
	""", dependsOnlyOnImports: true)

	private static let appOfTwoScreensThatOpenEachOther = LibraryOwnTreeApp(name: "side-by-side-two-screens", text: """
	// module: Base package: shop
	public protocol Hall: Sendable {}
	public protocol Attic: Sendable {}
	public protocol Window: Sendable {}
	// module: Halls package: shop
	import Base
	\(type("HallPage", isLibraryType: true, conformance: "Hall", fulfilling: "(any Hall)", [#"@Instantiated(fulfilledByType: "AtticPage") let atticBuilder: ErasedInstantiator<(), any Attic>"#, window]))
	// module: Attics package: shop
	import Base
	\(type("AtticPage", isLibraryType: true, conformance: "Attic", fulfilling: "(any Attic)", [hall]))
	// module: Top package: shop
	import Attics
	import Base
	import Halls
	\(type("Street", isLibraryType: true, [hall]))
	\(appModule)
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)

	private static let appHoldingTypeThatLeadsBack = LibraryOwnTreeApp(name: "side-by-side-held-type-leads-back", text: """
	// module: Base package: shop
	public protocol Hall: Sendable {}
	public protocol Attic: Sendable {}
	public protocol Cellar: Sendable {}
	public protocol Window: Sendable {}
	// module: Halls package: shop
	import Base
	\(type("HallPage", isLibraryType: true, conformance: "Hall", fulfilling: "(any Hall)", [attic]))
	// module: Attics package: shop
	import Base
	import Halls
	\(type("AtticPage", isLibraryType: true, conformance: "Attic", fulfilling: "(any Attic)", [sendableHall, "@Instantiated let cellar: any Cellar", window]))
	// module: Cellars package: shop
	import Base
	import Halls
	\(type("CellarPage", isLibraryType: true, conformance: "Cellar", fulfilling: "(any Cellar)", [attic, sendableHall]))
	// module: Top package: shop
	import Attics
	import Base
	import Cellars
	import Halls
	\(type("Street", isLibraryType: true, [hall]))
	\(appModule)
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)

	private static let appLeadingBackThroughTwoLoops = LibraryOwnTreeApp(name: "side-by-side-two-loops", text: """
	// module: Base package: shop
	public protocol Lobby: Sendable {}
	public protocol Hall: Sendable {}
	public protocol Attic: Sendable {}
	public protocol Window: Sendable {}
	\(type("Porch", isLibraryType: true, ["@Instantiated let lobby: any Lobby"]))
	// module: Lobbies package: shop
	import Base
	\(type("LobbyPage", isLibraryType: true, conformance: "Lobby", fulfilling: "(any Lobby)", [hall]))
	// module: Halls package: shop
	import Base
	import Lobbies
	\(type("HallPage", isLibraryType: true, conformance: "Hall", fulfilling: "(any Hall)", [window, #"@Instantiated(fulfilledByType: "AtticPage") let atticBuilder: SendableErasedInstantiator<(), any Attic>"#, lobby]))
	// module: Attics package: shop
	import Base
	import Lobbies
	\(type("AtticPage", isLibraryType: true, conformance: "Attic", fulfilling: "(any Attic)", [lobby, hall]))
	// module: Top package: shop
	import Attics
	import Base
	import Halls
	import Lobbies
	\(type("Street", isLibraryType: true, ["@Instantiated let porch: Porch"]))
	\(appModule)
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
}
