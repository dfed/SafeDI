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

/// What a root builds where builders in a loop receive or rebuild one another.
/// Each test compiles its types with their generated code, walks what the root or the mock builds, and compares the
/// print with the one the code of published SafeDI 2.4.6 gave for the same types, which the test spells out
/// (`expectReleasedValues`). None reads how the generator writes its code, so all hold for any generator that builds the
/// same values. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and these tests judge nothing.
struct SafeDIToolLoopReleasedValueTests: ~Copyable {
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

	/// `A` and `B` each receive the other’s `SendableInstantiator`, and are built from the root and from its mock.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValuesFromRootAndMock_whenTwoSendableBuildersReceiveEachOther() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true, generateMock: true", declarations: ["@Instantiated let aBuilder: SendableInstantiator<A>", "@Instantiated let bBuilder: SendableInstantiator<B>"]),
				releasedValueType(named: "A", conformances: ", Sendable", declarations: ["@Received let bBuilder: SendableInstantiator<B>"]),
				releasedValueType(named: "B", conformances: ", Sendable", declarations: ["@Received let aBuilder: SendableInstantiator<A>"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: aBuilder=builder bBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: bBuilder=builder
			A#1.bBuilder() = B#1
			B#1: aBuilder=builder
			B#1.aBuilder() = A#2
			A#2: bBuilder=builder
			Root#1.bBuilder() = B#2
			B#2: aBuilder=builder
			B#2.aBuilder() = A#3
			A#3: bBuilder=builder
			A#3.bBuilder() = B#3
			B#3: aBuilder=builder
			Root.mock() = Root#2
			Root#2: aBuilder=builder bBuilder=builder
			Root#2.aBuilder() = A#4
			A#4: bBuilder=builder
			A#4.bBuilder() = B#4
			B#4: aBuilder=builder
			B#4.aBuilder() = A#5
			A#5: bBuilder=builder
			Root#2.bBuilder() = B#5
			B#5: aBuilder=builder
			B#5.aBuilder() = A#6
			A#6: bBuilder=builder
			A#6.bBuilder() = B#6
			B#6: aBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `First` and `Second` each declare the loop of `A` and `B` and a router, spelled `any Routing` and `Routing`. Every `B` of a
	/// parent’s loop holds that parent’s router, also a `B` that an `A` builds.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachParentsRouterRoundItsLoop_whenTwoParentsDeclareTheLoopAndSpellTheRouterApart() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				"public protocol Routing {}",
				releasedValueType(named: "LiveRouter", conformances: ", Routing"),
				releasedValueType(named: "First", declarations: ["@Instantiated(fulfilledByType: \"LiveRouter\") let router: any Routing", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated(fulfilledByType: \"LiveRouter\") let router: Routing", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "A", declarations: ["@Received let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "B", declarations: ["@Received let aBuilder: Instantiator<A>", "@Received let router: any Routing"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: first=First#1 second=Second#1
			First#1: router=LiveRouter#1 aBuilder=builder bBuilder=builder
			First#1.aBuilder() = A#1
			A#1: bBuilder=builder
			A#1.bBuilder() = B#1
			B#1: aBuilder=builder router=LiveRouter#1
			B#1.aBuilder() = A#2
			A#2: bBuilder=builder
			First#1.bBuilder() = B#2
			B#2: aBuilder=builder router=LiveRouter#1
			B#2.aBuilder() = A#3
			A#3: bBuilder=builder
			A#3.bBuilder() = B#3
			B#3: aBuilder=builder router=LiveRouter#1
			Second#1: router=LiveRouter#2 aBuilder=builder bBuilder=builder
			Second#1.aBuilder() = A#4
			A#4: bBuilder=builder
			A#4.bBuilder() = B#4
			B#4: aBuilder=builder router=LiveRouter#2
			B#4.aBuilder() = A#5
			A#5: bBuilder=builder
			Second#1.bBuilder() = B#5
			B#5: aBuilder=builder router=LiveRouter#2
			B#5.aBuilder() = A#6
			A#6: bBuilder=builder
			A#6.bBuilder() = B#6
			B#6: aBuilder=builder router=LiveRouter#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `A` receives `bBuilder`, `B`’s child `E` receives `dBuilder`, and `D` receives `aBuilder`, so the ring runs through what `B`
	/// builds.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenRingOfBuildersRunsThroughAMembersTree() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let dBuilder: Instantiator<D>"]),
				releasedValueType(named: "A", declarations: ["@Received let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "B", declarations: ["@Instantiated let e: E"]),
				releasedValueType(named: "E", declarations: ["@Received let dBuilder: Instantiator<D>"]),
				releasedValueType(named: "D", declarations: ["@Received let aBuilder: Instantiator<A>"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: aBuilder=builder bBuilder=builder dBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: bBuilder=builder
			A#1.bBuilder() = B#1
			B#1: e=E#1
			E#1: dBuilder=builder
			E#1.dBuilder() = D#1
			D#1: aBuilder=builder
			D#1.aBuilder() = A#2
			A#2: bBuilder=builder
			Root#1.bBuilder() = B#2
			B#2: e=E#2
			E#2: dBuilder=builder
			E#2.dBuilder() = D#2
			D#2: aBuilder=builder
			D#2.aBuilder() = A#3
			A#3: bBuilder=builder
			A#3.bBuilder() = B#3
			B#3: e=E#3
			E#3: dBuilder=builder
			Root#1.dBuilder() = D#3
			D#3: aBuilder=builder
			D#3.aBuilder() = A#4
			A#4: bBuilder=builder
			A#4.bBuilder() = B#4
			B#4: e=E#4
			E#4: dBuilder=builder
			E#4.dBuilder() = D#4
			D#4: aBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `A` declares a `bBuilder` of its own, which hides the root’s from the types beneath `A`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenAMemberDeclaresTheBuilderTheRootDeclaresToo() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "A", declarations: ["@Instantiated let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "B", declarations: ["@Received let aBuilder: Instantiator<A>"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: aBuilder=builder bBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: bBuilder=builder
			A#1.bBuilder() = B#1
			B#1: aBuilder=builder
			B#1.aBuilder() = A#2
			A#2: bBuilder=builder
			A#2.bBuilder() = B#2
			B#2: aBuilder=builder
			B#2.aBuilder() = A#3
			A#3: bBuilder=builder
			Root#1.bBuilder() = B#3
			B#3: aBuilder=builder
			B#3.aBuilder() = A#4
			A#4: bBuilder=builder
			A#4.bBuilder() = B#4
			B#4: aBuilder=builder
			B#4.aBuilder() = A#5
			A#5: bBuilder=builder
			A#5.bBuilder() = B#5
			B#5: aBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `B` receives `otherBuilder`, which `Holder` declares as a rename of `aBuilder`, and `A` receives `bBuilder`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenAMemberReceivesARenameOfItsSiblingsBuilder() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let holder: Holder"]),
				releasedValueType(named: "Holder", declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self) let otherBuilder: Instantiator<A>"]),
				releasedValueType(named: "A", declarations: ["@Received let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "B", declarations: ["@Received let otherBuilder: Instantiator<A>"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: holder=Holder#1
			Holder#1: aBuilder=builder bBuilder=builder otherBuilder=builder
			Holder#1.aBuilder() = A#1
			A#1: bBuilder=builder
			A#1.bBuilder() = B#1
			B#1: otherBuilder=builder
			B#1.otherBuilder() = A#2
			A#2: bBuilder=builder
			A#2.bBuilder() = B#2
			B#2: otherBuilder=builder
			B#2.otherBuilder() = A#3
			A#3: bBuilder=builder
			Holder#1.bBuilder() = B#3
			B#3: otherBuilder=builder
			B#3.otherBuilder() = A#4
			A#4: bBuilder=builder
			A#4.bBuilder() = B#4
			B#4: otherBuilder=builder
			B#4.otherBuilder() = A#5
			A#5: bBuilder=builder
			A#5.bBuilder() = B#5
			B#5: otherBuilder=builder
			Holder#1.otherBuilder() = A#6
			A#6: bBuilder=builder
			A#6.bBuilder() = B#6
			B#6: otherBuilder=builder
			B#6.otherBuilder() = A#7
			A#7: bBuilder=builder
			A#7.bBuilder() = B#7
			B#7: otherBuilder=builder
			B#7.otherBuilder() = A#8
			A#8: bBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `A` receives `bBuilder`, `B` builds `C`, and `C` declares `aBuilder` again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenTheWayBackToAMemberRunsThroughATypeThatDeclaresItAgain() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "A", declarations: ["@Received let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "B", declarations: ["@Instantiated let cBuilder: Instantiator<C>"]),
				releasedValueType(named: "C", declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: aBuilder=builder bBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: bBuilder=builder
			A#1.bBuilder() = B#1
			B#1: cBuilder=builder
			B#1.cBuilder() = C#1
			C#1: aBuilder=builder
			C#1.aBuilder() = A#2
			A#2: bBuilder=builder
			A#2.bBuilder() = B#2
			B#2: cBuilder=builder
			B#2.cBuilder() = C#2
			C#2: aBuilder=builder
			C#2.aBuilder() = A#3
			A#3: bBuilder=builder
			Root#1.bBuilder() = B#3
			B#3: cBuilder=builder
			B#3.cBuilder() = C#3
			C#3: aBuilder=builder
			C#3.aBuilder() = A#4
			A#4: bBuilder=builder
			A#4.bBuilder() = B#4
			B#4: cBuilder=builder
			B#4.cBuilder() = C#4
			C#4: aBuilder=builder
			C#4.aBuilder() = A#5
			A#5: bBuilder=builder
			A#5.bBuilder() = B#5
			B#5: cBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each of four builders receives the next.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenFourBuildersReceiveOneAnotherInARing() async throws {
		try await expectReleasedValues(
			of: Self.ringFixture(memberCount: 4),
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: m0Builder=builder m1Builder=builder m2Builder=builder m3Builder=builder
			Root#1.m0Builder() = M0#1
			M0#1: m1Builder=builder
			M0#1.m1Builder() = M1#1
			M1#1: m2Builder=builder
			M1#1.m2Builder() = M2#1
			M2#1: m3Builder=builder
			M2#1.m3Builder() = M3#1
			M3#1: m0Builder=builder
			M3#1.m0Builder() = M0#2
			M0#2: m1Builder=builder
			Root#1.m1Builder() = M1#2
			M1#2: m2Builder=builder
			M1#2.m2Builder() = M2#2
			M2#2: m3Builder=builder
			M2#2.m3Builder() = M3#2
			M3#2: m0Builder=builder
			M3#2.m0Builder() = M0#3
			M0#3: m1Builder=builder
			M0#3.m1Builder() = M1#3
			M1#3: m2Builder=builder
			Root#1.m2Builder() = M2#3
			M2#3: m3Builder=builder
			M2#3.m3Builder() = M3#3
			M3#3: m0Builder=builder
			M3#3.m0Builder() = M0#4
			M0#4: m1Builder=builder
			M0#4.m1Builder() = M1#4
			M1#4: m2Builder=builder
			M1#4.m2Builder() = M2#4
			M2#4: m3Builder=builder
			Root#1.m3Builder() = M3#4
			M3#4: m0Builder=builder
			M3#4.m0Builder() = M0#5
			M0#5: m1Builder=builder
			M0#5.m1Builder() = M1#5
			M1#5: m2Builder=builder
			M1#5.m2Builder() = M2#5
			M2#5: m3Builder=builder
			M2#5.m3Builder() = M3#5
			M3#5: m0Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The code of a ring of builders grows with its members, not with the routes round it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_growsWithTheRing_whenRingOfBuildersGrows() async throws {
		var lineCounts = [Int]()
		for memberCount in [4, 8, 16] {
			let output = try await executeSafeDIToolTest(
				swiftFileContent: Self.ringFixture(memberCount: memberCount),
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
			let code = try #require(output.generatedFiles?["Root+SafeDI.swift"])
			lineCounts.append(code.split(separator: "\n").count)
		}

		// Twice as many more of them add at most twice as many more lines.
		#expect(lineCounts[2] - lineCounts[1] <= 2 * (lineCounts[1] - lineCounts[0]), "\(lineCounts)")
	}

	/// `Root` holds a `B` and `X` a `SendableLazilyInstantiated<B>`, and the `C` that `B` builds holds one too, which closes the
	/// loop. No lazy value is shared between two holders.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenSendableLazyValueClosesALoopThatAConstantAlsoOpens() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let b: B", "@Instantiated let x: X"]),
				releasedValueType(named: "X", declarations: ["@Instantiated let b: SendableLazilyInstantiated<B>"]),
				releasedValueType(named: "B", conformances: ", Sendable", declarations: ["@Instantiated let cBuilder: SendableInstantiator<C>"]),
				releasedValueType(named: "C", conformances: ", Sendable", declarations: ["@Instantiated let b: SendableLazilyInstantiated<B>"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: b=B#1 x=X#1
			B#1: cBuilder=builder
			B#1.cBuilder() = C#1
			C#1: b=lazy#1
			X#1: b=lazy#2
			lazy#1.instance = B#2
			B#2: cBuilder=builder
			B#2.cBuilder() = C#2
			C#2: b=lazy#3
			lazy#2.instance = B#3
			B#3: cBuilder=builder
			B#3.cBuilder() = C#3
			C#3: b=lazy#4
			lazy#3.instance = B#4
			B#4: cBuilder=builder
			lazy#4.instance = B#5
			B#5: cBuilder=builder
			B#5.cBuilder() = C#4
			C#4: b=lazy#5
			lazy#5.instance = B#6
			B#6: cBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Second` builds `model` as a constant and `First` as a `SendableLazilyInstantiated`. In either, `Screen` holds the model
	/// and theme of the parent that built it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesEachModelWithItsScreen_whenLoopBuildsTheModelAsAConstantAndAsASendableLazyValue() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", conformances: ", Sendable", declarations: ["@Instantiated let secondBuilder: SendableInstantiator<Second>", "@Instantiated let firstBuilder: SendableInstantiator<First>"]),
				releasedValueType(named: "First", conformances: ", Sendable", declarations: ["@Instantiated let theme: Theme", "@Instantiated let screen: Screen", "@Instantiated let model: SendableLazilyInstantiated<Model>"]),
				releasedValueType(named: "Second", conformances: ", Sendable", declarations: ["@Instantiated let theme: Theme", "@Instantiated let model: Model", "@Instantiated let screen: Screen"]),
				releasedValueType(named: "Model", conformances: ", Sendable", declarations: ["@Received let theme: Theme", "@Instantiated let secondBuilder: SendableInstantiator<Second>"]),
				releasedValueType(named: "Theme", conformances: ", Sendable"),
				releasedValueType(named: "Screen", conformances: ", Sendable", declarations: ["@Received let model: Model"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: secondBuilder=builder firstBuilder=builder
			Root#1.secondBuilder() = Second#1
			Second#1: theme=Theme#1 model=Model#1 screen=Screen#1
			Model#1: theme=Theme#1 secondBuilder=builder
			Model#1.secondBuilder() = Second#2
			Second#2: theme=Theme#2 model=Model#2 screen=Screen#2
			Model#2: theme=Theme#2 secondBuilder=builder
			Model#2.secondBuilder() = Second#3
			Second#3: theme=Theme#3 model=Model#3 screen=Screen#3
			Model#3: theme=Theme#3 secondBuilder=builder
			Screen#3: model=Model#3
			Screen#2: model=Model#2
			Screen#1: model=Model#1
			Root#1.firstBuilder() = First#1
			First#1: theme=Theme#4 screen=Screen#4 model=lazy#1
			Screen#4: model=Model#4
			Model#4: theme=Theme#4 secondBuilder=builder
			Model#4.secondBuilder() = Second#4
			Second#4: theme=Theme#5 model=Model#5 screen=Screen#5
			Model#5: theme=Theme#5 secondBuilder=builder
			Model#5.secondBuilder() = Second#5
			Second#5: theme=Theme#6 model=Model#6 screen=Screen#6
			Model#6: theme=Theme#6 secondBuilder=builder
			Screen#6: model=Model#6
			Screen#5: model=Model#5
			lazy#1.instance = Model#4
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The loop’s `screenBuilder` is made by a function of its own, and the root holds a second builder whose label spells that function’s name.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesBothBuilders_whenRootsOtherBuilderHasTheNameOfTheFunctionThatMakesTheLoopsBuilder() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Session"),
				releasedValueType(named: "Other"),
				releasedValueType(named: "Screen", declarations: ["@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
				releasedValueType(named: "Detail", declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
				releasedValueType(named: "Step", declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let make_screenBuilder: Instantiator<Other>"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: session=Session#1 screenBuilder=builder make_screenBuilder=builder
			Root#1.screenBuilder() = Screen#1
			Screen#1: session=Session#1 stepBuilder=builder detail=Detail#1
			Screen#1.stepBuilder() = Step#1
			Step#1: session=Session#2 screenBuilder=builder
			Step#1.screenBuilder() = Screen#2
			Screen#2: session=Session#2 stepBuilder=builder detail=Detail#2
			Detail#2: screenBuilder=builder
			Detail#2.screenBuilder() = Screen#3
			Screen#3: session=Session#2 stepBuilder=builder detail=Detail#3
			Detail#3: screenBuilder=builder
			Detail#1: screenBuilder=builder
			Detail#1.screenBuilder() = Screen#4
			Screen#4: session=Session#1 stepBuilder=builder detail=Detail#4
			Screen#4.stepBuilder() = Step#2
			Step#2: session=Session#3 screenBuilder=builder
			Step#2.screenBuilder() = Screen#5
			Screen#5: session=Session#3 stepBuilder=builder detail=Detail#5
			Detail#5: screenBuilder=builder
			Detail#4: screenBuilder=builder
			Root#1.make_screenBuilder() = Other#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `memberCount` types, each receiving the next one's builder and the last the first's, all declared by `Root`.
	private static func ringFixture(memberCount: Int) -> [String] {
		(0..<memberCount).map { member in
			let next = (member + 1) % memberCount
			return releasedValueType(named: "M\(member)", declarations: ["@Received let m\(next)Builder: Instantiator<M\(next)>"])
		} + [releasedValueType(named: "Root", attribute: "isRoot: true", declarations: (0..<memberCount).map { "@Instantiated let m\($0)Builder: Instantiator<M\($0)>" })]
	}
}
