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

/// What a type receives where its parents declare a value apart, lazily, or not at all, and what a loop hands round.
/// Each test compiles its types with their generated code, walks what the root or the mock builds, and compares the
/// print with the one the code of published SafeDI 2.4.6 gave for the same types, which the test spells out
/// (`expectReleasedValues`). None reads how the generator writes its code, so all hold for any generator that builds the
/// same values. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and these tests judge nothing.
struct SafeDIToolReaderReleasedValueTests: ~Copyable {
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

	/// `Leaf`, which builds itself again, receives `theme` only if available, and its three parents declare a value, a lazy
	/// value and nothing.
	@Test(arguments: [
		["@Instantiated public let first: First", "@Instantiated public let second: Second", "@Instantiated public let third: Third"],
		["@Instantiated public let first: First", "@Instantiated public let third: Third", "@Instantiated public let second: Second"],
		["@Instantiated public let second: Second", "@Instantiated public let first: First", "@Instantiated public let third: Third"],
		["@Instantiated public let second: Second", "@Instantiated public let third: Third", "@Instantiated public let first: First"],
		["@Instantiated public let third: Third", "@Instantiated public let first: First", "@Instantiated public let second: Second"],
		["@Instantiated public let third: Third", "@Instantiated public let second: Second", "@Instantiated public let first: First"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachBranchItsOwn_whenParentsDeclareTheValueALazyValueAndNothingInAnyOrder(declarations: [String]) async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: declarations),
				releasedValueType(named: "First", declarations: ["@Instantiated public let theme: Theme", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Third", declarations: ["@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) public let theme: Theme?", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			let root = Root()
			walk.show("first", root.first)
			walk.show("second", root.second)
			walk.show("third", root.third)
			"""#,
			printed: #"""
			first = First#1
			First#1: theme=Theme#1 leafBuilder=builder
			First#1.leafBuilder() = Leaf#1
			Leaf#1: theme=Theme#1 leafBuilder=builder
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: theme=Theme#1 leafBuilder=builder
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: theme=Theme#1 leafBuilder=builder
			second = Second#1
			Second#1: theme=lazy#1 leafBuilder=builder
			Second#1.leafBuilder() = Leaf#4
			Leaf#4: theme=Theme#2 leafBuilder=builder
			Leaf#4.leafBuilder() = Leaf#5
			Leaf#5: theme=Theme#2 leafBuilder=builder
			Leaf#5.leafBuilder() = Leaf#6
			Leaf#6: theme=Theme#2 leafBuilder=builder
			lazy#1.instance = Theme#2
			third = Third#1
			Third#1: leafBuilder=builder
			Third#1.leafBuilder() = Leaf#7
			Leaf#7: theme=nil leafBuilder=builder
			Leaf#7.leafBuilder() = Leaf#8
			Leaf#8: theme=nil leafBuilder=builder
			Leaf#8.leafBuilder() = Leaf#9
			Leaf#9: theme=nil leafBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf`, which builds itself again, receives `theme` only if available from a lazy value under one parent and from
	/// nothing under the other.
	@Test(arguments: [
		["@Instantiated public let second: Second", "@Instantiated public let third: Third"],
		["@Instantiated public let third: Third", "@Instantiated public let second: Second"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachBranchItsOwn_whenOneParentDeclaresALazyValueAndTheOtherNothingInEitherOrder(declarations: [String]) async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: declarations),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Third", declarations: ["@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) public let theme: Theme?", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			let root = Root()
			walk.show("second", root.second)
			walk.show("third", root.third)
			"""#,
			printed: #"""
			second = Second#1
			Second#1: theme=lazy#1 leafBuilder=builder
			Second#1.leafBuilder() = Leaf#1
			Leaf#1: theme=Theme#1 leafBuilder=builder
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: theme=Theme#1 leafBuilder=builder
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: theme=Theme#1 leafBuilder=builder
			lazy#1.instance = Theme#1
			third = Third#1
			Third#1: leafBuilder=builder
			Third#1.leafBuilder() = Leaf#4
			Leaf#4: theme=nil leafBuilder=builder
			Leaf#4.leafBuilder() = Leaf#5
			Leaf#5: theme=nil leafBuilder=builder
			Leaf#5.leafBuilder() = Leaf#6
			Leaf#6: theme=nil leafBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` receives `theme` only if available as a value, and its child `Sub` as a lazy value; the three parents declare a
	/// value, a lazy value and nothing.
	@Test(arguments: [
		["@Instantiated public let first: First", "@Instantiated public let second: Second", "@Instantiated public let third: Third"],
		["@Instantiated public let first: First", "@Instantiated public let third: Third", "@Instantiated public let second: Second"],
		["@Instantiated public let second: Second", "@Instantiated public let first: First", "@Instantiated public let third: Third"],
		["@Instantiated public let second: Second", "@Instantiated public let third: Third", "@Instantiated public let first: First"],
		["@Instantiated public let third: Third", "@Instantiated public let first: First", "@Instantiated public let second: Second"],
		["@Instantiated public let third: Third", "@Instantiated public let second: Second", "@Instantiated public let first: First"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachBranchItsOwn_whenATypeAndItsChildReceiveTheValueOnlyIfAvailableInTwoForms(declarations: [String]) async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: declarations),
				releasedValueType(named: "First", declarations: ["@Instantiated public let theme: Theme", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Third", declarations: ["@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) public let theme: Theme?", "@Instantiated public let sub: Sub", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Sub", declarations: ["@Received(onlyIfAvailable: true) public let theme: LazilyInstantiated<Theme>?"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			let root = Root()
			walk.show("first", root.first)
			walk.show("second", root.second)
			walk.show("third", root.third)
			"""#,
			printed: #"""
			first = First#1
			First#1: theme=Theme#1 leafBuilder=builder
			First#1.leafBuilder() = Leaf#1
			Leaf#1: theme=Theme#1 sub=Sub#1 leafBuilder=builder
			Sub#1: theme=nil
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: theme=Theme#1 sub=Sub#2 leafBuilder=builder
			Sub#2: theme=nil
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: theme=Theme#1 sub=Sub#3 leafBuilder=builder
			Sub#3: theme=nil
			second = Second#1
			Second#1: theme=lazy#1 leafBuilder=builder
			Second#1.leafBuilder() = Leaf#4
			Leaf#4: theme=Theme#2 sub=Sub#4 leafBuilder=builder
			Sub#4: theme=lazy#1
			Leaf#4.leafBuilder() = Leaf#5
			Leaf#5: theme=Theme#2 sub=Sub#5 leafBuilder=builder
			Sub#5: theme=lazy#1
			Leaf#5.leafBuilder() = Leaf#6
			Leaf#6: theme=Theme#2 sub=Sub#6 leafBuilder=builder
			Sub#6: theme=lazy#1
			lazy#1.instance = Theme#2
			third = Third#1
			Third#1: leafBuilder=builder
			Third#1.leafBuilder() = Leaf#7
			Leaf#7: theme=nil sub=Sub#7 leafBuilder=builder
			Sub#7: theme=nil
			Leaf#7.leafBuilder() = Leaf#8
			Leaf#8: theme=nil sub=Sub#8 leafBuilder=builder
			Sub#8: theme=nil
			Leaf#8.leafBuilder() = Leaf#9
			Leaf#9: theme=nil sub=Sub#9 leafBuilder=builder
			Sub#9: theme=nil
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf`, which builds itself again, receives `theme` under another name and only if available from a value, a lazy
	/// value and nothing.
	@Test(arguments: [
		["@Instantiated public let first: First", "@Instantiated public let second: Second", "@Instantiated public let third: Third"],
		["@Instantiated public let first: First", "@Instantiated public let third: Third", "@Instantiated public let second: Second"],
		["@Instantiated public let second: Second", "@Instantiated public let first: First", "@Instantiated public let third: Third"],
		["@Instantiated public let second: Second", "@Instantiated public let third: Third", "@Instantiated public let first: First"],
		["@Instantiated public let third: Third", "@Instantiated public let first: First", "@Instantiated public let second: Second"],
		["@Instantiated public let third: Third", "@Instantiated public let second: Second", "@Instantiated public let first: First"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachBranchItsOwn_whenLeafRenamesAValueALazyValueOrNothingInAnyOrder(declarations: [String]) async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: declarations),
				releasedValueType(named: "First", declarations: ["@Instantiated public let theme: Theme", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Third", declarations: ["@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: [#"@Received(fulfilledByDependencyNamed: "theme", ofType: Theme.self, onlyIfAvailable: true) public let renamedTheme: Theme?"#, "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			let root = Root()
			walk.show("first", root.first)
			walk.show("second", root.second)
			walk.show("third", root.third)
			"""#,
			printed: #"""
			first = First#1
			First#1: theme=Theme#1 leafBuilder=builder
			First#1.leafBuilder() = Leaf#1
			Leaf#1: renamedTheme=Theme#1 leafBuilder=builder
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: renamedTheme=Theme#1 leafBuilder=builder
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: renamedTheme=Theme#1 leafBuilder=builder
			second = Second#1
			Second#1: theme=lazy#1 leafBuilder=builder
			Second#1.leafBuilder() = Leaf#4
			Leaf#4: renamedTheme=Theme#2 leafBuilder=builder
			Leaf#4.leafBuilder() = Leaf#5
			Leaf#5: renamedTheme=Theme#2 leafBuilder=builder
			Leaf#5.leafBuilder() = Leaf#6
			Leaf#6: renamedTheme=Theme#2 leafBuilder=builder
			lazy#1.instance = Theme#2
			third = Third#1
			Third#1: leafBuilder=builder
			Third#1.leafBuilder() = Leaf#7
			Leaf#7: renamedTheme=nil leafBuilder=builder
			Leaf#7.leafBuilder() = Leaf#8
			Leaf#8: renamedTheme=nil leafBuilder=builder
			Leaf#8.leafBuilder() = Leaf#9
			Leaf#9: renamedTheme=nil leafBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf`, which builds itself again, receives `theme` under another name from a `SendableLazilyInstantiated` and from a
	/// `LazilyInstantiated`.
	@Test(arguments: [
		["@Instantiated public let first: First", "@Instantiated public let second: Second"],
		["@Instantiated public let second: Second", "@Instantiated public let first: First"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachBranchItsOwn_whenLeafRenamesASendableAndAPlainLazyValueInEitherOrder(declarations: [String]) async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: declarations),
				releasedValueType(named: "First", declarations: ["@Instantiated public let theme: SendableLazilyInstantiated<Theme>", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Leaf", declarations: [#"@Received(fulfilledByDependencyNamed: "theme", ofType: Theme.self, onlyIfAvailable: true) public let renamedTheme: Theme?"#, "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Theme", conformances: ", Sendable"),
			],
			showing: #"""
			let root = Root()
			walk.show("first", root.first)
			walk.show("second", root.second)
			"""#,
			printed: #"""
			first = First#1
			First#1: theme=lazy#1 leafBuilder=builder
			First#1.leafBuilder() = Leaf#1
			Leaf#1: renamedTheme=Theme#1 leafBuilder=builder
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: renamedTheme=Theme#1 leafBuilder=builder
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: renamedTheme=Theme#1 leafBuilder=builder
			lazy#1.instance = Theme#1
			second = Second#1
			Second#1: theme=lazy#2 leafBuilder=builder
			Second#1.leafBuilder() = Leaf#4
			Leaf#4: renamedTheme=Theme#2 leafBuilder=builder
			Leaf#4.leafBuilder() = Leaf#5
			Leaf#5: renamedTheme=Theme#2 leafBuilder=builder
			Leaf#5.leafBuilder() = Leaf#6
			Leaf#6: renamedTheme=Theme#2 leafBuilder=builder
			lazy#2.instance = Theme#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Mid` renames `theme`, which one parent declares as a value and the other lazily, and `Leaf` renames it again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachParentsOwn_whenATypeAndItsChildRenameAValueOneAfterTheOther() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
				releasedValueType(named: "First", declarations: ["@Instantiated public let theme: Theme", "@Instantiated public let midBuilder: Instantiator<Mid>"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>", "@Instantiated public let midBuilder: Instantiator<Mid>"]),
				releasedValueType(named: "Mid", declarations: [#"@Received(fulfilledByDependencyNamed: "theme", ofType: Theme.self) public let renamed: Theme"#, "@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Leaf", declarations: [#"@Received(fulfilledByDependencyNamed: "renamed", ofType: Theme.self) public let renamedAgain: Theme"#]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: first=First#1 second=Second#1
			First#1: theme=Theme#1 midBuilder=builder
			First#1.midBuilder() = Mid#1
			Mid#1: renamed=Theme#1 leaf=Leaf#1
			Leaf#1: renamedAgain=Theme#1
			Second#1: theme=lazy#1 midBuilder=builder
			Second#1.midBuilder() = Mid#2
			Mid#2: renamed=Theme#2 leaf=Leaf#2
			Leaf#2: renamedAgain=Theme#2
			lazy#1.instance = Theme#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Child` receives `x` only if available: `First` declares it lazily and `Second` doesn’t.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNilToOneParentsChild_whenTheOtherParentDeclaresTheValueLazily() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
				releasedValueType(named: "First", declarations: ["@Instantiated public let x: LazilyInstantiated<X>", "@Instantiated public let child: Child"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let child: Child"]),
				releasedValueType(named: "Child", declarations: ["@Received(onlyIfAvailable: true) public let x: X?"]),
				releasedValueType(named: "X"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: first=First#1 second=Second#1
			First#1: x=lazy#1 child=Child#1
			Child#1: x=X#1
			Second#1: child=Child#2
			Child#2: x=nil
			lazy#1.instance = X#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Child` receives `x` only if available: `First` declares it and `Second` doesn’t.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNilToOneParentsChild_whenTheOtherParentDeclaresTheValue() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
				releasedValueType(named: "First", declarations: ["@Instantiated public let x: X", "@Instantiated public let child: Child"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let child: Child"]),
				releasedValueType(named: "Child", declarations: ["@Received(onlyIfAvailable: true) public let x: X?"]),
				releasedValueType(named: "X"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: first=First#1 second=Second#1
			First#1: x=X#1 child=Child#1
			Child#1: x=X#1
			Second#1: child=Child#2
			Child#2: x=nil
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The root’s lazy `analytics` builds a `Logger` that receives it back, and `Screen` beside it builds another.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheRootsLazyValue_whenATypeInsideItAndATypeBesideItReceiveIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let analytics: LazilyInstantiated<Analytics>", "@Instantiated public let screen: Screen"]),
				releasedValueType(named: "Analytics", declarations: ["@Instantiated public let loggerBuilder: Instantiator<Logger>"]),
				releasedValueType(named: "Screen", declarations: ["@Instantiated public let loggerBuilder: Instantiator<Logger>"]),
				releasedValueType(named: "Logger", declarations: ["@Received(onlyIfAvailable: true) public let analytics: LazilyInstantiated<Analytics>?", "@Instantiated public let loggerBuilder: Instantiator<Logger>"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: analytics=lazy#1 screen=Screen#1
			Screen#1: loggerBuilder=builder
			Screen#1.loggerBuilder() = Logger#1
			Logger#1: analytics=lazy#1 loggerBuilder=builder
			Logger#1.loggerBuilder() = Logger#2
			Logger#2: analytics=lazy#1 loggerBuilder=builder
			Logger#2.loggerBuilder() = Logger#3
			Logger#3: analytics=lazy#1 loggerBuilder=builder
			lazy#1.instance = Analytics#1
			Analytics#1: loggerBuilder=builder
			Analytics#1.loggerBuilder() = Logger#4
			Logger#4: analytics=nil loggerBuilder=builder
			Logger#4.loggerBuilder() = Logger#5
			Logger#5: analytics=nil loggerBuilder=builder
			Logger#5.loggerBuilder() = Logger#6
			Logger#6: analytics=nil loggerBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As above, with `Other`, beside `Screen`, receiving the instance of the lazy `analytics`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheRootsLazyValueInBothForms_whenATypeOutsideItsTreeReceivesItsInstance() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let analytics: LazilyInstantiated<Analytics>", "@Instantiated public let screen: Screen", "@Instantiated public let other: Other"]),
				releasedValueType(named: "Analytics", declarations: ["@Instantiated public let loggerBuilder: Instantiator<Logger>"]),
				releasedValueType(named: "Screen", declarations: ["@Instantiated public let loggerBuilder: Instantiator<Logger>"]),
				releasedValueType(named: "Logger", declarations: ["@Received(onlyIfAvailable: true) public let analytics: LazilyInstantiated<Analytics>?", "@Instantiated public let loggerBuilder: Instantiator<Logger>"]),
				releasedValueType(named: "Other", declarations: ["@Received(onlyIfAvailable: true) public let analytics: Analytics?"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: analytics=lazy#1 screen=Screen#1 other=Other#1
			Screen#1: loggerBuilder=builder
			Screen#1.loggerBuilder() = Logger#1
			Logger#1: analytics=lazy#1 loggerBuilder=builder
			Logger#1.loggerBuilder() = Logger#2
			Logger#2: analytics=lazy#1 loggerBuilder=builder
			Logger#2.loggerBuilder() = Logger#3
			Logger#3: analytics=lazy#1 loggerBuilder=builder
			Other#1: analytics=Analytics#1
			Analytics#1: loggerBuilder=builder
			Analytics#1.loggerBuilder() = Logger#4
			Logger#4: analytics=nil loggerBuilder=builder
			Logger#4.loggerBuilder() = Logger#5
			Logger#5: analytics=nil loggerBuilder=builder
			Logger#5.loggerBuilder() = Logger#6
			Logger#6: analytics=nil loggerBuilder=builder
			lazy#1.instance = Analytics#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `A` receives a lazy `theme` only if available, which only `Mid`, beneath it, declares; `Theme` builds `A` again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNilOnEveryLap_whenALazyValueInTheLoopIsReceivedAboveItsDeclaration() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "A", declarations: ["@Received(onlyIfAvailable: true) public let theme: LazilyInstantiated<Theme>?", "@Instantiated public let midBuilder: Instantiator<Mid>"]),
				releasedValueType(named: "Mid", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>"]),
				releasedValueType(named: "Theme", declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: aBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: theme=nil midBuilder=builder
			A#1.midBuilder() = Mid#1
			Mid#1: theme=lazy#1
			lazy#1.instance = Theme#1
			Theme#1: aBuilder=builder
			Theme#1.aBuilder() = A#2
			A#2: theme=nil midBuilder=builder
			A#2.midBuilder() = Mid#2
			Mid#2: theme=lazy#2
			lazy#2.instance = Theme#2
			Theme#2: aBuilder=builder
			Theme#2.aBuilder() = A#3
			A#3: theme=nil midBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Child` receives `firstBuilder` beneath `First`, which that builder builds, and beneath `Second`, which it doesn’t.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheRootsBuilder_whenAChildReceivesTheBuilderThatIsBuildingIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let firstBuilder: Instantiator<First>", "@Instantiated public let second: Second"]),
				releasedValueType(named: "First", declarations: ["@Instantiated public let child: Child"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let child: Child"]),
				releasedValueType(named: "Child", declarations: ["@Received public let firstBuilder: Instantiator<First>"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: firstBuilder=builder second=Second#1
			Root#1.firstBuilder() = First#1
			First#1: child=Child#1
			Child#1: firstBuilder=builder
			Child#1.firstBuilder() = First#2
			First#2: child=Child#2
			Child#2: firstBuilder=builder
			Child#2.firstBuilder() = First#3
			First#3: child=Child#3
			Child#3: firstBuilder=builder
			Second#1: child=Child#4
			Child#4: firstBuilder=builder
			Child#4.firstBuilder() = First#4
			First#4: child=Child#5
			Child#5: firstBuilder=builder
			Child#5.firstBuilder() = First#5
			First#5: child=Child#6
			Child#6: firstBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` receives `home` only if available beneath the `Home` that builds it, which `First` declares as a value and
	/// `Second` lazily.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNilForTheValueBeingBuilt_whenTwoParentsDeclareItAsAValueAndLazily() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
				releasedValueType(named: "First", declarations: ["@Instantiated public let home: Home"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let home: LazilyInstantiated<Home>"]),
				releasedValueType(named: "Home", declarations: ["@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) public let home: Home?"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: first=First#1 second=Second#1
			First#1: home=Home#1
			Home#1: leaf=Leaf#1
			Leaf#1: home=nil
			Second#1: home=lazy#1
			lazy#1.instance = Home#2
			Home#2: leaf=Leaf#2
			Leaf#2: home=nil
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As above, with `Leaf` also receiving `theme`, a value under `First` and lazy under `Second`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachParentsTheme_whenTheValueBeingBuiltIsReceivedBesideIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
				releasedValueType(named: "First", declarations: ["@Instantiated public let theme: Theme", "@Instantiated public let home: Home"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>", "@Instantiated public let home: LazilyInstantiated<Home>"]),
				releasedValueType(named: "Home", declarations: ["@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) public let home: Home?", "@Received public let theme: Theme"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: first=First#1 second=Second#1
			First#1: theme=Theme#1 home=Home#1
			Home#1: leaf=Leaf#1
			Leaf#1: home=nil theme=Theme#1
			Second#1: theme=lazy#1 home=lazy#2
			lazy#1.instance = Theme#2
			lazy#2.instance = Home#2
			Home#2: leaf=Leaf#2
			Leaf#2: home=nil theme=Theme#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` receives `home` only if available, and only the `Home` that is building it has that name.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNil_whenAChildReceivesTheConstantThatIsBuildingIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let first: First"]),
				releasedValueType(named: "First", declarations: ["@Instantiated public let home: Home"]),
				releasedValueType(named: "Home", declarations: ["@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) public let home: Home?"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: first=First#1
			First#1: home=Home#1
			Home#1: leaf=Leaf#1
			Leaf#1: home=nil
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Ring0` receives `mark` only if available from `Entry0`, on the first lap and on each later one.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheValueRoundTheLoop_whenOnlyTheTypeThatOpensTheLoopDeclaresIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let entry0: Entry0"]),
				releasedValueType(named: "Entry0", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let ring0Builder: Instantiator<Ring0>"]),
				releasedValueType(named: "Ring0", declarations: ["@Instantiated public let ring1Builder: Instantiator<Ring1>", "@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				releasedValueType(named: "Ring1", declarations: ["@Instantiated public let ring0Builder: Instantiator<Ring0>"]),
				releasedValueType(named: "Mark"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: entry0=Entry0#1
			Entry0#1: mark=Mark#1 ring0Builder=builder
			Entry0#1.ring0Builder() = Ring0#1
			Ring0#1: ring1Builder=builder mark=Mark#1
			Ring0#1.ring1Builder() = Ring1#1
			Ring1#1: ring0Builder=builder
			Ring1#1.ring0Builder() = Ring0#2
			Ring0#2: ring1Builder=builder mark=Mark#1
			Ring0#2.ring1Builder() = Ring1#2
			Ring1#2: ring0Builder=builder
			Ring1#2.ring0Builder() = Ring0#3
			Ring0#3: ring1Builder=builder mark=Mark#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each layer’s left type declares a token and its right type doesn’t, and `Reader` at the bottom receives every token
	/// only if available.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRouteTheTokensOfItsLeftTypes_whenEveryLayerDoublesTheRoutes() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let left0Builder: Instantiator<Left0>", "@Instantiated public let right0Builder: Instantiator<Right0>"]),
				releasedValueType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) public let token0: Token0?", "@Received(onlyIfAvailable: true) public let token1: Token1?"]),
				releasedValueType(named: "Token0"),
				releasedValueType(named: "Left0", declarations: ["@Instantiated public let token0: Token0", "@Instantiated public let left1Builder: Instantiator<Left1>", "@Instantiated public let right1Builder: Instantiator<Right1>"]),
				releasedValueType(named: "Right0", declarations: ["@Instantiated public let left1Builder: Instantiator<Left1>", "@Instantiated public let right1Builder: Instantiator<Right1>"]),
				releasedValueType(named: "Token1"),
				releasedValueType(named: "Left1", declarations: ["@Instantiated public let token1: Token1", "@Instantiated public let reader: Reader"]),
				releasedValueType(named: "Right1", declarations: ["@Instantiated public let reader: Reader"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: left0Builder=builder right0Builder=builder
			Root#1.left0Builder() = Left0#1
			Left0#1: token0=Token0#1 left1Builder=builder right1Builder=builder
			Left0#1.left1Builder() = Left1#1
			Left1#1: token1=Token1#1 reader=Reader#1
			Reader#1: token0=Token0#1 token1=Token1#1
			Left0#1.right1Builder() = Right1#1
			Right1#1: reader=Reader#2
			Reader#2: token0=Token0#1 token1=nil
			Root#1.right0Builder() = Right0#1
			Right0#1: left1Builder=builder right1Builder=builder
			Right0#1.left1Builder() = Left1#2
			Left1#2: token1=Token1#2 reader=Reader#3
			Reader#3: token0=nil token1=Token1#2
			Right0#1.right1Builder() = Right1#2
			Right1#2: reader=Reader#4
			Reader#4: token0=nil token1=nil
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each member declares a label and builds `Hub` again, whose `Leaf` receives every label only if available.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachMembersLabelToTheHubsLeaf_whenHubIsBuiltAgainByEveryMember() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let hubBuilder: Instantiator<Hub>"]),
				releasedValueType(named: "Hub", declarations: ["@Instantiated public let leaf: Leaf", "@Instantiated public let member0Builder: Instantiator<Member0>", "@Instantiated public let member1Builder: Instantiator<Member1>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) public let label0: Label0?", "@Received(onlyIfAvailable: true) public let label1: Label1?"]),
				releasedValueType(named: "Label0"),
				releasedValueType(named: "Member0", declarations: ["@Instantiated public let label0: Label0", "@Instantiated public let hubBuilder: Instantiator<Hub>"]),
				releasedValueType(named: "Label1"),
				releasedValueType(named: "Member1", declarations: ["@Instantiated public let label1: Label1", "@Instantiated public let hubBuilder: Instantiator<Hub>"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: hubBuilder=builder
			Root#1.hubBuilder() = Hub#1
			Hub#1: leaf=Leaf#1 member0Builder=builder member1Builder=builder
			Leaf#1: label0=nil label1=nil
			Hub#1.member0Builder() = Member0#1
			Member0#1: label0=Label0#1 hubBuilder=builder
			Member0#1.hubBuilder() = Hub#2
			Hub#2: leaf=Leaf#2 member0Builder=builder member1Builder=builder
			Leaf#2: label0=Label0#1 label1=nil
			Hub#2.member1Builder() = Member1#1
			Member1#1: label1=Label1#1 hubBuilder=builder
			Member1#1.hubBuilder() = Hub#3
			Hub#3: leaf=Leaf#3 member0Builder=builder member1Builder=builder
			Leaf#3: label0=Label0#1 label1=Label1#1
			Hub#1.member1Builder() = Member1#2
			Member1#2: label1=Label1#2 hubBuilder=builder
			Member1#2.hubBuilder() = Hub#4
			Hub#4: leaf=Leaf#4 member0Builder=builder member1Builder=builder
			Leaf#4: label0=nil label1=Label1#2
			Hub#4.member0Builder() = Member0#2
			Member0#2: label0=Label0#2 hubBuilder=builder
			Member0#2.hubBuilder() = Hub#5
			Hub#5: leaf=Leaf#5 member0Builder=builder member1Builder=builder
			Leaf#5: label0=Label0#2 label1=Label1#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Reader` receives the builder of every layer’s left type, on a route that runs through `Left0` and on one that
	/// doesn’t.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryLayersBuilder_whenTheReaderIsBuiltInsideAndOutsideIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let left0Builder: Instantiator<Left0>", "@Instantiated public let right0Builder: Instantiator<Right0>"]),
				releasedValueType(named: "Reader", declarations: ["@Received public let left0Builder: Instantiator<Left0>", "@Received public let left1Builder: Instantiator<Left1>"]),
				releasedValueType(named: "Left0", declarations: ["@Instantiated public let left1Builder: Instantiator<Left1>"]),
				releasedValueType(named: "Right0", declarations: ["@Instantiated public let left1Builder: Instantiator<Left1>"]),
				releasedValueType(named: "Left1", declarations: ["@Instantiated public let reader: Reader"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: left0Builder=builder right0Builder=builder
			Root#1.left0Builder() = Left0#1
			Left0#1: left1Builder=builder
			Left0#1.left1Builder() = Left1#1
			Left1#1: reader=Reader#1
			Reader#1: left0Builder=builder left1Builder=builder
			Reader#1.left0Builder() = Left0#2
			Left0#2: left1Builder=builder
			Reader#1.left1Builder() = Left1#2
			Left1#2: reader=Reader#2
			Reader#2: left0Builder=builder left1Builder=builder
			Reader#2.left0Builder() = Left0#3
			Left0#3: left1Builder=builder
			Root#1.right0Builder() = Right0#1
			Right0#1: left1Builder=builder
			Right0#1.left1Builder() = Left1#3
			Left1#3: reader=Reader#3
			Reader#3: left0Builder=builder left1Builder=builder
			Reader#3.left0Builder() = Left0#4
			Left0#4: left1Builder=builder
			Left0#4.left1Builder() = Left1#4
			Left1#4: reader=Reader#4
			Reader#4: left0Builder=builder left1Builder=builder
			Reader#4.left1Builder() = Left1#5
			Left1#5: reader=Reader#5
			Reader#5: left0Builder=builder left1Builder=builder
			Reader#3.left1Builder() = Left1#6
			Left1#6: reader=Reader#6
			Reader#6: left0Builder=builder left1Builder=builder
			Reader#6.left0Builder() = Left0#5
			Left0#5: left1Builder=builder
			Left0#5.left1Builder() = Left1#7
			Left1#7: reader=Reader#7
			Reader#7: left0Builder=builder left1Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` is built beneath an `Instantiator` and beneath a `SendableInstantiator`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenOneTypeIsBuiltByAPlainAndByASendableBuilder() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let plainBuilder: Instantiator<Plain>", "@Instantiated public let sharedBuilder: SendableInstantiator<Shared>"]),
				releasedValueType(named: "Plain", declarations: ["@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Shared", conformances: ", Sendable", declarations: ["@Instantiated public let leaf: Leaf"]),
				releasedValueType(named: "Leaf", conformances: ", Sendable"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: plainBuilder=builder sharedBuilder=builder
			Root#1.plainBuilder() = Plain#1
			Plain#1: leaf=Leaf#1
			Root#1.sharedBuilder() = Shared#1
			Shared#1: leaf=Leaf#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Preview`, which a `SendableInstantiator` builds, declares `editor` again as a `SendableLazilyInstantiated`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsANewEditorPerLap_whenSendableLazyValueClosesTheLoop() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let editor: Editor"]),
				releasedValueType(named: "Editor", conformances: ", Sendable", declarations: ["@Instantiated public let previewBuilder: SendableInstantiator<Preview>"]),
				releasedValueType(named: "Preview", conformances: ", Sendable", declarations: ["@Instantiated public let editor: SendableLazilyInstantiated<Editor>"]),
			],
			showing: #"""
			walk.show("Root()", Root())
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
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As above, with `Status`, beside the lazy `editor`, receiving its instance.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheNearestLazyValue_whenATypeBesideASendableLazyValueInALoopReceivesItsInstance() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let editor: Editor"]),
				releasedValueType(named: "Editor", conformances: ", Sendable", declarations: ["@Instantiated public let previewBuilder: SendableInstantiator<Preview>"]),
				releasedValueType(named: "Preview", conformances: ", Sendable", declarations: ["@Instantiated public let editor: SendableLazilyInstantiated<Editor>", "@Instantiated public let status: Status"]),
				releasedValueType(named: "Status", conformances: ", Sendable", declarations: ["@Received public let editor: Editor"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: editor=Editor#1
			Editor#1: previewBuilder=builder
			Editor#1.previewBuilder() = Preview#1
			Preview#1: editor=lazy#1 status=Status#1
			Status#1: editor=Editor#2
			Editor#2: previewBuilder=builder
			Editor#2.previewBuilder() = Preview#2
			Preview#2: editor=lazy#2 status=Status#2
			Status#2: editor=Editor#3
			Editor#3: previewBuilder=builder
			lazy#1.instance = Editor#2
			lazy#2.instance = Editor#3
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As above, with `editor` declared as a value.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheNearestValue_whenATypeBesideAConstantThatClosesALoopReceivesIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let editor: Editor"]),
				releasedValueType(named: "Editor", conformances: ", Sendable", declarations: ["@Instantiated public let previewBuilder: SendableInstantiator<Preview>"]),
				releasedValueType(named: "Preview", conformances: ", Sendable", declarations: ["@Instantiated public let editor: Editor", "@Instantiated public let status: Status"]),
				releasedValueType(named: "Status", conformances: ", Sendable", declarations: ["@Received public let editor: Editor"]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: editor=Editor#1
			Editor#1: previewBuilder=builder
			Editor#1.previewBuilder() = Preview#1
			Preview#1: editor=Editor#2 status=Status#1
			Editor#2: previewBuilder=builder
			Editor#2.previewBuilder() = Preview#2
			Preview#2: editor=Editor#3 status=Status#2
			Editor#3: previewBuilder=builder
			Status#2: editor=Editor#3
			Status#1: editor=Editor#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `First` declares `theme` as a `SendableLazilyInstantiated` and `Second` as a `LazilyInstantiated`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenOneTypeIsASendableAndAPlainLazyValue() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
				releasedValueType(named: "First", declarations: ["@Instantiated public let theme: SendableLazilyInstantiated<Theme>"]),
				releasedValueType(named: "Second", declarations: ["@Instantiated public let theme: LazilyInstantiated<Theme>"]),
				releasedValueType(named: "Theme", conformances: ", Sendable"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: first=First#1 second=Second#1
			First#1: theme=lazy#1
			Second#1: theme=lazy#2
			lazy#1.instance = Theme#1
			lazy#2.instance = Theme#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `C` builds `B` again with a `SendableInstantiator`; `A`, above, builds it with an `Instantiator`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenASendableBuilderClosesALoopOnATypeAPlainBuilderBuilds() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "A", declarations: ["@Instantiated public let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "B", declarations: ["@Instantiated public let cBuilder: Instantiator<C>"]),
				releasedValueType(named: "C", declarations: ["@Instantiated public let otherBBuilder: SendableInstantiator<B>", "@Instantiated public let d: D"]),
				releasedValueType(named: "D"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: aBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: bBuilder=builder
			A#1.bBuilder() = B#1
			B#1: cBuilder=builder
			B#1.cBuilder() = C#1
			C#1: otherBBuilder=builder d=D#1
			C#1.otherBBuilder() = B#2
			B#2: cBuilder=builder
			B#2.cBuilder() = C#2
			C#2: otherBBuilder=builder d=D#2
			C#2.otherBBuilder() = B#3
			B#3: cBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Screen3` receives `model` and then `service`, and `Screen4` the other way round, in a loop that builds `Screen0` and
	/// its `model` again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBothValuesInTheRightPlaces_whenTypesInALoopReceiveThemInOppositeOrders() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let service: Service", "@Instantiated public let screen0Builder: Instantiator<Screen0>"]),
				releasedValueType(named: "Screen0", declarations: ["@Instantiated public let screen1Builder: Instantiator<Screen1>", "@Instantiated public let model: Model"]),
				releasedValueType(named: "Screen1", declarations: ["@Instantiated public let screen2Builder: Instantiator<Screen2>"]),
				releasedValueType(named: "Pane2", declarations: ["@Instantiated public let screen1Builder: Instantiator<Screen1>"]),
				releasedValueType(named: "Screen2", declarations: ["@Instantiated public let screen3Builder: Instantiator<Screen3>", "@Instantiated public let screen1Builder: Instantiator<Screen1>", "@Instantiated public let pane2: Pane2"]),
				releasedValueType(named: "Screen3", declarations: ["@Received public let model: Model", "@Received public let service: Service", "@Instantiated public let screen4Builder: Instantiator<Screen4>"]),
				releasedValueType(named: "Screen4", declarations: ["@Received public let service: Service", "@Received public let model: Model", "@Instantiated public let screen0Builder: Instantiator<Screen0>"]),
				releasedValueType(named: "Service"),
				releasedValueType(named: "Model"),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: service=Service#1 screen0Builder=builder
			Root#1.screen0Builder() = Screen0#1
			Screen0#1: screen1Builder=builder model=Model#1
			Screen0#1.screen1Builder() = Screen1#1
			Screen1#1: screen2Builder=builder
			Screen1#1.screen2Builder() = Screen2#1
			Screen2#1: screen3Builder=builder screen1Builder=builder pane2=Pane2#1
			Screen2#1.screen3Builder() = Screen3#1
			Screen3#1: model=Model#1 service=Service#1 screen4Builder=builder
			Screen3#1.screen4Builder() = Screen4#1
			Screen4#1: service=Service#1 model=Model#1 screen0Builder=builder
			Screen4#1.screen0Builder() = Screen0#2
			Screen0#2: screen1Builder=builder model=Model#2
			Screen2#1.screen1Builder() = Screen1#2
			Screen1#2: screen2Builder=builder
			Pane2#1: screen1Builder=builder
			Pane2#1.screen1Builder() = Screen1#3
			Screen1#3: screen2Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Ring0` receives `zeta` and its `Leaf` `alpha`; `Early`, built before them, receives `alpha`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBothValuesRoundTheLoop_whenAnEarlierSiblingReceivesTheSecondOneFirst() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let entry0: Entry0"]),
				releasedValueType(named: "Entry0", declarations: ["@Instantiated public let alpha: Alpha", "@Instantiated public let zeta: Zeta", "@Instantiated public let early: Early", "@Instantiated public let ring0Builder: Instantiator<Ring0>"]),
				releasedValueType(named: "Early", declarations: ["@Received(onlyIfAvailable: true) public let alpha: Alpha?"]),
				releasedValueType(named: "Ring0", declarations: ["@Received(onlyIfAvailable: true) public let zeta: Zeta?", "@Instantiated public let leaf: Leaf", "@Instantiated public let ring1Builder: Instantiator<Ring1>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) public let alpha: Alpha?"]),
				releasedValueType(named: "Ring1", declarations: ["@Instantiated public let ring0Builder: Instantiator<Ring0>"]),
				releasedValueType(named: "Alpha"),
				releasedValueType(named: "Zeta"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: entry0=Entry0#1
			Entry0#1: alpha=Alpha#1 zeta=Zeta#1 early=Early#1 ring0Builder=builder
			Early#1: alpha=Alpha#1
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

	/// As above, with `Ring0` receiving `zeta` under another name.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBothValuesRoundTheLoop_whenTheLoopsTypeRenamesOneOfThem() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let entry0: Entry0"]),
				releasedValueType(named: "Entry0", declarations: ["@Instantiated public let alpha: Alpha", "@Instantiated public let zeta: Zeta", "@Instantiated public let early: Early", "@Instantiated public let ring0Builder: Instantiator<Ring0>"]),
				releasedValueType(named: "Early", declarations: ["@Received(onlyIfAvailable: true) public let alpha: Alpha?"]),
				releasedValueType(named: "Ring0", declarations: [#"@Received(fulfilledByDependencyNamed: "zeta", ofType: Zeta.self) public let renamedZeta: Zeta"#, "@Instantiated public let leaf: Leaf", "@Instantiated public let ring1Builder: Instantiator<Ring1>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) public let alpha: Alpha?"]),
				releasedValueType(named: "Ring1", declarations: ["@Instantiated public let ring0Builder: Instantiator<Ring0>"]),
				releasedValueType(named: "Alpha"),
				releasedValueType(named: "Zeta"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: entry0=Entry0#1
			Entry0#1: alpha=Alpha#1 zeta=Zeta#1 early=Early#1 ring0Builder=builder
			Early#1: alpha=Alpha#1
			Entry0#1.ring0Builder() = Ring0#1
			Ring0#1: renamedZeta=Zeta#1 leaf=Leaf#1 ring1Builder=builder
			Leaf#1: alpha=Alpha#1
			Ring0#1.ring1Builder() = Ring1#1
			Ring1#1: ring0Builder=builder
			Ring1#1.ring0Builder() = Ring0#2
			Ring0#2: renamedZeta=Zeta#1 leaf=Leaf#2 ring1Builder=builder
			Leaf#2: alpha=Alpha#1
			Ring0#2.ring1Builder() = Ring1#2
			Ring1#2: ring0Builder=builder
			Ring1#2.ring0Builder() = Ring0#3
			Ring0#3: renamedZeta=Zeta#1 leaf=Leaf#3 ring1Builder=builder
			Leaf#3: alpha=Alpha#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each `Feature` declares `m` with a type of its own, and `Reader` beneath the first receives it under another name.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheReaderItsParentsModel_whenEveryParentDeclaresTheLabelWithATypeOfItsOwn() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let feature1: Feature1", "@Instantiated public let feature2: Feature2", "@Instantiated public let feature3: Feature3"]),
				releasedValueType(named: "Feature1", declarations: ["@Instantiated public let m: Model1", "@Instantiated public let reader: Reader"]),
				releasedValueType(named: "Feature2", declarations: ["@Instantiated public let m: Model2"]),
				releasedValueType(named: "Feature3", declarations: ["@Instantiated public let m: Model3"]),
				releasedValueType(named: "Reader", declarations: [#"@Received(fulfilledByDependencyNamed: "m", ofType: Model1.self, onlyIfAvailable: true) public let model: Model1?"#]),
				releasedValueType(named: "Model1"),
				releasedValueType(named: "Model2"),
				releasedValueType(named: "Model3"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: feature1=Feature1#1 feature2=Feature2#1 feature3=Feature3#1
			Feature1#1: m=Model1#1 reader=Reader#1
			Reader#1: model=Model1#1
			Feature2#1: m=Model2#1
			Feature3#1: m=Model3#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As above, with a reader beneath each `Feature`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachReaderItsParentsModel_whenEveryParentHasAReaderOfItsOwnType() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let feature1: Feature1", "@Instantiated public let feature2: Feature2", "@Instantiated public let feature3: Feature3"]),
				releasedValueType(named: "Feature1", declarations: ["@Instantiated public let m: Model1", "@Instantiated public let reader: Reader1"]),
				releasedValueType(named: "Model1"),
				releasedValueType(named: "Reader1", declarations: [#"@Received(fulfilledByDependencyNamed: "m", ofType: Model1.self, onlyIfAvailable: true) public let model: Model1?"#]),
				releasedValueType(named: "Feature2", declarations: ["@Instantiated public let m: Model2", "@Instantiated public let reader: Reader2"]),
				releasedValueType(named: "Model2"),
				releasedValueType(named: "Reader2", declarations: [#"@Received(fulfilledByDependencyNamed: "m", ofType: Model2.self, onlyIfAvailable: true) public let model: Model2?"#]),
				releasedValueType(named: "Feature3", declarations: ["@Instantiated public let m: Model3", "@Instantiated public let reader: Reader3"]),
				releasedValueType(named: "Model3"),
				releasedValueType(named: "Reader3", declarations: [#"@Received(fulfilledByDependencyNamed: "m", ofType: Model3.self, onlyIfAvailable: true) public let model: Model3?"#]),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: feature1=Feature1#1 feature2=Feature2#1 feature3=Feature3#1
			Feature1#1: m=Model1#1 reader=Reader1#1
			Reader1#1: model=Model1#1
			Feature2#1: m=Model2#1 reader=Reader2#1
			Reader2#1: model=Model2#1
			Feature3#1: m=Model3#1 reader=Reader3#1
			Reader3#1: model=Model3#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// A small app with what real ones hold: a shared value, a loop of screens, a `Sendable` builder, a lazy value, a rename
	/// and a value nothing declares.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenAppHoldsASharedValueALoopALazyValueARenameAndAMissingOptional() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let session: Session", "@Instantiated public let store: LazilyInstantiated<Store>", "@Instantiated public let homeBuilder: Instantiator<Home>", "@Instantiated public let worker: SendableInstantiator<Worker>"]),
				releasedValueType(named: "Session"),
				releasedValueType(named: "Store", declarations: ["@Received public let session: Session"]),
				releasedValueType(named: "Home", declarations: ["@Received public let session: Session", "@Received public let store: Store", "@Instantiated public let detailBuilder: Instantiator<Detail>", "@Received(onlyIfAvailable: true) public let banner: Banner?"]),
				releasedValueType(named: "Detail", declarations: ["@Received public let session: Session", "@Instantiated public let homeBuilder: Instantiator<Home>", #"@Received(fulfilledByDependencyNamed: "session", ofType: Session.self) public let account: Session"#]),
				releasedValueType(named: "Banner"),
				releasedValueType(named: "Worker"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: session=Session#1 store=lazy#1 homeBuilder=builder worker=builder
			Root#1.homeBuilder() = Home#1
			Home#1: session=Session#1 store=Store#1 detailBuilder=builder banner=nil
			Store#1: session=Session#1
			Home#1.detailBuilder() = Detail#1
			Detail#1: session=Session#1 homeBuilder=builder account=Session#1
			Detail#1.homeBuilder() = Home#2
			Home#2: session=Session#1 store=Store#1 detailBuilder=builder banner=nil
			Home#2.detailBuilder() = Detail#2
			Detail#2: session=Session#1 homeBuilder=builder account=Session#1
			Detail#2.homeBuilder() = Home#3
			Home#3: session=Session#1 store=Store#1 detailBuilder=builder banner=nil
			Root#1.worker() = Worker#1
			lazy#1.instance = Store#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each layer builds the next twice as a constant, and all receive the root’s `session`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsAValuePerRoute_whenEveryLayerBuildsTheNextTwice() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let session: Session", "@Instantiated public let layer: Layer1"]),
				releasedValueType(named: "Layer1", declarations: ["@Received public let session: Session", "@Instantiated public let first: Layer2", "@Instantiated public let second: Layer2"]),
				releasedValueType(named: "Layer2", declarations: ["@Received public let session: Session", "@Instantiated public let first: Layer3", "@Instantiated public let second: Layer3"]),
				releasedValueType(named: "Layer3", declarations: ["@Received public let session: Session"]),
				releasedValueType(named: "Session"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: session=Session#1 layer=Layer1#1
			Layer1#1: session=Session#1 first=Layer2#1 second=Layer2#2
			Layer2#1: session=Session#1 first=Layer3#1 second=Layer3#2
			Layer3#1: session=Session#1
			Layer3#2: session=Session#1
			Layer2#2: session=Session#1 first=Layer3#3 second=Layer3#4
			Layer3#3: session=Session#1
			Layer3#4: session=Session#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The root declares `credential` and builds `Alpha`, whose loop with `Beta` declares it again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheNearestCredential_whenALoopWithASendableBuilderDeclaresItAgain() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let credential: Credential", "@Instantiated public let alphaBuilder: Instantiator<Alpha>"]),
				releasedValueType(named: "Alpha", conformances: ", Sendable", declarations: ["@Received public let credential: Credential", "@Instantiated public let betaBuilder: SendableInstantiator<Beta>"]),
				releasedValueType(named: "Beta", declarations: ["@Instantiated public let credential: Credential", "@Instantiated public let alphaBuilder: Instantiator<Alpha>"]),
				releasedValueType(named: "Credential", conformances: ", Sendable"),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: credential=Credential#1 alphaBuilder=builder
			Root#1.alphaBuilder() = Alpha#1
			Alpha#1: credential=Credential#1 betaBuilder=builder
			Alpha#1.betaBuilder() = Beta#1
			Beta#1: credential=Credential#2 alphaBuilder=builder
			Beta#1.alphaBuilder() = Alpha#2
			Alpha#2: credential=Credential#2 betaBuilder=builder
			Alpha#2.betaBuilder() = Beta#2
			Beta#2: credential=Credential#3 alphaBuilder=builder
			Beta#2.alphaBuilder() = Alpha#3
			Alpha#3: credential=Credential#3 betaBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each of three links builds the one above and the one below again, and the last builds `Tail` by a
	/// `SendableInstantiator`, which builds it again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenASendableBuilderEndsAChainWhereEachTypeBuildsTheOneAbove() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let link0Builder: Instantiator<Link0>"]),
				releasedValueType(named: "Link0", declarations: ["@Instantiated public let link1Builder: Instantiator<Link1>"]),
				releasedValueType(named: "Link1", declarations: ["@Instantiated public let link0Builder: Instantiator<Link0>", "@Instantiated public let link2Builder: Instantiator<Link2>"]),
				releasedValueType(named: "Link2", declarations: ["@Instantiated public let link1Builder: Instantiator<Link1>", "@Instantiated public let tailBuilder: SendableInstantiator<Tail>"]),
				releasedValueType(named: "Tail", declarations: ["@Instantiated public let link2Builder: Instantiator<Link2>"]),
			],
			laps: 1,
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: link0Builder=builder
			Root#1.link0Builder() = Link0#1
			Link0#1: link1Builder=builder
			Link0#1.link1Builder() = Link1#1
			Link1#1: link0Builder=builder link2Builder=builder
			Link1#1.link0Builder() = Link0#2
			Link0#2: link1Builder=builder
			Link1#1.link2Builder() = Link2#1
			Link2#1: link1Builder=builder tailBuilder=builder
			Link2#1.link1Builder() = Link1#2
			Link1#2: link0Builder=builder link2Builder=builder
			Link1#2.link0Builder() = Link0#3
			Link0#3: link1Builder=builder
			Link2#1.tailBuilder() = Tail#1
			Tail#1: link2Builder=builder
			Tail#1.link2Builder() = Link2#2
			Link2#2: link1Builder=builder tailBuilder=builder
			Link2#2.link1Builder() = Link1#3
			Link1#3: link0Builder=builder link2Builder=builder
			Link1#3.link0Builder() = Link0#4
			Link0#4: link1Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
