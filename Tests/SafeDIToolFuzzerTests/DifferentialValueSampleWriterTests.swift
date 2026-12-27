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

/// The samples the comparator writes for the values a fixture’s types forward: that a test which registers none has its
/// builders opened, each opening with a value of its own, so that a value read from another opening is a difference.
struct DifferentialValueSampleWriterTests: ~Copyable {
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

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."), arguments: ForwardedType.allCases, Mistake.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsNoDifference_whenEachScreenReadsItsOwnUser(forwardedType: ForwardedType, fixture: Mistake) async throws {
		let differences = try await differences(forwardedType: forwardedType, fixture: fixture, mistake: nil)
		#expect(differences == [])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."), arguments: ForwardedType.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheUserOfTheOtherScreen_whenSecondScreensReaderReadsTheFirstScreensUser(forwardedType: ForwardedType) async throws {
		let differences = try await differences(forwardedType: forwardedType, fixture: .otherScreen, mistake: .otherScreen)
		let lastFirstScreen = Opening(identity: 7, path: ["firstBuilder", "instantiate(sample) again"])
		let screen = Opening(identity: 10, path: ["secondBuilder", "instantiate(sample)"])
		let screenAgain = Opening(identity: 14, path: ["secondBuilder", "instantiate(sample) again"])
		#expect(differences == [
			forwardedType.difference(inReaderOf: screen, call: "instantiate()", readsTheUserOf: lastFirstScreen),
			forwardedType.difference(inReaderOf: screen, call: "instantiate() again", readsTheUserOf: lastFirstScreen),
			forwardedType.difference(inReaderOf: screenAgain, call: "instantiate()", readsTheUserOf: lastFirstScreen),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."), arguments: ForwardedType.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheUserOfTheEarlierRound_whenScreenBuiltByAScreenReadsTheUserOfTheOneAroundIt(forwardedType: ForwardedType) async throws {
		let differences = try await differences(forwardedType: forwardedType, fixture: .earlierRound, mistake: .earlierRound)
		let first = Opening(identity: 3, path: ["firstBuilder", "instantiate(sample)"])
		let second = first.next(identity: 5)
		let third = second.next(identity: 7)
		let thirdAgain = second.next(identity: 11, again: true)
		let secondAgain = first.next(identity: 16, again: true)
		let thirdOfSecondAgain = secondAgain.next(identity: 18)
		let firstAgain = Opening(identity: 24, path: ["firstBuilder", "instantiate(sample) again"])
		let secondOfFirstAgain = firstAgain.next(identity: 26)
		let thirdOfFirstAgain = secondOfFirstAgain.next(identity: 28)
		#expect(differences == [
			forwardedType.difference(inReaderOf: third, call: "instantiate()", readsTheUserOf: second),
			forwardedType.difference(inReaderOf: third, call: "instantiate() again", readsTheUserOf: second),
			forwardedType.difference(inReaderOf: thirdAgain, call: "instantiate()", readsTheUserOf: second),
			forwardedType.difference(inReaderOf: second, call: "instantiate()", readsTheUserOf: first),
			forwardedType.difference(inReaderOf: second, call: "instantiate() again", readsTheUserOf: first),
			forwardedType.difference(inReaderOf: thirdOfSecondAgain, call: "instantiate()", readsTheUserOf: secondAgain),
			forwardedType.difference(inReaderOf: secondAgain, call: "instantiate()", readsTheUserOf: first),
			forwardedType.difference(inReaderOf: thirdOfFirstAgain, call: "instantiate()", readsTheUserOf: secondOfFirstAgain),
			forwardedType.difference(inReaderOf: secondOfFirstAgain, call: "instantiate()", readsTheUserOf: firstAgain),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."), arguments: ForwardedType.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsNil_whenReaderBeneathAnErasedBuilderIsHandedNone(forwardedType: ForwardedType) async throws {
		let differences = try await differences(forwardedType: forwardedType, fixture: .missing, mistake: .missing)
		let screen = Opening(identity: 3, path: ["firstBuilder", "instantiate(sample)"])
		let screenAgain = Opening(identity: 7, path: ["firstBuilder", "instantiate(sample) again"])
		#expect(differences == [
			forwardedType.difference(inReaderOf: screen, call: "instantiate()", readsTheUserOf: nil),
			forwardedType.difference(inReaderOf: screen, call: "instantiate() again", readsTheUserOf: nil),
			forwardedType.difference(inReaderOf: screenAgain, call: "instantiate()", readsTheUserOf: nil),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheSecondInstance_whenAnOpenedScreenBuildsAnotherWhereItShouldShareOne() async throws {
		let differences = try await differences(timing: .secondHeader)
		let screen = "<1> Root > screenBuilder > instantiate(sample)"
		#expect(differences == [
			DifferentialValueDifference(
				probe: "Root.make()",
				path: ["<1> Root", "screenBuilder", "instantiate(sample)", "footer", "header"],
				feature: "header: <6> Header",
				knownRight: "header: <4> Header (seen, first at \(screen) > header)",
			),
			DifferentialValueDifference(
				probe: "Root.make()",
				path: ["<1> Root", "screenBuilder", "instantiate(sample) again", "footer", "header"],
				feature: "header: <14> Header",
				knownRight: "header: <11> Header (seen, first at \(screen) again > header)",
			),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheCreationOrder_whenAnOpenedScreenBuildsItsBadgeFirst() async throws {
		let differences = try await differences(timing: .badgeFirst)
		#expect(differences == [
			Self.creationOrderDifference(feature: "<1> <6> <4> <5> <2> <13> <11> <12> <9> <16> <17> <18> <19>"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."), arguments: [
		(Timing.earlyDrawer, "<1> <4> <5> <6> <16> <2> <11> <12> <13> <18> <9> <17> <19>"),
		(Timing.earlySheet, "<1> <4> <5> <6> <17> <2> <11> <12> <13> <19> <9> <16> <18>"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheCreationOrder_whenAnOpenedScreensLazyValueIsBuiltBeforeItIsRead(timing: Timing, creationOrder: String) async throws {
		let differences = try await differences(timing: timing)
		#expect(differences == [Self.creationOrderDifference(feature: creationOrder)])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_opensABuilderOfAnInteger_whenNoTypeForwardsOne() async throws {
		let description = try await Self.description(ofBuilder: "ErasedInstantiator<Int, String>", madeBy: #"ErasedInstantiator { "row \($0)" }"#, declarations: "", filesToDelete: &filesToDelete)
		#expect(description == """
		probe Root.make()
		<1> Root
		  builder: ErasedInstantiator<Int, String>
		    instantiate(sample): String "row 1000001"
		    instantiate(sample) again: String "row 1000002"

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_opensAScreen_whenItsUsersInitializerTakesAnAutoclosure() async throws {
		let description = try await Self.description(ofBuilder: "Instantiator<Screen>", madeBy: "Instantiator { Screen(user: $0) }", declarations: """
		public struct User {
		    public init(limit: @autoclosure @escaping () -> Int) { self.limit = limit() }
		    let limit: Int
		}
		@Instantiable
		public final class Screen: Instantiable {
		    public init(user: User) { self.user = user }
		    @Forwarded let user: User
		}
		""", filesToDelete: &filesToDelete)
		#expect(description == """
		probe Root.make()
		<1> Root
		  builder: Instantiator<Screen>
		    instantiate(sample): <2> Screen
		      user: User
		        limit: <3> Int (sample)
		    instantiate(sample) again: <4> Screen
		      user: User
		        limit: <5> Int (sample)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_opensAScreen_whenItForwardsACFunctionThatTakesAndReturnsNothing() async throws {
		let description = try await Self.description(ofBuilder: "Instantiator<Screen>", madeBy: "Instantiator { Screen(count: $0.count, handler: $0.handler) }", declarations: """
		@Instantiable
		public final class Screen: Instantiable {
		    public init(count: Int, handler: @escaping @convention(c) () -> Void) {
		        self.count = count
		        self.handler = handler
		    }
		    @Forwarded let count: Int
		    @Forwarded let handler: @convention(c) () -> Void
		}
		""", filesToDelete: &filesToDelete)
		#expect(description == """
		probe Root.make()
		<1> Root
		  builder: Instantiator<Screen>
		    instantiate(sample): <2> Screen
		      count: <3> Int (sample)
		      handler: @convention(c) () -> () (Function)
		    instantiate(sample) again: <4> Screen
		      count: <5> Int (sample)
		      handler: @convention(c) () -> () (Function)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_opensAScreen_whenItsForwardedTypeSharesItsNameWithATypeAliasOutside() async throws {
		let description = try await Self.description(ofBuilder: "Instantiator<Screen>", madeBy: "Instantiator { Screen(handler: $0) }", declarations: """
		public typealias Handler = () -> Int
		@Instantiable
		public final class Screen: Instantiable {
		    public struct Handler {
		        public init(count: Int) { self.count = count }
		        let count: Int
		    }
		    public init(handler: Handler) { self.handler = handler }
		    @Forwarded let handler: Handler
		}
		""", filesToDelete: &filesToDelete)
		#expect(description == """
		probe Root.make()
		<1> Root
		  builder: Instantiator<Screen>
		    instantiate(sample): <2> Screen
		      handler: Screen.Handler
		        count: <3> Int (sample)
		    instantiate(sample) again: <4> Screen
		      handler: Screen.Handler
		        count: <5> Int (sample)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code."), arguments: ["Forwarded", "SafeDI.Forwarded"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_opensAScreen_whenAForwardedPropertysAttributeIsSpelledThroughItsModule(otherAttribute: String) async throws {
		let description = try await Self.description(ofBuilder: "Instantiator<Screen>", madeBy: "Instantiator { Screen(count: $0.count, name: $0.name) }", declarations: """
		@Instantiable
		public final class Screen: Instantiable {
		    public init(count: Int, name: String) {
		        self.count = count
		        self.name = name
		    }
		    @\(otherAttribute) let count: Int
		    @SafeDI.Forwarded let name: String
		}
		""", filesToDelete: &filesToDelete)
		#expect(description == """
		probe Root.make()
		<1> Root
		  builder: Instantiator<Screen>
		    instantiate(sample): <2> Screen
		      count: <3> Int (sample)
		      name: <4> String (sample)
		    instantiate(sample) again: <5> Screen
		      count: <6> Int (sample)
		      name: <7> String (sample)

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A type of value a screen forwards, each told from another opening’s in its own way.
	enum ForwardedType: String, CaseIterable {
		case instance = "User"
		case structure = "Ticket"
		case existential = "any Naming"
		case text = "String"
		case number = "Int"

		/// Where the reader of `opening`, built by `call`, reads another opening’s user, or `nil`, instead of its own.
		func difference(inReaderOf opening: Opening, call: String, readsTheUserOf other: Opening?) -> DifferentialValueDifference {
			let reader = ["<1> Root"] + opening.path + ["readerBuilder", call, "user"]
			// A structure has no identity, so what tells two of them apart is the text each holds.
			if self == .structure, let other {
				return DifferentialValueDifference(probe: "Root.make()", path: reader + ["owner"], feature: line(ofUserOf: other), knownRight: line(ofUserOf: opening))
			} else {
				return DifferentialValueDifference(probe: "Root.make()", path: reader, feature: other.map(line(ofUserOf:)) ?? "user: nil", knownRight: self == .structure ? "user: Ticket" : line(ofUserOf: opening))
			}
		}

		/// The line a reader shows for the user of `opening`, or for the text a structure holds.
		private func line(ofUserOf opening: Opening) -> String {
			let first = (["<1> Root"] + opening.path).joined(separator: " > ")
			return switch self {
			case .instance, .existential: "user: <\(opening.identity)> User (seen, first at \(first) > user)"
			case .structure: "owner: <\(opening.identity)> String (seen, first at \(first) > user > owner)"
			case .text: "user: <\(opening.identity)> String (seen, first at \(first) > user)"
			case .number: "user: <\(opening.identity)> Int (seen, first at \(first) > user)"
			}
		}
	}

	/// One call of a builder with a sample user: the number the description gives that user, and where the screen is.
	struct Opening {
		let identity: Int
		let path: [String]

		/// The opening of the next screen that this one’s screen builds.
		func next(identity: Int, again: Bool = false) -> Opening {
			Opening(identity: identity, path: path + ["nextBuilder", again ? "instantiate(sample) again" : "instantiate(sample)"])
		}
	}

	/// What the generated code gets wrong, which decides what the app opens: a second screen beside the first, or a screen
	/// that opens the next one.
	enum Mistake: CaseIterable {
		case otherScreen
		case earlierRound
		case missing
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func differences(forwardedType: ForwardedType, fixture: Mistake, mistake: Mistake?) async throws -> [DifferentialValueDifference] {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.path(forwardedType: forwardedType, fixture: fixture, mistake: mistake),
			knownRight: Self.path(forwardedType: forwardedType, fixture: fixture, mistake: nil),
			probes: [DifferentialValueProbe("Root.make()")],
			filesToDelete: &filesToDelete,
		)
		return try #require(comparison).differences
	}

	/// Screens opened for a user, whose reader sits beneath an erased builder.
	private static func path(forwardedType: ForwardedType, fixture: Mistake, mistake: Mistake?) -> DifferentialValuePath {
		let user = forwardedType.rawValue
		let opensSecondScreen = fixture == .otherScreen
		let opensNextScreen = fixture == .earlierRound
		let userRead = switch mistake {
		case .otherScreen: "isSecond ? firstUser : user"
		case .earlierRound: "earlierUser ?? user"
		case .missing: "nil"
		case nil: "user"
		}
		return DifferentialValuePath(
			fixtureFiles: ["Fixture.swift": """
			public protocol Naming {}
			public final class User: Naming {
			    public init() {}
			}
			public struct Ticket {
			    let owner: String
			}
			@Instantiable
			public final class Screen: Instantiable {
			    public init(user: \(user)\(opensNextScreen ? ", nextBuilder: Instantiator<Screen>" : ""), readerBuilder: ErasedInstantiator<(), Reader>) {
			        self.user = user
			        \(opensNextScreen ? "self.nextBuilder = nextBuilder" : "")
			        self.readerBuilder = readerBuilder
			    }
			    @Forwarded let user: \(user)
			    \(opensNextScreen ? "@Instantiated let nextBuilder: Instantiator<Screen>" : "")
			    @Instantiated(fulfilledByType: "Reader") let readerBuilder: ErasedInstantiator<(), Reader>
			}
			@Instantiable
			public final class Reader: Instantiable {
			    public init(user: (\(user))?) {
			        self.user = user
			    }
			    @Received(onlyIfAvailable: true) let user: (\(user))?
			}
			public final class Root {
			    init(firstBuilder: Instantiator<Screen>, secondBuilder: ErasedInstantiator<\(user), Screen>?) {
			        self.firstBuilder = firstBuilder
			        self.secondBuilder = secondBuilder
			    }
			    let firstBuilder: Instantiator<Screen>
			    let secondBuilder: ErasedInstantiator<\(user), Screen>?
			}
			"""],
			generatedFiles: ["Root+Make.swift": """
			extension Root {
			    static func make() -> Root {
			        var firstUser: (\(user))?
			        func screen(user: \(user), earlierUser: (\(user))?, isSecond: Bool) -> Screen {
			            Screen(
			                user: user,
			                \(opensNextScreen ? "nextBuilder: Instantiator { screen(user: $0, earlierUser: user, isSecond: isSecond) }," : "")
			                readerBuilder: ErasedInstantiator { Reader(user: \(userRead)) }
			            )
			        }
			        return Root(
			            firstBuilder: Instantiator {
			                firstUser = $0
			                return screen(user: $0, earlierUser: nil, isSecond: false)
			            },
			            secondBuilder: \(opensSecondScreen ? "ErasedInstantiator { screen(user: $0, earlierUser: nil, isSecond: true) }" : "nil")
			        )
			    }
			}
			"""],
		)
	}

	/// What an opened screen builds twice, in another order, or too early. Each class of the app stores a creation stamp:
	/// without one, a changed order isn’t seen, nor is a lazy value that is built up front.
	enum Timing {
		case secondHeader
		case badgeFirst
		/// A `LazilyInstantiated` value built before its wrapper.
		case earlyDrawer
		/// A `SendableLazilyInstantiated` value built before its wrapper.
		case earlySheet
	}

	private static func creationOrderDifference(feature: String) -> DifferentialValueDifference {
		DifferentialValueDifference(
			probe: "Root.make()",
			path: ["creation order"],
			feature: "creation order: \(feature)",
			knownRight: "creation order: <1> <4> <5> <6> <2> <11> <12> <13> <9> <16> <17> <18> <19>",
		)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func differences(timing: Timing) async throws -> [DifferentialValueDifference] {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.path(timing: timing),
			knownRight: Self.path(timing: nil),
			probes: [DifferentialValueProbe("Root.make()")],
			filesToDelete: &filesToDelete,
		)
		return try #require(comparison).differences
	}

	/// The description of a root that holds one builder, made by `builder`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func description(ofBuilder type: String, madeBy builder: String, declarations: String, filesToDelete: inout [URL]) async throws -> String? {
		try await DifferentialValueOracle.describe(
			DifferentialValuePath(
				fixtureFiles: ["Fixture.swift": """
				\(declarations)
				public final class Root {
				    init(builder: \(type)) { self.builder = builder }
				    let builder: \(type)
				}
				"""],
				generatedFiles: ["Root+Make.swift": """
				extension Root {
				    static func make() -> Root { Root(builder: \(builder)) }
				}
				"""],
			),
			probes: [DifferentialValueProbe("Root.make()")],
			filesToDelete: &filesToDelete,
		)
	}

	/// A screen opened for a user, which holds a value each way it can.
	private static func path(timing: Timing?) -> DifferentialValuePath {
		DifferentialValuePath(
			fixtureFiles: ["Fixture.swift": """
			enum Counter {
			    nonisolated(unsafe) static var last = 0
			    static func next() -> Int { last += 1; return last }
			}
			public final class Header { let differentialValueCreationStamp = Counter.next() }
			public final class Footer {
			    init(header: Header) { self.header = header }
			    let header: Header
			    let differentialValueCreationStamp = Counter.next()
			}
			public final class Badge { let differentialValueCreationStamp = Counter.next() }
			public final class Drawer { let differentialValueCreationStamp = Counter.next() }
			public final class Sheet: Sendable { let differentialValueCreationStamp = Counter.next() }
			@Instantiable
			public final class Screen: Instantiable {
			    public init(user: String, header: Header, footer: Footer, badge: Badge, drawer: LazilyInstantiated<Drawer>, sheet: SendableLazilyInstantiated<Sheet>) {
			        self.user = user
			        self.header = header
			        self.footer = footer
			        self.badge = badge
			        self.drawer = drawer
			        self.sheet = sheet
			    }
			    @Forwarded let user: String
			    @Received let header: Header
			    @Received let footer: Footer
			    @Received let badge: Badge
			    @Received let drawer: LazilyInstantiated<Drawer>
			    @Received let sheet: SendableLazilyInstantiated<Sheet>
			    let differentialValueCreationStamp = Counter.next()
			}
			public final class Root {
			    init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			    let screenBuilder: Instantiator<Screen>
			    let differentialValueCreationStamp = Counter.next()
			}
			"""],
			generatedFiles: ["Root+Make.swift": """
			extension Root {
			    static func make() -> Root {
			        Root(screenBuilder: Instantiator { user in
			            \(timing == .badgeFirst ? "let badge = Badge()" : "")
			            let header = Header()
			            let footer = Footer(header: \(timing == .secondHeader ? "Header()" : "header"))
			            \(timing == .badgeFirst ? "" : "let badge = Badge()")
			            \(timing == .earlyDrawer ? "let early = Drawer()" : "")
			            let drawer = LazilyInstantiated<Drawer> { \(timing == .earlyDrawer ? "early" : "Drawer()") }
			            \(timing == .earlySheet ? "let earlySheet = Sheet()" : "")
			            let sheet = SendableLazilyInstantiated<Sheet> { \(timing == .earlySheet ? "earlySheet" : "Sheet()") }
			            return Screen(user: user, header: header, footer: footer, badge: badge, drawer: drawer, sheet: sheet)
			        })
			    }
			}
			"""],
		)
	}
}
