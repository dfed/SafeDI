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

/// What a mock builds where the types beneath it form a loop.
/// Each test compiles its types with their generated code, walks what the root or the mock builds, and compares the
/// print with the one the code of published SafeDI 2.4.6 gave for the same types, which the test spells out
/// (`expectReleasedValues`). None reads how the generator writes its code, so all hold for any generator that builds the
/// same values. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and these tests judge nothing.
struct SafeDIToolMockLoopOrderReleasedValueTests: ~Copyable {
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

	/// `A`, which the mocked `Root` holds, builds `Root` again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenTheMockedTypeIsBuiltAgainInItsLoop() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let a: A"]),
				releasedValueType(named: "A", declarations: ["@Instantiated public let rootBuilder: Instantiator<Root>"]),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: a=A#1
			A#1: rootBuilder=builder
			A#1.rootBuilder() = Root#2
			Root#2: a=A#2
			A#2: rootBuilder=builder
			A#2.rootBuilder() = Root#3
			Root#3: a=A#3
			A#3: rootBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Theme`, a value of the root and a lazy value of `Mid`, builds `A` again. An override given for the value holds for the
	/// lazy ones beneath it, on every lap.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenRootHoldsTheValueALazyValueInALoopDeclaresAgain() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let theme: Theme", "@Instantiated public let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "A", declarations: ["@Instantiated public let midBuilder: Instantiator<Mid>", "@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Mid", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>"]),
				releasedValueType(named: "Theme", declarations: ["@Instantiated public let aBuilder: Instantiator<A>", "@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Leaf"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("Root.mock with theme leaf", Root.mock(safeDIOverrides: .init(theme: .init(leaf: { walk.passed(Leaf()) }))))
			walk.show("Root.mock with aBuilder leaf", Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { walk.passed(Leaf()) }))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: theme=Theme#1 aBuilder=builder
			Theme#1: aBuilder=builder leaf=Leaf#1
			Theme#1.aBuilder() = A#1
			A#1: midBuilder=builder leaf=Leaf#2
			A#1.midBuilder() = Mid#1
			Mid#1: theme=lazy#1
			Root#1.aBuilder() = A#2
			A#2: midBuilder=builder leaf=Leaf#3
			A#2.midBuilder() = Mid#2
			Mid#2: theme=lazy#2
			lazy#1.instance = Theme#2
			Theme#2: aBuilder=builder leaf=Leaf#4
			Theme#2.aBuilder() = A#3
			A#3: midBuilder=builder leaf=Leaf#5
			A#3.midBuilder() = Mid#3
			Mid#3: theme=lazy#3
			lazy#2.instance = Theme#3
			Theme#3: aBuilder=builder leaf=Leaf#6
			Theme#3.aBuilder() = A#4
			A#4: midBuilder=builder leaf=Leaf#7
			A#4.midBuilder() = Mid#4
			Mid#4: theme=lazy#4
			lazy#3.instance = Theme#4
			Theme#4: aBuilder=builder leaf=Leaf#8
			lazy#4.instance = Theme#5
			Theme#5: aBuilder=builder leaf=Leaf#9
			Theme#5.aBuilder() = A#5
			A#5: midBuilder=builder leaf=Leaf#10
			Root.mock with theme leaf = Root#2
			Root#2: theme=Theme#6 aBuilder=builder
			Theme#6: aBuilder=builder leaf=Leaf passed
			Theme#6.aBuilder() = A#6
			A#6: midBuilder=builder leaf=Leaf#11
			A#6.midBuilder() = Mid#5
			Mid#5: theme=lazy#5
			Root#2.aBuilder() = A#7
			A#7: midBuilder=builder leaf=Leaf#12
			A#7.midBuilder() = Mid#6
			Mid#6: theme=lazy#6
			lazy#5.instance = Theme#7
			Theme#7: aBuilder=builder leaf=Leaf passed
			Theme#7.aBuilder() = A#8
			A#8: midBuilder=builder leaf=Leaf#13
			A#8.midBuilder() = Mid#7
			Mid#7: theme=lazy#7
			lazy#6.instance = Theme#8
			Theme#8: aBuilder=builder leaf=Leaf#14
			Theme#8.aBuilder() = A#9
			A#9: midBuilder=builder leaf=Leaf#15
			A#9.midBuilder() = Mid#8
			Mid#8: theme=lazy#8
			lazy#7.instance = Theme#9
			Theme#9: aBuilder=builder leaf=Leaf passed
			lazy#8.instance = Theme#10
			Theme#10: aBuilder=builder leaf=Leaf#16
			Theme#10.aBuilder() = A#10
			A#10: midBuilder=builder leaf=Leaf#17
			Root.mock with aBuilder leaf = Root#3
			Root#3: theme=Theme#11 aBuilder=builder
			Theme#11: aBuilder=builder leaf=Leaf#18
			Theme#11.aBuilder() = A#11
			A#11: midBuilder=builder leaf=Leaf#19
			A#11.midBuilder() = Mid#9
			Mid#9: theme=lazy#9
			Root#3.aBuilder() = A#12
			A#12: midBuilder=builder leaf=Leaf passed
			A#12.midBuilder() = Mid#10
			Mid#10: theme=lazy#10
			lazy#9.instance = Theme#12
			Theme#12: aBuilder=builder leaf=Leaf#20
			Theme#12.aBuilder() = A#13
			A#13: midBuilder=builder leaf=Leaf#21
			A#13.midBuilder() = Mid#11
			Mid#11: theme=lazy#11
			lazy#10.instance = Theme#13
			Theme#13: aBuilder=builder leaf=Leaf#22
			Theme#13.aBuilder() = A#14
			A#14: midBuilder=builder leaf=Leaf passed
			A#14.midBuilder() = Mid#12
			Mid#12: theme=lazy#12
			lazy#11.instance = Theme#14
			Theme#14: aBuilder=builder leaf=Leaf#23
			lazy#12.instance = Theme#15
			Theme#15: aBuilder=builder leaf=Leaf#24
			Theme#15.aBuilder() = A#15
			A#15: midBuilder=builder leaf=Leaf passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Ring` and `Ball` build each other, and `Ring` and the root each hold a `Leaf`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenALoopOfTwoBuildersHoldsATypeOutsideIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let ringBuilder: Instantiator<Ring>", "@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Ring", declarations: ["@Instantiated public let leaf: Leaf", "@Instantiated public let ballBuilder: Instantiator<Ball>"]),
				releasedValueType(named: "Ball", declarations: ["@Instantiated public let ringBuilder: Instantiator<Ring>"]),
				releasedValueType(named: "Leaf"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: ringBuilder=builder leaf=Leaf#1
			Root#1.ringBuilder() = Ring#1
			Ring#1: leaf=Leaf#2 ballBuilder=builder
			Ring#1.ballBuilder() = Ball#1
			Ball#1: ringBuilder=builder
			Ball#1.ringBuilder() = Ring#2
			Ring#2: leaf=Leaf#3 ballBuilder=builder
			Ring#2.ballBuilder() = Ball#2
			Ball#2: ringBuilder=builder
			Ball#2.ringBuilder() = Ring#3
			Ring#3: leaf=Leaf#4 ballBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `homeBuilder` builds a `Home` in one loop and a `Den` in another. An override given for one loop holds on each of its
	/// laps, and not in the other loop.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenTwoLoopsCloseOnOneLabelOfTwoTypes() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
				releasedValueType(named: "First", declarations: ["@Instantiated public let homeBuilder: Instantiator<Home>"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let homeBuilder: Instantiator<Den>"]),
				releasedValueType(named: "Home", declarations: ["@Instantiated public let leaf: Leaf", "@Instantiated public let roomBuilder: Instantiator<Room>"]),
				releasedValueType(named: "Room", declarations: ["@Instantiated public let homeBuilder: Instantiator<Home>"]),
				releasedValueType(named: "Den", declarations: ["@Instantiated public let leaf: Leaf", "@Instantiated public let caveBuilder: Instantiator<Cave>"]),
				releasedValueType(named: "Cave", declarations: ["@Instantiated public let homeBuilder: Instantiator<Den>"]),
				releasedValueType(named: "Leaf"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("Root.mock with first leaf", Root.mock(safeDIOverrides: .init(first: .init(homeBuilder: .init(leaf: { walk.passed(Leaf()) })))))
			walk.show("Root.mock with second leaf", Root.mock(safeDIOverrides: .init(second: .init(homeBuilder: .init(leaf: { walk.passed(Leaf()) })))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: first=First#1 second=Second#1
			First#1: homeBuilder=builder
			First#1.homeBuilder() = Home#1
			Home#1: leaf=Leaf#1 roomBuilder=builder
			Home#1.roomBuilder() = Room#1
			Room#1: homeBuilder=builder
			Room#1.homeBuilder() = Home#2
			Home#2: leaf=Leaf#2 roomBuilder=builder
			Home#2.roomBuilder() = Room#2
			Room#2: homeBuilder=builder
			Room#2.homeBuilder() = Home#3
			Home#3: leaf=Leaf#3 roomBuilder=builder
			Second#1: homeBuilder=builder
			Second#1.homeBuilder() = Den#1
			Den#1: leaf=Leaf#4 caveBuilder=builder
			Den#1.caveBuilder() = Cave#1
			Cave#1: homeBuilder=builder
			Cave#1.homeBuilder() = Den#2
			Den#2: leaf=Leaf#5 caveBuilder=builder
			Den#2.caveBuilder() = Cave#2
			Cave#2: homeBuilder=builder
			Cave#2.homeBuilder() = Den#3
			Den#3: leaf=Leaf#6 caveBuilder=builder
			Root.mock with first leaf = Root#2
			Root#2: first=First#2 second=Second#2
			First#2: homeBuilder=builder
			First#2.homeBuilder() = Home#4
			Home#4: leaf=Leaf passed roomBuilder=builder
			Home#4.roomBuilder() = Room#3
			Room#3: homeBuilder=builder
			Room#3.homeBuilder() = Home#5
			Home#5: leaf=Leaf passed roomBuilder=builder
			Home#5.roomBuilder() = Room#4
			Room#4: homeBuilder=builder
			Room#4.homeBuilder() = Home#6
			Home#6: leaf=Leaf passed roomBuilder=builder
			Second#2: homeBuilder=builder
			Second#2.homeBuilder() = Den#4
			Den#4: leaf=Leaf#7 caveBuilder=builder
			Den#4.caveBuilder() = Cave#3
			Cave#3: homeBuilder=builder
			Cave#3.homeBuilder() = Den#5
			Den#5: leaf=Leaf#8 caveBuilder=builder
			Den#5.caveBuilder() = Cave#4
			Cave#4: homeBuilder=builder
			Cave#4.homeBuilder() = Den#6
			Den#6: leaf=Leaf#9 caveBuilder=builder
			Root.mock with second leaf = Root#3
			Root#3: first=First#3 second=Second#3
			First#3: homeBuilder=builder
			First#3.homeBuilder() = Home#7
			Home#7: leaf=Leaf#10 roomBuilder=builder
			Home#7.roomBuilder() = Room#5
			Room#5: homeBuilder=builder
			Room#5.homeBuilder() = Home#8
			Home#8: leaf=Leaf#11 roomBuilder=builder
			Home#8.roomBuilder() = Room#6
			Room#6: homeBuilder=builder
			Room#6.homeBuilder() = Home#9
			Home#9: leaf=Leaf#12 roomBuilder=builder
			Second#3: homeBuilder=builder
			Second#3.homeBuilder() = Den#7
			Den#7: leaf=Leaf passed caveBuilder=builder
			Den#7.caveBuilder() = Cave#5
			Cave#5: homeBuilder=builder
			Cave#5.homeBuilder() = Den#8
			Den#8: leaf=Leaf passed caveBuilder=builder
			Den#8.caveBuilder() = Cave#6
			Cave#6: homeBuilder=builder
			Cave#6.homeBuilder() = Den#9
			Den#9: leaf=Leaf passed caveBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Room` builds `Home` again by the label the root uses and by another.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenATypeInTheLoopBuildsAnotherByTwoLabels() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let homeBuilder: Instantiator<Home>"]),
				releasedValueType(named: "Home", declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"]),
				releasedValueType(named: "Room", declarations: ["@Instantiated public let homeBuilder: Instantiator<Home>", "@Instantiated public let otherHomeBuilder: Instantiator<Home>"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: homeBuilder=builder
			Root#1.homeBuilder() = Home#1
			Home#1: roomBuilder=builder
			Home#1.roomBuilder() = Room#1
			Room#1: homeBuilder=builder otherHomeBuilder=builder
			Room#1.homeBuilder() = Home#2
			Home#2: roomBuilder=builder
			Room#1.otherHomeBuilder() = Home#3
			Home#3: roomBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each of twenty types builds the next, the last the first again, and their names sort the other way.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenTwentyMembersOfALoopAreNamedInReverseOrder() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let member19Builder: Instantiator<Member19>"]),
				releasedValueType(named: "Member19", declarations: ["@Instantiated public let member18Builder: Instantiator<Member18>"]),
				releasedValueType(named: "Member18", declarations: ["@Instantiated public let member17Builder: Instantiator<Member17>"]),
				releasedValueType(named: "Member17", declarations: ["@Instantiated public let member16Builder: Instantiator<Member16>"]),
				releasedValueType(named: "Member16", declarations: ["@Instantiated public let member15Builder: Instantiator<Member15>"]),
				releasedValueType(named: "Member15", declarations: ["@Instantiated public let member14Builder: Instantiator<Member14>"]),
				releasedValueType(named: "Member14", declarations: ["@Instantiated public let member13Builder: Instantiator<Member13>"]),
				releasedValueType(named: "Member13", declarations: ["@Instantiated public let member12Builder: Instantiator<Member12>"]),
				releasedValueType(named: "Member12", declarations: ["@Instantiated public let member11Builder: Instantiator<Member11>"]),
				releasedValueType(named: "Member11", declarations: ["@Instantiated public let member10Builder: Instantiator<Member10>"]),
				releasedValueType(named: "Member10", declarations: ["@Instantiated public let member09Builder: Instantiator<Member09>"]),
				releasedValueType(named: "Member09", declarations: ["@Instantiated public let member08Builder: Instantiator<Member08>"]),
				releasedValueType(named: "Member08", declarations: ["@Instantiated public let member07Builder: Instantiator<Member07>"]),
				releasedValueType(named: "Member07", declarations: ["@Instantiated public let member06Builder: Instantiator<Member06>"]),
				releasedValueType(named: "Member06", declarations: ["@Instantiated public let member05Builder: Instantiator<Member05>"]),
				releasedValueType(named: "Member05", declarations: ["@Instantiated public let member04Builder: Instantiator<Member04>"]),
				releasedValueType(named: "Member04", declarations: ["@Instantiated public let member03Builder: Instantiator<Member03>"]),
				releasedValueType(named: "Member03", declarations: ["@Instantiated public let member02Builder: Instantiator<Member02>"]),
				releasedValueType(named: "Member02", declarations: ["@Instantiated public let member01Builder: Instantiator<Member01>"]),
				releasedValueType(named: "Member01", declarations: ["@Instantiated public let member00Builder: Instantiator<Member00>"]),
				releasedValueType(named: "Member00", declarations: ["@Instantiated public let member19Builder: Instantiator<Member19>"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: member19Builder=builder
			Root#1.member19Builder() = Member19#1
			Member19#1: member18Builder=builder
			Member19#1.member18Builder() = Member18#1
			Member18#1: member17Builder=builder
			Member18#1.member17Builder() = Member17#1
			Member17#1: member16Builder=builder
			Member17#1.member16Builder() = Member16#1
			Member16#1: member15Builder=builder
			Member16#1.member15Builder() = Member15#1
			Member15#1: member14Builder=builder
			Member15#1.member14Builder() = Member14#1
			Member14#1: member13Builder=builder
			Member14#1.member13Builder() = Member13#1
			Member13#1: member12Builder=builder
			Member13#1.member12Builder() = Member12#1
			Member12#1: member11Builder=builder
			Member12#1.member11Builder() = Member11#1
			Member11#1: member10Builder=builder
			Member11#1.member10Builder() = Member10#1
			Member10#1: member09Builder=builder
			Member10#1.member09Builder() = Member09#1
			Member09#1: member08Builder=builder
			Member09#1.member08Builder() = Member08#1
			Member08#1: member07Builder=builder
			Member08#1.member07Builder() = Member07#1
			Member07#1: member06Builder=builder
			Member07#1.member06Builder() = Member06#1
			Member06#1: member05Builder=builder
			Member06#1.member05Builder() = Member05#1
			Member05#1: member04Builder=builder
			Member05#1.member04Builder() = Member04#1
			Member04#1: member03Builder=builder
			Member04#1.member03Builder() = Member03#1
			Member03#1: member02Builder=builder
			Member03#1.member02Builder() = Member02#1
			Member02#1: member01Builder=builder
			Member02#1.member01Builder() = Member01#1
			Member01#1: member00Builder=builder
			Member01#1.member00Builder() = Member00#1
			Member00#1: member19Builder=builder
			Member00#1.member19Builder() = Member19#2
			Member19#2: member18Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The root builds `Home` and `Room`, which build each other, `Room` by a label of its own.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenRootAlsoBuildsTheLoopsSecondType() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let homeBuilder: Instantiator<Home>", "@Instantiated public let roomBuilder: Instantiator<Room>"]),
				releasedValueType(named: "Home", declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"]),
				releasedValueType(named: "Room", declarations: ["@Instantiated public let otherHomeBuilder: Instantiator<Home>"]),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: homeBuilder=builder roomBuilder=builder
			Root#1.homeBuilder() = Home#1
			Home#1: roomBuilder=builder
			Home#1.roomBuilder() = Room#1
			Room#1: otherHomeBuilder=builder
			Room#1.otherHomeBuilder() = Home#2
			Home#2: roomBuilder=builder
			Home#2.roomBuilder() = Room#2
			Room#2: otherHomeBuilder=builder
			Room#2.otherHomeBuilder() = Home#3
			Home#3: roomBuilder=builder
			Root#1.roomBuilder() = Room#3
			Room#3: otherHomeBuilder=builder
			Room#3.otherHomeBuilder() = Home#4
			Home#4: roomBuilder=builder
			Home#4.roomBuilder() = Room#4
			Room#4: otherHomeBuilder=builder
			Room#4.otherHomeBuilder() = Home#5
			Home#5: roomBuilder=builder
			Home#5.roomBuilder() = Room#5
			Room#5: otherHomeBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Room` builds `Home` again as `otherHomeBuilder`, where the root says `homeBuilder`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenTheLoopBuildsItsFirstTypeByAnotherLabel() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let homeBuilder: Instantiator<Home>"]),
				releasedValueType(named: "Home", declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"]),
				releasedValueType(named: "Room", declarations: ["@Instantiated public let otherHomeBuilder: Instantiator<Home>"]),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: homeBuilder=builder
			Root#1.homeBuilder() = Home#1
			Home#1: roomBuilder=builder
			Home#1.roomBuilder() = Room#1
			Room#1: otherHomeBuilder=builder
			Room#1.otherHomeBuilder() = Home#2
			Home#2: roomBuilder=builder
			Home#2.roomBuilder() = Room#2
			Room#2: otherHomeBuilder=builder
			Room#2.otherHomeBuilder() = Home#3
			Home#3: roomBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Home` holds `Hall`, which builds `Room`, which builds `Home` again. An override given for `Home` holds on every lap.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenAConstantStandsBetweenTheTypesOfALoop() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let homeBuilder: Instantiator<Home>", "@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Home", declarations: ["@Instantiated public let hall: Hall", "@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Hall", declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"]),
				releasedValueType(named: "Room", declarations: ["@Instantiated public let otherHomeBuilder: Instantiator<Home>"]),
				releasedValueType(named: "Leaf"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("Root.mock with homeBuilder leaf", Root.mock(safeDIOverrides: .init(homeBuilder: .init(leaf: { walk.passed(Leaf()) }))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: homeBuilder=builder leaf=Leaf#1
			Root#1.homeBuilder() = Home#1
			Home#1: hall=Hall#1 leaf=Leaf#2
			Hall#1: roomBuilder=builder
			Hall#1.roomBuilder() = Room#1
			Room#1: otherHomeBuilder=builder
			Room#1.otherHomeBuilder() = Home#2
			Home#2: hall=Hall#2 leaf=Leaf#3
			Hall#2: roomBuilder=builder
			Hall#2.roomBuilder() = Room#2
			Room#2: otherHomeBuilder=builder
			Room#2.otherHomeBuilder() = Home#3
			Home#3: hall=Hall#3 leaf=Leaf#4
			Hall#3: roomBuilder=builder
			Root.mock with homeBuilder leaf = Root#2
			Root#2: homeBuilder=builder leaf=Leaf#5
			Root#2.homeBuilder() = Home#4
			Home#4: hall=Hall#4 leaf=Leaf passed
			Hall#4: roomBuilder=builder
			Hall#4.roomBuilder() = Room#3
			Room#3: otherHomeBuilder=builder
			Room#3.otherHomeBuilder() = Home#5
			Home#5: hall=Hall#5 leaf=Leaf passed
			Hall#5: roomBuilder=builder
			Hall#5.roomBuilder() = Room#4
			Room#4: otherHomeBuilder=builder
			Room#4.otherHomeBuilder() = Home#6
			Home#6: hall=Hall#6 leaf=Leaf passed
			Hall#6: roomBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The last of three links builds three homes, each in a loop with its own room.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenThreeTypesBeneathAChainAreEachBuiltAgainInALoopOfTheirOwn() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let link0: Link0"]),
				releasedValueType(named: "Link0", declarations: ["@Instantiated public let link1: Link1"]),
				releasedValueType(named: "Link1", declarations: ["@Instantiated public let link2: Link2"]),
				releasedValueType(named: "Link2", declarations: ["@Instantiated public let home0Builder: Instantiator<Home0>", "@Instantiated public let home1Builder: Instantiator<Home1>", "@Instantiated public let home2Builder: Instantiator<Home2>"]),
				releasedValueType(named: "Home0", declarations: ["@Instantiated public let room0Builder: Instantiator<Room0>"]),
				releasedValueType(named: "Room0", declarations: ["@Instantiated public let otherHome0Builder: Instantiator<Home0>"]),
				releasedValueType(named: "Home1", declarations: ["@Instantiated public let room1Builder: Instantiator<Room1>"]),
				releasedValueType(named: "Room1", declarations: ["@Instantiated public let otherHome1Builder: Instantiator<Home1>"]),
				releasedValueType(named: "Home2", declarations: ["@Instantiated public let room2Builder: Instantiator<Room2>"]),
				releasedValueType(named: "Room2", declarations: ["@Instantiated public let otherHome2Builder: Instantiator<Home2>"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: link0=Link0#1
			Link0#1: link1=Link1#1
			Link1#1: link2=Link2#1
			Link2#1: home0Builder=builder home1Builder=builder home2Builder=builder
			Link2#1.home0Builder() = Home0#1
			Home0#1: room0Builder=builder
			Home0#1.room0Builder() = Room0#1
			Room0#1: otherHome0Builder=builder
			Room0#1.otherHome0Builder() = Home0#2
			Home0#2: room0Builder=builder
			Link2#1.home1Builder() = Home1#1
			Home1#1: room1Builder=builder
			Home1#1.room1Builder() = Room1#1
			Room1#1: otherHome1Builder=builder
			Room1#1.otherHome1Builder() = Home1#2
			Home1#2: room1Builder=builder
			Link2#1.home2Builder() = Home2#1
			Home2#1: room2Builder=builder
			Home2#1.room2Builder() = Room2#1
			Room2#1: otherHome2Builder=builder
			Room2#1.otherHome2Builder() = Home2#2
			Home2#2: room2Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Screen` builds itself again by a `SendableInstantiator`, and holds a `Leaf` with a chain of links beneath it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenAChainIsHeldInsideAndOutsideASendableSelfBuilder() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let first: Screen", "@Instantiated public let screenBuilder: Instantiator<Screen>", "@Instantiated public let service: Service"]),
				releasedValueType(named: "Screen", conformances: ", Sendable", declarations: ["@Instantiated public let screenBuilder: SendableInstantiator<Screen>", "@Instantiated public let leaf: Leaf", "@Received public let service: Service"]),
				releasedValueType(named: "Leaf", conformances: ", Sendable", declarations: ["@Instantiated public let link0: Link0", "@Received public let service: Service"]),
				releasedValueType(named: "Service", conformances: ", Sendable"),
				releasedValueType(named: "Link0", conformances: ", Sendable", declarations: ["@Instantiated public let link1: Link1"]),
				releasedValueType(named: "Link1", conformances: ", Sendable"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: first=Screen#1 screenBuilder=builder service=Service#1
			Screen#1: screenBuilder=builder leaf=Leaf#1 service=Service#1
			Screen#1.screenBuilder() = Screen#2
			Screen#2: screenBuilder=builder leaf=Leaf#2 service=Service#1
			Screen#2.screenBuilder() = Screen#3
			Screen#3: screenBuilder=builder leaf=Leaf#3 service=Service#1
			Leaf#3: link0=Link0#1 service=Service#1
			Link0#1: link1=Link1#1
			Leaf#2: link0=Link0#2 service=Service#1
			Link0#2: link1=Link1#2
			Leaf#1: link0=Link0#3 service=Service#1
			Link0#3: link1=Link1#3
			Root#1.screenBuilder() = Screen#4
			Screen#4: screenBuilder=builder leaf=Leaf#4 service=Service#1
			Screen#4.screenBuilder() = Screen#5
			Screen#5: screenBuilder=builder leaf=Leaf#5 service=Service#1
			Screen#5.screenBuilder() = Screen#6
			Screen#6: screenBuilder=builder leaf=Leaf#6 service=Service#1
			Leaf#6: link0=Link0#4 service=Service#1
			Link0#4: link1=Link1#4
			Leaf#5: link0=Link0#5 service=Service#1
			Link0#5: link1=Link1#5
			Leaf#4: link0=Link0#6 service=Service#1
			Link0#6: link1=Link1#6
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Preview`, which a `SendableInstantiator` builds, declares `editor` again as a `SendableLazilyInstantiated`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenSendableLazyValueClosesTheLoop() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true, generateMock: true", declarations: ["@Instantiated public let editor: Editor"]),
				releasedValueType(named: "Editor", conformances: ", Sendable", declarations: ["@Instantiated public let previewBuilder: SendableInstantiator<Preview>"]),
				releasedValueType(named: "Preview", conformances: ", Sendable", declarations: ["@Instantiated public let editor: SendableLazilyInstantiated<Editor>"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: editor=Editor#1
			Editor#1: previewBuilder=builder
			Editor#1.previewBuilder() = Preview#1
			Preview#1: editor=lazy#1
			lazy#1.instance = Editor#2
			Editor#2: previewBuilder=builder
			Editor#2.previewBuilder() = Preview#2
			Preview#2: editor=lazy#2
			lazy#2.instance = Editor#3
			Editor#3: previewBuilder=builder
			Root.mock() = Root#2
			Root#2: editor=Editor#4
			Editor#4: previewBuilder=builder
			Editor#4.previewBuilder() = Preview#3
			Preview#3: editor=lazy#3
			lazy#3.instance = Editor#5
			Editor#5: previewBuilder=builder
			Editor#5.previewBuilder() = Preview#4
			Preview#4: editor=lazy#4
			lazy#4.instance = Editor#6
			Editor#6: previewBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Screen` forwards `gizmo: Gizmo`, and `Settings`, which its mock builds, receives `gizmo` as a builder of `Widget`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheTypeItsReaderNames_whenTheMockedTypeForwardsAnotherTypeUnderThatName() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Screen", attribute: "generateMock: .public", declarations: ["@Forwarded public let gizmo: Gizmo", "@Received public let settingsBuilder: Instantiator<Settings>", "@Instantiated public let gadget: Gadget"]),
				releasedValueType(named: "Settings", declarations: ["@Received public let gizmo: Instantiator<Widget>"]),
				releasedValueType(named: "Gizmo"),
				releasedValueType(named: "Widget"),
				releasedValueType(named: "Gadget"),
			],
			showing: #"""
			let gizmo = walk.passed(Gizmo())
			walk.show("Screen.mock with gizmo", Screen.mock(gizmo: gizmo))
			"""#,
			printed: #"""
			Screen.mock with gizmo = Screen#1
			Screen#1: gizmo=Gizmo passed settingsBuilder=builder gadget=Gadget#1
			Screen#1.settingsBuilder() = Settings#1
			Settings#1: gizmo=builder
			Settings#1.gizmo() = Widget#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each of seven types builds the next three, and `T4` builds them by `SendableInstantiator`s. The route closes a loop on
	/// `T4` and one on `T2`, which `T4`’s builders run through.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachTypeOnTheRoute_whenOneOfSevenTypesInALoopBuildsBySendableBuilders() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Hub", attribute: "generateMock: true", declarations: ["@Forwarded public let id: String", "@Instantiated public let t0Builder: Instantiator<T0>"]),
				releasedValueType(named: "T0", declarations: ["@Instantiated public let t1Builder: Instantiator<T1>", "@Instantiated public let t2Builder: Instantiator<T2>", "@Instantiated public let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "T1", declarations: ["@Instantiated public let t2Builder: Instantiator<T2>", "@Instantiated public let t3Builder: Instantiator<T3>", "@Instantiated public let t4Builder: Instantiator<T4>"]),
				releasedValueType(named: "T2", declarations: ["@Instantiated public let t3Builder: Instantiator<T3>", "@Instantiated public let t4Builder: Instantiator<T4>", "@Instantiated public let t5Builder: Instantiator<T5>"]),
				releasedValueType(named: "T3", declarations: ["@Instantiated public let t4Builder: Instantiator<T4>", "@Instantiated public let t5Builder: Instantiator<T5>", "@Instantiated public let t6Builder: Instantiator<T6>"]),
				releasedValueType(named: "T4", declarations: ["@Instantiated public let t5Builder: SendableInstantiator<T5>", "@Instantiated public let t6Builder: SendableInstantiator<T6>", "@Instantiated public let t0Builder: SendableInstantiator<T0>"]),
				releasedValueType(named: "T5", declarations: ["@Instantiated public let t6Builder: Instantiator<T6>", "@Instantiated public let t0Builder: Instantiator<T0>", "@Instantiated public let t1Builder: Instantiator<T1>"]),
				releasedValueType(named: "T6", declarations: ["@Instantiated public let t0Builder: Instantiator<T0>", "@Instantiated public let t1Builder: Instantiator<T1>", "@Instantiated public let t2Builder: Instantiator<T2>"]),
			],
			showing: #"""
			let t4 = Hub.mock(id: "hub").t0Builder.instantiate().t1Builder.instantiate().t4Builder.instantiate()
			let t2 = t4.t5Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate()
			let t4Again = t2.t4Builder.instantiate()
			print(type(of: t4), type(of: t2), type(of: t4Again), type(of: t4Again.t5Builder.instantiate().t6Builder.instantiate().t2Builder.instantiate()))
			"""#,
			printed: #"""
			T4 T2 T4 T2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
