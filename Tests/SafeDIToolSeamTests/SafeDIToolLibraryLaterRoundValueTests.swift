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

	@Test(arguments: ["panel-that-hands-on-closure", "panel-that-hands-on-named-closure"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheClosureOfItsRound_whenLibraryTypeForwardsClosure(name: String, reversed: Bool) async throws {
		// What takes a closure to hand it on has to declare it `@escaping`, which SafeDI can’t tell from a closure’s other name.
		try await expectSameValuesAsOneModule(name, reversed: reversed)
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_opensLevelAgainInEachRound_whenLoopOfTheLibraryHandsPlaceTheValueOfTheRound(reversed: Bool) async throws {
		// `House`’s own tree holds the loop of `Screen` and `Shelf`, and only its first round is opened with a level of the app. A
		// tree that handed the first round’s level for `Shelf` on would compile, and give every badge the first screen’s user.
		try await expectSameValuesAsOneModule("shelf-in-loop-of-the-library", reversed: reversed)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_publishesLevelAsFunctionOfForwardedValue_whenLibraryTypeBuildsAnotherThatForwards() async throws {
		// `Panel`’s initializer for code written by hand takes the builder it always took, and hands no value on.
		let modules = try #require(Self.app("panel-beneath-lazy-place")).modules(reversed: false).map { module in
			ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContentByFilePath: module.swiftFileContentByFilePath.merging(module.name == "Kit" ? ["SafeDIConfiguration.swift": "#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)\n"] : [:], uniquingKeysWith: { source, _ in source }), dependencies: module.dependencies)
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Kit"]?.generatedFiles["Kit.swift"] == generatedFileHeader + """
		extension Panel {
		    public typealias __safeDI_BadgingBuilt = any Badging

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_BadgingSendableCarrier<__safeDI_Built>: Sendable {
		        public let screenBuilder_Sendable: @Sendable (User) -> __safeDI_Kit_Screen.__safeDI_BadgingSendableCarrier<__safeDI_Built>

		        public init(screenBuilder_Sendable: @escaping @Sendable (User) -> __safeDI_Kit_Screen.__safeDI_BadgingSendableCarrier<__safeDI_Built>) {
		            self.screenBuilder_Sendable = screenBuilder_Sendable
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(user: User, badgingSendableBuilder: @escaping @Sendable () -> any Badging) {
		        @Sendable nonisolated func __safeDI_noScope_Panel_SafeDISendableCarrierScope_Badging<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Kit_Panel.__safeDI_BadgingSendableCarrier<__safeDI_Built> {
		            .init(screenBuilder_Sendable: { _ in __safeDI_noScope_Screen_SafeDISendableCarrierScope_Badging(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDISendableCarrierScope_Badging<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Kit_Screen.__safeDI_BadgingSendableCarrier<__safeDI_Built> {
		            .init(badge: { __safeDI_builder() })
		        }
		        self.init(__safeDI_user: user, __safeDI_badgingSendableBuilder: __safeDI_noScope_Panel_SafeDISendableCarrierScope_Badging(badgingSendableBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_user user: User, __safeDI_badgingSendableBuilder: __safeDI_BadgingSendableCarrier<__safeDI_BadgingBuilt>) {
		        @inline(never) func __safeDI_screenBuilder(user: User, up: @escaping @Sendable (User) -> __safeDI_Kit_Screen.__safeDI_BadgingSendableCarrier<any Badging>) -> Screen {
		            _ = Screen.__safeDI_Screen_5C11F2B9355FE790.self
		            return Screen(__safeDI_user: user, __safeDI_badgingSendableBuilder: up(user))
		        }
		        let screenBuilder = Instantiator<Screen> {
		            __safeDI_screenBuilder(user: $0, up: __safeDI_badgingSendableBuilder.screenBuilder_Sendable)
		        }
		        self.init(screenBuilder: screenBuilder, user: user)
		    }
		}

		public typealias __safeDI_Kit_Panel = Panel

		extension Panel {
		    public enum __safeDI_Panel_1EB9C9060B3D60C3 {}
		}

		extension Screen {
		    public typealias __safeDI_BadgingBuilt = any Badging

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_BadgingSendableCarrier<__safeDI_Built>: Sendable {
		        public let badge: @Sendable () -> __safeDI_Built

		        public init(badge: @escaping @Sendable () -> __safeDI_Built) {
		            self.badge = badge
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(user: User, badgingSendableBuilder: @escaping @Sendable () -> any Badging) {
		        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDISendableCarrierScope_Badging<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Kit_Screen.__safeDI_BadgingSendableCarrier<__safeDI_Built> {
		            .init(badge: { __safeDI_builder() })
		        }
		        self.init(__safeDI_user: user, __safeDI_badgingSendableBuilder: __safeDI_noScope_Screen_SafeDISendableCarrierScope_Badging(badgingSendableBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_user user: User, __safeDI_badgingSendableBuilder: __safeDI_BadgingSendableCarrier<__safeDI_BadgingBuilt>) {
		        let badge = SendableLazilyInstantiated<any Badging> { __safeDI_badgingSendableBuilder.badge() }
		        self.init(user: user, badge: badge)
		    }
		}

		public typealias __safeDI_Kit_Screen = Screen

		extension Screen {
		    public enum __safeDI_Screen_5C11F2B9355FE790 {}
		}
		""")

		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_badgingSendableBuilder(user: User) -> __safeDI_Kit_Screen.__safeDI_BadgingSendableCarrier<__safeDI_Kit_Screen.__safeDI_BadgingBuilt> {
		            .init(badge: { __safeDI_badge(user: user) })
		        }
		        @Sendable nonisolated func __safeDI_badge(user: User) -> Badge {
		            let panel: Panel = __safeDI_panel(user: user)
		            return Badge(panel: panel)
		        }
		        @Sendable nonisolated func __safeDI_panel(user: User) -> Panel {
		            _ = Panel.__safeDI_Panel_1EB9C9060B3D60C3.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_user: user, __safeDI_badgingSendableBuilder: __safeDI_badgingSendableBuilder_())
		        }
		        @Sendable nonisolated func __safeDI_badgingSendableBuilder_() -> __safeDI_Kit_Panel.__safeDI_BadgingSendableCarrier<__safeDI_Kit_Panel.__safeDI_BadgingBuilt> {
		            .init(screenBuilder_Sendable: { values_user in __safeDI_badgingSendableBuilder(user: values_user) })
		        }
		        func __safeDI_screenBuilder(user: User) -> Screen {
		            _ = Screen.__safeDI_Screen_5C11F2B9355FE790.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen(__safeDI_user: user, __safeDI_badgingSendableBuilder: __safeDI_badgingSendableBuilder(user: user))
		        }
		        let screenBuilder = Instantiator<Screen> {
		            __safeDI_screenBuilder(user: $0)
		        }
		        self.init(screenBuilder: screenBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsStructOfForwardedValueToMember_whenForwardingLibraryTypeFillsPlaceOfAnother() async throws {
		// `Deck`’s functions in `Panel`’s tree take a function of the user, since `Panel` has none when it builds a `Deck`.
		let modules = try #require(Self.app("screen-fills-place-of-deck")).modules(reversed: false)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Screens"]?.generatedFiles["Screens.swift"] == generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif

		extension Panel {
		    public typealias __safeDI_BadgingBuilt = any Badging

		    nonisolated public enum SafeDISendableScope_Badging {
		        nonisolated public struct deckBuilder_screen_ShowingBuilder_Sendable_Values {
		            public let user: User
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let deckBuilder_screen_ShowingBuilder_Sendable: @Sendable (deckBuilder_screen_ShowingBuilder_Sendable_Values) -> __safeDI_Screens_Screen.__safeDI_BadgingSendableCarrier<__safeDI_Built>

		            public init(deckBuilder_screen_ShowingBuilder_Sendable: @escaping @Sendable (deckBuilder_screen_ShowingBuilder_Sendable_Values) -> __safeDI_Screens_Screen.__safeDI_BadgingSendableCarrier<__safeDI_Built>) {
		                self.deckBuilder_screen_ShowingBuilder_Sendable = deckBuilder_screen_ShowingBuilder_Sendable
		            }
		        }
		    }

		    // SafeDI counts `Badging` as `public`: no module it reads declares it narrower. If `Badging` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_user user: User, __safeDI_badgingSendableBuilder: SafeDISendableScope_Badging.__safeDI_Builder<__safeDI_BadgingBuilt>) {
		        @inline(never) func __safeDI_screen_ShowingBuilder(up: @escaping @Sendable (User) -> __safeDI_Screens_Screen.__safeDI_BadgingSendableCarrier<any Badging>) -> __safeDI_Kit_Deck.__safeDI_Screen_ShowingCarrier<any Showing> {
		            .init(showingBuilder: { { __safeDI_showingBuilder(user: $0, up: up) } })
		        }
		        @inline(never) func __safeDI_showingBuilder(user: User, up: @escaping @Sendable (User) -> __safeDI_Screens_Screen.__safeDI_BadgingSendableCarrier<any Badging>) -> Screen {
		            _ = Screen.__safeDI_Screen_5C11F2B9355FE790.self
		            return Screen(__safeDI_user: user, __safeDI_badgingSendableBuilder: up(user))
		        }
		        @inline(never) func __safeDI_deckBuilder(up: @escaping @Sendable (User) -> __safeDI_Screens_Screen.__safeDI_BadgingSendableCarrier<any Badging>) -> Deck {
		            _ = Deck.__safeDI_Deck_F420D13194C17957.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Deck(__safeDI_screen_ShowingBuilder: __safeDI_screen_ShowingBuilder(up: up))
		        }
		        let deckBuilder = Instantiator<Deck> {
		            __safeDI_deckBuilder(up: { __safeDI_badgingSendableBuilder.deckBuilder_screen_ShowingBuilder_Sendable(SafeDISendableScope_Badging.deckBuilder_screen_ShowingBuilder_Sendable_Values(user: $0)) })
		        }
		        self.init(deckBuilder: deckBuilder, user: user)
		    }
		}

		public typealias __safeDI_Screens_Panel = Panel

		extension Panel {
		    public enum __safeDI_Panel_7E301CB607C89637 {}
		}

		extension Screen {
		    public typealias __safeDI_BadgingBuilt = any Badging

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_BadgingSendableCarrier<__safeDI_Built>: Sendable {
		        public let badge: @Sendable () -> __safeDI_Built

		        public init(badge: @escaping @Sendable () -> __safeDI_Built) {
		            self.badge = badge
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_user user: User, __safeDI_badgingSendableBuilder: __safeDI_BadgingSendableCarrier<__safeDI_BadgingBuilt>) {
		        let badge = SendableLazilyInstantiated<any Badging> { __safeDI_badgingSendableBuilder.badge() }
		        self.init(user: user, badge: badge)
		    }
		}

		public typealias __safeDI_Screens_Screen = Screen

		extension Screen {
		    public enum __safeDI_Screen_5C11F2B9355FE790 {}
		}
		""")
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
		let values = switch name {
		case "panel-reads-one-of-two-values":
			"(cursor: Cursor(name: $0), user: User(name: $0))"
		case "panel-that-hands-on-closure", "panel-that-hands-on-named-closure":
			"{ User(name: $0) }"
		default:
			"User(name: $0)"
		}
		return LibraryOwnTreeApp(
			name: name,
			text: text,
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: """
			{
				let first = Root()\(name == "shelf-in-loop-of-the-library" ? ".house" : "").screenBuilder.instantiate(\(values.replacingOccurrences(of: "$0", with: "\"A\"")))
				let second = \(next.replacingOccurrences(of: "$0", with: "first")).instantiate(\(values.replacingOccurrences(of: "$0", with: "\"B\"")))
				let third = \(next.replacingOccurrences(of: "$0", with: "second")).instantiate(\(values.replacingOccurrences(of: "$0", with: "\"C\"")))
				return [first, second, third] as [Any]
			}()
			""",
		)
	}

	/// Each app, and what opens the next screen from the screen `$0`.
	private static let sources: [String: (next: String, text: String)] = [
		"panel-that-hands-on-closure": (next: "($0.badge.instance as! Badge).panel.screenBuilder", text: closureText(typed: "@Sendable () -> User")),
		"panel-that-hands-on-named-closure": (next: "($0.badge.instance as! Badge).panel.screenBuilder", text: closureText(typed: "UserMaker")),
		"shelf-in-loop-of-the-library": (next: "$0.shelfBuilder.instantiate().screenBuilder", text: """
		// module: Kit package: shop

		public final class User: Sendable {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public protocol Badging {}

		@Instantiable
		public final class Screen: Instantiable {
		    public init(user: User, shelfBuilder: Instantiator<Shelf>) {
		        self.user = user
		        self.shelfBuilder = shelfBuilder
		    }

		    @Forwarded public let user: User
		    @Instantiated public let shelfBuilder: Instantiator<Shelf>
		}

		@Instantiable
		public final class Shelf: Instantiable {
		    public init(screenBuilder: Instantiator<Screen>, badge: any Badging) {
		        self.screenBuilder = screenBuilder
		        self.badge = badge
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		    @Instantiated public let badge: any Badging
		}

		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
		    public init(screenBuilder: Instantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		}

		// module: App package: shop
		import Kit

		@Instantiable(fulfillingAdditionalTypes: [Badging.self])
		public final class Badge: Instantiable, Badging {
		    public init(user: User) {
		        self.user = user
		    }

		    @Received public let user: User
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(house: House) {
		        self.house = house
		    }

		    @Instantiated public let house: House
		}
		"""),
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

	/// An app whose `Screen` forwards a closure, spelled as `type`, that `Panel` receives and calls once.
	private static func closureText(typed type: String) -> String {
		"""
		// module: Kit package: shop

		public final class User: Sendable {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public typealias UserMaker = @Sendable () -> User

		public protocol Badging: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable, @unchecked Sendable {
		    public init(makeUser: @escaping \(type), badge: SendableLazilyInstantiated<any Badging>) {
		        self.makeUser = makeUser
		        self.badge = badge
		        user = makeUser()
		    }

		    @Forwarded public let makeUser: \(type)
		    @Instantiated public let badge: SendableLazilyInstantiated<any Badging>
		    public let user: User
		}

		@Instantiable(generateDependencyTree: true)
		public final class Panel: Instantiable, @unchecked Sendable {
		    public init(screenBuilder: Instantiator<Screen>, makeUser: @escaping \(type)) {
		        self.screenBuilder = screenBuilder
		        self.makeUser = makeUser
		        user = makeUser()
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		    @Received public let makeUser: \(type)
		    public let user: User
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
		"""
	}
}
