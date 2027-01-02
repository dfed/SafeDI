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

/// Which of the builders a caller supplies a release calls (`GraphFuzzerCalledBuilder`), and the finished app that release
/// acceptance writes around a library’s type (`GraphFuzzerFinishedApp`).
struct GraphFuzzerReleaseTruthPartsTests {
	// MARK: Tests

	@Test
	func and_keepsTheFirstReasonThatIsNotRight_whenOnePartIsWrong() {
		#expect(GraphFuzzerReleaseTruth.right(onlyThisTree: true, onlyAsInOneModule: false).and(.thisTreeIsWrong("another value")).and(.unclear("not read")) == .thisTreeIsWrong("another value"))
	}

	@Test
	func and_keepsWhatEitherPartSays_whenBothAreRight() {
		#expect(GraphFuzzerReleaseTruth.right(onlyThisTree: false, onlyAsInOneModule: true).and(.right(onlyThisTree: true, onlyAsInOneModule: false)) == .right(onlyThisTree: true, onlyAsInOneModule: true))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isTrue_whenItsBuilderWasSuppliedForThePlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > row > badge", older: "badge > detail > badge"), standing: Self.badgeOfRow) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isFalse_whenItsBuilderWasSuppliedForAnotherPlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > detail > badge", older: "badge > row > badge"), standing: Self.badgeOfRow) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isFalse_whenSendableCodeCallsTheBuilderForOtherCode() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badgeBuilder > badge", older: "badgeSendableBuilder > badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["badge"], isInSendableCode: true)) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_saysNothing_whenOnlyTheEndOfItsBuildersWayIsThatOfThePlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > list > row > badge", older: "badge > detail > badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["home", "row", "badge"], isInSendableCode: false)) == nil)
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_saysNothing_whenItsBuilderIsForTheRightCodeAndAnotherPlace(isInSendableCode: Bool) {
		let (current, older) = isInSendableCode ? ("badgeSendableBuilder", "badgeBuilder") : ("badgeBuilder", "badgeSendableBuilder")
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "\(current) > detail > badge", older: "\(older) > row > badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["row", "badge"], isInSendableCode: isInSendableCode)) == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isTrue_whenItsBuilderAloneIsForTheSecondFillOnTheWay() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > screen_s1_Fill_S1_Row > rowBuilder_s1_Fill_S1_Row > badge", older: "badge > screen_s1_Fill_S1_Row > badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["screen", "content", "rowBuilder", "content", "badge"], isInSendableCode: false)) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isTrue_whenItsBuilderStandsForTheLabelThatIsNotNamed() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > a > b > a > badge", older: "badge > a > badge"), standing: Self.badgeBehindAnUnknownLabel) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_saysNothing_whenTheBuildersDifferInTheLabelThatIsNotNamed() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > a > b > a > badge", older: "badge > a > c > a > badge"), standing: Self.badgeBehindAnUnknownLabel) == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func standing_leavesAnUnknownLabel_whereAnObjectHoldsWhatItsBuilderWasHanded() {
		let description = GraphFuzzerCalledBuilder.Description(ofProbe: "S1_Root()", in: """
		probe S1_Root()
		<1> S1_Root
		  a: <2> S1_A
		    badge: <3> S1_Badge
		      handed: Array<Any>
		        0: SendableInstantiator<S1_B>
		          instantiate(): <4> S1_B
		            badge: <5> S1_Badge
		              place: String "badge > a > b > badge"
		""")
		let difference = DifferentialValueDifference(probe: "S1_Root()", path: ["<1> S1_Root", "a", "badge", "handed", "0", "instantiate()", "badge", "place"], feature: "", knownRight: "")
		#expect(GraphFuzzerCalledBuilder.standing(of: difference, in: description) == GraphFuzzerCalledBuilder.Standing(levels: ["a", "?", "badge"], isInSendableCode: true))
	}

	@Test(arguments: [
		("token: <3> S1_Token (seen, first at <1> S1_Root > row > badge)", "token: <3> S1_Token (seen, first at <1> S1_Root > row > badge)", true),
		("token: <3> S1_Token (seen, first at <1> S1_Root > row > badge)", "token: <3> S1_Token (seen, first at <1> S1_Root > tab > badge)", false),
		("token: <3> S1_Token (seen, first at <1> S1_Root > tab > badge)", "token: <3> S1_Token (seen, first at <1> S1_Root > tab > badge)", false),
		("token: <3> S1_Token (seen, first at <2>.instance > badge)", "token: <3> S1_Token (seen, first at <2>.instance > badge)", false),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func repeatsFirstSight_isTrue_onlyWhereBothPathsNameThePlaceOfAnotherDifference(feature: String, knownRight: String, isRepeated: Bool) {
		let difference = DifferentialValueDifference(probe: "S1_Root()", path: ["<1> S1_Root", "row", "token"], feature: feature, knownRight: knownRight)
		#expect(difference.repeatsFirstSight(amongst: [Self.difference(current: "badge > a", older: "badge > b")]) == isRepeated)
	}

	@Test(arguments: [
		("<2>.instance: <7> S1_Badge (sample b)", "<2>.instance: <3> S1_Badge (seen, first at <1> S1_Root > row > badge)", true),
		("<2>.instance: <3> S1_Badge (seen, first at <1> S1_Root > row > badge)", "<2>.instance: <7> S1_Badge (sample a)", true),
		("<2>.instance: <7> S1_Badge (seen, first at <6>.instance)", "<2>.instance: <3> S1_Badge (seen, first at <1> S1_Root > row > badge)", true),
		("<2>.instance: <7> S1_Badge (sample a)", "<2>.instance: <3> S1_Badge (seen, first at <1> S1_Root > row > badge)", false),
		("<2>.instance: <7> S1_Badge (sample b)", "<2>.instance: <3> S1_Badge (seen, first at <1> S1_Root > tab > badge)", false),
		("<2>.instance: <7> S1_Badge", "<2>.instance: <3> S1_Badge (seen, first at <1> S1_Root > row > badge)", false),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func holdOneSample_isTrue_onlyWhereBothPathsHoldTheSampleThatTheyHandDifferentTypesBefore(feature: String, knownRight: String, isOneSample: Bool) {
		func description(rowBadge: String) -> String {
			"""
			probe S1_Root()
			<1> S1_Root
			  row: <4> S1_Row
			    badge: <3> S1_Badge (sample \(rowBadge))
			  tab: <5> S1_Tab
			    badge: <8> S1_Badge (sample b)
			<6>.instance: <7> S1_Badge (sample b)
			"""
		}
		let firstSight = DifferentialValueDifference(probe: "S1_Root()", path: ["<1> S1_Root", "row", "badge"], feature: "badge: <3> S1_Badge (sample a)", knownRight: "badge: <3> S1_Badge (sample b)")
		let difference = DifferentialValueDifference(probe: "S1_Root()", path: ["<2>.instance"], feature: feature, knownRight: knownRight)
		let descriptions = GraphFuzzerCalledBuilder.Descriptions(ofProbe: "S1_Root()", in: DifferentialValueComparison(featureDescription: description(rowBadge: "a"), knownRightDescription: description(rowBadge: "b"), differences: [firstSight, difference]))
		#expect(descriptions.holdOneSample(at: difference, metBeforeAtOneOf: [firstSight]) == isOneSample)
	}

	/// Each path numbers its wrappers on its own: the second is another one on each.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func descriptionNamingADifference_isTheOneWhoseObjectsItsPathNames() {
		let descriptions = GraphFuzzerCalledBuilder.Descriptions(ofProbe: "S1_Root()", in: DifferentialValueComparison(
			featureDescription: """
			probe S1_Root()
			<1> S1_Root
			  row: <2> LazilyInstantiated<S1_Row> (instance read last)
			  tab: <3> LazilyInstantiated<S1_Tab> (instance read last)
			""",
			knownRightDescription: """
			probe S1_Root()
			<1> S1_Root
			  tab: <2> LazilyInstantiated<S1_Tab> (instance read last)
			  row: <3> LazilyInstantiated<S1_Row> (instance read last)
			""",
			differences: [],
		))
		#expect(["badge: nil", DifferentialValueDifference.absent].map { knownRight in
			let difference = DifferentialValueDifference(probe: "S1_Root()", path: ["<3>.instance", "badge"], feature: "badge: <4> S1_Badge", knownRight: knownRight)
			return GraphFuzzerCalledBuilder.standing(of: difference, in: descriptions.description(naming: difference))?.levels
		} == [Optional(["row", "badge"]), ["tab", "badge"]])
	}

	@Test(arguments: [
		(.nearest, .other, "@Instantiated let token: LazilyInstantiated<S1_Token>", Optional(true)),
		(.other, .nearest, "@Instantiated let token: LazilyInstantiated<S1_Token>", Optional(false)),
		(.nearest, .other, "@Received let token: LazilyInstantiated<S1_Token>", nil),
		(.nearest, .other, "@Instantiated let token: LazilyInstantiated<S1_Other>", nil),
		(.other, .other, "@Instantiated let token: LazilyInstantiated<S1_Token>", nil),
	] as [(HandedToken, HandedToken, String, Bool?)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyOfTheNearestDeclarationInThisTree_isTrue_onlyWhereThisTreeAloneHandsOnWhatTheNearestTypeHolds(current: HandedToken, older: HandedToken, declaration: String, isRight: Bool?) {
		for wrapperIsASample in [false, true] {
			func type(_ name: String, _ property: String) -> String {
				"@Instantiable\npublic final class \(name): Instantiable {\n\t\(property)\n}\n"
			}
			let fixture = GraphFuzzerFixture(seed: 1, swiftFileContent: [
				type("S1_Home", declaration),
				type("S1_List", "@Instantiated let rowBuilder: Instantiator<S1_Row>"),
				type("S1_Row", "@Received let token: S1_Token"),
			])
			func description(_ handed: HandedToken, _ other: String) -> String {
				let sample = handed == .nearest ? "token" : other
				return """
				probe S1_Home.mock()
				<1> S1_Home
				  list: <2> S1_List
				    rowBuilder: Instantiator<S1_Row>
				      instantiate(): <3> S1_Row
				        token: <4> S1_Token (sample \(sample))
				  token: <5> LazilyInstantiated<S1_Token> (\(wrapperIsASample ? "sample token" : "instance read last"))
				""" + (wrapperIsASample ? "" : "\n<5>.instance: <\(handed == .nearest ? "4> S1_Token (seen, first at <1> S1_Home > list)" : "6> S1_Token (sample token)")")
			}
			let difference = DifferentialValueDifference(
				probe: "S1_Home.mock()",
				path: ["<1> S1_Home", "list", "rowBuilder", "instantiate()", "token"],
				feature: "token: <4> S1_Token (sample \(current == .nearest ? "token" : "first"))",
				knownRight: "token: <4> S1_Token (sample \(older == .nearest ? "token" : "second"))",
			)
			let descriptions = GraphFuzzerCalledBuilder.Descriptions(ofProbe: "S1_Home.mock()", in: DifferentialValueComparison(featureDescription: description(current, "first"), knownRightDescription: description(older, "second"), differences: [difference]))

			#expect(GraphFuzzerCalledBuilder.isOnlyOfTheNearestDeclarationInThisTree(difference, in: descriptions, of: fixture) == isRight)
		}
	}

	/// Which of two tokens that a caller hands a mock the row at its end gets.
	enum HandedToken {
		case nearest
		case other
	}

	@Test(arguments: [(["row", "badge"], true), (["badge"], true), (["tab", "badge"], false), (["row", "token"], false)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func holds_isTrue_onlyForAValueAtTheEndOfTheWay(levels: [String], isHeld: Bool) {
		let description = GraphFuzzerCalledBuilder.Description(ofProbe: "S1_Root()", in: """
		probe S1_Root()
		<1> S1_Root
		  row: <2> S1_Row
		    badge: <3> S1_Badge
		    token: nil
		  tab: <4> S1_Tab
		    badge: nil
		""")
		#expect(description.holds(at: levels) == isHeld)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func requiredValue_isTheOneThatARefusalNames() {
		#expect(GraphFuzzerFinishedApp.RequiredValue(missingIn: "S1_Row.swift:9:2: error: @Received property `leaf: LazilyInstantiated<S1_Leaf>` is not @Instantiated or @Forwarded in chain: S1_ZFinishedApp -> S1_Row.") == GraphFuzzerFinishedApp.RequiredValue(label: "leaf", type: "LazilyInstantiated<S1_Leaf>"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func requiredValue_isNil_whenARefusalNamesNone() {
		#expect(GraphFuzzerFinishedApp.RequiredValue(missingIn: "S1_Row.swift:9:2: error: No @Instantiable type or extension fulfills `S1_Leaf`.") == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func finishedApp_isBuiltInOneModuleAlone_whenTheLibrarysInitializerIsInternal() throws {
		let app = try #require(Self.finishedApp(generatesMock: true))
		#expect([app.fixture, app.inOneModule].map { $0.swiftFileContent.flatMap { $0.components(separatedBy: "\n") }.filter { $0.hasPrefix("@Instantiable(") } } == [
			["@Instantiable(generateMock: .public)", "@Instantiable(generateMock: .public)", "@Instantiable(generateMock: .public)"],
			["@Instantiable(generateMock: .public)", "@Instantiable(isRoot: true, generateMock: .public)", "@Instantiable(generateMock: .public)"],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func finishedApp_fillsAPlaceWithTheTypeThatItNames() throws {
		let app = try #require(Self.finishedApp(generatesMock: false))
		#expect(app.fixture.swiftFileContent.last == """
		// module: FuzzApp, lists FuzzFeature
		// file: S1_Fill.swift
		import FuzzFeature

		@Instantiable
		public final class S1_Fill: S1_Content, Instantiable, @unchecked Sendable {
		    public init(badge: S1_Badge?, pageBuilder: Instantiator<S1_Screen>?) {
		        self.badge = badge
		        self.pageBuilder = pageBuilder
		    }

		    @Received(onlyIfAvailable: true) public let badge: S1_Badge?
		    @Received(onlyIfAvailable: true) public let pageBuilder: Instantiator<S1_Screen>?
		}

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func finishedApp_doesNotConformAgain_whenTheClassItFillsIsInstantiable() throws {
		let library = GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		public final class S1_Value: Instantiable, Sendable {}

		@Instantiable
		public final class S1_Screen: Instantiable {
		    public init(value: S1_Value?) {
		        self.value = value
		    }

		    @Received(onlyIfAvailable: true) public let value: S1_Value?
		}
		"""])
		let app = try #require(GraphFuzzerFinishedApp(around: "S1_Screen", of: library, wantedValues: [], requiredValues: [], otherValues: .none, generatesMock: false))
		#expect(app.fixture.swiftFileContent.flatMap { $0.components(separatedBy: "\n") }.filter { $0.contains("S1_Value") && !$0.contains("value: ") } == [
			"open class S1_Value: Instantiable, @unchecked Sendable {",
			"@Instantiable(fulfillingAdditionalTypes: [S1_Value.self], conformsElsewhere: true)",
			"public final class S1_ZFinishedValue: S1_Value, @unchecked Sendable {",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isTrue_whenTheOlderReleaseMakesAnObjectOfItsOwn() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "badge > row > badge", olderLine: "badge: <4> S1_Badge"), standing: Self.badgeOfRow, places: Self.noOtherPlaces) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isFalse_whenTheBuilderIsForAnotherPlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "badge > detail > badge", olderLine: "badge: <4> S1_Badge"), standing: Self.badgeOfRow, places: Self.noOtherPlaces) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isFalse_whenTheOlderReleasesObjectWasMetBefore() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "badge > row > badge", olderLine: "badge: <4> S1_Badge (seen, first at <1> S1_Root > badge)"), standing: Self.badgeOfRow, places: Self.noOtherPlaces) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isFalse_whenABuilderForEveryPlaceIsForAnotherLabel() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "signBuilder", olderLine: "badge: <4> S1_Badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["hub", "badge"], isInSendableCode: false), places: Self.noOtherPlaces) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isTrue_whenABuilderForEveryPlaceIsForTheLabel() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "badgeBuilder", olderLine: "badge: <4> S1_Badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["hub", "badge"], isInSendableCode: false), places: Self.noOtherPlaces) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isTrue_whenABuilderForEveryPlaceIsForTheLabelsType() {
		let places = GraphFuzzerCalledBuilder.SuppliedPlaces(probeExpression: #"S1_Root.mock(s1_MarkBuilder: { differentialValueSample(S1_Badge(), named: "s1_MarkBuilder") })"#, fixtureContents: ["@Instantiated let badge: LazilyInstantiated<any S1_Mark>", "@Instantiated let sign: any S1_Mark"])
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "s1_MarkBuilder", olderLine: "badge: <4> S1_Badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["hub", "badge"], isInSendableCode: false), places: places) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isFalse_whenTheCallerAlsoSuppliesABuilderForTheLabel() {
		let places = GraphFuzzerCalledBuilder.SuppliedPlaces(probeExpression: #"S1_Root.mock(s1_MarkBuilder: { differentialValueSample(S1_Badge(), named: "s1_MarkBuilder") }, badgeBuilder: { differentialValueSample(S1_Badge(), named: "badgeBuilder") })"#, fixtureContents: ["@Instantiated let badge: LazilyInstantiated<any S1_Mark>", "@Instantiated let sign: any S1_Mark"])
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "s1_MarkBuilder", olderLine: "badge: <4> S1_Badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["hub", "badge"], isInSendableCode: false), places: places) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isFalse_whenTheObjectDoesNotNameItsLabel() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "badge > hub > sign", olderLine: "badge: <4> S1_Badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["hall", "hub", "?"], isInSendableCode: false), places: Self.noOtherPlaces) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isFalse_whenAnotherWayLeadsToTheHolder() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "badge > a > b > badge", olderLine: "badge: <4> S1_Badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["a", "c", "b", "badge"], isInSendableCode: false), places: Self.noOtherPlaces) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isTrue_whenOnlyRoundsOfALoopLieBetween() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "badge > a > b > badge", olderLine: "badge: <4> S1_Badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["a", "b", "a", "b", "badge"], isInSendableCode: false), places: Self.noOtherPlaces) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isFalse_whenSendableCodeCallsTheBuilderForOtherCode() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "badgeBuilder > hub > badge", olderLine: "badge: <4> S1_Badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["hall", "hub", "badge"], isInSendableCode: true), places: Self.noOtherPlaces) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isTrue_whenTheBuilderIsForThePlaceInAFill() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "badge > screen_s1_Fill_S1_Row > badge", olderLine: "badge: <4> S1_Badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["screen", "content", "badge"], isInSendableCode: false), places: Self.noOtherPlaces) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyCalledInThisTree_isFalse_whenTheCallerSuppliesABuilderForANearerPlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(Self.difference(current: "badge > a > b > badge", olderLine: "badge: <4> S1_Badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["a", "b", "a", "b", "badge"], isInSendableCode: false), places: Self.placesOfTwoRounds) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_saysNothing_whenTheObjectDoesNotNameItsLabelAndTheBuildersAreForTwo() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > hub > sign", older: "badge > loft > badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["hall", "hub", "?"], isInSendableCode: false)) == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mostLevelsInCommon_countsTheLevelsOfTheNearestPlaceOnTheWay() {
		#expect(Self.placesOfTwoRounds.mostLevelsInCommon(ofParameter: "badge", with: ["a", "b", "a", "b", "badge"]) == 5)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mostLevelsInCommon_isZero_whenNoPlaceEndsTheWay() {
		#expect(Self.placesOfTwoRounds.mostLevelsInCommon(ofParameter: "badge", with: ["a", "c", "badge"]) == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isTrue_whenItsBuilderIsOfTheLastRoundBeforeThePlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > a > b > a > c > badge", older: "badge > a > c > badge"), standing: Self.badgeOfThirdRound) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isFalse_whenItsBuilderIsOfAnEarlierRound() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > a > c > badge", older: "badge > a > b > a > c > badge"), standing: Self.badgeOfThirdRound) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isTrue_whenItsBuilderAloneIsForAPlaceOnTheWayToTheObject() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > b > c > badge", older: "badge > d > c > badge"), standing: Self.badgeOfThirdRound) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isFalse_whenTheOlderBuilderAloneIsForAPlaceOnTheWayToTheObject() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > d > c > badge", older: "badge > b > c > badge"), standing: Self.badgeOfThirdRound) == false)
	}

	@Test
	func createsAsOnKnownRight_isFalse_whenAnObjectIsCreatedEarlier() {
		#expect(DifferentialValueCreationOrders(feature: ["3", "1", "2"], knownRight: ["1", "2", "3"]).createsAsOnKnownRight("3") == false)
	}

	@Test
	func createsAsOnKnownRight_isTrue_whenOtherObjectsAloneChangePlaces() {
		#expect(DifferentialValueCreationOrders(feature: ["2", "1", "3"], knownRight: ["1", "2", "3"]).createsAsOnKnownRight("3") == true)
	}

	@Test
	func createsAsOnKnownRight_isTrue_whenOnlyAnObjectLeftOutIsCreatedEarlier() {
		#expect(DifferentialValueCreationOrders(feature: ["1", "lazy", "2"], knownRight: ["1", "2", "lazy"]).createsAsOnKnownRight("2", leavingOut: ["lazy"]) == true)
	}

	@Test
	func createsAsOnKnownRight_isFalse_whenAnotherObjectThanThatLeftOutIsCreatedEarlier() {
		#expect(DifferentialValueCreationOrders(feature: ["1", "3", "lazy", "2"], knownRight: ["1", "2", "3", "lazy"]).createsAsOnKnownRight("2", leavingOut: ["lazy"]) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func repaired_writesEscapingWhereTheCompilerNamesItsParameterAlone() {
		#expect(GraphFuzzerMissingEscaping.repaired(["S1_Root+SafeDI.swift": Self.codeWithoutEscaping], compilerOutput: """
		/folder/Module/S1_Root+SafeDI.swift:5:29: error: passing non-escaping parameter 'tap' to function expecting an '@escaping' closure
		 4 |         let buttonBuilder = Instantiator<S1_Button> {
		 5 |             __safeDI_button(tap: tap)
		   |                                  `- error: passing non-escaping parameter 'tap' to function expecting an '@escaping' closure
		""") == ["S1_Root+SafeDI.swift": Self.codeWithoutEscaping.replacingOccurrences(of: "__safeDI_form(tap: S1", with: "__safeDI_form(tap: @escaping S1")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func repaired_isNil_whenTheCompilerNamesAnotherErrorToo() {
		#expect(GraphFuzzerMissingEscaping.repaired(["S1_Root+SafeDI.swift": Self.codeWithoutEscaping], compilerOutput: """
		/folder/Module/S1_Root+SafeDI.swift:5:29: error: passing non-escaping parameter 'tap' to function expecting an '@escaping' closure
		/folder/Module/S1_Root+SafeDI.swift:2:9: error: cannot find type 'S1_Handler' in scope
		""") == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func labelsOfReceivedBuilders_holdsALabel_unlessItMeansTwoBuilders() {
		let graph = GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		@Instantiable
		public final class S1_Row: Instantiable {
			@Received(fulfilledByDependencyNamed: "aBuilder", ofType: Instantiator<S1_A>.self) public let renamed: Instantiator<S1_A>
			@Received(fulfilledByDependencyNamed: "aBuilder", ofType: Instantiator<S1_A>.self) public let other: Instantiator<S1_A>
			@Received(fulfilledByDependencyNamed: "badge", ofType: S1_Badge.self) public let value: S1_Badge
		}

		@Instantiable
		public final class S1_List: Instantiable {
			@Received(fulfilledByDependencyNamed: "bBuilder", ofType: Instantiator<S1_A>.self) public let other: Instantiator<S1_A>
		}
		"""])
		#expect(GraphFuzzerCalledBuilder.labelsOfReceivedBuilders(in: graph) == ["renamed": "aBuilder"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_saysNothing_whenNeitherBuilderWasSuppliedForThePlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > list > badge", older: "badge > detail > badge"), standing: Self.badgeOfRow) == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func inOneModule_reportsDebug_whenOneOfTheModulesDoes() {
		let app = GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		// module: FuzzFeature
		// The integration reports DEBUG.
		public protocol S1_Content {}
		""", """
		// module: FuzzApp
		import FuzzFeature
		@Instantiable
		public final class S1_Badge: Instantiable {
			public init() {}
		}
		"""])
		#expect(app.inOneModule.activeCompilationConditions == ["DEBUG"])
	}

	@Test
	func inOneModule_dropsEveryNameOfAModule() {
		let app = GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		// module: FuzzFeature
		@Instantiable
		public final class S1_Badge: Instantiable {
			public init() {}
		}
		""", """
		// module: FuzzApp
		import FuzzFeature

		@Instantiable(isRoot: true)
		public final class S1_Root: Instantiable {
			public init(badge: S1_Badge) {
				self.badge = badge
			}

			@Instantiated let badge: S1_Badge
		}
		"""])
		#expect(app.inOneModule == GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		@Instantiable
		public final class S1_Badge: Instantiable {
			public init() {}
		}
		""", """

		@Instantiable(isRoot: true)
		public final class S1_Root: Instantiable {
			public init(badge: S1_Badge) {
				self.badge = badge
			}

			@Instantiated let badge: S1_Badge
		}
		"""]))
	}

	// MARK: Private

	private static let codeWithoutEscaping = """
	func __safeDI_other(tap: S1_Handler) -> S1_Other { S1_Other(tap: tap) }
	func __safeDI_form(tap: S1_Handler) -> S1_Form {
	    let buttonBuilder = Instantiator<S1_Button> {
	        __safeDI_button(tap: tap)
	    }
	    return S1_Form(buttonBuilder: buttonBuilder)
	}
	"""

	/// A badge that stands in a row.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let badgeOfRow = GraphFuzzerCalledBuilder.Standing(levels: ["row", "badge"], isInSendableCode: false)

	/// What is known of a probe that names no place.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let noOtherPlaces = GraphFuzzerCalledBuilder.SuppliedPlaces(probeExpression: "S1_Root()")

	/// The places of a mock that takes a builder for the badge of `b` in the loop of `a` and `b`, in each of its first two rounds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let placesOfTwoRounds = GraphFuzzerCalledBuilder.SuppliedPlaces(probeExpression: """
	{ @Sendable func builder3(_ place: String) -> Fourth<S1_Badge> { .init(badge: { differentialValue(S1_Badge(place: place + " > badge"), handed: [], areShown: true) }) }; @Sendable func builder2(_ place: String) -> Third<S1_Badge> { .init(b: { builder3(place + " > b") }) }; @Sendable func builder1(_ place: String) -> Second<S1_Badge> { .init(badge: { differentialValue(S1_Badge(place: place + " > badge"), handed: [], areShown: true) }, a: { builder2(place + " > a") }) }; @Sendable func builder0(_ place: String) -> First<S1_Badge> { .init(b: { builder1(place + " > b") }) }; @Sendable func builder4(_ place: String) -> Zeroth<S1_Badge> { .init(a: { builder0(place + " > a") }) }; return S1_A.__safeDI_mock(badge: builder4("badge")) }()
	""")

	/// A badge in the third round of a loop, which another way leads to than to those that a caller can supply builders for.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let badgeOfThirdRound = GraphFuzzerCalledBuilder.Standing(levels: ["a", "b", "a", "b", "c", "badge"], isInSendableCode: false)

	/// A badge beneath what a builder was handed, whose label the object that holds it doesn’t name.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let badgeBehindAnUnknownLabel = GraphFuzzerCalledBuilder.Standing(levels: ["a", "?", "a", "badge"], isInSendableCode: false)

	/// The app around a library’s screen, whose initializer is internal, and whose place names the type that fills it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func finishedApp(generatesMock: Bool) -> GraphFuzzerFinishedApp? {
		let library = GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		// module: FuzzFeature
		public protocol S1_Content: Sendable {}

		@Instantiable
		public final class S1_Badge: Instantiable {
		    public init() {}
		}

		@Instantiable(generateMock: .public)
		public final class S1_Screen: Instantiable {
		    init(badge: S1_Badge, content: any S1_Content, pageBuilder: Instantiator<S1_Screen>) {
		        self.badge = badge
		        self.content = content
		        self.pageBuilder = pageBuilder
		    }

		    @Instantiated public let badge: S1_Badge
		    @Instantiated(fulfilledByType: "S1_Fill") public let content: any S1_Content
		    @Instantiated public let pageBuilder: Instantiator<S1_Screen>
		}
		"""])
		return GraphFuzzerFinishedApp(around: "S1_Screen", of: library, wantedValues: GraphFuzzerFinishedApp.wantedValues(of: library, includesBuilders: true), requiredValues: [], otherValues: .none, generatesMock: generatesMock)
	}

	private static func difference(current: String, older: String) -> DifferentialValueDifference {
		difference(current: current, olderLine: "badge: <3> S1_Badge (sample \(older))")
	}

	private static func difference(current: String, olderLine: String) -> DifferentialValueDifference {
		DifferentialValueDifference(probe: "S1_Root()", path: ["<1> S1_Root", "row", "badge"], feature: "badge: <3> S1_Badge (sample \(current))", knownRight: olderLine)
	}
}
