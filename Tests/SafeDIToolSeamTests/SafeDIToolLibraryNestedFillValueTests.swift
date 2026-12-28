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
		// The library hands the actor a level that is handed the token, whether or not the token is `Sendable`: the app’s code
		// has Swift check what its badge shares.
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

	/// The list is an actor, and what `House` puts in it leaves a badge open. `House` hands the actor the level of its caller, whose
	/// member returns it as `sending`, so the badge of the app gets there.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsActorTheLevelOfCaller_whenWhatFillsItsPlaceLeavesOneOpen() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.actorOfLibraryText, openedValues: nil).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Home"]?.generatedFiles["Home.swift"] == generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif

		extension House {
		    nonisolated public enum SafeDIScope_BadgingOptional {
		        nonisolated public struct listBuilder_titledRow_RowBuilder_Values {
		            public let clock: Clock
		        }

		        nonisolated public enum TitledRow_Scope {
		            nonisolated public struct badge_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let badge: (badge_Values) -> __safeDI_Built

		                public init(badge: @escaping (badge_Values) -> __safeDI_Built) {
		                    self.badge = badge
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let listBuilder_titledRow_RowBuilder: (listBuilder_titledRow_RowBuilder_Values) -> sending __safeDI_Core_List.__safeDI_TitledRow_RowCarrier<SafeDIScope_BadgingOptional.TitledRow_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(listBuilder_titledRow_RowBuilder: @escaping (listBuilder_titledRow_RowBuilder_Values) -> sending __safeDI_Core_List.__safeDI_TitledRow_RowCarrier<SafeDIScope_BadgingOptional.TitledRow_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.listBuilder_titledRow_RowBuilder = listBuilder_titledRow_RowBuilder
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgingOptionalBuilder: SafeDIScope_BadgingOptional.__safeDI_Builder<(any Badging)?>) {
		        let clock = Clock()
		        @inline(never) func __safeDI_titledRow_RowBuilder(up: __safeDI_Core_List.__safeDI_TitledRow_RowCarrier<SafeDIScope_BadgingOptional.TitledRow_Scope.__safeDI_Builder<(any Badging)?>>) -> __safeDI_Core_List.__safeDI_TitledRow_RowCarrier<any Row> {
		            .init(row: { __safeDI_row(up: up.row()) })
		        }
		        @inline(never) func __safeDI_row(up: SafeDIScope_BadgingOptional.TitledRow_Scope.__safeDI_Builder<(any Badging)?>) -> TitledRow {
		            let badge: (any Badging)? = up.badge(SafeDIScope_BadgingOptional.TitledRow_Scope.badge_Values())
		            return TitledRow(badge: badge)
		        }
		        @inline(never) func __safeDI_listBuilder(up: @escaping () -> sending __safeDI_Core_List.__safeDI_TitledRow_RowCarrier<SafeDIScope_BadgingOptional.TitledRow_Scope.__safeDI_Builder<(any Badging)?>>) -> List {
		            _ = List.__safeDI_List_4C902B3FAB106B3A.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return List(__safeDI_titledRow_RowBuilder: __safeDI_titledRow_RowBuilder(up: up()))
		        }
		        #if swift(>=6)
		        let listBuilder = Instantiator<List> {
		            __safeDI_listBuilder(up: { __safeDI_badgingOptionalBuilder.listBuilder_titledRow_RowBuilder(SafeDIScope_BadgingOptional.listBuilder_titledRow_RowBuilder_Values(clock: clock)) })
		        }
		        #else
		        let __safeDI_badgingOptionalBuilder_listBuilder_titledRow_RowBuilder = __safeDI_badgingOptionalBuilder.listBuilder_titledRow_RowBuilder(SafeDIScope_BadgingOptional.listBuilder_titledRow_RowBuilder_Values(clock: clock))
		        let listBuilder = Instantiator<List> {
		            __safeDI_listBuilder(up: { __safeDI_badgingOptionalBuilder_listBuilder_titledRow_RowBuilder })
		        }
		        #endif
		        self.init(clock: clock, listBuilder: listBuilder)
		    }
		}

		public typealias __safeDI_Home_House = House

		extension House {
		    public enum __safeDI_House_ECE39654CE6A98D3 {}
		}
		""")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfRow_whenActorOfAnotherLibraryHoldsTheRow(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(text: Self.actorOfLibraryText, openedValues: "Main().house.listBuilder.instantiate()", reversed: reversed)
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

	@Test(arguments: ["any Badging", "SendableLazilyInstantiated<any Badging>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEveryPlace_whenOneLibraryFillsThreePlacesOfOneLabelBesideOnesLabeledLikeAMember(badge: String, reversed: Bool) async throws {
		// The level of `TitledRow` in `Home`’s tree names the second and the third member of `row` apart, and a place that is
		// labeled `row_` or `row_3` itself keeps its label. `WideList`’s row is of another protocol.
		try await expectSameValuesAsOneModule(
			text: Self.rowsText(
				lists: [
					("ShortList", "row", "", "any Row"),
					("LongList", "row", "", "LazilyInstantiated<any Row>"),
					("WideList", "row", "(fulfilledByType: \"TitledRow\")", "ErasedInstantiator<(), any Tile>"),
					("SideList", "row_", "", "any Row"),
					("LastList", "row_3", "", "any Row"),
				],
				badge: badge,
			),
			openedValues: """
			{
				let home = Root().home
				let rows: [Any] = [home.shortList.row, home.longList.row.instance, home.wideList.row.instantiate(), home.sideList.row_, home.lastList.row_3]
				return rows.map { $0 as! TitledRow }.flatMap { [$0.badge\(badge.hasPrefix("Sendable") ? ".instance" : "") as Any, ($0.label as! BadgedLabel).badge as Any] }
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEveryPlace_whenOneLibraryFillsThreePlacesOfOneLabelInSendableFunctions(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.rowsText(
				lists: [
					("ShortList", "row", "(fulfilledByType: \"TitledRow\")", "SendableErasedInstantiator<(), any Row>"),
					("LongList", "row", "(fulfilledByType: \"TitledRow\")", "SendableErasedInstantiator<(), any Tile>"),
					("WideList", "row", "", "SendableLazilyInstantiated<any Row>"),
				],
			),
			openedValues: """
			{
				let home = Root().home
				let rows: [Any] = [home.shortList.row.instantiate(), home.longList.row.instantiate(), home.wideList.row.instance]
				return rows.map { $0 as! TitledRow }.flatMap { [$0.badge as Any, ($0.label as! BadgedLabel).badge as Any] }
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesMembersOfPlacesOfOneLabelApart_whenOneLibraryFillsPlacesOfTwoTypes(integration: MultiModuleIntegration) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(text: Self.twoRowsText(secondRow: .lazy), openedValues: nil).modules(reversed: false), integration: integration, filesToDelete: &filesToDelete)

		#expect(output.modules["Upper"]?.generatedFiles == [integration == .moduleInfo ? "Upper.swift" : "Upper+SafeDI.swift": generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(Middle)
		import Middle
		#endif

		extension Home {
		    nonisolated public enum SafeDIScope_Badging {
		        nonisolated public struct shortList_rowBuilder_Values {}

		        nonisolated public struct longList_rowBuilder_Values {
		            public let shortList: ShortList
		        }

		        nonisolated public enum TitledRow_Scope {
		            nonisolated public struct row_Values: Sendable {}

		            nonisolated public struct row_labelBuilder_Values: Sendable {}

		            nonisolated public struct row__Values: Sendable {}

		            nonisolated public struct row_labelBuilder__Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let row: (row_Values) -> __safeDI_Middle_TitledRow.__safeDI_BadgingCarrier<__safeDI_Built>
		                public let row_labelBuilder: (row_labelBuilder_Values) -> __safeDI_Middle_TitledRow.__safeDI_LabelCarrier<SafeDIScope_Badging.BadgedLabel_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let row_: (row__Values) -> __safeDI_Middle_TitledRow.__safeDI_BadgingCarrier<__safeDI_Built>
		                public let row_labelBuilder_: (row_labelBuilder__Values) -> __safeDI_Middle_TitledRow.__safeDI_LabelCarrier<SafeDIScope_Badging.BadgedLabel_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(row: @escaping (row_Values) -> __safeDI_Middle_TitledRow.__safeDI_BadgingCarrier<__safeDI_Built>, row_labelBuilder: @escaping (row_labelBuilder_Values) -> __safeDI_Middle_TitledRow.__safeDI_LabelCarrier<SafeDIScope_Badging.BadgedLabel_Scope.__safeDI_Builder<__safeDI_Built>>, row_: @escaping (row__Values) -> __safeDI_Middle_TitledRow.__safeDI_BadgingCarrier<__safeDI_Built>, row_labelBuilder_: @escaping (row_labelBuilder__Values) -> __safeDI_Middle_TitledRow.__safeDI_LabelCarrier<SafeDIScope_Badging.BadgedLabel_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.row = row
		                    self.row_labelBuilder = row_labelBuilder
		                    self.row_ = row_
		                    self.row_labelBuilder_ = row_labelBuilder_
		                }
		            }
		        }

		        nonisolated public enum BadgedLabel_Scope {
		            nonisolated public struct badge_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let badge: (badge_Values) -> __safeDI_Built

		                public init(badge: @escaping (badge_Values) -> __safeDI_Built) {
		                    self.badge = badge
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let shortList_rowBuilder: (shortList_rowBuilder_Values) -> __safeDI_Base_ShortList.__safeDI_RowCarrier<SafeDIScope_Badging.TitledRow_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let longList_rowBuilder: (longList_rowBuilder_Values) -> __safeDI_Base_LongList.__safeDI_RowCarrier<SafeDIScope_Badging.TitledRow_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(shortList_rowBuilder: @escaping (shortList_rowBuilder_Values) -> __safeDI_Base_ShortList.__safeDI_RowCarrier<SafeDIScope_Badging.TitledRow_Scope.__safeDI_Builder<__safeDI_Built>>, longList_rowBuilder: @escaping (longList_rowBuilder_Values) -> __safeDI_Base_LongList.__safeDI_RowCarrier<SafeDIScope_Badging.TitledRow_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.shortList_rowBuilder = shortList_rowBuilder
		                self.longList_rowBuilder = longList_rowBuilder
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgingBuilder: SafeDIScope_Badging.__safeDI_Builder<any Badging>) {
		        @inline(never) func __safeDI_rowBuilder(up: __safeDI_Base_ShortList.__safeDI_RowCarrier<SafeDIScope_Badging.TitledRow_Scope.__safeDI_Builder<any Badging>>) -> __safeDI_Base_ShortList.__safeDI_RowCarrier<any Row> {
		            .init(row: { __safeDI_row(up: up.row().row_(SafeDIScope_Badging.TitledRow_Scope.row__Values()), up_above: up.row().row_labelBuilder_(SafeDIScope_Badging.TitledRow_Scope.row_labelBuilder__Values())) })
		        }
		        @inline(never) func __safeDI_row(up: __safeDI_Middle_TitledRow.__safeDI_BadgingCarrier<any Badging>, up_above: __safeDI_Middle_TitledRow.__safeDI_LabelCarrier<SafeDIScope_Badging.BadgedLabel_Scope.__safeDI_Builder<any Badging>>) -> TitledRow {
		            _ = TitledRow.__safeDI_TitledRow_4E9C11D7AD1907D9.self\(integration.seamCallComment(type: "TitledRow", declaringModule: "Middle"))
		            return TitledRow(__safeDI_badgingBuilder: up, __safeDI_labelBuilder: __safeDI_labelBuilder(up: up_above))
		        }
		        @inline(never) func __safeDI_labelBuilder(up: __safeDI_Middle_TitledRow.__safeDI_LabelCarrier<SafeDIScope_Badging.BadgedLabel_Scope.__safeDI_Builder<any Badging>>) -> __safeDI_Middle_TitledRow.__safeDI_LabelCarrier<any Label> {
		            .init(label: { values_badge in __safeDI_label(up: up.label(values_badge)) })
		        }
		        @inline(never) func __safeDI_label(up: SafeDIScope_Badging.BadgedLabel_Scope.__safeDI_Builder<any Badging>) -> BadgedLabel {
		            let badge: any Badging = up.badge(SafeDIScope_Badging.BadgedLabel_Scope.badge_Values())
		            return BadgedLabel(badge: badge)
		        }
		        @inline(never) func __safeDI_shortList(up: __safeDI_Base_ShortList.__safeDI_RowCarrier<SafeDIScope_Badging.TitledRow_Scope.__safeDI_Builder<any Badging>>) -> ShortList {
		            _ = ShortList.__safeDI_ShortList_858B4A098C83E00D.self\(integration.seamCallComment(type: "ShortList", declaringModule: "Base"))
		            return ShortList(__safeDI_rowBuilder: __safeDI_rowBuilder(up: up))
		        }
		        let shortList: ShortList = __safeDI_shortList(up: __safeDI_badgingBuilder.shortList_rowBuilder(SafeDIScope_Badging.shortList_rowBuilder_Values()))
		        @inline(never) func __safeDI_rowBuilder_(up: __safeDI_Base_LongList.__safeDI_RowCarrier<SafeDIScope_Badging.TitledRow_Scope.__safeDI_Builder<any Badging>>) -> __safeDI_Base_LongList.__safeDI_RowCarrier<any Row> {
		            .init(row: { __safeDI_row(up: up.row().row(SafeDIScope_Badging.TitledRow_Scope.row_Values()), up_above: up.row().row_labelBuilder(SafeDIScope_Badging.TitledRow_Scope.row_labelBuilder_Values())) })
		        }
		        @inline(never) func __safeDI_longList(up: __safeDI_Base_LongList.__safeDI_RowCarrier<SafeDIScope_Badging.TitledRow_Scope.__safeDI_Builder<any Badging>>) -> LongList {
		            _ = LongList.__safeDI_LongList_E383E48A58E22E0B.self\(integration.seamCallComment(type: "LongList", declaringModule: "Base"))
		            return LongList(__safeDI_rowBuilder: __safeDI_rowBuilder_(up: up))
		        }
		        let longList: LongList = __safeDI_longList(up: __safeDI_badgingBuilder.longList_rowBuilder(SafeDIScope_Badging.longList_rowBuilder_Values(shortList: shortList)))
		        self.init(shortList: shortList, longList: longList)
		    }
		}

		public typealias __safeDI_Upper_Home = Home

		extension Home {
		    public enum __safeDI_Home_3A4864D29AC0F9AB {}
		}
		"""])
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachCabinetsOwnClock_whenClockBuildsCabinetWhoseTwoPlacesOneTypeFills(isDrawerFirst: Bool, rootHoldsClock: Bool) async throws {
		// `TimedLabel` fills the `label` of `Cabinet` and that of the drawer inside it, and reads the clock the cabinet declares
		// before both. The clock builds the next cabinet, so both places are met inside the clock’s own fill.
		// Reversed, the cabinet declares its clock after the places that read it, which is an error.
		try await expectSameValuesAsOneModule(
			text: Self.cabinetText(isDrawerFirst: isDrawerFirst, rootHoldsClock: rootHoldsClock),
			openedValues: """
			{
				let cabinet = Root().study.cabinet
				let nextCabinet = (cabinet.clock.instance as! WallClock).cabinetBuilder.instantiate()
				return [cabinet, nextCabinet].flatMap { cabinet in
					[cabinet.label, (cabinet.drawer as! WoodenDrawer).label].map { ($0 as! TimedLabel).clock === cabinet.clock }
				}
			}()
			""",
			reversed: false,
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
		rowsText(lists: [("ShortList", "row", "", "any Row"), ("LongList", "row", secondRow.arguments, secondRow.type)])
	}

	/// An app whose `Home` builds each of `lists`, library types with a place each, all of which `TitledRow` fills.
	private static func rowsText(lists: [(name: String, label: String, arguments: String, type: String)], badge: String = "any Badging") -> String {
		let properties = lists.map { (label: $0.name.prefix(1).lowercased() + $0.name.dropFirst(), type: $0.name) }
		return """
		// module: Base package: shop

		public protocol Row: Sendable {}

		public protocol Tile: Sendable {}

		\(lists.map { list in
			"""
			@Instantiable(generateDependencyTree: true)
			public final class \(list.name): Instantiable, @unchecked Sendable {
			    public init(\(list.label): \(list.type)) {
			        self.\(list.label) = \(list.label)
			    }

			    @Instantiated\(list.arguments) public let \(list.label): \(list.type)
			}
			"""
		}.joined(separator: "\n\n"))

		// module: Middle package: shop
		import Base

		public protocol Badging: Sendable {}

		public protocol Label: Sendable {}

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Row.self, Tile.self])
		public final class TitledRow: Instantiable, Row, Tile, @unchecked Sendable {
		    public init(badge: \(badge), label: any Label) {
		        self.badge = badge
		        self.label = label
		    }

		    @Instantiated public let badge: \(badge)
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
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		        \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "\n        "))
		    }

		    \(properties.map { "@Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n    "))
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

	private static func cabinetText(isDrawerFirst: Bool, rootHoldsClock: Bool) -> String {
		let drawer = "    @Instantiated public let drawer: any Drawer"
		let label = "    @Instantiated public let label: any Label"
		return """
		// module: Base package: shop
		public protocol Drawer {}
		public protocol Label {}
		public protocol Clock {}

		@Instantiable(generateDependencyTree: true)
		public final class Cabinet: Instantiable {
		    public init(clock: LazilyInstantiated<any Clock>, drawer: any Drawer, label: any Label) {
		        self.clock = clock
		        self.drawer = drawer
		        self.label = label
		    }

		    @Instantiated public let clock: LazilyInstantiated<any Clock>
		\(isDrawerFirst ? drawer : label)
		\(isDrawerFirst ? label : drawer)
		}

		// module: Middle package: shop
		import Base

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Drawer).self])
		public final class WoodenDrawer: Instantiable, Drawer {
		    public init(label: any Label) {
		        self.label = label
		    }

		    @Instantiated public let label: any Label
		}

		// module: Upper package: shop
		import Base
		import Middle

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Label).self])
		public final class TimedLabel: Instantiable, Label {
		    public init(clock: LazilyInstantiated<any Clock>) {
		        self.clock = clock
		    }

		    @Received public let clock: LazilyInstantiated<any Clock>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Study: Instantiable {
		    public init(cabinet: Cabinet) {
		        self.cabinet = cabinet
		    }

		    @Instantiated public let cabinet: Cabinet
		}

		// module: App package: shop
		import Base
		import Middle
		import Upper

		@Instantiable(fulfillingAdditionalTypes: [(any Clock).self])
		public final class WallClock: Instantiable, Clock {
		    public init(cabinetBuilder: Instantiator<Cabinet>) {
		        self.cabinetBuilder = cabinetBuilder
		    }

		    @Instantiated public let cabinetBuilder: Instantiator<Cabinet>
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(\(rootHoldsClock ? "clock: LazilyInstantiated<any Clock>, " : "")study: Study) {
		        \(rootHoldsClock ? "self.clock = clock" : "")
		        self.study = study
		    }

		    \(rootHoldsClock ? "@Instantiated public let clock: LazilyInstantiated<any Clock>" : "")
		    @Instantiated public let study: Study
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

		\(badge)

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(home: Home) {
		        self.home = home
		    }

		    @Instantiated public let home: Home
		}
		"""
	}

	private static let actorOfLibraryText = """
	// module: Core package: shop
	public protocol Row {}
	@Instantiable(generateDependencyTree: true)
	public actor List: Instantiable {
	    public init(row: any Row) { self.row = row }
	    @Instantiated(fulfilledByType: "TitledRow") public let row: any Row
	}
	// module: Home package: shop
	import Core
	public protocol Badging: AnyObject {}
	@Instantiable
	public final class Clock: Instantiable {
	    public init() {}
	}
	@Instantiable(fulfillingAdditionalTypes: [Row.self])
	public final class TitledRow: Row, Instantiable {
	    public init(badge: (any Badging)?) { self.badge = badge }
	    @Instantiated(onlyIfAvailable: true) public let badge: (any Badging)?
	}
	@Instantiable(generateDependencyTree: true)
	public final class House: Instantiable {
	    public init(clock: Clock, listBuilder: Instantiator<List>) { self.clock = clock; self.listBuilder = listBuilder }
	    @Instantiated public let clock: Clock
	    @Instantiated public let listBuilder: Instantiator<List>
	}
	// module: App package: shop
	import Core
	import Home
	@Instantiable(fulfillingAdditionalTypes: [Badging.self])
	public final class RealBadge: Badging, Instantiable {
	    public init() {}
	}
	@Instantiable(isRoot: true)
	public final class Main: Instantiable {
	    public init(house: House) { self.house = house }
	    @Instantiated public let house: House
	}
	"""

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
		let app = Self.app(text: text, openedValues: openedValues)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	private static func app(text: String, openedValues: String?) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "nested-fill", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: openedValues)
	}
}
