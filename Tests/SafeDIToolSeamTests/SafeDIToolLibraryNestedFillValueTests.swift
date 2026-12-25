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

/// Libraries filled one inside the other: `Base`’s `List` leaves a place that `Middle`’s row fills, the row leaves one that
/// `Upper`’s label fills, and the label leaves the innermost place, a badge, for the app. Each app is judged against the same
/// types in one module.
struct SafeDIToolLibraryNestedFillValueTests: ~Copyable {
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

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsInnermostPlaceInEveryRound_whenLoopOfSendableBuildersIsEnteredTwice(isOnlyIfAvailable: Bool, reversed: Bool) async throws {
		// `Home` builds a `List` itself and, beneath a `Sendable` builder, a `Shelf` that leads to one: what `Shelf` hands its
		// `List` is the level that every later `List` hands on.
		try await expectSameValuesAsOneModule(
			text: Self.shelfText(isOnlyIfAvailable: isOnlyIfAvailable),
			openedValues: """
			{
				let home = Root().home
				let list = home.shelfBuilder.instantiate().listBuilder.instantiate()
				let nextList = list.listBuilder.instantiate()
				return [home.list, home.list.listBuilder.instantiate(), list, nextList, nextList.listBuilder.instantiate()].map { (($0.row as! TitledRow).label as! BadgedLabel).badge as Any }
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlacesOfBothLibraries_whenOneTypeFillsPlaceOfEach(isOnlyIfAvailable: Bool, reversed: Bool) async throws {
		// `BadgedLabel` fills the `label` of `List` and that of the row inside it, which are two places.
		try await expectSameValuesAsOneModule(
			text: Self.labelTwiceText(isOnlyIfAvailable: isOnlyIfAvailable),
			openedValues: """
			{
				let list = Root().home.listBuilder.instantiate()
				return [list.label, (list.row as! TitledRow).label].map { ($0 as! BadgedLabel).badge as Any }
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInEveryRound_whenTwoFillsEnterLoopThatIsPlainOnOneWay(isOnlyIfAvailable: Bool, reversed: Bool) async throws {
		// `Puppet` enters the loop of the two stages at the closing one and `Walker` at the opening one, whose own tree hands
		// the place of `glow` on along one of the two ways alone.
		try await expectSameValuesAsOneModule(
			text: Self.stagesText(isOnlyIfAvailable: isOnlyIfAvailable),
			openedValues: """
			{
				let stage = Root().theater.openingStageBuilder.instantiate()
				let nextStages = [stage.closingStageBuilder.instantiate(), (stage.prop.instantiate() as! Puppet).closingStageBuilder.instantiate()].map { $0.openingStageBuilder.instantiate() } + [(stage.partner as! Walker).openingStageBuilder.instantiate()]
				return ([stage] + nextStages + nextStages.map { $0.closingStageBuilder.instantiate().openingStageBuilder.instantiate() }).map { ($0.partner as! Walker).glow as Any }
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: HandedValue.allCases.flatMap { [($0, false), ($0, true)] }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsActorLevelItsInitializerCanTake_whenActorFillsPlaceInsideFill(handed: (value: HandedValue, isInLoop: Bool), reversed: Bool) async throws {
		// A level read from a member that is handed a token goes to an actor only if the token is `Sendable`. A row that opens
		// the next list hands its label a struct, which isn’t, so the actor gets no badge there, and the app builds none.
		try await expectSameValuesAsOneModule(
			text: Self.actorText(handing: handed.value, isInLoop: handed.isInLoop),
			openedValues: "(Root().home.list.rowBuilder.instantiate(Token()) as! TitledRow).label",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsActorLevelItsInitializerCanTake_whenActorHoldsPlaceFilledInsideFill(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(text: Self.actorListText, openedValues: nil, reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsBothPlacesOfOneType_whenRowAndItsLabelLeaveOneEach(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.rowAndLabelBadgeText,
			openedValues: """
			{
				let row = Root().home.list.rowBuilder.instantiate(Token()) as! TitledRow
				return [row.badge as Any, (row.label as! BadgedLabel).badge as Any]
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsThreadSafeLazyPlacesOfOneType_whenRowAndItsLabelLeaveOneEach(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.lazyBadgesText,
			openedValues: """
			{
				let row = Root().home.list.rowBuilder.instantiate(Token()) as! TitledRow
				return [row.badge.instance as Any, (row.label.instance as! BadgedLabel).badge.instance as Any]
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsActorItsLevel_whenRowIsAlsoBuiltOutsideTheList(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.rowOutsideListText,
			openedValues: """
			{
				let home = Root().home
				let rows = [home.list.rowBuilder.instantiate(Token()) as! TitledRow, home.rowBuilder.instantiate(Token())]
				return rows.map { $0.label }
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsActorItsLevel_whenSendableBuildersLeadToIt(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.builtActorText,
			openedValues: "(Root().home.list.rowBuilder.instantiate(Token()) as! TitledRow).label.instantiate(Token())",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfOneFillInEveryRound_whenFillsOfBothPlacesBuildTheLibraryAgain(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.twoFillsBuildListText,
			openedValues: """
			{
				let home = Root().home
				let list = home.listBuilder.instantiate()
				let row = list.first.instance as! GiftedRow
				let rows = [row, home.rowBuilder.instantiate(), row.listBuilder.instantiate().first.instance as! GiftedRow]
				let plainRow = list.second.instantiate() as! PlainRow
				return (rows + [plainRow.listBuilder.instantiate().first.instance as! GiftedRow]).map { $0.gift as Any }
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: SecondRow.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsBothPlaces_whenOneLibraryFillsPlacesOfOneLabelAndOfTwoTypes(secondRow: SecondRow, reversed: Bool) async throws {
		// `TitledRow` fills `row` of `ShortList` and of `LongList`, and the badge of its label is the app’s, so the level of
		// `TitledRow` in `Home`’s tree has a member for each `row`.
		try await expectSameValuesAsOneModule(
			text: Self.twoRowsText(secondRow: secondRow),
			openedValues: """
			{
				let home = Root().home
				let rows: [any Row] = [home.shortList.row, home.longList.row\(secondRow.opening)]
				return rows.map { $0 as! TitledRow }.flatMap { [$0.badge as Any, ($0.label as! BadgedLabel).badge as Any] }
			}()
			""",
			reversed: reversed,
		)
	}

	// MARK: Apps

	/// How `LongList` of `twoRowsText(secondRow:)` holds its row, beside the plain one of `ShortList`.
	enum SecondRow: CaseIterable {
		case lazy
		case threadSafeLazy
		case builder
		case threadSafeBuilder
		case optional

		// MARK: Internal

		var type: String {
			switch self {
			case .lazy: "LazilyInstantiated<any Row>"
			case .threadSafeLazy: "SendableLazilyInstantiated<any Row>"
			case .builder: "ErasedInstantiator<(), any Row>"
			case .threadSafeBuilder: "SendableErasedInstantiator<(), any Row>"
			case .optional: "(any Row)?"
			}
		}

		/// What reads the row of the property.
		var opening: String {
			switch self {
			case .lazy, .threadSafeLazy: ".instance"
			case .builder, .threadSafeBuilder: ".instantiate()"
			case .optional: "!"
			}
		}

		/// What `@Instantiated` takes for the property.
		var arguments: String {
			switch self {
			case .lazy, .threadSafeLazy: ""
			case .builder, .threadSafeBuilder: "(fulfilledByType: \"TitledRow\")"
			case .optional: "(onlyIfAvailable: true)"
			}
		}
	}

	private static func twoRowsText(secondRow: SecondRow) -> String {
		"""
		// module: Base package: shop

		public protocol Row: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class ShortList: Instantiable, @unchecked Sendable {
		    public init(row: any Row) {
		        self.row = row
		    }

		    @Instantiated public let row: any Row
		}

		@Instantiable(generateDependencyTree: true)
		public final class LongList: Instantiable, @unchecked Sendable {
		    public init(row: \(secondRow.type)) {
		        self.row = row
		    }

		    @Instantiated\(secondRow.arguments) public let row: \(secondRow.type)
		}

		// module: Middle package: shop
		import Base

		public protocol Badging: Sendable {}

		public protocol Label: Sendable {}

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Row.self])
		public final class TitledRow: Instantiable, Row, @unchecked Sendable {
		    public init(badge: any Badging, label: any Label) {
		        self.badge = badge
		        self.label = label
		    }

		    @Instantiated public let badge: any Badging
		    @Instantiated public let label: any Label
		}

		// module: Upper package: shop
		import Base
		import Middle

		@Instantiable(fulfillingAdditionalTypes: [Label.self])
		public final class BadgedLabel: Instantiable, Label, @unchecked Sendable {
		    public init(badge: any Badging) {
		        self.badge = badge
		    }

		    @Instantiated public let badge: any Badging
		}

		@Instantiable(generateDependencyTree: true)
		public final class Home: Instantiable, @unchecked Sendable {
		    public init(shortList: ShortList, longList: LongList) {
		        self.shortList = shortList
		        self.longList = longList
		    }

		    @Instantiated public let shortList: ShortList
		    @Instantiated public let longList: LongList
		}

		// module: App package: shop
		import Base
		import Middle
		import Upper

		@Instantiable(fulfillingAdditionalTypes: [Badging.self])
		public final class Badge: Instantiable, Badging, @unchecked Sendable {
		    public init() {}
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(home: Home) {
		        self.home = home
		    }

		    @Instantiated public let home: Home
		}
		"""
	}

	/// What the row hands the label of `actorText(handing:isInLoop:)`.
	enum HandedValue: CaseIterable {
		/// SafeDI can’t tell that the token is `Sendable`, so the actor gets no badge, and the app builds none.
		case typeSafeDIDoesNotSee
		case sendableType
		case mainActorType

		// MARK: Internal

		var declaration: String {
			switch self {
			case .typeSafeDIDoesNotSee:
				"""
				public final class Token: @unchecked Sendable {
				    public init() {}
				}
				"""
			case .sendableType:
				"""
				@Instantiable
				public final class Token: Instantiable, Sendable {
				    public init() {}
				}
				"""
			case .mainActorType:
				"""
				@Instantiable
				@MainActor
				public final class Token: Instantiable {
				    public nonisolated init() {}
				}
				"""
			}
		}

		var isKnownToBeSendable: Bool {
			switch self {
			case .typeSafeDIDoesNotSee: false
			case .sendableType, .mainActorType: true
			}
		}
	}

	private static func shelfText(isOnlyIfAvailable: Bool) -> String {
		"""
		// module: Base package: shop

		public protocol Row: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class List: Instantiable, @unchecked Sendable {
		    public init(row: any Row, listBuilder: SendableInstantiator<List>) {
		        self.row = row
		        self.listBuilder = listBuilder
		    }

		    @Instantiated public let row: any Row
		    @Instantiated public let listBuilder: SendableInstantiator<List>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Shelf: Instantiable, @unchecked Sendable {
		    public init(listBuilder: SendableInstantiator<List>) {
		        self.listBuilder = listBuilder
		    }

		    @Instantiated public let listBuilder: SendableInstantiator<List>
		}

		// module: Middle package: shop
		import Base

		public protocol Label: Sendable {}

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Row.self])
		public final class TitledRow: Instantiable, Row, @unchecked Sendable {
		    public init(label: any Label) {
		        self.label = label
		    }

		    @Instantiated public let label: any Label
		}

		// module: Upper package: shop
		import Base
		import Middle

		public protocol Badging: Sendable {}

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Label.self])
		public final class BadgedLabel: Instantiable, Label, @unchecked Sendable {
		    public init(shelfBuilder: SendableInstantiator<Shelf>, badge: \(isOnlyIfAvailable ? "(any Badging)?" : "any Badging")) {
		        self.shelfBuilder = shelfBuilder
		        self.badge = badge
		    }

		    @Received public let shelfBuilder: SendableInstantiator<Shelf>
		    @Instantiated\(isOnlyIfAvailable ? "(onlyIfAvailable: true)" : "") public let badge: \(isOnlyIfAvailable ? "(any Badging)?" : "any Badging")
		}

		@Instantiable(generateDependencyTree: true)
		public final class Home: Instantiable, @unchecked Sendable {
		    public init(list: List, shelfBuilder: SendableInstantiator<Shelf>) {
		        self.list = list
		        self.shelfBuilder = shelfBuilder
		    }

		    @Instantiated public let list: List
		    @Instantiated public let shelfBuilder: SendableInstantiator<Shelf>
		}

		// module: App package: shop
		import Base
		import Middle
		import Upper

		@Instantiable(fulfillingAdditionalTypes: [Badging.self])
		public final class Badge: Instantiable, Badging, @unchecked Sendable {
		    public init() {}
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(home: Home) {
		        self.home = home
		    }

		    @Instantiated public let home: Home
		}
		"""
	}

	private static func labelTwiceText(isOnlyIfAvailable: Bool) -> String {
		"""
		// module: Base package: shop

		public protocol Row: Sendable {}

		public protocol Label: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class List: Instantiable, @unchecked Sendable {
		    public init(row: any Row, label: any Label) {
		        self.row = row
		        self.label = label
		    }

		    @Instantiated public let row: any Row
		    @Instantiated public let label: any Label
		}

		// module: Middle package: shop
		import Base

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Row.self])
		public final class TitledRow: Instantiable, Row, @unchecked Sendable {
		    public init(label: any Label) {
		        self.label = label
		    }

		    @Instantiated public let label: any Label
		}

		// module: Upper package: shop
		import Base
		import Middle

		public protocol Badging: Sendable {}

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Label.self])
		public final class BadgedLabel: Instantiable, Label, @unchecked Sendable {
		    public init(badge: \(isOnlyIfAvailable ? "(any Badging)?" : "any Badging")) {
		        self.badge = badge
		    }

		    @Instantiated\(isOnlyIfAvailable ? "(onlyIfAvailable: true)" : "") public let badge: \(isOnlyIfAvailable ? "(any Badging)?" : "any Badging")
		}

		@Instantiable(generateDependencyTree: true)
		public final class Home: Instantiable, @unchecked Sendable {
		    public init(listBuilder: SendableInstantiator<List>) {
		        self.listBuilder = listBuilder
		    }

		    @Instantiated public let listBuilder: SendableInstantiator<List>
		}

		// module: App package: shop
		import Base
		import Middle
		import Upper

		@Instantiable(fulfillingAdditionalTypes: [Badging.self])
		public final class Badge: Instantiable, Badging, @unchecked Sendable {
		    public init() {}
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(home: Home) {
		        self.home = home
		    }

		    @Instantiated public let home: Home
		}
		"""
	}

	private static func stagesText(isOnlyIfAvailable: Bool) -> String {
		"""
		// module: Stages package: shop

		public protocol Prop: Sendable {}

		public protocol Glow: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class OpeningStage: Instantiable, @unchecked Sendable {
		    public init(closingStageBuilder: Instantiator<ClosingStage>, prop: SendableErasedInstantiator<(), any Prop>, partner: any Prop) {
		        self.closingStageBuilder = closingStageBuilder
		        self.prop = prop
		        self.partner = partner
		    }

		    @Instantiated public let closingStageBuilder: Instantiator<ClosingStage>
		    @Instantiated(fulfilledByType: "Puppet") public let prop: SendableErasedInstantiator<(), any Prop>
		    @Instantiated(fulfilledByType: "Walker") public let partner: any Prop
		}

		@Instantiable(generateDependencyTree: true)
		public final class ClosingStage: Instantiable, @unchecked Sendable {
		    public init(openingStageBuilder: SendableInstantiator<OpeningStage>) {
		        self.openingStageBuilder = openingStageBuilder
		    }

		    @Instantiated public let openingStageBuilder: SendableInstantiator<OpeningStage>
		}

		// module: Middle package: shop
		import Stages

		@Instantiable
		public final class Puppet: Instantiable, Prop, @unchecked Sendable {
		    public init(closingStageBuilder: Instantiator<ClosingStage>) {
		        self.closingStageBuilder = closingStageBuilder
		    }

		    @Instantiated public let closingStageBuilder: Instantiator<ClosingStage>
		}

		@Instantiable
		public final class Walker: Instantiable, Prop, @unchecked Sendable {
		    public init(openingStageBuilder: Instantiator<OpeningStage>, glow: \(isOnlyIfAvailable ? "(any Glow)?" : "any Glow")) {
		        self.openingStageBuilder = openingStageBuilder
		        self.glow = glow
		    }

		    @Instantiated public let openingStageBuilder: Instantiator<OpeningStage>
		    @Instantiated\(isOnlyIfAvailable ? "(onlyIfAvailable: true)" : "") public let glow: \(isOnlyIfAvailable ? "(any Glow)?" : "any Glow")
		}

		@Instantiable(generateDependencyTree: true)
		public final class Theater: Instantiable, @unchecked Sendable {
		    public init(openingStageBuilder: SendableInstantiator<OpeningStage>) {
		        self.openingStageBuilder = openingStageBuilder
		    }

		    @Instantiated public let openingStageBuilder: SendableInstantiator<OpeningStage>
		}

		// module: App package: shop
		import Middle
		import Stages

		@Instantiable(fulfillingAdditionalTypes: [Glow.self])
		public final class Light: Instantiable, Glow, @unchecked Sendable {
		    public init() {}
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(theater: Theater) {
		        self.theater = theater
		    }

		    @Instantiated public let theater: Theater
		}
		"""
	}

	private static func actorText(handing value: HandedValue, isInLoop: Bool) -> String {
		let badge = """
		@Instantiable(fulfillingAdditionalTypes: [Badging.self])
		public final class Badge: Instantiable, Badging, @unchecked Sendable {
		    public init() {}
		}
		"""
		return """
		// module: Base package: shop

		\(value.declaration)

		public protocol Row: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class List: Instantiable, @unchecked Sendable {
		    public init(rowBuilder: SendableErasedInstantiator<Token, any Row>) {
		        self.rowBuilder = rowBuilder
		    }

		    @Instantiated(fulfilledByType: "TitledRow") public let rowBuilder: SendableErasedInstantiator<Token, any Row>
		}

		// module: Middle package: shop
		import Base

		public protocol Label: Sendable {}

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Row.self])
		public final class TitledRow: Instantiable, Row, @unchecked Sendable {
		    public init(token: Token, \(isInLoop ? "listBuilder: SendableInstantiator<List>, " : "")label: any Label) {
		        self.token = token\(isInLoop ? "\n        self.listBuilder = listBuilder" : "")
		        self.label = label
		    }

		    @Forwarded public let token: Token\(isInLoop ? "\n    @Instantiated public let listBuilder: SendableInstantiator<List>" : "")
		    @Instantiated public let label: any Label
		}

		// module: Upper package: shop
		import Base
		import Middle

		public protocol Badging: Sendable {}

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Label.self])
		public actor BadgedLabel: Instantiable, Label {
		    public init(token: Token, badge: (any Badging)?) {
		        self.token = token
		        self.badge = badge
		    }

		    @Received public let token: Token
		    @Instantiated(onlyIfAvailable: true) public let badge: (any Badging)?
		}

		@Instantiable(generateDependencyTree: true)
		public final class Home: Instantiable, @unchecked Sendable {
		    public init(list: List) {
		        self.list = list
		    }

		    @Instantiated public let list: List
		}

		// module: App package: shop
		import Base
		import Middle
		import Upper

		\(value.isKnownToBeSendable && !isInLoop ? badge : "")

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(home: Home) {
		        self.home = home
		    }

		    @Instantiated public let home: Home
		}
		"""
	}

	private static let actorListText = """
	// module: Base package: shop

	public protocol Row {}

	@Instantiable(generateDependencyTree: true)
	public actor List: Instantiable {
	    public init(rowBuilder: ErasedInstantiator<(), any Row>, clock: Clock) {
	        self.rowBuilder = rowBuilder
	        self.clock = clock
	    }

	    @Instantiated(fulfilledByType: "TitledRow") public let rowBuilder: ErasedInstantiator<(), any Row>
	    @Received public let clock: Clock
	}

	@Instantiable(generateDependencyTree: true, generatedInitializerAttributes: "nonisolated")
	@MainActor
	public final class Clock: Instantiable {
	    public nonisolated init() {}
	}

	// module: Middle package: shop
	import Base

	public protocol Label {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Row.self])
	public final class TitledRow: Instantiable, Row {
	    public init(label: any Label, clock: LazilyInstantiated<Clock>) {
	        self.label = label
	        self.clock = clock
	    }

	    @Instantiated public let label: any Label
	    @Instantiated public let clock: LazilyInstantiated<Clock>
	}

	// module: Upper package: shop
	import Base
	import Middle

	public protocol Badging {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Label.self])
	public final class BadgedLabel: Instantiable, Label {
	    public init(clock: LazilyInstantiated<Clock>, badge: (any Badging)?) {
	        self.clock = clock
	        self.badge = badge
	    }

	    @Received public let clock: LazilyInstantiated<Clock>
	    @Instantiated(onlyIfAvailable: true) public let badge: (any Badging)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Home: Instantiable {
	    public init(list: List) {
	        self.list = list
	    }

	    @Instantiated public let list: List
	}

	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(home: Home, clock: LazilyInstantiated<Clock>) {
	        self.home = home
	        self.clock = clock
	    }

	    @Instantiated public let home: Home
	    @Instantiated public let clock: LazilyInstantiated<Clock>
	}
	"""

	/// The row leaves a badge open beside its label, whose library leaves one of the same type open.
	private static let rowAndLabelBadgeText = """
	// module: Base package: shop

	public protocol Row: Sendable {}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class List: Instantiable, @unchecked Sendable {
	    public init(rowBuilder: SendableErasedInstantiator<Token, any Row>) {
	        self.rowBuilder = rowBuilder
	    }

	    @Instantiated(fulfilledByType: "TitledRow") public let rowBuilder: SendableErasedInstantiator<Token, any Row>
	}

	// module: Middle package: shop
	import Base

	public protocol Label: Sendable {}
	public protocol Badging: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Row).self])
	public final class TitledRow: Instantiable, Row, @unchecked Sendable {
	    public init(token: Token, badge: (any Badging)?, label: any Label) {
	        self.token = token
	        self.badge = badge
	        self.label = label
	    }

	    @Forwarded public let token: Token
	    @Instantiated(onlyIfAvailable: true) public let badge: (any Badging)?
	    @Instantiated public let label: any Label
	}

	// module: Upper package: shop
	import Base
	import Middle

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Label).self])
	public final class BadgedLabel: Instantiable, Label, @unchecked Sendable {
	    public init(token: Token, badge: (any Badging)?) {
	        self.token = token
	        self.badge = badge
	    }

	    @Received public let token: Token
	    @Instantiated(onlyIfAvailable: true) public let badge: (any Badging)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Home: Instantiable, @unchecked Sendable {
	    public init(list: List) {
	        self.list = list
	    }

	    @Instantiated public let list: List
	}

	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Badging).self])
	public final class Badge: Instantiable, Badging, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(home: Home) {
	        self.home = home
	    }

	    @Instantiated public let home: Home
	}
	"""

	/// Like `rowAndLabelBadgeText`, with every place a `SendableLazilyInstantiated`.
	private static let lazyBadgesText = """
	// module: Base package: shop

	public protocol Row: Sendable {}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class List: Instantiable, @unchecked Sendable {
	    public init(rowBuilder: SendableErasedInstantiator<Token, any Row>) {
	        self.rowBuilder = rowBuilder
	    }

	    @Instantiated(fulfilledByType: "TitledRow") public let rowBuilder: SendableErasedInstantiator<Token, any Row>
	}

	// module: Middle package: shop
	import Base

	public protocol Label: Sendable {}
	public protocol Badging: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Row).self])
	public final class TitledRow: Instantiable, Row, @unchecked Sendable {
	    public init(token: Token, badge: SendableLazilyInstantiated<any Badging>, label: SendableLazilyInstantiated<any Label>) {
	        self.token = token
	        self.badge = badge
	        self.label = label
	    }

	    @Forwarded public let token: Token
	    @Instantiated public let badge: SendableLazilyInstantiated<any Badging>
	    @Instantiated public let label: SendableLazilyInstantiated<any Label>
	}

	// module: Upper package: shop
	import Base
	import Middle

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Label).self])
	public final class BadgedLabel: Instantiable, Label, @unchecked Sendable {
	    public init(token: Token, badge: SendableLazilyInstantiated<any Badging>) {
	        self.token = token
	        self.badge = badge
	    }

	    @Received public let token: Token
	    @Instantiated public let badge: SendableLazilyInstantiated<any Badging>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Home: Instantiable, @unchecked Sendable {
	    public init(list: List) {
	        self.list = list
	    }

	    @Instantiated public let list: List
	}

	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Badging).self])
	public final class Badge: Instantiable, Badging, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(home: Home) {
	        self.home = home
	    }

	    @Instantiated public let home: Home
	}
	"""

	/// `Home` builds rows itself beside the list’s, so the row’s label, an actor, is filled inside a fill and outside one.
	private static let rowOutsideListText = """
	// module: Base package: shop

	public protocol Row: Sendable {}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class List: Instantiable, @unchecked Sendable {
	    public init(rowBuilder: SendableErasedInstantiator<Token, any Row>) {
	        self.rowBuilder = rowBuilder
	    }

	    @Instantiated(fulfilledByType: "TitledRow") public let rowBuilder: SendableErasedInstantiator<Token, any Row>
	}

	// module: Middle package: shop
	import Base

	public protocol Label: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Row).self])
	public final class TitledRow: Instantiable, Row, @unchecked Sendable {
	    public init(token: Token, label: any Label) {
	        self.token = token
	        self.label = label
	    }

	    @Forwarded public let token: Token
	    @Instantiated public let label: any Label
	}

	// module: Upper package: shop
	import Base
	import Middle

	public protocol Badging: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Label).self])
	public actor BadgedLabel: Instantiable, Label {
	    public init(token: Token, badge: (any Badging)?) {
	        self.token = token
	        self.badge = badge
	    }

	    @Received public let token: Token
	    @Instantiated(onlyIfAvailable: true) public let badge: (any Badging)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Home: Instantiable, @unchecked Sendable {
	    public init(list: List, rowBuilder: SendableInstantiator<TitledRow>) {
	        self.list = list
	        self.rowBuilder = rowBuilder
	    }

	    @Instantiated public let list: List
	    @Instantiated public let rowBuilder: SendableInstantiator<TitledRow>
	}

	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Badging).self])
	public final class Badge: Instantiable, Badging, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(home: Home) {
	        self.home = home
	    }

	    @Instantiated public let home: Home
	}
	"""

	/// The row builds its label, an actor, with a `Sendable` builder that forwards the token.
	private static let builtActorText = """
	// module: Base package: shop

	public protocol Row: Sendable {}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class List: Instantiable, @unchecked Sendable {
	    public init(rowBuilder: SendableErasedInstantiator<Token, any Row>) {
	        self.rowBuilder = rowBuilder
	    }

	    @Instantiated(fulfilledByType: "TitledRow") public let rowBuilder: SendableErasedInstantiator<Token, any Row>
	}

	// module: Middle package: shop
	import Base

	public protocol Label: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Row).self])
	public final class TitledRow: Instantiable, Row, @unchecked Sendable {
	    public init(token: Token, label: SendableErasedInstantiator<Token, any Label>) {
	        self.token = token
	        self.label = label
	    }

	    @Forwarded public let token: Token
	    @Instantiated(fulfilledByType: "BadgedLabel") public let label: SendableErasedInstantiator<Token, any Label>
	}

	// module: Upper package: shop
	import Base
	import Middle

	public protocol Badging: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Label).self])
	public actor BadgedLabel: Instantiable, Label {
	    public init(token: Token, badge: (any Badging)?) {
	        self.token = token
	        self.badge = badge
	    }

	    @Forwarded public let token: Token
	    @Instantiated(onlyIfAvailable: true) public let badge: (any Badging)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Home: Instantiable, @unchecked Sendable {
	    public init(list: List) {
	        self.list = list
	    }

	    @Instantiated public let list: List
	}

	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Badging).self])
	public final class Badge: Instantiable, Badging, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(home: Home) {
	        self.home = home
	    }

	    @Instantiated public let home: Home
	}
	"""

	/// Both fills of a list build a list again, and one leaves a gift open. `Home` builds a list with a `Sendable` builder and that
	/// row by itself.
	private static let twoFillsBuildListText = """
	// module: Base package: shop

	public protocol Row: Sendable {}

	public protocol Header: Sendable {}

	public protocol Gift: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class List: Instantiable, @unchecked Sendable {
	    public init(first: LazilyInstantiated<any Header>, second: ErasedInstantiator<(), any Row>) {
	        self.first = first
	        self.second = second
	    }

	    @Instantiated(fulfilledByType: "GiftedRow") public let first: LazilyInstantiated<any Header>

	    @Instantiated(fulfilledByType: "PlainRow") public let second: ErasedInstantiator<(), any Row>
	}

	// module: Middle package: shop
	import Base

	@Instantiable(generateDependencyTree: true)
	public final class Home: Instantiable, @unchecked Sendable {
	    public init(listBuilder: SendableInstantiator<List>, rowBuilder: Instantiator<GiftedRow>) {
	        self.listBuilder = listBuilder
	        self.rowBuilder = rowBuilder
	    }

	    @Instantiated public let listBuilder: SendableInstantiator<List>

	    @Instantiated public let rowBuilder: Instantiator<GiftedRow>
	}

	@Instantiable
	public final class GiftedRow: Instantiable, Header, @unchecked Sendable {
	    public init(listBuilder: Instantiator<List>, gift: (any Gift)?) {
	        self.listBuilder = listBuilder
	        self.gift = gift
	    }

	    @Instantiated public let listBuilder: Instantiator<List>

	    @Instantiated(onlyIfAvailable: true) public let gift: (any Gift)?
	}

	@Instantiable
	public final class PlainRow: Instantiable, Row, @unchecked Sendable {
	    public init(listBuilder: Instantiator<List>) {
	        self.listBuilder = listBuilder
	    }

	    @Instantiated public let listBuilder: Instantiator<List>
	}

	// module: App package: shop
	import Base
	import Middle

	@Instantiable(fulfillingAdditionalTypes: [Gift.self])
	public final class Present: Instantiable, Gift, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(home: Home) {
	        self.home = home
	    }

	    @Instantiated public let home: Home
	}
	"""

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(text: String, openedValues: String?, reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(name: "nested-fill", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: openedValues)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}
}
