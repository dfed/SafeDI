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

/// Loops that build a library type which forwards a value, again and again: what the app builds in the library type’s place, in
/// `Sendable` code, reads the value of its own round and never the one of a round before. Each app is judged by its
/// first three rounds, each opened with a value of its own, against the same types in one module.
struct SafeDIToolLibraryLaterRoundValueTests: ~Copyable {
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

	@Test(arguments: ["panel-beneath-lazy-place", "panel-that-renames-beneath-builder-place"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenLibraryTypeOfTheFillsTreeBuildsTheForwardingOne(name: String, reversed: Bool) async throws {
		// `Badge`, which the app builds in a place of `Screen`, holds `Panel`, a library type that opens the next `Screen`.
		try await expectSameValuesAsOneModule(name, reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_capturesNoValueThatIsNotSendable_whenFillReadsAnotherOfTheRound(reversed: Bool) async throws {
		// `Cursor` isn’t `Sendable`, so an app whose `@Sendable` function captured the one that `Screen` forwards would not compile.
		try await expectSameValuesAsOneModule("panel-reads-one-of-two-values", reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenLibraryTypeBuildsItselfAgain(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule("screen-builds-itself-again", reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenForwardingLibraryTypeFillsPlaceOfAnother(reversed: Bool) async throws {
		// `Deck` opens the next `Screen`, which `Panel`’s module fills its place with.
		try await expectSameValuesAsOneModule("screen-fills-place-of-deck", reversed: reversed)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ name: String, reversed: Bool) async throws {
		let app = try #require(Self.app(name))
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// The app `name`, which opens three screens, the second and the third from what the screen before holds.
	private static func app(_ name: String) -> LibraryOwnTreeApp? {
		guard let (next, text) = sources[name] else { return nil }
		let values = name == "panel-reads-one-of-two-values" ? "(cursor: Cursor(name: $0), user: User(name: $0))" : "User(name: $0)"
		return LibraryOwnTreeApp(
			name: name,
			text: text,
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: """
			{
				let first = Root().screenBuilder.instantiate(\(values.replacingOccurrences(of: "$0", with: "\"A\"")))
				let second = \(next.replacingOccurrences(of: "$0", with: "first")).instantiate(\(values.replacingOccurrences(of: "$0", with: "\"B\"")))
				let third = \(next.replacingOccurrences(of: "$0", with: "second")).instantiate(\(values.replacingOccurrences(of: "$0", with: "\"C\"")))
				return [first, second, third] as [Any]
			}()
			""",
		)
	}

	/// Each app, and what opens the next screen from the screen `$0`.
	private static let sources: [String: (next: String, text: String)] = [
		"panel-beneath-lazy-place": (next: "($0.badge.instance as! Badge).panel.screenBuilder", text: """
		// module: Kit package: shop

		public final class User: Sendable {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public protocol Badging: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable, @unchecked Sendable {
		    public init(user: User, badge: SendableLazilyInstantiated<any Badging>) {
		        self.user = user
		        self.badge = badge
		    }

		    @Forwarded public let user: User
		    @Instantiated public let badge: SendableLazilyInstantiated<any Badging>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Panel: Instantiable, @unchecked Sendable {
		    public init(screenBuilder: Instantiator<Screen>, user: User) {
		        self.screenBuilder = screenBuilder
		        self.user = user
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		    @Received public let user: User
		}

		// module: App package: shop
		import Kit

		@Instantiable(fulfillingAdditionalTypes: [Badging.self])
		public final class Badge: Instantiable, Badging, @unchecked Sendable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated public let panel: Panel
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(screenBuilder: Instantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		}
		"""),
		"panel-that-renames-beneath-builder-place": (next: "($0.badgeBuilder.instantiate() as! Badge).panel.screenBuilder", text: """
		// module: Kit package: shop

		public final class User: Sendable {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public protocol Badging: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable, @unchecked Sendable {
		    public init(user: User, badgeBuilder: SendableErasedInstantiator<(), any Badging>) {
		        self.user = user
		        self.badgeBuilder = badgeBuilder
		    }

		    @Forwarded public let user: User
		    @Instantiated(fulfilledByType: "Badge") public let badgeBuilder: SendableErasedInstantiator<(), any Badging>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Panel: Instantiable, @unchecked Sendable {
		    public init(screenBuilder: SendableInstantiator<Screen>, owner: User) {
		        self.screenBuilder = screenBuilder
		        self.owner = owner
		    }

		    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
		    @Received(fulfilledByDependencyNamed: "user", ofType: User.self) public let owner: User
		}

		// module: App package: shop
		import Kit

		@Instantiable(fulfillingAdditionalTypes: [Badging.self])
		public final class Badge: Instantiable, Badging, @unchecked Sendable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated public let panel: Panel
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(screenBuilder: Instantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		}
		"""),
		"panel-reads-one-of-two-values": (next: "($0.badge.instance as! Badge).panel.screenBuilder", text: """
		// module: Kit package: shop

		public final class User: Sendable {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public final class Cursor {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public protocol Badging: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable, @unchecked Sendable {
		    public init(cursor: Cursor, user: User, badge: SendableLazilyInstantiated<any Badging>) {
		        self.cursor = cursor
		        self.user = user
		        self.badge = badge
		    }

		    @Forwarded public let cursor: Cursor
		    @Forwarded public let user: User
		    @Instantiated public let badge: SendableLazilyInstantiated<any Badging>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Panel: Instantiable, @unchecked Sendable {
		    public init(screenBuilder: Instantiator<Screen>, user: User) {
		        self.screenBuilder = screenBuilder
		        self.user = user
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		    @Received public let user: User
		}

		// module: App package: shop
		import Kit

		@Instantiable(fulfillingAdditionalTypes: [Badging.self])
		public final class Badge: Instantiable, Badging, @unchecked Sendable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated public let panel: Panel
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(screenBuilder: Instantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		}
		"""),
		"screen-builds-itself-again": (next: "$0.drawer.screenBuilder", text: """
		// module: Kit package: shop

		public final class User: Sendable {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public protocol Badging: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable, @unchecked Sendable {
		    public init(user: User, badge: SendableLazilyInstantiated<any Badging>, drawer: Drawer) {
		        self.user = user
		        self.badge = badge
		        self.drawer = drawer
		    }

		    @Forwarded public let user: User
		    @Instantiated public let badge: SendableLazilyInstantiated<any Badging>
		    @Instantiated public let drawer: Drawer
		}

		@Instantiable
		public final class Drawer: Instantiable, @unchecked Sendable {
		    public init(screenBuilder: Instantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		}

		// module: App package: shop
		import Kit

		@Instantiable(fulfillingAdditionalTypes: [Badging.self])
		public final class Badge: Instantiable, Badging, @unchecked Sendable {
		    public init(user: User) {
		        self.user = user
		    }

		    @Received public let user: User
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(screenBuilder: Instantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		}
		"""),
		"screen-fills-place-of-deck": (next: "(($0 as! Screen).badge.instance as! Badge).panel.deckBuilder.instantiate().showingBuilder", text: """
		// module: Kit package: shop

		public final class User: Sendable {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public protocol Badging: Sendable {}

		public protocol Showing: AnyObject {}

		@Instantiable(generateDependencyTree: true)
		public final class Deck: Instantiable, @unchecked Sendable {
		    public init(showingBuilder: ErasedInstantiator<User, any Showing>) {
		        self.showingBuilder = showingBuilder
		    }

		    @Instantiated(fulfilledByType: "Screen") public let showingBuilder: ErasedInstantiator<User, any Showing>
		}

		// module: Screens package: shop
		import Kit

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Showing.self])
		public final class Screen: Instantiable, Showing, @unchecked Sendable {
		    public init(user: User, badge: SendableLazilyInstantiated<any Badging>) {
		        self.user = user
		        self.badge = badge
		    }

		    @Forwarded public let user: User
		    @Instantiated public let badge: SendableLazilyInstantiated<any Badging>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Panel: Instantiable, @unchecked Sendable {
		    public init(deckBuilder: Instantiator<Deck>, user: User) {
		        self.deckBuilder = deckBuilder
		        self.user = user
		    }

		    @Instantiated public let deckBuilder: Instantiator<Deck>
		    @Received public let user: User
		}

		// module: App package: shop
		import Kit
		import Screens

		@Instantiable(fulfillingAdditionalTypes: [Badging.self])
		public final class Badge: Instantiable, Badging, @unchecked Sendable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated public let panel: Panel
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(screenBuilder: Instantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		}
		"""),
	]
}
