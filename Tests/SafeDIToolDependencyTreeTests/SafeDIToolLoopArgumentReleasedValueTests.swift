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

/// Which declaration’s value a type in a loop holds, when the calls that build it have a value, a lazy value or nothing to
/// hand it.
/// Each test compiles its types with their generated code, walks what the root or the mock builds, and compares the
/// print with the one the code of published SafeDI 2.4.6 gave for the same types, which the test spells out
/// (`expectReleasedValues`). None reads how the generator writes its code, so all hold for any generator that builds the
/// same values. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and these tests judge nothing.
struct SafeDIToolLoopArgumentReleasedValueTests: ~Copyable {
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

	/// `Leaf` receives `theme` only if available and builds itself again. Its one parent declares the theme
	/// lazily, and every `Leaf` holds that wrapper’s instance.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheLazyValueRoundTheLoop_whenTheOnlyParentDeclaresItLazily() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let second: Second"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated let theme: LazilyInstantiated<Theme>", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let theme: Theme?", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: second=Second#1
			Second#1: theme=lazy#1 leafBuilder=builder
			Second#1.leafBuilder() = Leaf#1
			Leaf#1: theme=Theme#1 leafBuilder=builder
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: theme=Theme#1 leafBuilder=builder
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: theme=Theme#1 leafBuilder=builder
			lazy#1.instance = Theme#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` receives `theme` only if available and builds itself again. Its one parent declares no theme.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNil_whenTheOnlyParentDeclaresNothing() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let third: Third"]),
				releasedValueType(named: "Third", declarations: ["@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let theme: Theme?", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: third=Third#1
			Third#1: leafBuilder=builder
			Third#1.leafBuilder() = Leaf#1
			Leaf#1: theme=nil leafBuilder=builder
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: theme=nil leafBuilder=builder
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: theme=nil leafBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Second` declares the theme lazily and `Third` none; `MidA` and `MidB`, which read no theme, build `Leaf` beneath them.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachBranchItsOwn_whenLazyValueAndNothingMeetBeneathTwoTypesThatPassThemOn() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let second: Second", "@Instantiated let third: Third"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated let theme: LazilyInstantiated<Theme>", "@Instantiated let midA: MidA"]),
				releasedValueType(named: "Third", declarations: ["@Instantiated let midB: MidB"]),
				releasedValueType(named: "MidA", declarations: ["@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "MidB", declarations: ["@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let theme: Theme?"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: second=Second#1 third=Third#1
			Second#1: theme=lazy#1 midA=MidA#1
			MidA#1: leafBuilder=builder
			MidA#1.leafBuilder() = Leaf#1
			Leaf#1: theme=Theme#1
			Third#1: midB=MidB#1
			MidB#1: leafBuilder=builder
			MidB#1.leafBuilder() = Leaf#2
			Leaf#2: theme=nil
			lazy#1.instance = Theme#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` receives `theme` only if available and builds itself again. One of 21 parents declares the theme
	/// lazily: the first, the middle or the last.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [0, 10, 20])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheLazyValueToOneBranchOnly_whenTwentyOtherParentsDeclareNothing(wrapperIndex: Int) async throws {
		try await expectReleasedValues(
			of: Self.twentyOneParentsFixture(wrapperIndex: wrapperIndex),
			showing: #"""
			func themes(of builders: [Instantiator<Leaf>]) -> String {
			    builders.map { $0.instantiate().theme.map { "\(type(of: $0))" } ?? "nil" }.joined(separator: " ")
			}
			let root = Root()
			let builders = [root.parent0.leafBuilder, root.parent1.leafBuilder, root.parent2.leafBuilder, root.parent3.leafBuilder, root.parent4.leafBuilder, root.parent5.leafBuilder, root.parent6.leafBuilder, root.parent7.leafBuilder, root.parent8.leafBuilder, root.parent9.leafBuilder, root.parent10.leafBuilder, root.parent11.leafBuilder, root.parent12.leafBuilder, root.parent13.leafBuilder, root.parent14.leafBuilder, root.parent15.leafBuilder, root.parent16.leafBuilder, root.parent17.leafBuilder, root.parent18.leafBuilder, root.parent19.leafBuilder, root.parent20.leafBuilder]
			print("first leaf: \(themes(of: builders))")
			print("second leaf: \(themes(of: builders.map { $0.instantiate().leafBuilder }))")
			"""#,
			printed: #"""
			first leaf: \#(((0...20).map { $0 == wrapperIndex ? "Theme" : "nil" }).joined(separator: " "))
			second leaf: \#(((0...20).map { $0 == wrapperIndex ? "Theme" : "nil" }).joined(separator: " "))
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` receives `theme` only if available and builds itself again. `First` declares the theme as a
	/// value and `Second` lazily.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachBranchItsOwn_whenOneParentDeclaresTheValueAndAnotherALazyValue() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				releasedValueType(named: "First", declarations: ["@Instantiated let theme: Theme", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated let theme: LazilyInstantiated<Theme>", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let theme: Theme?", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: first=First#1 second=Second#1
			First#1: theme=Theme#1 leafBuilder=builder
			First#1.leafBuilder() = Leaf#1
			Leaf#1: theme=Theme#1 leafBuilder=builder
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: theme=Theme#1 leafBuilder=builder
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: theme=Theme#1 leafBuilder=builder
			Second#1: theme=lazy#1 leafBuilder=builder
			Second#1.leafBuilder() = Leaf#4
			Leaf#4: theme=Theme#2 leafBuilder=builder
			Leaf#4.leafBuilder() = Leaf#5
			Leaf#5: theme=Theme#2 leafBuilder=builder
			Leaf#5.leafBuilder() = Leaf#6
			Leaf#6: theme=Theme#2 leafBuilder=builder
			lazy#1.instance = Theme#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` receives `theme` only if available and is in no loop. `First` declares the theme as a value and `Second` lazily.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheInstanceOfTheLazyValue_whenReaderOutsideALoopIsBuiltBesideAValueAndALazyValue() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				releasedValueType(named: "First", declarations: ["@Instantiated let theme: Theme", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated let theme: LazilyInstantiated<Theme>", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let theme: Theme?"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: first=First#1 second=Second#1
			First#1: theme=Theme#1 leafBuilder=builder
			First#1.leafBuilder() = Leaf#1
			Leaf#1: theme=Theme#1
			Second#1: theme=lazy#1 leafBuilder=builder
			Second#1.leafBuilder() = Leaf#2
			Leaf#2: theme=Theme#2
			lazy#1.instance = Theme#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` receives `theme` only if available and builds itself again. Its child `Sub` receives
	/// the lazy wrapper of the same label. `Second` declares the theme lazily and `Third` declares none.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsValueAndLazyValueOfOneDeclaration_whenATypeAndItsChildReceiveItInTwoForms() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let second: Second", "@Instantiated let third: Third"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated let theme: LazilyInstantiated<Theme>", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Third", declarations: ["@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let theme: Theme?", "@Instantiated let sub: Sub", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Sub", declarations: ["@Received(onlyIfAvailable: true) let theme: LazilyInstantiated<Theme>?"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: second=Second#1 third=Third#1
			Second#1: theme=lazy#1 leafBuilder=builder
			Second#1.leafBuilder() = Leaf#1
			Leaf#1: theme=Theme#1 sub=Sub#1 leafBuilder=builder
			Sub#1: theme=lazy#1
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: theme=Theme#1 sub=Sub#2 leafBuilder=builder
			Sub#2: theme=lazy#1
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: theme=Theme#1 sub=Sub#3 leafBuilder=builder
			Sub#3: theme=lazy#1
			Third#1: leafBuilder=builder
			Third#1.leafBuilder() = Leaf#4
			Leaf#4: theme=nil sub=Sub#4 leafBuilder=builder
			Sub#4: theme=nil
			Leaf#4.leafBuilder() = Leaf#5
			Leaf#5: theme=nil sub=Sub#5 leafBuilder=builder
			Sub#5: theme=nil
			Leaf#5.leafBuilder() = Leaf#6
			Leaf#6: theme=nil sub=Sub#6 leafBuilder=builder
			Sub#6: theme=nil
			lazy#1.instance = Theme#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Toolbar`, inside `A`, receives `theme`, which `Root` declares and `B` declares again before it builds `A`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheNearestValue_whenAConstantInALoopReceivesAValueDeclaredAgainInTheLoop() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let theme: Theme", "@Instantiated let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "A", declarations: ["@Instantiated let toolbar: Toolbar", "@Instantiated let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "B", declarations: ["@Instantiated let theme: Theme", "@Instantiated let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "Toolbar", declarations: ["@Received let theme: Theme"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: theme=Theme#1 aBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: toolbar=Toolbar#1 bBuilder=builder
			Toolbar#1: theme=Theme#1
			A#1.bBuilder() = B#1
			B#1: theme=Theme#2 aBuilder=builder
			B#1.aBuilder() = A#2
			A#2: toolbar=Toolbar#2 bBuilder=builder
			Toolbar#2: theme=Theme#2
			A#2.bBuilder() = B#2
			B#2: theme=Theme#3 aBuilder=builder
			B#2.aBuilder() = A#3
			A#3: toolbar=Toolbar#3 bBuilder=builder
			Toolbar#3: theme=Theme#3
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As above, with both themes declared lazily.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheNearestLazyValue_whenAConstantInALoopReceivesTheValueOfALazyDeclaration() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let theme: LazilyInstantiated<Theme>", "@Instantiated let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "A", declarations: ["@Instantiated let toolbar: Toolbar", "@Instantiated let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "B", declarations: ["@Instantiated let theme: LazilyInstantiated<Theme>", "@Instantiated let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "Toolbar", declarations: ["@Received let theme: Theme"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: theme=lazy#1 aBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: toolbar=Toolbar#1 bBuilder=builder
			Toolbar#1: theme=Theme#1
			A#1.bBuilder() = B#1
			B#1: theme=lazy#2 aBuilder=builder
			B#1.aBuilder() = A#2
			A#2: toolbar=Toolbar#2 bBuilder=builder
			Toolbar#2: theme=Theme#2
			A#2.bBuilder() = B#2
			B#2: theme=lazy#3 aBuilder=builder
			B#2.aBuilder() = A#3
			A#3: toolbar=Toolbar#3 bBuilder=builder
			Toolbar#3: theme=Theme#3
			lazy#1.instance = Theme#1
			lazy#2.instance = Theme#2
			lazy#3.instance = Theme#3
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `T3` receives the session by value, which `Root` and `T0` each declare lazily.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheNearestLazyValue_whenATypeABuilderInALoopBuildsReceivesItsValue() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let session: LazilyInstantiated<Session>", "@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "T3", declarations: ["@Received let session: Session", "@Instantiated let t0Builder: Instantiator<T0>"]),
				releasedValueType(named: "T0", declarations: ["@Instantiated let session: LazilyInstantiated<Session>", "@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "Session"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: session=lazy#1 t3Builder=builder
			Root#1.t3Builder() = T3#1
			T3#1: session=Session#1 t0Builder=builder
			T3#1.t0Builder() = T0#1
			T0#1: session=lazy#2 t3Builder=builder
			T0#1.t3Builder() = T3#2
			T3#2: session=Session#2 t0Builder=builder
			T3#2.t0Builder() = T0#2
			T0#2: session=lazy#3 t3Builder=builder
			T0#2.t3Builder() = T3#3
			T3#3: session=Session#3 t0Builder=builder
			lazy#1.instance = Session#1
			lazy#2.instance = Session#2
			lazy#3.instance = Session#3
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `D`, built by a builder inside `A`, receives `x` by value, which `Root` and `Mid` each declare lazily.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheNearestLazyValue_whenABuilderInsideTheLoopBuildsTheReader() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let x: LazilyInstantiated<X>", "@Instantiated let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "A", declarations: ["@Instantiated let midBuilder: Instantiator<Mid>", "@Instantiated let dBuilder: Instantiator<D>"]),
				releasedValueType(named: "Mid", declarations: ["@Instantiated let x: LazilyInstantiated<X>", "@Instantiated let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "D", declarations: ["@Received let x: X"]),
				releasedValueType(named: "X"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: x=lazy#1 aBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: midBuilder=builder dBuilder=builder
			A#1.midBuilder() = Mid#1
			Mid#1: x=lazy#2 aBuilder=builder
			Mid#1.aBuilder() = A#2
			A#2: midBuilder=builder dBuilder=builder
			A#2.midBuilder() = Mid#2
			Mid#2: x=lazy#3 aBuilder=builder
			Mid#2.aBuilder() = A#3
			A#3: midBuilder=builder dBuilder=builder
			A#3.dBuilder() = D#1
			D#1: x=X#1
			A#2.dBuilder() = D#2
			D#2: x=X#2
			A#1.dBuilder() = D#3
			D#3: x=X#3
			lazy#1.instance = X#3
			lazy#2.instance = X#2
			lazy#3.instance = X#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Ring0` receives `zeta` and its `Leaf` receives `alpha`, both only if available, and `Ring1` builds `Ring0` again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBothLabelsOnEveryLap_whenTheLoopsOtherTypeDeclaresNeither() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let entry0: Entry0"]),
				releasedValueType(named: "Entry0", declarations: ["@Instantiated let alpha: Alpha", "@Instantiated let zeta: Zeta", "@Instantiated let ring0Builder: Instantiator<Ring0>"]),
				releasedValueType(named: "Ring0", declarations: ["@Received(onlyIfAvailable: true) let zeta: Zeta?", "@Instantiated let leaf: Leaf", "@Instantiated let ring1Builder: Instantiator<Ring1>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let alpha: Alpha?"]),
				releasedValueType(named: "Ring1", declarations: ["@Instantiated let ring0Builder: Instantiator<Ring0>"]),
				releasedValueType(named: "Alpha"),
				releasedValueType(named: "Zeta"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: entry0=Entry0#1
			Entry0#1: alpha=Alpha#1 zeta=Zeta#1 ring0Builder=builder
			Entry0#1.ring0Builder() = Ring0#1
			Ring0#1: zeta=Zeta#1 leaf=Leaf#1 ring1Builder=builder
			Leaf#1: alpha=Alpha#1
			Ring0#1.ring1Builder() = Ring1#1
			Ring1#1: ring0Builder=builder
			Ring1#1.ring0Builder() = Ring0#2
			Ring0#2: zeta=Zeta#1 leaf=Leaf#2 ring1Builder=builder
			Leaf#2: alpha=Alpha#1
			Ring0#2.ring1Builder() = Ring1#2
			Ring1#2: ring0Builder=builder
			Ring1#2.ring0Builder() = Ring0#3
			Ring0#3: zeta=Zeta#1 leaf=Leaf#3 ring1Builder=builder
			Leaf#3: alpha=Alpha#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Root` and `T0` each declare a logger that itself receives `t3Builder`, so no `T3` of theirs can hold it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNilForAValueBuiltAfterItsReader_whenLoopDeclaresTheLoggerAfterTheBuilderItReceives() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let session: Session", "@Instantiated let logger: Logger", "@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "T3", declarations: ["@Received(onlyIfAvailable: true) let session: Session?", "@Received(fulfilledByDependencyNamed: \"session\", ofType: Session.self, onlyIfAvailable: true) let aliasedSession: Session?", "@Received(onlyIfAvailable: true) let logger: Logger?", "@Instantiated let t0Builder: Instantiator<T0>", "@Instantiated let t4Builder: Instantiator<T4>"]),
				releasedValueType(named: "T0", declarations: ["@Instantiated let session: Session", "@Instantiated let logger: Logger", "@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "T4", declarations: ["@Instantiated let t5: T5"]),
				releasedValueType(named: "T5", declarations: ["@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "Session"),
				releasedValueType(named: "Logger", declarations: ["@Received(onlyIfAvailable: true) let t3Builder: Instantiator<T3>?"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: session=Session#1 logger=Logger#1 t3Builder=builder
			Logger#1: t3Builder=builder
			Logger#1.t3Builder() = T3#1
			T3#1: session=Session#1 aliasedSession=Session#1 logger=nil t0Builder=builder t4Builder=builder
			T3#1.t0Builder() = T0#1
			T0#1: session=Session#2 logger=Logger#2 t3Builder=builder
			Logger#2: t3Builder=builder
			T0#1.t3Builder() = T3#2
			T3#2: session=Session#2 aliasedSession=Session#2 logger=nil t0Builder=builder t4Builder=builder
			T3#2.t4Builder() = T4#1
			T4#1: t5=T5#1
			T5#1: t3Builder=builder
			T5#1.t3Builder() = T3#3
			T3#3: session=Session#2 aliasedSession=Session#2 logger=nil t0Builder=builder t4Builder=builder
			T3#1.t4Builder() = T4#2
			T4#2: t5=T5#2
			T5#2: t3Builder=builder
			T5#2.t3Builder() = T3#4
			T3#4: session=Session#1 aliasedSession=Session#1 logger=nil t0Builder=builder t4Builder=builder
			T3#4.t0Builder() = T0#2
			T0#2: session=Session#3 logger=Logger#3 t3Builder=builder
			Logger#3: t3Builder=builder
			T0#2.t3Builder() = T3#5
			T3#5: session=Session#3 aliasedSession=Session#3 logger=nil t0Builder=builder t4Builder=builder
			Root#1.t3Builder() = T3#6
			T3#6: session=Session#1 aliasedSession=Session#1 logger=nil t0Builder=builder t4Builder=builder
			T3#6.t0Builder() = T0#3
			T0#3: session=Session#4 logger=Logger#4 t3Builder=builder
			Logger#4: t3Builder=builder
			Logger#4.t3Builder() = T3#7
			T3#7: session=Session#4 aliasedSession=Session#4 logger=nil t0Builder=builder t4Builder=builder
			T3#7.t4Builder() = T4#3
			T4#3: t5=T5#3
			T5#3: t3Builder=builder
			T5#3.t3Builder() = T3#8
			T3#8: session=Session#4 aliasedSession=Session#4 logger=nil t0Builder=builder t4Builder=builder
			T0#3.t3Builder() = T3#9
			T3#9: session=Session#4 aliasedSession=Session#4 logger=nil t0Builder=builder t4Builder=builder
			T3#9.t4Builder() = T4#4
			T4#4: t5=T5#4
			T5#4: t3Builder=builder
			T5#4.t3Builder() = T3#10
			T3#10: session=Session#4 aliasedSession=Session#4 logger=nil t0Builder=builder t4Builder=builder
			T3#6.t4Builder() = T4#5
			T4#5: t5=T5#5
			T5#5: t3Builder=builder
			T5#5.t3Builder() = T3#11
			T3#11: session=Session#1 aliasedSession=Session#1 logger=nil t0Builder=builder t4Builder=builder
			T3#11.t0Builder() = T0#4
			T0#4: session=Session#5 logger=Logger#5 t3Builder=builder
			Logger#5: t3Builder=builder
			Logger#5.t3Builder() = T3#12
			T3#12: session=Session#5 aliasedSession=Session#5 logger=nil t0Builder=builder t4Builder=builder
			T0#4.t3Builder() = T3#13
			T3#13: session=Session#5 aliasedSession=Session#5 logger=nil t0Builder=builder t4Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As above, and `T4` declares a logger before the `T5` that builds `T3` again, so those `T3`s hold `T4`’s logger.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheLoggerOfTheOneTypeThatHasIt_whenThatTypeDeclaresItBeforeTheWayBack() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let session: Session", "@Instantiated let logger: Logger", "@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "T3", declarations: ["@Received(onlyIfAvailable: true) let session: Session?", "@Received(fulfilledByDependencyNamed: \"session\", ofType: Session.self, onlyIfAvailable: true) let aliasedSession: Session?", "@Received(onlyIfAvailable: true) let logger: Logger?", "@Instantiated let t0Builder: Instantiator<T0>", "@Instantiated let t4Builder: Instantiator<T4>"]),
				releasedValueType(named: "T0", declarations: ["@Instantiated let session: Session", "@Instantiated let logger: Logger", "@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "T4", declarations: ["@Instantiated let logger: Logger", "@Instantiated let t5: T5"]),
				releasedValueType(named: "T5", declarations: ["@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "Session"),
				releasedValueType(named: "Logger", declarations: ["@Received(onlyIfAvailable: true) let t3Builder: Instantiator<T3>?"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: session=Session#1 logger=Logger#1 t3Builder=builder
			Logger#1: t3Builder=builder
			Logger#1.t3Builder() = T3#1
			T3#1: session=Session#1 aliasedSession=Session#1 logger=nil t0Builder=builder t4Builder=builder
			T3#1.t0Builder() = T0#1
			T0#1: session=Session#2 logger=Logger#2 t3Builder=builder
			Logger#2: t3Builder=builder
			T0#1.t3Builder() = T3#2
			T3#2: session=Session#2 aliasedSession=Session#2 logger=nil t0Builder=builder t4Builder=builder
			T3#2.t4Builder() = T4#1
			T4#1: logger=Logger#3 t5=T5#1
			Logger#3: t3Builder=builder
			T5#1: t3Builder=builder
			T5#1.t3Builder() = T3#3
			T3#3: session=Session#2 aliasedSession=Session#2 logger=Logger#3 t0Builder=builder t4Builder=builder
			T3#1.t4Builder() = T4#2
			T4#2: logger=Logger#4 t5=T5#2
			Logger#4: t3Builder=builder
			T5#2: t3Builder=builder
			T5#2.t3Builder() = T3#4
			T3#4: session=Session#1 aliasedSession=Session#1 logger=Logger#4 t0Builder=builder t4Builder=builder
			T3#4.t0Builder() = T0#2
			T0#2: session=Session#3 logger=Logger#5 t3Builder=builder
			Logger#5: t3Builder=builder
			T0#2.t3Builder() = T3#5
			T3#5: session=Session#3 aliasedSession=Session#3 logger=nil t0Builder=builder t4Builder=builder
			Root#1.t3Builder() = T3#6
			T3#6: session=Session#1 aliasedSession=Session#1 logger=nil t0Builder=builder t4Builder=builder
			T3#6.t0Builder() = T0#3
			T0#3: session=Session#4 logger=Logger#6 t3Builder=builder
			Logger#6: t3Builder=builder
			Logger#6.t3Builder() = T3#7
			T3#7: session=Session#4 aliasedSession=Session#4 logger=nil t0Builder=builder t4Builder=builder
			T3#7.t4Builder() = T4#3
			T4#3: logger=Logger#7 t5=T5#3
			Logger#7: t3Builder=builder
			T5#3: t3Builder=builder
			T5#3.t3Builder() = T3#8
			T3#8: session=Session#4 aliasedSession=Session#4 logger=Logger#7 t0Builder=builder t4Builder=builder
			T0#3.t3Builder() = T3#9
			T3#9: session=Session#4 aliasedSession=Session#4 logger=nil t0Builder=builder t4Builder=builder
			T3#9.t4Builder() = T4#4
			T4#4: logger=Logger#8 t5=T5#4
			Logger#8: t3Builder=builder
			Logger#8.t3Builder() = T3#10
			T3#10: session=Session#4 aliasedSession=Session#4 logger=nil t0Builder=builder t4Builder=builder
			T5#4: t3Builder=builder
			T5#4.t3Builder() = T3#11
			T3#11: session=Session#4 aliasedSession=Session#4 logger=Logger#8 t0Builder=builder t4Builder=builder
			T3#6.t4Builder() = T4#5
			T4#5: logger=Logger#9 t5=T5#5
			Logger#9: t3Builder=builder
			Logger#9.t3Builder() = T3#12
			T3#12: session=Session#1 aliasedSession=Session#1 logger=nil t0Builder=builder t4Builder=builder
			T3#12.t0Builder() = T0#4
			T0#4: session=Session#5 logger=Logger#10 t3Builder=builder
			Logger#10: t3Builder=builder
			T0#4.t3Builder() = T3#13
			T3#13: session=Session#5 aliasedSession=Session#5 logger=nil t0Builder=builder t4Builder=builder
			T5#5: t3Builder=builder
			T5#5.t3Builder() = T3#14
			T3#14: session=Session#1 aliasedSession=Session#1 logger=Logger#9 t0Builder=builder t4Builder=builder
			T3#14.t0Builder() = T0#5
			T0#5: session=Session#6 logger=Logger#11 t3Builder=builder
			Logger#11: t3Builder=builder
			Logger#11.t3Builder() = T3#15
			T3#15: session=Session#6 aliasedSession=Session#6 logger=nil t0Builder=builder t4Builder=builder
			T0#5.t3Builder() = T3#16
			T3#16: session=Session#6 aliasedSession=Session#6 logger=nil t0Builder=builder t4Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As above, with the logger declared after `T5`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheLoggerOfTheOneTypeThatHasIt_whenThatTypeDeclaresItAfterTheWayBack() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let session: Session", "@Instantiated let logger: Logger", "@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "T3", declarations: ["@Received(onlyIfAvailable: true) let session: Session?", "@Received(fulfilledByDependencyNamed: \"session\", ofType: Session.self, onlyIfAvailable: true) let aliasedSession: Session?", "@Received(onlyIfAvailable: true) let logger: Logger?", "@Instantiated let t0Builder: Instantiator<T0>", "@Instantiated let t4Builder: Instantiator<T4>"]),
				releasedValueType(named: "T0", declarations: ["@Instantiated let session: Session", "@Instantiated let logger: Logger", "@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "T4", declarations: ["@Instantiated let t5: T5", "@Instantiated let logger: Logger"]),
				releasedValueType(named: "T5", declarations: ["@Instantiated let t3Builder: Instantiator<T3>"]),
				releasedValueType(named: "Session"),
				releasedValueType(named: "Logger", declarations: ["@Received(onlyIfAvailable: true) let t3Builder: Instantiator<T3>?"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: session=Session#1 logger=Logger#1 t3Builder=builder
			Logger#1: t3Builder=builder
			Logger#1.t3Builder() = T3#1
			T3#1: session=Session#1 aliasedSession=Session#1 logger=nil t0Builder=builder t4Builder=builder
			T3#1.t0Builder() = T0#1
			T0#1: session=Session#2 logger=Logger#2 t3Builder=builder
			Logger#2: t3Builder=builder
			T0#1.t3Builder() = T3#2
			T3#2: session=Session#2 aliasedSession=Session#2 logger=nil t0Builder=builder t4Builder=builder
			T3#2.t4Builder() = T4#1
			T4#1: t5=T5#1 logger=Logger#3
			T5#1: t3Builder=builder
			T5#1.t3Builder() = T3#3
			T3#3: session=Session#2 aliasedSession=Session#2 logger=Logger#3 t0Builder=builder t4Builder=builder
			Logger#3: t3Builder=builder
			T3#1.t4Builder() = T4#2
			T4#2: t5=T5#2 logger=Logger#4
			T5#2: t3Builder=builder
			T5#2.t3Builder() = T3#4
			T3#4: session=Session#1 aliasedSession=Session#1 logger=Logger#4 t0Builder=builder t4Builder=builder
			Logger#4: t3Builder=builder
			T3#4.t0Builder() = T0#2
			T0#2: session=Session#3 logger=Logger#5 t3Builder=builder
			Logger#5: t3Builder=builder
			T0#2.t3Builder() = T3#5
			T3#5: session=Session#3 aliasedSession=Session#3 logger=nil t0Builder=builder t4Builder=builder
			Root#1.t3Builder() = T3#6
			T3#6: session=Session#1 aliasedSession=Session#1 logger=nil t0Builder=builder t4Builder=builder
			T3#6.t0Builder() = T0#3
			T0#3: session=Session#4 logger=Logger#6 t3Builder=builder
			Logger#6: t3Builder=builder
			Logger#6.t3Builder() = T3#7
			T3#7: session=Session#4 aliasedSession=Session#4 logger=nil t0Builder=builder t4Builder=builder
			T3#7.t4Builder() = T4#3
			T4#3: t5=T5#3 logger=Logger#7
			T5#3: t3Builder=builder
			T5#3.t3Builder() = T3#8
			T3#8: session=Session#4 aliasedSession=Session#4 logger=Logger#7 t0Builder=builder t4Builder=builder
			Logger#7: t3Builder=builder
			T0#3.t3Builder() = T3#9
			T3#9: session=Session#4 aliasedSession=Session#4 logger=nil t0Builder=builder t4Builder=builder
			T3#9.t4Builder() = T4#4
			T4#4: t5=T5#4 logger=Logger#8
			T5#4: t3Builder=builder
			T5#4.t3Builder() = T3#10
			T3#10: session=Session#4 aliasedSession=Session#4 logger=Logger#8 t0Builder=builder t4Builder=builder
			Logger#8: t3Builder=builder
			Logger#8.t3Builder() = T3#11
			T3#11: session=Session#4 aliasedSession=Session#4 logger=nil t0Builder=builder t4Builder=builder
			T3#6.t4Builder() = T4#5
			T4#5: t5=T5#5 logger=Logger#9
			T5#5: t3Builder=builder
			T5#5.t3Builder() = T3#12
			T3#12: session=Session#1 aliasedSession=Session#1 logger=Logger#9 t0Builder=builder t4Builder=builder
			Logger#9: t3Builder=builder
			Logger#9.t3Builder() = T3#13
			T3#13: session=Session#1 aliasedSession=Session#1 logger=nil t0Builder=builder t4Builder=builder
			T3#13.t0Builder() = T0#4
			T0#4: session=Session#5 logger=Logger#10 t3Builder=builder
			Logger#10: t3Builder=builder
			T0#4.t3Builder() = T3#14
			T3#14: session=Session#5 aliasedSession=Session#5 logger=nil t0Builder=builder t4Builder=builder
			T3#12.t0Builder() = T0#5
			T0#5: session=Session#6 logger=Logger#11 t3Builder=builder
			Logger#11: t3Builder=builder
			Logger#11.t3Builder() = T3#15
			T3#15: session=Session#6 aliasedSession=Session#6 logger=nil t0Builder=builder t4Builder=builder
			T0#5.t3Builder() = T3#16
			T3#16: session=Session#6 aliasedSession=Session#6 logger=nil t0Builder=builder t4Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Detail`, inside `Screen`, receives `screenBuilder`, which `Step` declares again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenAChildReceivesTheBuilderOfItsOwnParent() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
				releasedValueType(named: "Screen", declarations: ["@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
				releasedValueType(named: "Detail", declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
				releasedValueType(named: "Step", declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: screenBuilder=builder
			Root#1.screenBuilder() = Screen#1
			Screen#1: stepBuilder=builder detail=Detail#1
			Screen#1.stepBuilder() = Step#1
			Step#1: screenBuilder=builder
			Step#1.screenBuilder() = Screen#2
			Screen#2: stepBuilder=builder detail=Detail#2
			Detail#2: screenBuilder=builder
			Detail#2.screenBuilder() = Screen#3
			Screen#3: stepBuilder=builder detail=Detail#3
			Detail#3: screenBuilder=builder
			Detail#1: screenBuilder=builder
			Detail#1.screenBuilder() = Screen#4
			Screen#4: stepBuilder=builder detail=Detail#4
			Screen#4.stepBuilder() = Step#2
			Step#2: screenBuilder=builder
			Step#2.screenBuilder() = Screen#5
			Screen#5: stepBuilder=builder detail=Detail#5
			Detail#5: screenBuilder=builder
			Detail#4: screenBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `T` receives `mark` and builds `C` and `D`, each of which leads to `T` again. Beneath `C`, both `C` and `E` declare `mark`,
	/// so the next `T` holds `E`’s; beneath `D` nothing does, so the next `T` holds the same mark as the one before.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheNearestDeclaration_whenSomeWaysRoundTheLoopDeclareTheValueAgain() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let mark: Mark", "@Instantiated let tBuilder: Instantiator<T>"]),
				releasedValueType(named: "Mark"),
				releasedValueType(named: "T", declarations: ["@Received let mark: Mark", "@Instantiated let cBuilder: Instantiator<C>", "@Instantiated let dBuilder: Instantiator<D>"]),
				releasedValueType(named: "C", declarations: ["@Instantiated let mark: Mark", "@Instantiated let e: E"]),
				releasedValueType(named: "D", declarations: ["@Instantiated let tBuilder: Instantiator<T>"]),
				releasedValueType(named: "E", declarations: ["@Instantiated let mark: Mark", "@Instantiated let tBuilder: Instantiator<T>"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: mark=Mark#1 tBuilder=builder
			Root#1.tBuilder() = T#1
			T#1: mark=Mark#1 cBuilder=builder dBuilder=builder
			T#1.cBuilder() = C#1
			C#1: mark=Mark#2 e=E#1
			E#1: mark=Mark#3 tBuilder=builder
			E#1.tBuilder() = T#2
			T#2: mark=Mark#3 cBuilder=builder dBuilder=builder
			T#2.dBuilder() = D#1
			D#1: tBuilder=builder
			D#1.tBuilder() = T#3
			T#3: mark=Mark#3 cBuilder=builder dBuilder=builder
			T#1.dBuilder() = D#2
			D#2: tBuilder=builder
			D#2.tBuilder() = T#4
			T#4: mark=Mark#1 cBuilder=builder dBuilder=builder
			T#4.cBuilder() = C#2
			C#2: mark=Mark#4 e=E#2
			E#2: mark=Mark#5 tBuilder=builder
			E#2.tBuilder() = T#5
			T#5: mark=Mark#5 cBuilder=builder dBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Feature0` receives `mark`, each feature builds the next, and the last declares `mark` and builds `Feature0` again. The loop is
	/// deeper than the stack of a test’s thread holds recursion for.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachLapItsOwnValue_whenLoopRunsThroughTwoHundredTypes() async throws {
		try await expectReleasedValues(
			of: Self.deepCycleFixture(depth: 200),
			showing: #"""
			func lastFeature(beneath feature0Builder: Instantiator<Feature0>) -> Feature199 {
			    var feature: Any = feature0Builder.instantiate()
			    while !(feature is Feature199) {
			        feature = Mirror(reflecting: feature).children.first { $0.label != "mark" }!.value
			    }
			    return feature as! Feature199
			}
			func show(_ root: Root) {
			    let first = root.feature0Builder.instantiate()
			    let last = lastFeature(beneath: root.feature0Builder)
			    let again = last.feature0Builder.instantiate()
			    let lastAgain = lastFeature(beneath: last.feature0Builder)
			    let againTwice = lastAgain.feature0Builder.instantiate()
			    print("first lap holds the root's mark: \(first.mark === root.mark)")
			    print("second lap holds the last feature's mark: \(again.mark === last.mark)")
			    print("third lap holds the second last feature's mark: \(againTwice.mark === lastAgain.mark)")
			    print("the marks are three objects: \(Set([root.mark, last.mark, lastAgain.mark].map(ObjectIdentifier.init)).count == 3)")
			}
			show(Root())
			"""#,
			printed: #"""
			first lap holds the root's mark: true
			second lap holds the last feature's mark: true
			third lap holds the second last feature's mark: true
			the marks are three objects: true
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Twenty-one parents of `Leaf`, of which the one at `wrapperIndex` declares `theme` lazily.
	private static func twentyOneParentsFixture(wrapperIndex: Int) -> [String] {
		(0...20).map { index in
			releasedValueType(named: "Parent\(index)", declarations: (index == wrapperIndex ? ["@Instantiated let theme: LazilyInstantiated<Theme>"] : []) + ["@Instantiated let leafBuilder: Instantiator<Leaf>"])
		} + [
			releasedValueType(named: "Root", attribute: "isRoot: true", declarations: (0...20).map { "@Instantiated let parent\($0): Parent\($0)" }),
			releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let theme: Theme?", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
			releasedValueType(named: "Theme"),
		]
	}

	private static func deepCycleFixture(depth: Int) -> [String] {
		[
			releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated let mark: Mark", "@Instantiated let feature0Builder: Instantiator<Feature0>"]),
			releasedValueType(named: "Mark"),
			releasedValueType(named: "Feature0", declarations: ["@Received let mark: Mark", "@Instantiated let feature1: Feature1"]),
			releasedValueType(named: "Feature\(depth - 1)", declarations: ["@Instantiated let mark: Mark", "@Instantiated let feature0Builder: Instantiator<Feature0>"]),
		] + (1..<depth - 1).map { releasedValueType(named: "Feature\($0)", declarations: ["@Instantiated let feature\($0 + 1): Feature\($0 + 1)"]) }
	}
}
