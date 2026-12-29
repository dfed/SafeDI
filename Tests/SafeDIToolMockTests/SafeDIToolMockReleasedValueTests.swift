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

/// What a generated `mock()` builds outside the loop tests of `SafeDIToolMockLoopReleasedValueTests`, compared with what
/// published SafeDI 2.4.6 built from the same fixture: a label the mock binds in two forms,
/// configurations set deep in the tree, a type built both by its hand-written mock method and by its initializer, and an
/// optional value nobody provides. Each test compiles the fixture and its generated code with a program that prints the
/// values it meets, and compares the print with 2.4.6's, which is written in the test, in both orders of each type's
/// properties. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled, and only the
/// tests that also compare the generated text judge anything.
struct SafeDIToolMockReleasedValueTests: ~Copyable {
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

	/// `Other` receives `tracker` only if available as `(any Tracking)?`, and `Home` beneath it requires `tracker: Tracker`, so the
	/// mock binds the label in two forms. The override reaches `Badge` beside `Home`, but neither `Other` nor its custom
	/// builder, from `Screen.mock` and from `Other.mock` alike: a type beneath `Other` needs the label as another type, so an app
	/// gives `Other` `nil` too. As in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenTypeBeneathRequiresLabelInAnotherForm(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.twoFormsFixture : Self.twoFormsReversedFixture,
			running: Self.twoFormsProgram,
			printed: #"""
			Screen.mock, tracker T: other=nil home=T badge=nil title=badge
			Screen.mock, tracker T, override O: other=nil home=T badge=O title=badge
			Screen.mock, tracker T, override O, other custom: other=custom got nil home=T badge=O title=badge
			Screen.mock, tracker T, override O, badge custom: other=nil home=T badge=O title=custom got O
			Other.mock, tracker T: other=nil home=T badge=nil title=badge
			Other.mock, tracker T, override O: other=nil home=T badge=O title=badge
			Other.mock, tracker T, override O, home custom: other=nil home=home got T badge=O title=badge
			"""#,
		)
	}

	/// A type that needs a label from above in one form leaves no other form of it for the types beneath: in an app, the
	/// nearest declaration gives one form only. So `Lower` and `Needle` get `nil`, also where the caller overrides the builder
	/// that `Leaf` reads, as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenTypeAboveItRequiresLabelInAnotherForm(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.requiredInOtherFormFixture : Self.requiredInOtherFormReversedFixture,
			running: Self.requiredInOtherFormProgram,
			printed: #"""
			Root.mock: leaf=thing middle leaf=thing upper=thing lower=nil meter=A dial=G needle=nil
			Root.mock, thing T: leaf=thing middle leaf=thing upper=T lower=nil meter=A dial=G needle=nil
			Root.mock, builder B: leaf=B middle leaf=B upper=thing lower=nil meter=A dial=G needle=nil
			Root.mock, lower custom: leaf=thing middle leaf=thing upper=thing lower=custom got nil meter=A dial=G needle=nil
			"""#,
		)
	}

	/// The override of a label that `mock()` offers for the types that receive it only if available reaches each of them but
	/// those a type that requires the label in another form builds itself, the mocked type included, as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverrideOnlyToReceiversNotBuiltByRequirerOfOtherForm_whenMockedTypeAlsoRequiresLabelInAnotherForm(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.mockedTypeRequiresOtherFormFixture : Self.mockedTypeRequiresOtherFormReversedFixture,
			running: Self.mockedTypeRequiresOtherFormProgram,
			printed: #"""
			Screen.mock: user=user badge=nil menu badge=nil panel user=user badge=nil
			Screen.mock, account A: user=user badge=nil menu badge=A panel user=user badge=nil
			Screen.mock, user U, account A: user=U badge=nil menu badge=A panel user=U badge=nil
			"""#,
		)
	}

	/// `Client`, which builds `Feed` again, requires `token` as a builder. The override of `token` that `mock()` offers for the
	/// types that receive it only if available reaches the `Badge` of `Feed` in every round, but neither the one `Client`
	/// builds itself nor the one in its `Panel`, which stand beside the loop, as in 2.4.6. Without it each `Badge` gets `nil`.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverrideAroundLoopAndNotBesideIt_whenTypeOfLoopRequiresLabelInAnotherForm(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.loopRequiresOtherFormFixture : Self.loopRequiresOtherFormReversedFixture,
			running: Self.loopRequiresOtherFormProgram,
			printed: #"""
			Screen.mock: 1 badge=nil client=nil panel=nil | 2 badge=nil client=nil panel=nil | 3 badge=nil client=nil panel=nil
			Screen.mock, token T: 1 badge=T client=nil panel=nil | 2 badge=T client=nil panel=nil | 3 badge=T client=nil panel=nil
			Screen.mock, builder's token B: 1 badge=nil client=nil panel=nil | 2 badge=nil client=nil panel=nil | 3 badge=nil client=nil panel=nil
			"""#,
		)
	}

	/// `Feed` requires `token` as a value, and each type that goes on around the loop is built in a `@Sendable` function, which
	/// cannot capture the `Instantiator<Token>` of the override. The mock compiles, and the override reaches only the `Badge`
	/// beside the loop, as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesBuilderOverrideOnlyOutsideSendableFunctions_whenTypeOfLoopRequiresLabelAsValue(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.sendableLoopRequiresOtherFormFixture : Self.sendableLoopRequiresOtherFormReversedFixture,
			running: Self.sendableLoopRequiresOtherFormProgram,
			printed: #"""
			Screen.mock: badge=nil | 1 token=token client=nil | 2 token=token client=nil
			Screen.mock, token's builder B: badge=B | 1 token=token client=nil | 2 token=token client=nil
			"""#,
		)
	}

	/// `mock()` offers an override of `token` as a builder, which `Badge` gets. `Feed` receives one as well, and builds
	/// `Client`, which requires `token` as a value. `Feed` is built in a `@Sendable` function, which cannot capture the
	/// override, so the mock compiles and gives `Feed` `nil`, as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToTypeBuiltInSendableFunction_whenTypeBeneathItRequiresLabelOfItsBuilderAsValue(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.sendableBuilderAboveOtherFormFixture : Self.sendableBuilderAboveOtherFormReversedFixture,
			running: Self.sendableBuilderAboveOtherFormProgram,
			printed: #"""
			Screen.mock: badge=nil feed=nil client=token
			Screen.mock, token V: badge=nil feed=nil client=V
			Screen.mock, token's builder B: badge=B feed=nil client=token
			"""#,
		)
	}

	/// `Screen` receives `token` only if available, `Reader` reads the same one under another name, also only if available, and
	/// `Carrier` beneath requires `token` as a builder. The mock binds both forms, and `Screen` is passed the override of its
	/// own form. `Reader`, which builds `Carrier`, gets `nil`, as in an app. Both as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesMockedTypeOverrideOfItsForm_whenAliasBeneathNamesItAndAnotherTypeRequiresLabelAsBuilder(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.aliasBesideOtherFormFixture : Self.aliasBesideOtherFormReversedFixture,
			running: Self.aliasBesideOtherFormProgram,
			printed: #"""
			Screen.mock: screen=nil reader=nil carrier=token
			Screen.mock, token's value V: screen=V reader=nil carrier=token
			Screen.mock, token's builder B: screen=nil reader=nil carrier=B
			"""#,
		)
	}

	/// `Shelf` receives `device` only if available as a `Lamp`, and `Room`, which builds `Screen` again, requires `device` as a
	/// `Fan`. The lamp that a test sets reaches the first round's `Shelf`. In each later round `Room` stands above `Shelf` and
	/// hides the lamp, as in an app and in 2.4.6. The fan reaches `Room` in every round, set with the lamp or without it.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverrideInFirstRoundAlone_whenTypeThatBuildsMockedTypeAgainRequiresLabelAsAnotherType(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.loopBackRequiresOtherTypeFixture : Self.loopBackRequiresOtherTypeReversedFixture,
			running: Self.loopBackRequiresOtherTypeProgram,
			printed: #"""
			Screen.mock: 1 shelf=nil room=fan | 2 shelf=nil room=fan | 3 shelf=nil room=fan
			Screen.mock, lamp L: 1 shelf=L room=fan | 2 shelf=nil room=fan | 3 shelf=nil room=fan
			Screen.mock, fan F: 1 shelf=nil room=F | 2 shelf=nil room=F | 3 shelf=nil room=F
			Screen.mock, lamp L, fan F: 1 shelf=L room=F | 2 shelf=nil room=F | 3 shelf=nil room=F
			"""#,
		)
	}

	/// A mock's functions read the values `mock()` holds from around them, except where another call hands a different value of
	/// the same label: `Detail`, two levels down in a loop, forwards `user` again, and `Item` and `Row`, in `Sendable` builders,
	/// declare `tracker` and `user` again. Each type holds the value of the nearest place above it, in every round, as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueOfNearestPlace_whenLoopAndThreadSafeBuilderDeclareLabelsOfTheMockAgain(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.declaredAgainFixture : Self.declaredAgainReversedFixture,
			running: Self.declaredAgainProgram,
			printed: #"""
			Screen.mock: U tracker [U tracker]
			Screen.mock, entry: 0 U tracker [U tracker] | 1 round 1 tracker -> round 1 tracker [round 1 tracker] | 2 round 2 tracker -> round 2 tracker [round 2 tracker] | 3 round 3 tracker -> round 3 tracker [round 3 tracker]
			Screen.mock, item: U tracker [U tracker U tracker] [row tracker row tracker]
			Screen.mock, one tracker: true
			Screen.mock, tracker T: U T [U T]
			Screen.mock, tracker T, entry: 0 U T [U T] | 1 round 1 T -> round 1 T [round 1 T] | 2 round 2 T -> round 2 T [round 2 T] | 3 round 3 T -> round 3 T [round 3 T]
			Screen.mock, tracker T, item: U tracker [U tracker U tracker] [row tracker row tracker]
			Screen.mock, tracker T, one tracker: true
			Screen.mock, item's tracker I: U tracker [U tracker]
			Screen.mock, item's tracker I, entry: 0 U tracker [U tracker] | 1 round 1 tracker -> round 1 tracker [round 1 tracker] | 2 round 2 tracker -> round 2 tracker [round 2 tracker] | 3 round 3 tracker -> round 3 tracker [round 3 tracker]
			Screen.mock, item's tracker I, item: U I [U I U I] [row I row I]
			Screen.mock, item's tracker I, one tracker: true
			Entry.mock: 0 U P [U P] | 1 round 1 P -> round 1 P [round 1 P] | 2 round 2 P -> round 2 P [round 2 P] | 3 round 3 P -> round 3 P [round 3 P]
			"""#,
		)
	}

	/// A configuration set three and four levels beneath the mock, through a plain child and through an instantiator, and a
	/// custom builder there, as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_appliesConfiguration_whenFieldIsSetThreeLevelsDown(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.threeLevelsFixture : Self.threeLevelsReversedFixture,
			running: Self.threeLevelsProgram,
			printed: #"""
			Screen.mock, default: title=screen limit=1 | row row=row cell=cell badge=badge | built row=row cell=cell badge=badge
			Screen.mock, cell label three down: title=screen limit=1 | row row=row cell=deep badge=badge | built row=row cell=cell badge=badge
			Screen.mock, badge text four down: title=screen limit=1 | row row=row cell=cell badge=deeper | built row=row cell=cell badge=badge
			Screen.mock, builder's cell three down: title=screen limit=1 | row row=row cell=cell badge=badge | built row=row cell=built deep badge=badge
			Screen.mock, builder row name and title: title=T limit=1 | row row=row cell=cell badge=badge | built row=second cell=cell badge=badge
			Screen.mock, cell custom three down: title=screen limit=1 | row row=row cell=custom x badge=custom badge | built row=row cell=cell badge=badge
			Screen.mock, row custom two down: title=screen limit=1 | row row=custom row cell=inner badge=badge | built row=row cell=cell badge=badge
			Cell.mock, badge text: badge=own
			"""#,
		)
	}

	/// `Fern`, declared through an `@Instantiable` extension, is built with its `instantiate()` as `Fern` and with its
	/// hand-written mock method as `any Greeting`, by the mock root and again by `Leaf` in each round of a loop through the
	/// `leafBuilder` that each `Fern` receives. Each build reads the entry of its own place, also when set through the loop's
	/// configuration, as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachPlaceWithItsOwnEntry_whenLoopBuildsTypeByMockMethodAndByInstantiate(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.mockMethodAndInitFixture : Self.mockMethodAndInitReversedFixture,
			running: propertyOrder == .declared ? Self.mockMethodAndInitProgram : Self.mockMethodAndInitReversedProgram,
			printed: #"""
			Root.mock fern, route iii: start=sample | 1 again=sample leaf=leaf | 2 again=sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock greeting, route iii: start=made by sample, sample | 1 again=sample leaf=leaf | 2 again=sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock F/G fern, route iii: start=F | 1 again=sample leaf=leaf | 2 again=sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock F/G greeting, route iii: start=made by sample, G | 1 again=sample leaf=leaf | 2 again=sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock custom fern, route iii: start=custom fern sample | 1 again=sample leaf=leaf | 2 again=sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock custom greeting, route iii: start=custom greeting sample | 1 again=sample leaf=leaf | 2 again=sample leaf=leaf | 3 again=sample leaf=leaf
			Fern.mock title M, route iii: start=made by sample, M | 1 again=sample leaf=leaf | 2 again=sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock leaf's again LA, fern, route iii: start=sample | 1 again=LA leaf=leaf | 2 again=LA leaf=leaf | 3 again=LA leaf=leaf
			Root.mock leaf's greeting LG, greeting, route iii: start=made by sample, sample | 1 again=sample leaf=leaf | 2 again=sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock fern, route sss: start=sample | 1 greeting=made by sample, sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock greeting, route sss: start=made by sample, sample | 1 greeting=made by sample, sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock F/G fern, route sss: start=F | 1 greeting=made by sample, sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock F/G greeting, route sss: start=made by sample, G | 1 greeting=made by sample, sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock custom fern, route sss: start=custom fern sample | 1 greeting=made by sample, sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock custom greeting, route sss: start=custom greeting sample | 1 greeting=made by sample, sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Fern.mock title M, route sss: start=made by sample, M | 1 greeting=made by sample, sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock leaf's again LA, fern, route sss: start=sample | 1 greeting=made by sample, sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock leaf's greeting LG, greeting, route sss: start=made by sample, sample | 1 greeting=made by sample, LG leaf=leaf | 2 greeting=made by sample, LG leaf=leaf | 3 greeting=made by sample, LG leaf=leaf
			Root.mock fern, route isi: start=sample | 1 again=sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock greeting, route isi: start=made by sample, sample | 1 again=sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock F/G fern, route isi: start=F | 1 again=sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock F/G greeting, route isi: start=made by sample, G | 1 again=sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock custom fern, route isi: start=custom fern sample | 1 again=sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock custom greeting, route isi: start=custom greeting sample | 1 again=sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 again=sample leaf=leaf
			Fern.mock title M, route isi: start=made by sample, M | 1 again=sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 again=sample leaf=leaf
			Root.mock leaf's again LA, fern, route isi: start=sample | 1 again=LA leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 again=LA leaf=leaf
			Root.mock leaf's greeting LG, greeting, route isi: start=made by sample, sample | 1 again=sample leaf=leaf | 2 greeting=made by sample, LG leaf=leaf | 3 again=sample leaf=leaf
			Root.mock fern, route sis: start=sample | 1 greeting=made by sample, sample leaf=leaf | 2 again=sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock greeting, route sis: start=made by sample, sample | 1 greeting=made by sample, sample leaf=leaf | 2 again=sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock F/G fern, route sis: start=F | 1 greeting=made by sample, sample leaf=leaf | 2 again=sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock F/G greeting, route sis: start=made by sample, G | 1 greeting=made by sample, sample leaf=leaf | 2 again=sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock custom fern, route sis: start=custom fern sample | 1 greeting=made by sample, sample leaf=leaf | 2 again=sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock custom greeting, route sis: start=custom greeting sample | 1 greeting=made by sample, sample leaf=leaf | 2 again=sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Fern.mock title M, route sis: start=made by sample, M | 1 greeting=made by sample, sample leaf=leaf | 2 again=sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock leaf's again LA, fern, route sis: start=sample | 1 greeting=made by sample, sample leaf=leaf | 2 again=LA leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			Root.mock leaf's greeting LG, greeting, route sis: start=made by sample, sample | 1 greeting=made by sample, LG leaf=leaf | 2 again=sample leaf=leaf | 3 greeting=made by sample, LG leaf=leaf
			Leaf.mock A/G again, route isi: start=A | 1 again=sample leaf=leaf | 2 greeting=made by sample, sample leaf=leaf | 3 again=sample leaf=leaf
			Leaf.mock A/G greeting, route sis: start=made by sample, G | 1 greeting=made by sample, sample leaf=leaf | 2 again=sample leaf=leaf | 3 greeting=made by sample, sample leaf=leaf
			"""#,
		)
	}

	/// `Top` is built with its initializer by `topBuilder` and with its hand-written `mockOnly` mock method `fake` by `topP`, both
	/// round a loop through the `middleBuilder` each `Top` instantiates; `Middle.mock` is the loop's only mock. A `Top` the loop
	/// builds again reads the entry of the nearest place above it that builds `Top` the same way, and has none (the
	/// configuration's defaults) where no place above builds it that way, as the manual says and as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsAgainWithEntryOfNearestPlaceBuildingTheSameWay_whenLoopBuildsTypeByInitializerAndByMockOnlyMethod(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.sameWayFixture : Self.sameWayReversedFixture,
			running: propertyOrder == .declared ? Self.sameWayProgram : Self.sameWayReversedProgram,
			printed: #"""
			Middle.mock, route iii: | 1 init=fake | 2 init=fake | 3 init=fake
			Middle.mock I, route iii: | 1 init=I | 2 init=I | 3 init=I
			Middle.mock F, route iii: | 1 init=fake | 2 init=fake | 3 init=fake
			Middle.mock I/F, route iii: | 1 init=I | 2 init=I | 3 init=I
			Middle.mock custom, route iii: | 1 init=custom init fake | 2 init=custom init fake | 3 init=custom init fake
			Middle.mock, route fff: | 1 fake=made by fake, fake | 2 fake=made by fake, fake | 3 fake=made by fake, fake
			Middle.mock I, route fff: | 1 fake=made by fake, fake | 2 fake=made by fake, fake | 3 fake=made by fake, fake
			Middle.mock F, route fff: | 1 fake=made by fake, F | 2 fake=made by fake, F | 3 fake=made by fake, F
			Middle.mock I/F, route fff: | 1 fake=made by fake, F | 2 fake=made by fake, F | 3 fake=made by fake, F
			Middle.mock custom, route fff: | 1 fake=custom fake fake | 2 fake=custom fake fake | 3 fake=custom fake fake
			Middle.mock, route ifi: | 1 init=fake | 2 fake=made by fake, fake | 3 init=fake
			Middle.mock I, route ifi: | 1 init=I | 2 fake=made by fake, fake | 3 init=I
			Middle.mock F, route ifi: | 1 init=fake | 2 fake=made by fake, fake | 3 init=fake
			Middle.mock I/F, route ifi: | 1 init=I | 2 fake=made by fake, fake | 3 init=I
			Middle.mock custom, route ifi: | 1 init=custom init fake | 2 fake=made by fake, fake | 3 init=custom init fake
			Middle.mock, route fif: | 1 fake=made by fake, fake | 2 init=fake | 3 fake=made by fake, fake
			Middle.mock I, route fif: | 1 fake=made by fake, fake | 2 init=fake | 3 fake=made by fake, fake
			Middle.mock F, route fif: | 1 fake=made by fake, F | 2 init=fake | 3 fake=made by fake, F
			Middle.mock I/F, route fif: | 1 fake=made by fake, F | 2 init=fake | 3 fake=made by fake, F
			Middle.mock custom, route fif: | 1 fake=custom fake fake | 2 init=fake | 3 fake=custom fake fake
			Middle.mock, route iff: | 1 init=fake | 2 fake=made by fake, fake | 3 fake=made by fake, fake
			Middle.mock I, route iff: | 1 init=I | 2 fake=made by fake, fake | 3 fake=made by fake, fake
			Middle.mock F, route iff: | 1 init=fake | 2 fake=made by fake, fake | 3 fake=made by fake, fake
			Middle.mock I/F, route iff: | 1 init=I | 2 fake=made by fake, fake | 3 fake=made by fake, fake
			Middle.mock custom, route iff: | 1 init=custom init fake | 2 fake=made by fake, fake | 3 fake=made by fake, fake
			Middle.mock, route fii: | 1 fake=made by fake, fake | 2 init=fake | 3 init=fake
			Middle.mock I, route fii: | 1 fake=made by fake, fake | 2 init=fake | 3 init=fake
			Middle.mock F, route fii: | 1 fake=made by fake, F | 2 init=fake | 3 init=fake
			Middle.mock I/F, route fii: | 1 fake=made by fake, F | 2 init=fake | 3 init=fake
			Middle.mock custom, route fii: | 1 fake=custom fake fake | 2 init=fake | 3 init=fake
			"""#,
		)
	}

	/// An optional value nobody provides (`detecting`) is an override of the mock; the `Feed` a `SendableInstantiator` builds gets
	/// the passed one too, as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalOverrideToThreadSafeBuilder_whenNothingProvidesOptionalValue(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.group4OptionalOverrideArrivesNilFixture : Self.group4OptionalOverrideArrivesNilReversedFixture,
			running: Self.group4OptionalOverrideArrivesNilProgram,
			printed: #"""
			screen's feed: the passed one
			row's feed: the passed one
			nothing passed: nil
			"""#,
		)
	}

	/// A type that receives its own `SendableInstantiator` and instantiates an optional value nobody provides: the passed override
	/// reaches every round, as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalOverrideToEveryRound_whenThreadSafeLoopInstantiatesOptionalValueNobodyProvides(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.group4OptionalOverrideArrivesNilOneTypeFixture : Self.group4OptionalOverrideArrivesNilOneTypeReversedFixture,
			running: Self.group4OptionalOverrideArrivesNilOneTypeProgram,
			printed: #"""
			the mocked node: the passed one
			round 2: the passed one
			round 3: the passed one
			"""#,
		)
	}

	/// `Screen` forwards `user`, and its `Panel` takes a `LazilyInstantiated<User>` of the same label. The `Worker` built in a
	/// `@Sendable` function and the `Badge` beside it are handed the forwarded user, and only `Panel` the wrapper's own. `Page`
	/// takes the label as both kinds of lazy wrapper, of which only the `Sendable` one may be read in the `@Sendable` function.
	/// As in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsThreadSafeBuilderAndPlainReaderPassedValue_whenMockAlsoTakesLazyWrappersOfItsLabel(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.twoLazyFormsFixture : Self.twoLazyFormsReversedFixture,
			running: Self.twoLazyFormsProgram,
			printed: #"""
			Screen.mock, user U: user=U panel=user worker=U badge=U
			Screen.mock, user U, panel's user P: user=U panel=P worker=U badge=U
			Page.mock: panel=user gauge=user worker=user badge=user
			"""#,
		)
	}

	/// `Screen` instantiates `user` lazily, and its mock takes another `User` for `Gauge`, which `Screen` receives and which
	/// takes `user` in the other kind of lazy wrapper. `Panel`, which `Screen` builds, receives what `Screen` declares, as in
	/// an app. This is a deliberate difference from 2.4.6, which hands `Panel` the value taken for `Gauge`.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsChildValueMockedTypeDeclares_whenMockAlsoTakesValueOfItsLabelForAnotherType(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.ownLazyValueFixture : Self.ownLazyValueReversedFixture,
			running: Self.ownLazyValueProgram,
			printed: #"""
			Screen.mock: screen=screen’s panel=screen’s gauge=gauge’s
			"""#,
		)
	}

	/// `Screen`, which the mock of `Window` builds, instantiates `user` lazily, and the mock takes another `User` for `Gauge`,
	/// which takes `user` in the other kind of lazy wrapper. `Panel`, which `Screen` builds, receives what `Screen` declares.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsChildValueItsBuilderDeclares_whenMockAlsoTakesValueOfItsLabelForAnotherType(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.lazyValueOfChildFixture : Self.lazyValueOfChildReversedFixture,
			running: Self.lazyValueOfChildProgram,
			printed: #"""
			Window.mock: screen=screen’s panel=screen’s gauge=gauge’s
			"""#,
		)
	}

	/// The initializer of `Counter` takes `count` as a `@Sendable @autoclosure`, which `mock()` hands the value its configuration
	/// holds at each of the two places that build a `Counter`, as in 2.4.6.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachPlaceItsOwnDefault_whenDefaultIsSendableAutoclosure(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: propertyOrder == .declared ? Self.sendableAutoclosureFixture : Self.sendableAutoclosureReversedFixture,
			running: Self.sendableAutoclosureProgram,
			printed: #"""
			Parent.mock: own=1 child's=1
			Parent.mock, own count 2: own=2 child's=1
			Parent.mock, child's count 3: own=1 child's=3
			"""#,
		)
	}

	/// `Service` is built with its initializer by `Holder` and with its hand-written mock method by the `Ticker` beneath it. Its
	/// configuration describes the initializer, so the mock method is called with its own defaults, as in 2.4.6.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsMockMethodWithItsDefaults_whenTypeBuiltByInitializerIsBuiltByMockMethodBeneathItself() async throws {
		try await expectReleasedPrint(
			of: Self.leftOutMockMethodFixture,
			running: Self.leftOutMockMethodProgram,
			printed: #"""
			Holder.mock: stub > made by mock, stub, calm
			Holder.mock, service S: S > made by mock, stub, calm
			"""#,
		)
	}

	/// A loop of three mocked types, `Parser`, `Client` and `Screen`, behind thread-safe builders: once a mock above the loop
	/// enters it at `Parser`, the loop is cut at `Screen`’s `parserBuilder`, which leaves `Screen.SafeDIMockConfiguration`
	/// and adds `clientBuilder` to `Parser`’s. The configurations are compared in full with 2.4.6’s text, which they keep.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_dropsConfigurationFieldWhereLoopIsCut_whenAnotherMockEntersLoopFromAbove(propertyOrder: PropertyOrder) async throws {
		let loop = propertyOrder == .declared ? Self.cutLoopFixture : Self.cutLoopReversedFixture
		let above = propertyOrder == .declared ? Self.cutLoopAboveFixture : Self.cutLoopAboveReversedFixture
		let alone = try await executeSafeDIToolTest(swiftFileContent: [loop], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let entered = try await executeSafeDIToolTest(swiftFileContent: [loop, above], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(Self.configurationDeclarations(in: alone.generatedFiles ?? [:]) == (propertyOrder == .declared ? Self.cutLoopAloneConfiguration : Self.cutLoopAloneReversedConfiguration))
		#expect(Self.configurationDeclarations(in: entered.generatedFiles ?? [:]) == (propertyOrder == .declared ? Self.cutLoopEnteredConfiguration : Self.cutLoopEnteredReversedConfiguration))
	}

	/// A loop builds `Service` with its initializer, for `erased`, and with its hand-written mock method, for `shared`. Each
	/// place says which of the two it is, so each reads its own `name` in every round.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsConfigurationOfEachConstruction_whenLoopBuildsTypeWithInitializerAndWithHandWrittenMock() async throws {
		try await expect(
			generated: Self.twoConstructionsText,
			of: Self.twoConstructionsFixture,
			running: Self.twoConstructionsProgram,
			printed: #"""
			Holder.mock: stub stub/stub > stub stub/stub
			Holder.mock, shared S and erased E: stub S/E > stub S/E
			"""#,
		)
	}

	/// The overrides offer the plain `leaf` that `Bough` receives only if available, which `Orchard`’s own builder `leaf` hides
	/// from it, so `mock()` binds only `tag`, which `Bough` reads. 2.4.6 offers both as well.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsOnlyOverrideATypeReads_whenItAlsoOffersValueNothingReads() async throws {
		try await expect(
			generated: Self.valueNothingReadsText,
			of: Self.valueNothingReadsFixture,
			running: Self.valueNothingReadsProgram,
			printed: #"""
			Orchard.mock: leaf nil, tag nil > leaf nil, tag nil
			Orchard.mock, leaf L and tag T: leaf nil, tag T > leaf nil, tag T
			"""#,
		)
	}

	/// `Leaf`’s builder hides the lazy `leaf` from the `Reader` it builds, and `Basket` instantiates that value, so `mock()`
	/// still binds what it takes for `Basket`, as in 2.4.6.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsValueATypeInstantiates_whenThreadSafeBuilderHidesItFromTypeThatReceivesIt() async throws {
		try await expect(
			generated: Self.hiddenLazyValueText,
			of: Self.hiddenLazyValueFixture,
			running: Self.hiddenLazyValueProgram,
			printed: "Screen.mock: basket P, reader nil",
		)
	}

	/// `Nook` is built outside the `@Sendable` function of `nookBuilder` and inside it, and nothing fulfills its `lamp`, whose type
	/// isn’t `Sendable`. The override reaches both, which Swift 5 compiles.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideOfUnavailableValueToBothBuilds_whenOneStandsInSendableFunctionAndValueIsNotSendable(propertyOrder: PropertyOrder) async throws {
		let declarations = ["@Instantiated public let nookBuilder: SendableInstantiator<Nook>", "@Instantiated public let nook: Nook"]
		try await expectReleasedPrint(
			of: """
			public protocol Lamp {}
			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(\(propertyOrder == .declared ? "nookBuilder: SendableInstantiator<Nook>, nook: Nook" : "nook: Nook, nookBuilder: SendableInstantiator<Nook>")) { self.nookBuilder = nookBuilder; self.nook = nook }
			    \((propertyOrder == .declared ? declarations : declarations.reversed()).joined(separator: "\n    "))
			}
			@Instantiable
			public final class Nook: Instantiable {
			    public init(lamp: (any Lamp)?) { self.lamp = lamp }
			    @Instantiated(onlyIfAvailable: true) public let lamp: (any Lamp)?
			}
			""",
			running: """
			final class TestLamp: Lamp {}
			let lamp = TestLamp()
			let set = Home.mock(safeDIOverrides: .init(lamp: lamp))
			print("set:", set.nook.lamp as? TestLamp === lamp, set.nookBuilder.instantiate().lamp as? TestLamp === lamp)
			let unset = Home.mock()
			print("unset:", unset.nook.lamp == nil, unset.nookBuilder.instantiate().lamp == nil)
			""",
			printed: """
			set: true true
			unset: true true
			""",
			swiftLanguageMode: "5",
		)
	}

	/// The builders of `Home` forward an `async` closure, alone and in a tuple. Their code spells the whole type of each builder in
	/// an expression, where Swift doesn’t read every type that it reads after a colon.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_runsForwardedClosures_whenErasedBuildersForwardAsyncClosures(propertyOrder: PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: Self.asyncClosuresFixture(propertyOrder),
			running: #"""
			let passed = Lamp(); passed.name = "the test’s"
			for home in [Root().home, Home.mock(), Home.mock(safeDIOverrides: .init(lamp: { passed }))] {
			    await home.runnerBuilder.instantiate((title: "runner", work: { print("work") })).run()
			    await home.plainBuilder.instantiate { print("plain work") }.run()
			}
			"""#,
			printed: """
			work
			runner lamp made
			plain work
			plain
			work
			runner lamp made
			plain work
			plain
			work
			runner lamp the test’s
			plain work
			plain
			""",
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	enum PropertyOrder: CaseIterable, CustomTestStringConvertible {
		/// Each type's properties in the order the fixture declares them.
		case declared
		/// Each type's properties in the other order.
		case reversed

		var testDescription: String {
			switch self {
			case .declared: "declared"
			case .reversed: "reversed"
			}
		}
	}

	/// Every type’s `SafeDIMockConfiguration` extension in `generatedFiles`, whichever file holds it, sorted and joined: the
	/// configurations a test can set, compared in full and independent of how the mocks around them are written.
	private static func configurationDeclarations(in generatedFiles: [String: String]) -> String {
		let marker = "    /// Configuration for how this type is constructed within a mock tree.\n"
		var declarations = [String]()
		for text in generatedFiles.values {
			var rest = Substring(text)
			while let markerRange = rest.range(of: marker),
			      let extensionStart = rest[..<markerRange.lowerBound].range(of: "\nextension ", options: .backwards),
			      let end = rest[markerRange.upperBound...].range(of: "\n}\n")
			{
				declarations.append(String(rest[rest.index(after: extensionStart.lowerBound)..<end.upperBound]))
				rest = rest[end.upperBound...]
			}
		}
		return declarations.sorted().joined(separator: "\n")
	}

	/// Expects `text` as the code generated for `fixture`, its files in the order of their names, and the same print as
	/// `expectReleasedPrint(of:running:printed:)`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expect(generated text: String, of fixture: String, running program: String, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Types.swift": fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generated = try #require(output.generatedFiles, sourceLocation: sourceLocation).sorted { $0.key < $1.key }.map { "// \($0.key)\n\($0.value)" }.joined(separator: "\n")
		#expect(generated == text, sourceLocation: sourceLocation)
		try await expectReleasedPrint(of: fixture, running: program, printed: expected, sourceLocation: sourceLocation)
	}

	/// Generates `fixture`'s code with this checkout's tool, compiles it with `program`, the body of a `main.swift`, runs
	/// it, and expects it to print `expected`, what it printed with published 2.4.6's code.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectReleasedPrint(of fixture: String, running program: String, printed expected: String, swiftLanguageMode: String = "6", sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let fixtureFiles = ["Types.swift": fixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, verificationCompilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode))
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles, sourceLocation: sourceLocation), swiftLanguageMode: swiftLanguageMode),
			running: program,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}

	/// A root and a mock of `Home`, which holds both builders.
	private static func asyncClosuresFixture(_ propertyOrder: PropertyOrder) -> String {
		func ordered(_ properties: String...) -> [String] {
			propertyOrder == .declared ? properties : properties.reversed()
		}
		let runner = "ErasedInstantiator<(title: String, work: () async -> Void), any Screen>"
		let plain = "ErasedInstantiator<() async -> Void, any Panel>"
		let properties = ordered(
			"@Instantiated public let lamp: Lamp",
			#"@Instantiated(fulfilledByType: "Runner") public let runnerBuilder: \#(runner)"#,
			#"@Instantiated(fulfilledByType: "Plain") public let plainBuilder: \#(plain)"#,
		)
		return #"""
		public protocol Panel { func run() async }
		public protocol Screen { var title: String { get } ; func run() async }
		@Instantiable(generateMock: true)
		public final class Home: Instantiable {
		    public init(\#(ordered("lamp: Lamp", "runnerBuilder: \(runner)", "plainBuilder: \(plain)").joined(separator: ", "))) { self.lamp = lamp; self.runnerBuilder = runnerBuilder; self.plainBuilder = plainBuilder }
		    \#(properties.joined(separator: "\n    "))
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Screen).self])
		public final class Runner: Instantiable, Screen {
		    public init(work: @escaping () async -> Void, title: String, lamp: Lamp) { self.work = work; self.title = title; self.lamp = lamp }
		    @Forwarded let work: () async -> Void
		    @Forwarded public let title: String
		    @Received let lamp: Lamp
		    public func run() async { await work(); print("\(title) lamp \(lamp.name)") }
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Panel).self])
		public final class Plain: Instantiable, Panel {
		    public init(work: @escaping () async -> Void) { self.work = work }
		    @Forwarded let work: () async -> Void
		    public func run() async { await work(); print("plain") }
		}
		@Instantiable
		public final class Lamp: Instantiable {
		    public init() {}
		    public var name = "made"
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(home: Home) { self.home = home }
		    @Instantiated public let home: Home
		}
		"""#
	}

	private static let twoFormsFixture = #"""
	public protocol Tracking: AnyObject {
	    var name: String { get }
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(other: Other) {
	        self.other = other
	    }
	    @Instantiated let other: Other
	}

	@Instantiable(generateMock: true)
	public final class Home: Instantiable {
	    public init(tracker: Tracker) {
	        self.tracker = tracker
	    }
	    @Received let tracker: Tracker
	}

	@Instantiable(generateMock: true)
	public final class Other: Instantiable {
	    public init(tracker: (any Tracking)?, home: Home, badge: Badge) {
	        self.tracker = tracker
	        self.home = home
	        self.badge = badge
	    }
	    @Received(onlyIfAvailable: true) let tracker: (any Tracking)?
	    @Instantiated let home: Home
	    @Instantiated let badge: Badge
	}

	@Instantiable(generateMock: true)
	public final class Badge: Instantiable {
	    public init(tracker: (any Tracking)?, title: String = "badge") {
	        self.tracker = tracker
	        self.title = title
	    }
	    @Received(onlyIfAvailable: true) let tracker: (any Tracking)?
	    let title: String
	}

	public final class Tracker: Tracking {
	    public init(name: String) { self.name = name }
	    public let name: String
	}
	"""#

	private static let twoFormsReversedFixture = #"""
	public protocol Tracking: AnyObject {
	    var name: String { get }
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(other: Other) {
	        self.other = other
	    }
	    @Instantiated let other: Other
	}

	@Instantiable(generateMock: true)
	public final class Home: Instantiable {
	    public init(tracker: Tracker) {
	        self.tracker = tracker
	    }
	    @Received let tracker: Tracker
	}

	@Instantiable(generateMock: true)
	public final class Other: Instantiable {
	    public init(tracker: (any Tracking)?, home: Home, badge: Badge) {
	        self.tracker = tracker
	        self.home = home
	        self.badge = badge
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let home: Home
	    @Received(onlyIfAvailable: true) let tracker: (any Tracking)?
	}

	@Instantiable(generateMock: true)
	public final class Badge: Instantiable {
	    public init(tracker: (any Tracking)?, title: String = "badge") {
	        self.tracker = tracker
	        self.title = title
	    }
	    let title: String
	    @Received(onlyIfAvailable: true) let tracker: (any Tracking)?
	}

	public final class Tracker: Tracking {
	    public init(name: String) { self.name = name }
	    public let name: String
	}
	"""#

	private static let twoFormsProgram = #"""
	func trackerName(_ tracker: (any Tracking)?) -> String { tracker?.name ?? "nil" }
	func describe(_ name: String, _ other: Other) -> String {
	    "\(name): other=\(trackerName(other.tracker)) home=\(other.home.tracker.name) badge=\(trackerName(other.badge.tracker)) title=\(other.badge.title)"
	}
	let t = Tracker(name: "T")
	let o = Tracker(name: "O")
	print(describe("Screen.mock, tracker T", Screen.mock(tracker_Tracker: t).other))
	print(describe("Screen.mock, tracker T, override O", Screen.mock(tracker_Tracker: t, safeDIOverrides: .init(tracker: o)).other))
	print(describe("Screen.mock, tracker T, override O, other custom", Screen.mock(tracker_Tracker: t, safeDIOverrides: .init(other: .init(home: nil) { tracker, home, badge in Other(tracker: Tracker(name: "custom got \(trackerName(tracker))"), home: home, badge: badge) }, tracker: o)).other))
	print(describe("Screen.mock, tracker T, override O, badge custom", Screen.mock(tracker_Tracker: t, safeDIOverrides: .init(other: .init(badge: .init(title: "x") { tracker, title in Badge(tracker: tracker, title: "custom got \(trackerName(tracker))") }), tracker: o)).other))
	print(describe("Other.mock, tracker T", Other.mock(tracker_Tracker: t)))
	print(describe("Other.mock, tracker T, override O", Other.mock(tracker_Tracker: t, safeDIOverrides: .init(tracker: o))))
	print(describe("Other.mock, tracker T, override O, home custom", Other.mock(tracker_Tracker: t, safeDIOverrides: .init(home: { tracker in Home(tracker: Tracker(name: "home got \(tracker.name)")) }, tracker: o))))
	"""#

	private static let twoLazyFormsFixture = #"""
	@Instantiable
	public final class User: Instantiable, Sendable {
	    public init(name: String = "user") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(user: User, panel: Panel, workerBuilder: SendableInstantiator<Worker>, badge: Badge) {
	        self.user = user
	        self.panel = panel
	        self.workerBuilder = workerBuilder
	        self.badge = badge
	    }
	    @Forwarded let user: User
	    @Received let panel: Panel
	    @Instantiated let workerBuilder: SendableInstantiator<Worker>
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(user: LazilyInstantiated<User>) {
	        self.user = user
	    }
	    @Received let user: LazilyInstantiated<User>
	}

	@Instantiable
	public final class Worker: Instantiable, Sendable {
	    public init(user: User) {
	        self.user = user
	    }
	    @Received let user: User
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(user: User) {
	        self.user = user
	    }
	    @Received let user: User
	}

	@Instantiable(generateMock: true)
	public final class Page: Instantiable {
	    public init(panel: Panel, gauge: Gauge, workerBuilder: SendableInstantiator<Worker>, badge: Badge) {
	        self.panel = panel
	        self.gauge = gauge
	        self.workerBuilder = workerBuilder
	        self.badge = badge
	    }
	    @Received let panel: Panel
	    @Instantiated let gauge: Gauge
	    @Instantiated let workerBuilder: SendableInstantiator<Worker>
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(user: SendableLazilyInstantiated<User>) {
	        self.user = user
	    }
	    @Received let user: SendableLazilyInstantiated<User>
	}
	"""#

	private static let twoLazyFormsReversedFixture = #"""
	@Instantiable
	public final class User: Instantiable, Sendable {
	    public init(name: String = "user") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(badge: Badge, workerBuilder: SendableInstantiator<Worker>, panel: Panel, user: User) {
	        self.badge = badge
	        self.workerBuilder = workerBuilder
	        self.panel = panel
	        self.user = user
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let workerBuilder: SendableInstantiator<Worker>
	    @Received let panel: Panel
	    @Forwarded let user: User
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(user: LazilyInstantiated<User>) {
	        self.user = user
	    }
	    @Received let user: LazilyInstantiated<User>
	}

	@Instantiable
	public final class Worker: Instantiable, Sendable {
	    public init(user: User) {
	        self.user = user
	    }
	    @Received let user: User
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(user: User) {
	        self.user = user
	    }
	    @Received let user: User
	}

	@Instantiable(generateMock: true)
	public final class Page: Instantiable {
	    public init(badge: Badge, workerBuilder: SendableInstantiator<Worker>, gauge: Gauge, panel: Panel) {
	        self.badge = badge
	        self.workerBuilder = workerBuilder
	        self.gauge = gauge
	        self.panel = panel
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let workerBuilder: SendableInstantiator<Worker>
	    @Instantiated let gauge: Gauge
	    @Received let panel: Panel
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(user: SendableLazilyInstantiated<User>) {
	        self.user = user
	    }
	    @Received let user: SendableLazilyInstantiated<User>
	}
	"""#

	private static let twoLazyFormsProgram = #"""
	func describe(_ name: String, _ screen: Screen) {
	    print("\(name): user=\(screen.user.name) panel=\(screen.panel.user.instance.name) worker=\(screen.workerBuilder.instantiate().user.name) badge=\(screen.badge.user.name)")
	}
	describe("Screen.mock, user U", Screen.mock(user: User(name: "U")))
	describe("Screen.mock, user U, panel's user P", Screen.mock(user: User(name: "U"), safeDIOverrides: .init(user_LazilyInstantiated__User: .init(name: "P"))))
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func describe(_ name: String, _ page: Page) {
	    print("\(name): panel=\(page.panel.user.instance.name) gauge=\(page.gauge.user.instance.name) worker=\(page.workerBuilder.instantiate().user.name) badge=\(page.badge.user.name)")
	}
	if #available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *) {
	    describe("Page.mock", Page.mock())
	}
	"""#

	private static let ownLazyValueFixture = #"""
	public final class User: Sendable {
	    public init(name: String) {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(user: LazilyInstantiated<User>, panel: Panel, gauge: Gauge) {
	        self.user = user
	        self.panel = panel
	        self.gauge = gauge
	    }
	    @Instantiated let user: LazilyInstantiated<User>
	    @Instantiated let panel: Panel
	    @Received let gauge: Gauge
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(user: User) {
	        self.user = user
	    }
	    @Received let user: User
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(user: SendableLazilyInstantiated<User>) {
	        self.user = user
	    }
	    @Received let user: SendableLazilyInstantiated<User>
	}
	"""#

	private static let ownLazyValueReversedFixture = #"""
	public final class User: Sendable {
	    public init(name: String) {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(gauge: Gauge, panel: Panel, user: LazilyInstantiated<User>) {
	        self.gauge = gauge
	        self.panel = panel
	        self.user = user
	    }
	    @Received let gauge: Gauge
	    @Instantiated let panel: Panel
	    @Instantiated let user: LazilyInstantiated<User>
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(user: User) {
	        self.user = user
	    }
	    @Received let user: User
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(user: SendableLazilyInstantiated<User>) {
	        self.user = user
	    }
	    @Received let user: SendableLazilyInstantiated<User>
	}
	"""#

	private static let ownLazyValueProgram = #"""
	let screen = Screen.mock(user_User: User(name: "gauge’s"), user: LazilyInstantiated { User(name: "screen’s") })
	print("Screen.mock: screen=\(screen.user.instance.name) panel=\(screen.panel.user.name) gauge=\(screen.gauge.user.instance.name)")
	"""#

	private static let lazyValueOfChildFixture = #"""
	public final class User: Sendable {
	    public init(name: String) {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Window: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }
	    @Instantiated let screen: Screen
	}

	@Instantiable
	public final class Screen: Instantiable {
	    public init(user: LazilyInstantiated<User>, panel: Panel, gauge: Gauge) {
	        self.user = user
	        self.panel = panel
	        self.gauge = gauge
	    }
	    @Instantiated let user: LazilyInstantiated<User>
	    @Instantiated let panel: Panel
	    @Received let gauge: Gauge
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(user: User) {
	        self.user = user
	    }
	    @Received let user: User
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(user: SendableLazilyInstantiated<User>) {
	        self.user = user
	    }
	    @Received let user: SendableLazilyInstantiated<User>
	}
	"""#

	private static let lazyValueOfChildReversedFixture = #"""
	public final class User: Sendable {
	    public init(name: String) {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Window: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }
	    @Instantiated let screen: Screen
	}

	@Instantiable
	public final class Screen: Instantiable {
	    public init(gauge: Gauge, panel: Panel, user: LazilyInstantiated<User>) {
	        self.gauge = gauge
	        self.panel = panel
	        self.user = user
	    }
	    @Received let gauge: Gauge
	    @Instantiated let panel: Panel
	    @Instantiated let user: LazilyInstantiated<User>
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(user: User) {
	        self.user = user
	    }
	    @Received let user: User
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(user: SendableLazilyInstantiated<User>) {
	        self.user = user
	    }
	    @Received let user: SendableLazilyInstantiated<User>
	}
	"""#

	private static let lazyValueOfChildProgram = #"""
	let screen = Window.mock(user_User: User(name: "gauge’s"), user: LazilyInstantiated { User(name: "screen’s") }).screen
	print("Window.mock: screen=\(screen.user.instance.name) panel=\(screen.panel.user.name) gauge=\(screen.gauge.user.instance.name)")
	"""#

	private static let sendableAutoclosureFixture = #"""
	@Instantiable(generateMock: true)
	public final class Parent: Instantiable {
	    public init(child: Child, builder: Instantiator<First>, counter: Counter) {
	        self.child = child
	        self.builder = builder
	        self.counter = counter
	    }
	    @Received let child: Child
	    @Received let builder: Instantiator<First>
	    @Instantiated let counter: Counter
	}

	@Instantiable
	public final class Child: Instantiable {
	    public init(builder: Instantiator<Counter>) {
	        self.builder = builder
	    }
	    @Received let builder: Instantiator<Counter>
	}

	@Instantiable
	public final class First: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Counter: Instantiable {
	    public init(count: @autoclosure @escaping @Sendable () -> Int = 1) {
	        self.count = count
	    }
	    public let count: @Sendable () -> Int
	}
	"""#

	private static let sendableAutoclosureReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Parent: Instantiable {
	    public init(counter: Counter, builder: Instantiator<First>, child: Child) {
	        self.counter = counter
	        self.builder = builder
	        self.child = child
	    }
	    @Instantiated let counter: Counter
	    @Received let builder: Instantiator<First>
	    @Received let child: Child
	}

	@Instantiable
	public final class Child: Instantiable {
	    public init(builder: Instantiator<Counter>) {
	        self.builder = builder
	    }
	    @Received let builder: Instantiator<Counter>
	}

	@Instantiable
	public final class First: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Counter: Instantiable {
	    public init(count: @autoclosure @escaping @Sendable () -> Int = 1) {
	        self.count = count
	    }
	    public let count: @Sendable () -> Int
	}
	"""#

	private static let sendableAutoclosureProgram = #"""
	func describe(_ name: String, _ parent: Parent) {
	    print("\(name): own=\(parent.counter.count()) child's=\(parent.child.builder.instantiate().count())")
	}
	describe("Parent.mock", Parent.mock())
	describe("Parent.mock, own count 2", Parent.mock(safeDIOverrides: .init(counter: .init(count: 2))))
	describe("Parent.mock, child's count 3", Parent.mock(safeDIOverrides: .init(builder_Counter: .init(count: 3))))
	"""#

	private static let twoConstructionsFixture = #"""
	public protocol Sharing {
	    var text: String { get }
	}

	@Instantiable(generateMock: true)
	public final class Holder: Instantiable {
	    public init(tickerBuilder: Instantiator<Ticker>) {
	        self.tickerBuilder = tickerBuilder
	    }
	    @Instantiated let tickerBuilder: Instantiator<Ticker>
	}

	@Instantiable(fulfillingAdditionalTypes: [Sharing.self])
	public final class Service: Instantiable, Sharing {
	    public init(tickerBuilder: Instantiator<Ticker>, name: String = "service") {
	        self.tickerBuilder = tickerBuilder
	        self.name = name
	    }
	    @Instantiated let tickerBuilder: Instantiator<Ticker>
	    let name: String
	    public var text: String { name }
	}

	@Instantiable(fulfillingAdditionalTypes: [Sharing.self], mockOnly: true)
	extension Service {
	    public static func mock(tickerBuilder: Instantiator<Ticker> = .init { fatalError("not handed over") }, name: String = "stub") -> Sharing {
	        Stub(tickerBuilder: tickerBuilder, name: name)
	    }
	}

	public struct Stub: Sharing {
	    let tickerBuilder: Instantiator<Ticker>
	    let name: String
	    public var text: String { "stub \(name)" }
	}

	public struct AnySharing: Sharing {
	    public init(_ value: any Sharing) {
	        self.value = value
	    }
	    public let value: any Sharing
	    public var text: String { value.text }
	}

	@Instantiable
	public final class Ticker: Instantiable {
	    public init(shared: Sharing, erased: AnySharing) {
	        self.shared = shared
	        self.erased = erased
	    }
	    @Instantiated let shared: Sharing
	    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let erased: AnySharing
	}
	"""#

	private static let twoConstructionsProgram = #"""
	func text(_ round: Ticker) -> String { "\(round.shared.text)/\(round.erased.text)" }
	func rounds(_ holder: Holder) -> String {
	    let first = holder.tickerBuilder.instantiate()
	    let second = (first.erased.value as! Service).tickerBuilder.instantiate()
	    return "\(text(first)) > \(text(second))"
	}
	print("Holder.mock: \(rounds(Holder.mock()))")
	print("Holder.mock, shared S and erased E: \(rounds(Holder.mock(safeDIOverrides: .init(tickerBuilder: .init(shared: .init(name: "S"), erased: .init(name: "E"))))))")
	"""#

	private static let twoConstructionsText = #"""
	// SafeDIMockConfiguration.swift
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if DEBUG
	extension Service {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            name: String = "stub",
	            _ safeDIBuilder: ((Instantiator<Ticker>, String) -> Service)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                name: name,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var name: String { __safeDI_storage.name }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Ticker>, String) -> Service)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                name: String,
	                safeDIBuilder: ((Instantiator<Ticker>, String) -> Service)?
	            ) {
	                self.name = name
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let name: String
	            let safeDIBuilder: ((Instantiator<Ticker>, String) -> Service)?
	        }
	    }
	}

	extension Ticker {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            shared: Service.SafeDIMockConfiguration = .init(),
	            erased: Service.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: ((Sharing, AnySharing) -> Ticker)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                shared: shared,
	                erased: erased,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var shared: Service.SafeDIMockConfiguration { __safeDI_storage.shared }
	        var erased: Service.SafeDIMockConfiguration { __safeDI_storage.erased }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Sharing, AnySharing) -> Ticker)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                shared: Service.SafeDIMockConfiguration,
	                erased: Service.SafeDIMockConfiguration,
	                safeDIBuilder: ((Sharing, AnySharing) -> Ticker)?
	            ) {
	                self.shared = shared
	                self.erased = erased
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let shared: Service.SafeDIMockConfiguration
	            let erased: Service.SafeDIMockConfiguration
	            let safeDIBuilder: ((Sharing, AnySharing) -> Ticker)?
	        }
	    }
	}

	nonisolated final class __safeDI_Made<Configuration> {
	    init(_ make: @escaping () -> Configuration) {
	        self.make = make
	    }
	    var configuration: Configuration {
	        if let kept { return kept }
	        let made = make()
	        kept = made
	        return made
	    }
	    private var kept: Configuration?
	    let make: () -> Configuration
	}
	nonisolated final class __safeDI_Place {
	    let slot: Int
	    let isNearestOfType: Bool
	    let isLeftOut: Bool
	    let configured: AnyObject
	    let above: __safeDI_Place?
	    let builtAlike: Int?
	    init(slot: Int, isNearestOfType: Bool, isLeftOut: Bool, configured: AnyObject, above: __safeDI_Place?, builtAlike: Int? = nil) {
	        self.slot = slot
	        self.isNearestOfType = isNearestOfType
	        self.isLeftOut = isLeftOut
	        self.configured = configured
	        self.above = above
	        self.builtAlike = builtAlike
	    }
	}
	nonisolated struct __safeDI_Entered<Configuration> {
	    init(configuration: @autoclosure @escaping () -> Configuration) {
	        self.init(made: __safeDI_Made<Configuration>(configuration), top: nil)
	    }
	    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
	        self.made = made
	        self.top = top
	        self.isLeftOut = isLeftOut
	    }
	    let made: __safeDI_Made<Configuration>
	    var configuration: Configuration { made.configuration }
	    let top: __safeDI_Place?
	    let isLeftOut: Bool
	    var leavingOut: __safeDI_Entered<Configuration> { __safeDI_Entered<Configuration>(made: made, top: top, isLeftOut: true) }
	    func place(of slot: Int) -> __safeDI_Place? {
	        var next = top
	        while let place = next, place.slot != slot {
	            next = place.above
	        }
	        return next
	    }
	    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
	        var next = top
	        while let place = next {
	            if place.isNearestOfType, let found = place.configured as? __safeDI_Made<Handed> {
	                return place.isLeftOut ? nil : found
	            }
	            next = place.above
	        }
	        return nil
	    }
	    func enteringFieldFirst<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, ownFieldLeftOut: Bool = false, builtAlike: Int? = nil) -> __safeDI_Entered<Handed> {
	        if let place = place(of: slot), let found = place.configured as? __safeDI_Made<Handed> {
	            return __safeDI_Entered<Handed>(made: place.isLeftOut && isLeftOut ? __safeDI_Made<Handed>(handed) : found, top: place, isLeftOut: place.isLeftOut)
	        }
	        let leftOut = ownFieldLeftOut || self.isLeftOut
	        if leftOut, let made = builtAlike == nil ? nearest(Handed.self) : nearest(Handed.self, builtAlike: builtAlike) {
	            return __safeDI_Entered<Handed>(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: true, isLeftOut: false, configured: made, above: top, builtAlike: builtAlike), isLeftOut: false)
	        }
	        let made = __safeDI_Made<Handed>(handed)
	        return __safeDI_Entered<Handed>(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: !leftOut, isLeftOut: leftOut, configured: made, above: top, builtAlike: builtAlike), isLeftOut: leftOut)
	    }
	    func nearest<Handed>(_: Handed.Type, builtAlike: Int?) -> __safeDI_Made<Handed>? {
	        var next = top
	        while let place = next {
	            if place.isNearestOfType, place.builtAlike == builtAlike, let found = place.configured as? __safeDI_Made<Handed> {
	                return place.isLeftOut ? nil : found
	            }
	            next = place.above
	        }
	        return nil
	    }
	}
	#endif

	// Types+SafeDIMock.swift
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if DEBUG
	extension Holder {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            tickerBuilder: Ticker.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                tickerBuilder: tickerBuilder
	            )
	        }

	        var tickerBuilder: Ticker.SafeDIMockConfiguration { __safeDI_storage.tickerBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                tickerBuilder: Ticker.SafeDIMockConfiguration
	            ) {
	                self.tickerBuilder = tickerBuilder
	            }

	            let tickerBuilder: Ticker.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Holder {
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        func __safeDI_tickerBuilder(__safeDI_entered: __safeDI_Entered<Ticker.SafeDIMockConfiguration>) -> Ticker {
	            let shared: Sharing = __safeDI_shared(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.configuration.shared, builtAlike: 1))
	            let erased = AnySharing(__safeDI_erased(__safeDI_entered: __safeDI_entered.enteringFieldFirst(2, __safeDI_entered.configuration.erased, builtAlike: 2)))
	            return if !__safeDI_entered.isLeftOut, let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(shared, erased) } else { Ticker(shared: shared, erased: erased) }
	        }
	        func __safeDI_shared(__safeDI_entered: __safeDI_Entered<Service.SafeDIMockConfiguration>) -> Sharing {
	            let tickerBuilder = Instantiator<Ticker> {
	                __safeDI_tickerBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, Ticker.SafeDIMockConfiguration(), ownFieldLeftOut: true))
	            }
	            return if __safeDI_entered.isLeftOut { Service.mock(tickerBuilder: tickerBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(tickerBuilder, __safeDI_entered.configuration.name) } else { Service.mock(tickerBuilder: tickerBuilder, name: __safeDI_entered.configuration.name) }
	        }
	        func __safeDI_erased(__safeDI_entered: __safeDI_Entered<Service.SafeDIMockConfiguration>) -> Service {
	            let tickerBuilder = Instantiator<Ticker> {
	                __safeDI_tickerBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, Ticker.SafeDIMockConfiguration(), ownFieldLeftOut: true))
	            }
	            return if __safeDI_entered.isLeftOut { Service(tickerBuilder: tickerBuilder, name: Service.SafeDIMockConfiguration().name) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(tickerBuilder, __safeDI_entered.configuration.name) } else { Service(tickerBuilder: tickerBuilder, name: __safeDI_entered.configuration.name) }
	        }
	        let tickerBuilder = Instantiator<Ticker> {
	            __safeDI_tickerBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, safeDIOverrides.tickerBuilder))
	        }
	        return Holder(tickerBuilder: tickerBuilder)
	    }
	}
	#endif
	"""#

	private static let hiddenLazyValueFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(leafRow: Leaf, basket: Basket) {
	        self.leafRow = leafRow
	        self.basket = basket
	    }
	    @Instantiated public let leafRow: Leaf
	    @Instantiated public let basket: Basket
	}

	@Instantiable
	public final class Leaf: Instantiable {
	    public init(reader: Reader) {
	        self.reader = reader
	    }
	    @Instantiated public let reader: Reader
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(leaf: LazilyInstantiated<Tag>?, sub: Sub) {
	        self.leaf = leaf
	        self.sub = sub
	    }
	    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Tag>?
	    @Instantiated public let sub: Sub
	}

	@Instantiable
	public final class Sub: Instantiable {
	    public init(leaf: SendableInstantiator<Leaf>) {
	        self.leaf = leaf
	    }
	    @Received public let leaf: SendableInstantiator<Leaf>
	}

	@Instantiable
	public final class Basket: Instantiable {
	    public init(leaf: LazilyInstantiated<Tag>) {
	        self.leaf = leaf
	    }
	    @Instantiated public let leaf: LazilyInstantiated<Tag>
	}

	public final class Tag: Sendable {
	    public init(_ name: String) {
	        self.name = name
	    }
	    public let name: String
	}
	"""#

	private static let hiddenLazyValueProgram = #"""
	func show(_ screen: Screen) -> String {
	    "basket \(screen.basket.leaf.instance.name), reader \(screen.leafRow.reader.leaf?.instance.name ?? "nil")"
	}
	print("Screen.mock: \(show(Screen.mock(leaf_LazilyInstantiated__Tag: LazilyInstantiated { Tag("P") })))")
	"""#

	private static let hiddenLazyValueText = #"""
	// SafeDIMockConfiguration.swift
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if DEBUG
	extension Reader {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            sub: (@Sendable (SendableInstantiator<Leaf>) -> Sub)? = nil,
	            _ safeDIBuilder: (@Sendable (LazilyInstantiated<Tag>?, Sub) -> Reader)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                sub: sub,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var sub: (@Sendable (SendableInstantiator<Leaf>) -> Sub)? { __safeDI_storage.sub }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (LazilyInstantiated<Tag>?, Sub) -> Reader)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                sub: (@Sendable (SendableInstantiator<Leaf>) -> Sub)?,
	                safeDIBuilder: (@Sendable (LazilyInstantiated<Tag>?, Sub) -> Reader)?
	            ) {
	                self.sub = sub
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let sub: (@Sendable (SendableInstantiator<Leaf>) -> Sub)?
	            let safeDIBuilder: (@Sendable (LazilyInstantiated<Tag>?, Sub) -> Reader)?
	        }
	    }
	}

	extension Leaf {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            reader: Reader.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: (@Sendable (Reader) -> Leaf)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                reader: reader,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var reader: Reader.SafeDIMockConfiguration { __safeDI_storage.reader }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (Reader) -> Leaf)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                reader: Reader.SafeDIMockConfiguration,
	                safeDIBuilder: (@Sendable (Reader) -> Leaf)?
	            ) {
	                self.reader = reader
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let reader: Reader.SafeDIMockConfiguration
	            let safeDIBuilder: (@Sendable (Reader) -> Leaf)?
	        }
	    }
	}
	#endif

	// Types+SafeDIMock.swift
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if DEBUG
	extension Screen {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            leaf: Leaf.SafeDIMockConfiguration = .init(),
	            leafRow: Leaf.SafeDIMockConfiguration = .init(),
	            basket: ((LazilyInstantiated<Tag>) -> Basket)? = nil,
	            leaf_Tag: Tag? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                leaf: leaf,
	                leafRow: leafRow,
	                basket: basket
	            )
	            self.leaf_Tag = leaf_Tag
	        }

	        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }
	        var leafRow: Leaf.SafeDIMockConfiguration { __safeDI_storage.leafRow }
	        var basket: ((LazilyInstantiated<Tag>) -> Basket)? { __safeDI_storage.basket }
	        let leaf_Tag: Tag?

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                leaf: Leaf.SafeDIMockConfiguration,
	                leafRow: Leaf.SafeDIMockConfiguration,
	                basket: ((LazilyInstantiated<Tag>) -> Basket)?
	            ) {
	                self.leaf = leaf
	                self.leafRow = leafRow
	                self.basket = basket
	            }

	            let leaf: Leaf.SafeDIMockConfiguration
	            let leafRow: Leaf.SafeDIMockConfiguration
	            let basket: ((LazilyInstantiated<Tag>) -> Basket)?
	        }
	    }

	    static func mock(
	        leaf_LazilyInstantiated__Tag: LazilyInstantiated<Tag>,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Screen {
	        @Sendable nonisolated func __safeDI_reader(leaf: SendableInstantiator<Leaf>, safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
	            let sub = if let safeDIBuilder = safeDIOverrides.sub { safeDIBuilder(leaf) } else { Sub(leaf: leaf) }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(nil, sub) } else { Reader(leaf: nil, sub: sub) }
	        }
	        @Sendable nonisolated func __safeDI_leaf(leaf: SendableInstantiator<Leaf>, safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
	            let reader: Reader = __safeDI_reader(leaf: leaf, safeDIOverrides: safeDIOverrides.reader)
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader) } else { Leaf(reader: reader) }
	        }
	        let __safeDI_leaf__overrides = safeDIOverrides.leaf
	        @Sendable nonisolated func __safeDI_make_leaf() -> SendableInstantiator<Leaf> {
	            SendableInstantiator<Leaf> {
	                __safeDI_leaf(leaf: __safeDI_make_leaf(), safeDIOverrides: __safeDI_leaf__overrides)
	            }
	        }
	        let leaf = __safeDI_make_leaf()
	        func __safeDI_reader_(safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
	            let sub = if let safeDIBuilder = safeDIOverrides.sub { safeDIBuilder(leaf) } else { Sub(leaf: leaf) }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(nil, sub) } else { Reader(leaf: nil, sub: sub) }
	        }
	        func __safeDI_leafRow(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
	            let reader: Reader = __safeDI_reader_(safeDIOverrides: safeDIOverrides.reader)
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader) } else { Leaf(reader: reader) }
	        }
	        let leafRow: Leaf = __safeDI_leafRow(safeDIOverrides: safeDIOverrides.leafRow)
	        let basket = if let safeDIBuilder = safeDIOverrides.basket { safeDIBuilder(leaf_LazilyInstantiated__Tag) } else { Basket(leaf: leaf_LazilyInstantiated__Tag) }
	        return Screen(leafRow: leafRow, basket: basket)
	    }
	}
	#endif
	"""#

	private static let valueNothingReadsFixture = #"""
	@Instantiable(generateMock: true)
	public final class Orchard: Instantiable {
	    public init(boughBuilder: Instantiator<Bough>, caneBuilder: Instantiator<Cane>, pickerBuilder: Instantiator<Picker>, mark: String = "own") {
	        self.boughBuilder = boughBuilder
	        self.caneBuilder = caneBuilder
	        self.pickerBuilder = pickerBuilder
	        self.mark = mark
	    }
	    @Instantiated public let boughBuilder: Instantiator<Bough>
	    @Instantiated public let caneBuilder: Instantiator<Cane>
	    @Instantiated public let pickerBuilder: Instantiator<Picker>
	    let mark: String
	}

	@Instantiable
	public final class Bough: Instantiable {
	    public init(orchard: Orchard, leaf: Orchard?, tag: Tag?) {
	        self.orchard = orchard
	        self.leaf = leaf
	        self.tag = tag
	    }
	    @Instantiated public let orchard: Orchard
	    @Received(onlyIfAvailable: true) public let leaf: Orchard?
	    @Received(onlyIfAvailable: true) public let tag: Tag?
	}

	@Instantiable
	public final class Picker: Instantiable {
	    public init(leaf: Instantiator<Orchard>) {
	        self.leaf = leaf
	    }
	    @Received public let leaf: Instantiator<Orchard>
	}

	@Instantiable
	public final class Cane: Instantiable {
	    public init(orchard: Orchard) {
	        self.orchard = orchard
	    }
	    @Instantiated public let orchard: Orchard
	}

	public final class Tag {
	    public init(_ name: String) {
	        self.name = name
	    }
	    public let name: String
	}
	"""#

	private static let valueNothingReadsProgram = #"""
	func rounds(_ orchard: Orchard) -> String {
	    let first = orchard.boughBuilder.instantiate()
	    let second = first.orchard.boughBuilder.instantiate()
	    return [first, second].map { "leaf \($0.leaf?.mark ?? "nil"), tag \($0.tag?.name ?? "nil")" }.joined(separator: " > ")
	}
	print("Orchard.mock: \(rounds(Orchard.mock()))")
	print("Orchard.mock, leaf L and tag T: \(rounds(Orchard.mock(safeDIOverrides: .init(leaf_Orchard: Orchard.mock(mark: "L"), tag: Tag("T")))))")
	"""#

	private static let valueNothingReadsText = #"""
	// SafeDIMockConfiguration.swift
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if DEBUG
	extension Cane {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            _ safeDIBuilder: ((Orchard) -> Cane)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Orchard) -> Cane)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                safeDIBuilder: ((Orchard) -> Cane)?
	            ) {
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let safeDIBuilder: ((Orchard) -> Cane)?
	        }
	    }
	}

	extension Bough {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            orchard: Orchard.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: ((Orchard, Orchard?, Tag?) -> Bough)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                orchard: orchard,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var orchard: Orchard.SafeDIMockConfiguration { __safeDI_storage.orchard }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Orchard, Orchard?, Tag?) -> Bough)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                orchard: Orchard.SafeDIMockConfiguration,
	                safeDIBuilder: ((Orchard, Orchard?, Tag?) -> Bough)?
	            ) {
	                self.orchard = orchard
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let orchard: Orchard.SafeDIMockConfiguration
	            let safeDIBuilder: ((Orchard, Orchard?, Tag?) -> Bough)?
	        }
	    }
	}

	nonisolated final class __safeDI_Made<Configuration> {
	    init(_ make: @escaping () -> Configuration) {
	        self.make = make
	    }
	    var configuration: Configuration {
	        if let kept { return kept }
	        let made = make()
	        kept = made
	        return made
	    }
	    private var kept: Configuration?
	    let make: () -> Configuration
	}
	nonisolated final class __safeDI_Place {
	    let slot: Int
	    let isNearestOfType: Bool
	    let isLeftOut: Bool
	    let configured: AnyObject
	    let above: __safeDI_Place?
	    init(slot: Int, isNearestOfType: Bool, isLeftOut: Bool, configured: AnyObject, above: __safeDI_Place?) {
	        self.slot = slot
	        self.isNearestOfType = isNearestOfType
	        self.isLeftOut = isLeftOut
	        self.configured = configured
	        self.above = above
	    }
	}
	nonisolated struct __safeDI_Entered<Configuration> {
	    init(configuration: @autoclosure @escaping () -> Configuration) {
	        self.init(made: __safeDI_Made<Configuration>(configuration), top: nil)
	    }
	    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
	        self.made = made
	        self.top = top
	        self.isLeftOut = isLeftOut
	    }
	    let made: __safeDI_Made<Configuration>
	    var configuration: Configuration { made.configuration }
	    let top: __safeDI_Place?
	    let isLeftOut: Bool
	    var leavingOut: __safeDI_Entered<Configuration> { __safeDI_Entered<Configuration>(made: made, top: top, isLeftOut: true) }
	    func place(of slot: Int) -> __safeDI_Place? {
	        var next = top
	        while let place = next, place.slot != slot {
	            next = place.above
	        }
	        return next
	    }
	    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
	        var next = top
	        while let place = next {
	            if place.isNearestOfType, let found = place.configured as? __safeDI_Made<Handed> {
	                return place.isLeftOut ? nil : found
	            }
	            next = place.above
	        }
	        return nil
	    }
	    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
	        if let place = place(of: slot), let found = place.configured as? __safeDI_Made<Handed> {
	            return __safeDI_Entered<Handed>(made: place.isLeftOut && isLeftOut ? __safeDI_Made<Handed>(handed) : found, top: place, isLeftOut: place.isLeftOut)
	        }
	        if nearestOfType, let made = nearest(Handed.self) {
	            return __safeDI_Entered<Handed>(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: true, isLeftOut: false, configured: made, above: top), isLeftOut: false)
	        }
	        let made = __safeDI_Made<Handed>(handed)
	        return __safeDI_Entered<Handed>(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, isLeftOut: isLeftOut, configured: made, above: top), isLeftOut: isLeftOut)
	    }
	    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
	        let made = __safeDI_Made<Handed>(handed)
	        return __safeDI_Entered<Handed>(made: made, top: __safeDI_Place(slot: -1, isNearestOfType: true, isLeftOut: isLeftOut, configured: made, above: top), isLeftOut: isLeftOut)
	    }
	}
	#endif

	// Types+SafeDIMock.swift
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if DEBUG
	extension Orchard {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            leaf: Orchard.SafeDIMockConfiguration = .init(),
	            boughBuilder: Bough.SafeDIMockConfiguration = .init(),
	            caneBuilder: Cane.SafeDIMockConfiguration = .init(),
	            pickerBuilder: ((Instantiator<Orchard>) -> Picker)? = nil,
	            leaf_Orchard: Orchard? = nil,
	            tag: Tag? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                leaf: leaf,
	                boughBuilder: boughBuilder,
	                caneBuilder: caneBuilder,
	                pickerBuilder: pickerBuilder
	            )
	            self.leaf_Orchard = leaf_Orchard
	            self.tag = tag
	        }

	        var leaf: Orchard.SafeDIMockConfiguration { __safeDI_storage.leaf }
	        var boughBuilder: Bough.SafeDIMockConfiguration { __safeDI_storage.boughBuilder }
	        var caneBuilder: Cane.SafeDIMockConfiguration { __safeDI_storage.caneBuilder }
	        var pickerBuilder: ((Instantiator<Orchard>) -> Picker)? { __safeDI_storage.pickerBuilder }
	        let leaf_Orchard: Orchard?
	        let tag: Tag?

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                leaf: Orchard.SafeDIMockConfiguration,
	                boughBuilder: Bough.SafeDIMockConfiguration,
	                caneBuilder: Cane.SafeDIMockConfiguration,
	                pickerBuilder: ((Instantiator<Orchard>) -> Picker)?
	            ) {
	                self.leaf = leaf
	                self.boughBuilder = boughBuilder
	                self.caneBuilder = caneBuilder
	                self.pickerBuilder = pickerBuilder
	            }

	            let leaf: Orchard.SafeDIMockConfiguration
	            let boughBuilder: Bough.SafeDIMockConfiguration
	            let caneBuilder: Cane.SafeDIMockConfiguration
	            let pickerBuilder: ((Instantiator<Orchard>) -> Picker)?
	        }
	    }

	    static func mock(
	        mark: String = "own",
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Orchard {
	        let tag: Tag? = safeDIOverrides.tag
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        func __safeDI_leaf(leaf: Instantiator<Orchard>, __safeDI_entered: __safeDI_Entered<Orchard.SafeDIMockConfiguration>) -> Orchard {
	            let boughBuilder = Instantiator<Bough> {
	                __safeDI_boughBuilder(leaf: leaf, __safeDI_entered: __safeDI_entered.leavingOut.entering(0, Bough.SafeDIMockConfiguration()))
	            }
	            let caneBuilder = Instantiator<Cane> {
	                __safeDI_caneBuilder(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.caneBuilder))
	            }
	            let pickerBuilder = Instantiator<Picker> {
	                __safeDI_pickerBuilder(leaf: leaf, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.pickerBuilder)
	            }
	            return if __safeDI_entered.isLeftOut { Orchard(boughBuilder: boughBuilder, caneBuilder: caneBuilder, pickerBuilder: pickerBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(boughBuilder, caneBuilder, pickerBuilder, __safeDI_entered.configuration.mark) } else { Orchard(boughBuilder: boughBuilder, caneBuilder: caneBuilder, pickerBuilder: pickerBuilder, mark: __safeDI_entered.configuration.mark) }
	        }
	        func __safeDI_boughBuilder(leaf: Instantiator<Orchard>, __safeDI_entered: __safeDI_Entered<Bough.SafeDIMockConfiguration>) -> Bough {
	            let orchard: Orchard = __safeDI_leaf(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.orchard, nearestOfType: true))
	            return if !__safeDI_entered.isLeftOut, let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(orchard, nil, tag) } else { Bough(orchard: orchard, leaf: nil, tag: tag) }
	        }
	        func __safeDI_caneBuilder(leaf: Instantiator<Orchard>, __safeDI_entered: __safeDI_Entered<Cane.SafeDIMockConfiguration>) -> Cane {
	            let orchard: Orchard = __safeDI_leaf(leaf: leaf, __safeDI_entered: __safeDI_entered.leavingOut.entering(2, Orchard.SafeDIMockConfiguration(), nearestOfType: true))
	            return if !__safeDI_entered.isLeftOut, let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(orchard) } else { Cane(orchard: orchard) }
	        }
	        func __safeDI_pickerBuilder(leaf: Instantiator<Orchard>, safeDIBuilder: ((Instantiator<Orchard>) -> Picker)?) -> Picker {
	            if let safeDIBuilder { safeDIBuilder(leaf) } else { Picker(leaf: leaf) }
	        }
	        func __safeDI_make_leaf() -> Instantiator<Orchard> {
	            Instantiator<Orchard> {
	                __safeDI_leaf(leaf: __safeDI_make_leaf(), __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.leaf))
	            }
	        }
	        let leaf = __safeDI_make_leaf()
	        let boughBuilder = Instantiator<Bough> {
	            __safeDI_boughBuilder(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.boughBuilder))
	        }
	        let caneBuilder = Instantiator<Cane> {
	            __safeDI_caneBuilder(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.caneBuilder))
	        }
	        let pickerBuilder = Instantiator<Picker> {
	            __safeDI_pickerBuilder(leaf: leaf, safeDIBuilder: safeDIOverrides.pickerBuilder)
	        }
	        return Orchard(boughBuilder: boughBuilder, caneBuilder: caneBuilder, pickerBuilder: pickerBuilder, mark: mark)
	    }
	}
	#endif

	#if DEBUG
	extension Orchard {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            caneBuilder: Cane.SafeDIMockConfiguration = .init(),
	            pickerBuilder: ((Instantiator<Orchard>) -> Picker)? = nil,
	            mark: String = "own",
	            _ safeDIBuilder: ((Instantiator<Bough>, Instantiator<Cane>, Instantiator<Picker>, String) -> Orchard)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                caneBuilder: caneBuilder,
	                pickerBuilder: pickerBuilder,
	                mark: mark,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var caneBuilder: Cane.SafeDIMockConfiguration { __safeDI_storage.caneBuilder }
	        var pickerBuilder: ((Instantiator<Orchard>) -> Picker)? { __safeDI_storage.pickerBuilder }
	        var mark: String { __safeDI_storage.mark }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Bough>, Instantiator<Cane>, Instantiator<Picker>, String) -> Orchard)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                caneBuilder: Cane.SafeDIMockConfiguration,
	                pickerBuilder: ((Instantiator<Orchard>) -> Picker)?,
	                mark: String,
	                safeDIBuilder: ((Instantiator<Bough>, Instantiator<Cane>, Instantiator<Picker>, String) -> Orchard)?
	            ) {
	                self.caneBuilder = caneBuilder
	                self.pickerBuilder = pickerBuilder
	                self.mark = mark
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let caneBuilder: Cane.SafeDIMockConfiguration
	            let pickerBuilder: ((Instantiator<Orchard>) -> Picker)?
	            let mark: String
	            let safeDIBuilder: ((Instantiator<Bough>, Instantiator<Cane>, Instantiator<Picker>, String) -> Orchard)?
	        }
	    }
	}
	#endif
	"""#

	private static let leftOutMockMethodFixture = #"""
	public protocol Sharing {
	    var text: String { get }
	}

	@Instantiable(generateMock: true)
	public final class Holder: Instantiable {
	    public init(sharing: AnySharing) {
	        self.sharing = sharing
	    }
	    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let sharing: AnySharing
	}

	@Instantiable(fulfillingAdditionalTypes: [Sharing.self])
	public final class Service: Instantiable, Sharing {
	    public init(tickerBuilder: Instantiator<Ticker>, name: String = "service") {
	        self.tickerBuilder = tickerBuilder
	        self.name = name
	    }
	    @Instantiated let tickerBuilder: Instantiator<Ticker>
	    let name: String
	    public var text: String { "\(name) > \(tickerBuilder.instantiate().sharing.text)" }
	}

	@Instantiable(fulfillingAdditionalTypes: [Sharing.self], mockOnly: true)
	extension Service {
	    public static func mock(name: String = "stub", mood: String? = "calm") -> Sharing {
	        Stub(text: "made by mock, \(name), \(mood ?? "nil")")
	    }
	}

	public struct Stub: Sharing {
	    public let text: String
	}

	public struct AnySharing: Sharing {
	    public init(_ value: any Sharing) {
	        self.value = value
	    }
	    public let value: any Sharing
	    public var text: String { value.text }
	}

	@Instantiable
	public final class Ticker: Instantiable {
	    public init(sharing: Sharing) {
	        self.sharing = sharing
	    }
	    @Instantiated let sharing: Sharing
	}
	"""#

	private static let leftOutMockMethodProgram = #"""
	print("Holder.mock: \(Holder.mock().sharing.text)")
	print("Holder.mock, service S: \(Holder.mock(safeDIOverrides: .init(sharing: .init(name: "S"))).sharing.text)")
	"""#

	private static let requiredInOtherFormFixture = #"""
	public protocol Gauging: AnyObject {
	    var name: String { get }
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(leaf: Leaf, middle: Middle, meter: Meter, dial: Dial) {
	        self.leaf = leaf
	        self.middle = middle
	        self.meter = meter
	        self.dial = dial
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let middle: Middle
	    @Instantiated let meter: Meter
	    @Instantiated let dial: Dial
	}

	@Instantiable
	public final class Leaf: Instantiable {
	    public init(thing: Instantiator<Thing>) {
	        self.thing = thing
	    }
	    @Received let thing: Instantiator<Thing>
	}

	@Instantiable
	public final class Middle: Instantiable {
	    public init(leaf: Leaf, upper: Upper) {
	        self.leaf = leaf
	        self.upper = upper
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let upper: Upper
	}

	@Instantiable
	public final class Upper: Instantiable {
	    public init(thing: Thing, lower: Lower) {
	        self.thing = thing
	        self.lower = lower
	    }
	    @Received let thing: Thing
	    @Instantiated let lower: Lower
	}

	@Instantiable
	public final class Lower: Instantiable {
	    public init(thing: Instantiator<Thing>?) {
	        self.thing = thing
	    }
	    @Received(onlyIfAvailable: true) let thing: Instantiator<Thing>?
	}

	@Instantiable
	public final class Meter: Instantiable {
	    public init(gauge: any Gauging) {
	        self.gauge = gauge
	    }
	    @Received let gauge: any Gauging
	}

	@Instantiable
	public final class Dial: Instantiable {
	    public init(gauge: Gauge, needle: Needle) {
	        self.gauge = gauge
	        self.needle = needle
	    }
	    @Received let gauge: Gauge
	    @Instantiated let needle: Needle
	}

	@Instantiable
	public final class Needle: Instantiable {
	    public init(gauge: (any Gauging)?) {
	        self.gauge = gauge
	    }
	    @Received(onlyIfAvailable: true) let gauge: (any Gauging)?
	}

	@Instantiable
	public final class Thing: Instantiable {
	    public init(name: String = "thing") { self.name = name }
	    public let name: String
	}

	public final class Gauge: Gauging {
	    public init(name: String) { self.name = name }
	    public let name: String
	}
	"""#

	private static let requiredInOtherFormReversedFixture = #"""
	public protocol Gauging: AnyObject {
	    var name: String { get }
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(leaf: Leaf, middle: Middle, meter: Meter, dial: Dial) {
	        self.leaf = leaf
	        self.middle = middle
	        self.meter = meter
	        self.dial = dial
	    }
	    @Instantiated let dial: Dial
	    @Instantiated let meter: Meter
	    @Instantiated let middle: Middle
	    @Instantiated let leaf: Leaf
	}

	@Instantiable
	public final class Leaf: Instantiable {
	    public init(thing: Instantiator<Thing>) {
	        self.thing = thing
	    }
	    @Received let thing: Instantiator<Thing>
	}

	@Instantiable
	public final class Middle: Instantiable {
	    public init(leaf: Leaf, upper: Upper) {
	        self.leaf = leaf
	        self.upper = upper
	    }
	    @Instantiated let upper: Upper
	    @Instantiated let leaf: Leaf
	}

	@Instantiable
	public final class Upper: Instantiable {
	    public init(thing: Thing, lower: Lower) {
	        self.thing = thing
	        self.lower = lower
	    }
	    @Instantiated let lower: Lower
	    @Received let thing: Thing
	}

	@Instantiable
	public final class Lower: Instantiable {
	    public init(thing: Instantiator<Thing>?) {
	        self.thing = thing
	    }
	    @Received(onlyIfAvailable: true) let thing: Instantiator<Thing>?
	}

	@Instantiable
	public final class Meter: Instantiable {
	    public init(gauge: any Gauging) {
	        self.gauge = gauge
	    }
	    @Received let gauge: any Gauging
	}

	@Instantiable
	public final class Dial: Instantiable {
	    public init(gauge: Gauge, needle: Needle) {
	        self.gauge = gauge
	        self.needle = needle
	    }
	    @Instantiated let needle: Needle
	    @Received let gauge: Gauge
	}

	@Instantiable
	public final class Needle: Instantiable {
	    public init(gauge: (any Gauging)?) {
	        self.gauge = gauge
	    }
	    @Received(onlyIfAvailable: true) let gauge: (any Gauging)?
	}

	@Instantiable
	public final class Thing: Instantiable {
	    public init(name: String = "thing") { self.name = name }
	    public let name: String
	}

	public final class Gauge: Gauging {
	    public init(name: String) { self.name = name }
	    public let name: String
	}
	"""#

	private static let requiredInOtherFormProgram = #"""
	func describe(_ name: String, _ root: Root) {
	    let upper = root.middle.upper
	    print("\(name): leaf=\(root.leaf.thing.instantiate().name) middle leaf=\(root.middle.leaf.thing.instantiate().name) upper=\(upper.thing.name) lower=\(upper.lower.thing.map { $0.instantiate().name } ?? "nil") meter=\(root.meter.gauge.name) dial=\(root.dial.gauge.name) needle=\(root.dial.needle.gauge?.name ?? "nil")")
	}
	let a = Gauge(name: "A")
	let g = Gauge(name: "G")
	describe("Root.mock", Root.mock(gauge_Gauge: g, gauge_Gauging: a))
	describe("Root.mock, thing T", Root.mock(gauge_Gauge: g, gauge_Gauging: a, safeDIOverrides: .init(thing_Thing: .init(name: "T"))))
	describe("Root.mock, builder B", Root.mock(gauge_Gauge: g, gauge_Gauging: a, safeDIOverrides: .init(thing_Instantiator__Thing: .init(name: "B"))))
	describe("Root.mock, lower custom", Root.mock(gauge_Gauge: g, gauge_Gauging: a, safeDIOverrides: .init(middle: .init(upper: .init(lower: { thing in Lower(thing: thing ?? Instantiator<Thing> { Thing(name: "custom got nil") }) })))))
	"""#

	private static let mockedTypeRequiresOtherFormFixture = #"""
	public protocol Account: AnyObject {
	    var name: String { get }
	}

	@Instantiable
	public final class User: Instantiable, Account {
	    public init(name: String = "user") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(user: User, menu: Menu, badge: Badge) {
	        self.user = user
	        self.menu = menu
	        self.badge = badge
	    }
	    @Received let user: User
	    @Received let menu: Menu
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Menu: Instantiable {
	    public init(badge: Badge, panel: Panel) {
	        self.badge = badge
	        self.panel = panel
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let panel: Panel
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(badge: Badge, user: User) {
	        self.badge = badge
	        self.user = user
	    }
	    @Instantiated let badge: Badge
	    @Received let user: User
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(user: (any Account)?) {
	        self.user = user
	    }
	    @Received(onlyIfAvailable: true) let user: (any Account)?
	}
	"""#

	private static let mockedTypeRequiresOtherFormReversedFixture = #"""
	public protocol Account: AnyObject {
	    var name: String { get }
	}

	@Instantiable
	public final class User: Instantiable, Account {
	    public init(name: String = "user") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(user: User, menu: Menu, badge: Badge) {
	        self.user = user
	        self.menu = menu
	        self.badge = badge
	    }
	    @Instantiated let badge: Badge
	    @Received let menu: Menu
	    @Received let user: User
	}

	@Instantiable
	public final class Menu: Instantiable {
	    public init(badge: Badge, panel: Panel) {
	        self.badge = badge
	        self.panel = panel
	    }
	    @Instantiated let panel: Panel
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(badge: Badge, user: User) {
	        self.badge = badge
	        self.user = user
	    }
	    @Received let user: User
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(user: (any Account)?) {
	        self.user = user
	    }
	    @Received(onlyIfAvailable: true) let user: (any Account)?
	}
	"""#

	private static let mockedTypeRequiresOtherFormProgram = #"""
	func describe(_ name: String, _ screen: Screen) {
	    func text(_ badge: Badge) -> String { badge.user?.name ?? "nil" }
	    print("\(name): user=\(screen.user.name) badge=\(text(screen.badge)) menu badge=\(text(screen.menu.badge)) panel user=\(screen.menu.panel.user.name) badge=\(text(screen.menu.panel.badge))")
	}
	describe("Screen.mock", Screen.mock())
	describe("Screen.mock, account A", Screen.mock(safeDIOverrides: .init(user_Account: User(name: "A"))))
	describe("Screen.mock, user U, account A", Screen.mock(safeDIOverrides: .init(user: .init(name: "U"), user_Account: User(name: "A"))))
	"""#

	private static let loopRequiresOtherFormFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(feedBuilder: Instantiator<Feed>) {
	        self.feedBuilder = feedBuilder
	    }
	    @Instantiated let feedBuilder: Instantiator<Feed>
	}

	@Instantiable
	public final class Feed: Instantiable {
	    public init(badge: Badge, client: Client) {
	        self.badge = badge
	        self.client = client
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let client: Client
	}

	@Instantiable
	public final class Client: Instantiable {
	    public init(token: Instantiator<Token>, feedBuilder: Instantiator<Feed>, badge: Badge, panel: Panel) {
	        self.token = token
	        self.feedBuilder = feedBuilder
	        self.badge = badge
	        self.panel = panel
	    }
	    @Received let token: Instantiator<Token>
	    @Instantiated let feedBuilder: Instantiator<Feed>
	    @Instantiated let badge: Badge
	    @Instantiated let panel: Panel
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(badge: Badge) {
	        self.badge = badge
	    }
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Token?) {
	        self.token = token
	    }
	    @Received(onlyIfAvailable: true) let token: Token?
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init(name: String = "token") {
	        self.name = name
	    }
	    public let name: String
	}
	"""#

	private static let loopRequiresOtherFormReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(feedBuilder: Instantiator<Feed>) {
	        self.feedBuilder = feedBuilder
	    }
	    @Instantiated let feedBuilder: Instantiator<Feed>
	}

	@Instantiable
	public final class Feed: Instantiable {
	    public init(client: Client, badge: Badge) {
	        self.client = client
	        self.badge = badge
	    }
	    @Instantiated let client: Client
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Client: Instantiable {
	    public init(panel: Panel, badge: Badge, feedBuilder: Instantiator<Feed>, token: Instantiator<Token>) {
	        self.panel = panel
	        self.badge = badge
	        self.feedBuilder = feedBuilder
	        self.token = token
	    }
	    @Instantiated let panel: Panel
	    @Instantiated let badge: Badge
	    @Instantiated let feedBuilder: Instantiator<Feed>
	    @Received let token: Instantiator<Token>
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(badge: Badge) {
	        self.badge = badge
	    }
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Token?) {
	        self.token = token
	    }
	    @Received(onlyIfAvailable: true) let token: Token?
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init(name: String = "token") {
	        self.name = name
	    }
	    public let name: String
	}
	"""#

	private static let loopRequiresOtherFormProgram = #"""
	func describe(_ name: String, _ screen: Screen) {
	    func text(_ badge: Badge) -> String { badge.token?.name ?? "nil" }
	    var feed = screen.feedBuilder.instantiate()
	    var rounds = [String]()
	    for round in 1...3 {
	        rounds.append("\(round) badge=\(text(feed.badge)) client=\(text(feed.client.badge)) panel=\(text(feed.client.panel.badge))")
	        feed = feed.client.feedBuilder.instantiate()
	    }
	    print("\(name): \(rounds.joined(separator: " | "))")
	}
	describe("Screen.mock", Screen.mock())
	describe("Screen.mock, token T", Screen.mock(safeDIOverrides: .init(token_Token: Token(name: "T"))))
	describe("Screen.mock, builder's token B", Screen.mock(safeDIOverrides: .init(token: .init(name: "B"))))
	"""#

	private static let sendableLoopRequiresOtherFormFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(feedBuilder: Instantiator<Feed>, badge: Badge) {
	        self.feedBuilder = feedBuilder
	        self.badge = badge
	    }
	    @Instantiated let feedBuilder: Instantiator<Feed>
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Feed: Instantiable {
	    public init(token: Token, clientBuilder: SendableInstantiator<Client>, feedBuilder: SendableInstantiator<Feed>) {
	        self.token = token
	        self.clientBuilder = clientBuilder
	        self.feedBuilder = feedBuilder
	    }
	    @Received let token: Token
	    @Instantiated let clientBuilder: SendableInstantiator<Client>
	    @Instantiated let feedBuilder: SendableInstantiator<Feed>
	}

	@Instantiable
	public final class Client: Instantiable {
	    public init(badge: Badge, feedBuilder: SendableInstantiator<Feed>) {
	        self.badge = badge
	        self.feedBuilder = feedBuilder
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let feedBuilder: SendableInstantiator<Feed>
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Instantiator<Token>?) {
	        self.token = token
	    }
	    @Received(onlyIfAvailable: true) let token: Instantiator<Token>?
	}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init(name: String = "token") {
	        self.name = name
	    }
	    public let name: String
	}
	"""#

	private static let sendableLoopRequiresOtherFormReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(badge: Badge, feedBuilder: Instantiator<Feed>) {
	        self.badge = badge
	        self.feedBuilder = feedBuilder
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let feedBuilder: Instantiator<Feed>
	}

	@Instantiable
	public final class Feed: Instantiable {
	    public init(feedBuilder: SendableInstantiator<Feed>, clientBuilder: SendableInstantiator<Client>, token: Token) {
	        self.feedBuilder = feedBuilder
	        self.clientBuilder = clientBuilder
	        self.token = token
	    }
	    @Instantiated let feedBuilder: SendableInstantiator<Feed>
	    @Instantiated let clientBuilder: SendableInstantiator<Client>
	    @Received let token: Token
	}

	@Instantiable
	public final class Client: Instantiable {
	    public init(feedBuilder: SendableInstantiator<Feed>, badge: Badge) {
	        self.feedBuilder = feedBuilder
	        self.badge = badge
	    }
	    @Instantiated let feedBuilder: SendableInstantiator<Feed>
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Instantiator<Token>?) {
	        self.token = token
	    }
	    @Received(onlyIfAvailable: true) let token: Instantiator<Token>?
	}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init(name: String = "token") {
	        self.name = name
	    }
	    public let name: String
	}
	"""#

	private static let sendableLoopRequiresOtherFormProgram = #"""
	func describe(_ name: String, _ screen: Screen) {
	    func text(_ badge: Badge) -> String { badge.token?.instantiate().name ?? "nil" }
	    var feed = screen.feedBuilder.instantiate()
	    var rounds = ["badge=\(text(screen.badge))"]
	    for round in 1...2 {
	        let client = feed.clientBuilder.instantiate()
	        rounds.append("\(round) token=\(feed.token.name) client=\(text(client.badge))")
	        feed = round == 1 ? client.feedBuilder.instantiate() : feed.feedBuilder.instantiate()
	    }
	    print("\(name): \(rounds.joined(separator: " | "))")
	}
	describe("Screen.mock", Screen.mock())
	describe("Screen.mock, token's builder B", Screen.mock(safeDIOverrides: .init(token_Instantiator__Token: .init { Token(name: "B") })))
	"""#

	private static let sendableBuilderAboveOtherFormFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(feedBuilder: SendableInstantiator<Feed>, badge: Badge) {
	        self.feedBuilder = feedBuilder
	        self.badge = badge
	    }
	    @Instantiated let feedBuilder: SendableInstantiator<Feed>
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Feed: Instantiable {
	    public init(token: Instantiator<Token>?, client: Client) {
	        self.token = token
	        self.client = client
	    }
	    @Received(onlyIfAvailable: true) let token: Instantiator<Token>?
	    @Instantiated let client: Client
	}

	@Instantiable
	public final class Client: Instantiable {
	    public init(token: Token) {
	        self.token = token
	    }
	    @Received let token: Token
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Instantiator<Token>?) {
	        self.token = token
	    }
	    @Received(onlyIfAvailable: true) let token: Instantiator<Token>?
	}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init(name: String = "token") {
	        self.name = name
	    }
	    public let name: String
	}
	"""#

	private static let sendableBuilderAboveOtherFormReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(badge: Badge, feedBuilder: SendableInstantiator<Feed>) {
	        self.badge = badge
	        self.feedBuilder = feedBuilder
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let feedBuilder: SendableInstantiator<Feed>
	}

	@Instantiable
	public final class Feed: Instantiable {
	    public init(client: Client, token: Instantiator<Token>?) {
	        self.client = client
	        self.token = token
	    }
	    @Instantiated let client: Client
	    @Received(onlyIfAvailable: true) let token: Instantiator<Token>?
	}

	@Instantiable
	public final class Client: Instantiable {
	    public init(token: Token) {
	        self.token = token
	    }
	    @Received let token: Token
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Instantiator<Token>?) {
	        self.token = token
	    }
	    @Received(onlyIfAvailable: true) let token: Instantiator<Token>?
	}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init(name: String = "token") {
	        self.name = name
	    }
	    public let name: String
	}
	"""#

	private static let sendableBuilderAboveOtherFormProgram = #"""
	func describe(_ name: String, _ screen: Screen) {
	    let feed = screen.feedBuilder.instantiate()
	    print("\(name): badge=\(screen.badge.token?.instantiate().name ?? "nil") feed=\(feed.token?.instantiate().name ?? "nil") client=\(feed.client.token.name)")
	}
	describe("Screen.mock", Screen.mock())
	describe("Screen.mock, token V", Screen.mock(safeDIOverrides: .init(token: .init(name: "V"))))
	describe("Screen.mock, token's builder B", Screen.mock(safeDIOverrides: .init(token_Instantiator__Token: .init { Token(name: "B") })))
	"""#

	private static let aliasBesideOtherFormFixture = #"""
	public protocol Tokening {
	    var name: String { get }
	}

	@Instantiable
	public final class Token: Tokening, Instantiable {
	    public init(name: String = "token") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(token: Token?, holderBuilder: Instantiator<Holder>) {
	        self.token = token
	        self.holderBuilder = holderBuilder
	    }
	    @Received(onlyIfAvailable: true) let token: Token?
	    @Instantiated let holderBuilder: Instantiator<Holder>
	}

	@Instantiable
	public final class Holder: Instantiable {
	    public init(reader: Reader) {
	        self.reader = reader
	    }
	    @Received let reader: Reader
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(mine: (any Tokening)?, carrier: Carrier) {
	        self.mine = mine
	        self.carrier = carrier
	    }
	    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let mine: (any Tokening)?
	    @Instantiated let carrier: Carrier
	}

	@Instantiable
	public final class Carrier: Instantiable {
	    public init(token: Instantiator<Token>) {
	        self.token = token
	    }
	    @Received let token: Instantiator<Token>
	}
	"""#

	private static let aliasBesideOtherFormReversedFixture = #"""
	public protocol Tokening {
	    var name: String { get }
	}

	@Instantiable
	public final class Token: Tokening, Instantiable {
	    public init(name: String = "token") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(holderBuilder: Instantiator<Holder>, token: Token?) {
	        self.holderBuilder = holderBuilder
	        self.token = token
	    }
	    @Instantiated let holderBuilder: Instantiator<Holder>
	    @Received(onlyIfAvailable: true) let token: Token?
	}

	@Instantiable
	public final class Holder: Instantiable {
	    public init(reader: Reader) {
	        self.reader = reader
	    }
	    @Received let reader: Reader
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(carrier: Carrier, mine: (any Tokening)?) {
	        self.carrier = carrier
	        self.mine = mine
	    }
	    @Instantiated let carrier: Carrier
	    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let mine: (any Tokening)?
	}

	@Instantiable
	public final class Carrier: Instantiable {
	    public init(token: Instantiator<Token>) {
	        self.token = token
	    }
	    @Received let token: Instantiator<Token>
	}
	"""#

	private static let aliasBesideOtherFormProgram = #"""
	func describe(_ name: String, _ screen: Screen) {
	    let reader = screen.holderBuilder.instantiate().reader
	    print("\(name): screen=\(screen.token?.name ?? "nil") reader=\(reader.mine?.name ?? "nil") carrier=\(reader.carrier.token.instantiate().name)")
	}
	describe("Screen.mock", Screen.mock())
	describe("Screen.mock, token's value V", Screen.mock(safeDIOverrides: .init(token_Token: Token(name: "V"))))
	describe("Screen.mock, token's builder B", Screen.mock(safeDIOverrides: .init(token: .init { _ in Token(name: "B") })))
	"""#

	private static let loopBackRequiresOtherTypeFixture = #"""
	@Instantiable
	public final class Lamp: Instantiable, Sendable {
	    public init(name: String = "lamp") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable
	public final class Fan: Instantiable, Sendable {
	    public init(name: String = "fan") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(shelf: Shelf, room: Room) {
	        self.shelf = shelf
	        self.room = room
	    }
	    @Instantiated let shelf: Shelf
	    @Instantiated let room: Room
	}

	@Instantiable
	public final class Shelf: Instantiable {
	    public init(device: Lamp?) {
	        self.device = device
	    }
	    @Received(onlyIfAvailable: true) let device: Lamp?
	}

	@Instantiable
	public final class Room: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, device: Fan) {
	        self.screenBuilder = screenBuilder
	        self.device = device
	    }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	    @Received let device: Fan
	}
	"""#

	private static let loopBackRequiresOtherTypeReversedFixture = #"""
	@Instantiable
	public final class Lamp: Instantiable, Sendable {
	    public init(name: String = "lamp") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable
	public final class Fan: Instantiable, Sendable {
	    public init(name: String = "fan") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(room: Room, shelf: Shelf) {
	        self.room = room
	        self.shelf = shelf
	    }
	    @Instantiated let room: Room
	    @Instantiated let shelf: Shelf
	}

	@Instantiable
	public final class Shelf: Instantiable {
	    public init(device: Lamp?) {
	        self.device = device
	    }
	    @Received(onlyIfAvailable: true) let device: Lamp?
	}

	@Instantiable
	public final class Room: Instantiable {
	    public init(device: Fan, screenBuilder: Instantiator<Screen>) {
	        self.device = device
	        self.screenBuilder = screenBuilder
	    }
	    @Received let device: Fan
	    @Instantiated let screenBuilder: Instantiator<Screen>
	}
	"""#

	private static let loopBackRequiresOtherTypeProgram = #"""
	func describe(_ name: String, _ screen: Screen) {
	    var screen = screen
	    let rounds = (1 ... 3).map { round in
	        defer { screen = screen.room.screenBuilder.instantiate() }
	        return "\(round) shelf=\(screen.shelf.device?.name ?? "nil") room=\(screen.room.device.name)"
	    }
	    print("\(name): \(rounds.joined(separator: " | "))")
	}
	describe("Screen.mock", Screen.mock())
	describe("Screen.mock, lamp L", Screen.mock(safeDIOverrides: .init(device_Lamp: Lamp(name: "L"))))
	describe("Screen.mock, fan F", Screen.mock(safeDIOverrides: .init(device: .init(name: "F"))))
	describe("Screen.mock, lamp L, fan F", Screen.mock(safeDIOverrides: .init(device: .init(name: "F"), device_Lamp: Lamp(name: "L"))))
	"""#

	private static let declaredAgainFixture = #"""
	@Instantiable
	public final class Tracker: Instantiable, Sendable {
	    public init(name: String = "tracker") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(user: String, tracker: Tracker, entry: Entry, itemBuilder: SendableInstantiator<Item>, badge: Badge) {
	        self.user = user
	        self.tracker = tracker
	        self.entry = entry
	        self.itemBuilder = itemBuilder
	        self.badge = badge
	    }
	    @Forwarded let user: String
	    @Instantiated let tracker: Tracker
	    @Instantiated let entry: Entry
	    @Instantiated let itemBuilder: SendableInstantiator<Item>
	    @Instantiated let badge: Badge
	}

	@Instantiable(generateMock: true)
	public final class Entry: Instantiable {
	    public init(user: String, tracker: Tracker, detailBuilder: Instantiator<Detail>, badge: Badge) {
	        self.user = user
	        self.tracker = tracker
	        self.detailBuilder = detailBuilder
	        self.badge = badge
	    }
	    @Received let user: String
	    @Received let tracker: Tracker
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(user: String, tracker: Tracker, entryBuilder: Instantiator<Entry>) {
	        self.user = user
	        self.tracker = tracker
	        self.entryBuilder = entryBuilder
	    }
	    @Forwarded let user: String
	    @Received let tracker: Tracker
	    @Instantiated let entryBuilder: Instantiator<Entry>
	}

	@Instantiable
	public final class Item: Instantiable, Sendable {
	    public init(user: String, tracker: Tracker, cell: Cell, rowBuilder: SendableInstantiator<Row>) {
	        self.user = user
	        self.tracker = tracker
	        self.cell = cell
	        self.rowBuilder = rowBuilder
	    }
	    @Received let user: String
	    @Instantiated let tracker: Tracker
	    @Instantiated let cell: Cell
	    @Instantiated let rowBuilder: SendableInstantiator<Row>
	}

	@Instantiable
	public final class Row: Instantiable, Sendable {
	    public init(user: String, tracker: Tracker, badge: Badge) {
	        self.user = user
	        self.tracker = tracker
	        self.badge = badge
	    }
	    @Forwarded let user: String
	    @Received let tracker: Tracker
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Cell: Instantiable, Sendable {
	    public init(user: String, tracker: Tracker, badge: Badge) {
	        self.user = user
	        self.tracker = tracker
	        self.badge = badge
	    }
	    @Received let user: String
	    @Received let tracker: Tracker
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Badge: Instantiable, Sendable {
	    public init(user: String, tracker: Tracker) {
	        self.user = user
	        self.tracker = tracker
	    }
	    @Received let user: String
	    @Received let tracker: Tracker
	}
	"""#

	private static let declaredAgainReversedFixture = #"""
	@Instantiable
	public final class Tracker: Instantiable, Sendable {
	    public init(name: String = "tracker") {
	        self.name = name
	    }
	    public let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(badge: Badge, itemBuilder: SendableInstantiator<Item>, entry: Entry, tracker: Tracker, user: String) {
	        self.badge = badge
	        self.itemBuilder = itemBuilder
	        self.entry = entry
	        self.tracker = tracker
	        self.user = user
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let itemBuilder: SendableInstantiator<Item>
	    @Instantiated let entry: Entry
	    @Instantiated let tracker: Tracker
	    @Forwarded let user: String
	}

	@Instantiable(generateMock: true)
	public final class Entry: Instantiable {
	    public init(badge: Badge, detailBuilder: Instantiator<Detail>, tracker: Tracker, user: String) {
	        self.badge = badge
	        self.detailBuilder = detailBuilder
	        self.tracker = tracker
	        self.user = user
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Received let tracker: Tracker
	    @Received let user: String
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(entryBuilder: Instantiator<Entry>, tracker: Tracker, user: String) {
	        self.entryBuilder = entryBuilder
	        self.tracker = tracker
	        self.user = user
	    }
	    @Instantiated let entryBuilder: Instantiator<Entry>
	    @Received let tracker: Tracker
	    @Forwarded let user: String
	}

	@Instantiable
	public final class Item: Instantiable, Sendable {
	    public init(rowBuilder: SendableInstantiator<Row>, cell: Cell, tracker: Tracker, user: String) {
	        self.rowBuilder = rowBuilder
	        self.cell = cell
	        self.tracker = tracker
	        self.user = user
	    }
	    @Instantiated let rowBuilder: SendableInstantiator<Row>
	    @Instantiated let cell: Cell
	    @Instantiated let tracker: Tracker
	    @Received let user: String
	}

	@Instantiable
	public final class Row: Instantiable, Sendable {
	    public init(badge: Badge, tracker: Tracker, user: String) {
	        self.badge = badge
	        self.tracker = tracker
	        self.user = user
	    }
	    @Instantiated let badge: Badge
	    @Received let tracker: Tracker
	    @Forwarded let user: String
	}

	@Instantiable
	public final class Cell: Instantiable, Sendable {
	    public init(badge: Badge, tracker: Tracker, user: String) {
	        self.badge = badge
	        self.tracker = tracker
	        self.user = user
	    }
	    @Instantiated let badge: Badge
	    @Received let tracker: Tracker
	    @Received let user: String
	}

	@Instantiable
	public final class Badge: Instantiable, Sendable {
	    public init(tracker: Tracker, user: String) {
	        self.tracker = tracker
	        self.user = user
	    }
	    @Received let tracker: Tracker
	    @Received let user: String
	}
	"""#

	private static let declaredAgainProgram = #"""
	func describe(_ badge: Badge) -> String { "\(badge.user) \(badge.tracker.name)" }
	func describe(_ entry: Entry) -> String { "\(entry.user) \(entry.tracker.name) [\(describe(entry.badge))]" }
	func describe(_ item: Item) -> String {
	    let row = item.rowBuilder.instantiate("row")
	    return "\(item.user) \(item.tracker.name) [\(item.cell.user) \(item.cell.tracker.name) \(describe(item.cell.badge))] [\(row.user) \(row.tracker.name) \(describe(row.badge))]"
	}
	func walk(_ name: String, _ entry: Entry) {
	    var entry = entry
	    var rounds = ["0 \(describe(entry))"]
	    for round in 1...3 {
	        let detail = entry.detailBuilder.instantiate("round \(round)")
	        entry = detail.entryBuilder.instantiate()
	        rounds.append("\(round) \(detail.user) \(detail.tracker.name) -> \(describe(entry))")
	    }
	    print("\(name): " + rounds.joined(separator: " | "))
	}
	func show(_ name: String, _ screen: Screen) {
	    print("\(name): \(screen.user) \(screen.tracker.name) [\(describe(screen.badge))]")
	    walk("\(name), entry", screen.entry)
	    print("\(name), item: \(describe(screen.itemBuilder.instantiate()))")
	    print("\(name), one tracker: \(screen.entry.tracker === screen.tracker && screen.entry.detailBuilder.instantiate("u").tracker === screen.tracker)")
	}
	show("Screen.mock", Screen.mock(user: "U"))
	show("Screen.mock, tracker T", Screen.mock(user: "U", safeDIOverrides: .init(tracker: .init(name: "T"))))
	show("Screen.mock, item's tracker I", Screen.mock(user: "U", safeDIOverrides: .init(itemBuilder: .init(tracker: .init(name: "I")))))
	walk("Entry.mock", Entry.mock(user: "U", safeDIOverrides: .init(tracker: .init(name: "P"))))
	"""#

	private static let threeLevelsFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(panel: Panel, title: String = "screen") {
	        self.panel = panel
	        self.title = title
	    }
	    @Instantiated let panel: Panel
	    let title: String
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(row: Row, rowBuilder: Instantiator<Row>, limit: Int = 1) {
	        self.row = row
	        self.rowBuilder = rowBuilder
	        self.limit = limit
	    }
	    @Instantiated let row: Row
	    @Instantiated let rowBuilder: Instantiator<Row>
	    let limit: Int
	}

	@Instantiable
	public final class Row: Instantiable {
	    public init(cell: Cell, name: String = "row") {
	        self.cell = cell
	        self.name = name
	    }
	    @Instantiated let cell: Cell
	    let name: String
	}

	@Instantiable(generateMock: true)
	public final class Cell: Instantiable {
	    public init(badge: Badge, label: String = "cell") {
	        self.badge = badge
	        self.label = label
	    }
	    @Instantiated let badge: Badge
	    let label: String
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(text: String = "badge") {
	        self.text = text
	    }
	    let text: String
	}
	"""#

	private static let threeLevelsReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable {
	    public init(panel: Panel, title: String = "screen") {
	        self.panel = panel
	        self.title = title
	    }
	    let title: String
	    @Instantiated let panel: Panel
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(row: Row, rowBuilder: Instantiator<Row>, limit: Int = 1) {
	        self.row = row
	        self.rowBuilder = rowBuilder
	        self.limit = limit
	    }
	    let limit: Int
	    @Instantiated let rowBuilder: Instantiator<Row>
	    @Instantiated let row: Row
	}

	@Instantiable
	public final class Row: Instantiable {
	    public init(cell: Cell, name: String = "row") {
	        self.cell = cell
	        self.name = name
	    }
	    let name: String
	    @Instantiated let cell: Cell
	}

	@Instantiable(generateMock: true)
	public final class Cell: Instantiable {
	    public init(badge: Badge, label: String = "cell") {
	        self.badge = badge
	        self.label = label
	    }
	    let label: String
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(text: String = "badge") {
	        self.text = text
	    }
	    let text: String
	}
	"""#

	private static let threeLevelsProgram = #"""
	typealias P = Panel.SafeDIMockConfiguration
	typealias R = Row.SafeDIMockConfiguration
	typealias C = Cell.SafeDIMockConfiguration
	typealias B = Badge.SafeDIMockConfiguration
	func describe(_ row: Row) -> String { "row=\(row.name) cell=\(row.cell.label) badge=\(row.cell.badge.text)" }
	func describe(_ name: String, _ screen: Screen) -> String {
	    "\(name): title=\(screen.title) limit=\(screen.panel.limit) | row \(describe(screen.panel.row)) | built \(describe(screen.panel.rowBuilder.instantiate()))"
	}
	print(describe("Screen.mock, default", Screen.mock()))
	print(describe("Screen.mock, cell label three down", Screen.mock(safeDIOverrides: .init(panel: P(row: R(cell: C(label: "deep")))))))
	print(describe("Screen.mock, badge text four down", Screen.mock(safeDIOverrides: .init(panel: P(row: R(cell: C(badge: B(text: "deeper"))))))))
	print(describe("Screen.mock, builder's cell three down", Screen.mock(safeDIOverrides: .init(panel: P(rowBuilder: R(cell: C(label: "built deep")))))))
	print(describe("Screen.mock, builder row name and title", Screen.mock(title: "T", safeDIOverrides: .init(panel: P(rowBuilder: R(name: "second"))))))
	print(describe("Screen.mock, cell custom three down", Screen.mock(safeDIOverrides: .init(panel: P(row: R(cell: C(label: "x") { badge, label in Cell(badge: Badge(text: "custom " + badge.text), label: "custom " + label) }))))))
	print(describe("Screen.mock, row custom two down", Screen.mock(safeDIOverrides: .init(panel: P(row: R(cell: C(label: "inner")) { cell, name in Row(cell: cell, name: "custom " + name) })))))
	print("Cell.mock, badge text: badge=\(Cell.mock(safeDIOverrides: .init(badge: B(text: "own"))).badge.text)")
	"""#

	private static let mockMethodAndInitFixture = #"""
	public protocol Greeting: AnyObject {
	    var text: String { get }
	    var leafBuilder: Instantiator<Leaf> { get }
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(fern: Fern, greeting: any Greeting) {
	        self.fern = fern
	        self.greeting = greeting
	    }
	    @Instantiated let fern: Fern
	    @Instantiated(fulfilledByType: "Fern") let greeting: any Greeting
	}

	public final class Fern: Greeting {
	    public init(leafBuilder: Instantiator<Leaf>, title: String) {
	        self.leafBuilder = leafBuilder
	        self.text = title
	    }
	    public let leafBuilder: Instantiator<Leaf>
	    public let text: String
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Greeting).self], generateMock: true, customMockName: "sample")
	extension Fern: Instantiable {
	    public static func instantiate(leafBuilder: Instantiator<Leaf>, title: String = "init") -> Fern {
	        Fern(leafBuilder: leafBuilder, title: title)
	    }

	    public static func sample(leafBuilder: Instantiator<Leaf>, title: String = "sample") -> any Greeting {
	        Fern(leafBuilder: leafBuilder, title: "made by sample, " + title)
	    }
	}

	@Instantiable(generateMock: true)
	public final class Leaf: Instantiable {
	    public init(again: Fern, greeting: any Greeting, name: String = "leaf") {
	        self.again = again
	        self.greeting = greeting
	        self.name = name
	    }
	    @Instantiated let again: Fern
	    @Instantiated(fulfilledByType: "Fern") let greeting: any Greeting
	    let name: String
	}
	"""#

	private static let mockMethodAndInitReversedFixture = #"""
	public protocol Greeting: AnyObject {
	    var text: String { get }
	    var leafBuilder: Instantiator<Leaf> { get }
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(fern: Fern, greeting: any Greeting) {
	        self.fern = fern
	        self.greeting = greeting
	    }
	    @Instantiated(fulfilledByType: "Fern") let greeting: any Greeting
	    @Instantiated let fern: Fern
	}

	public final class Fern: Greeting {
	    public init(leafBuilder: Instantiator<Leaf>, title: String) {
	        self.leafBuilder = leafBuilder
	        self.text = title
	    }
	    public let leafBuilder: Instantiator<Leaf>
	    public let text: String
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Greeting).self], generateMock: true, customMockName: "sample")
	extension Fern: Instantiable {
	    public static func instantiate(leafBuilder: Instantiator<Leaf>, title: String = "init") -> Fern {
	        Fern(leafBuilder: leafBuilder, title: title)
	    }

	    public static func sample(leafBuilder: Instantiator<Leaf>, title: String = "sample") -> any Greeting {
	        Fern(leafBuilder: leafBuilder, title: "made by sample, " + title)
	    }
	}

	@Instantiable(generateMock: true)
	public final class Leaf: Instantiable {
	    public init(again: Fern, greeting: any Greeting, name: String = "leaf") {
	        self.again = again
	        self.greeting = greeting
	        self.name = name
	    }
	    let name: String
	    @Instantiated(fulfilledByType: "Fern") let greeting: any Greeting
	    @Instantiated let again: Fern
	}
	"""#

	private static let mockMethodAndInitProgram = #"""
	typealias F = Fern.SafeDIMockConfiguration
	// Goes round the loop three times from `start`, each time through `again` (built with the initializer) or `greeting`
	// (built with the mock method), as `route` says, and prints the text of each Fern it meets.
	func walk(_ name: String, from start: any Greeting, route: String) -> String {
	    var line = name + ", route \(route): start=\(start.text)"
	    var current = start
	    for (round, step) in route.enumerated() {
	        let leaf = current.leafBuilder.instantiate()
	        current = step == "i" ? leaf.again : leaf.greeting
	        line += " | \(round + 1) \(step == "i" ? "again" : "greeting")=\(current.text) leaf=\(leaf.name)"
	    }
	    return line
	}
	let both = Root.SafeDIOverrides(fern: F(title: "F"), greeting: F(title: "G"))
	let custom = Root.SafeDIOverrides(fern: F { leafBuilder, title in Fern(leafBuilder: leafBuilder, title: "custom fern " + title) }, greeting: F { leafBuilder, title in Fern(leafBuilder: leafBuilder, title: "custom greeting " + title) })
	for route in ["iii", "sss", "isi", "sis"] {
	    print(walk("Root.mock fern", from: Root.mock().fern, route: route))
	    print(walk("Root.mock greeting", from: Root.mock().greeting, route: route))
	    print(walk("Root.mock F/G fern", from: Root.mock(safeDIOverrides: both).fern, route: route))
	    print(walk("Root.mock F/G greeting", from: Root.mock(safeDIOverrides: both).greeting, route: route))
	    print(walk("Root.mock custom fern", from: Root.mock(safeDIOverrides: custom).fern, route: route))
	    print(walk("Root.mock custom greeting", from: Root.mock(safeDIOverrides: custom).greeting, route: route))
	    print(walk("Fern.mock title M", from: Fern.mock(title: "M"), route: route))
	    print(walk("Root.mock leaf's again LA, fern", from: Root.mock(safeDIOverrides: .init(leafBuilder: .init(again: F(title: "LA")))).fern, route: route))
	    print(walk("Root.mock leaf's greeting LG, greeting", from: Root.mock(safeDIOverrides: .init(leafBuilder: .init(greeting: F(title: "LG")))).greeting, route: route))
	}
	let leaf = Leaf.mock(safeDIOverrides: .init(again: F(title: "A"), greeting: F(title: "G")))
	print(walk("Leaf.mock A/G again", from: leaf.again, route: "isi"))
	print(walk("Leaf.mock A/G greeting", from: leaf.greeting, route: "sis"))
	"""#

	private static let mockMethodAndInitReversedProgram = #"""
	typealias F = Fern.SafeDIMockConfiguration
	// Goes round the loop three times from `start`, each time through `again` (built with the initializer) or `greeting`
	// (built with the mock method), as `route` says, and prints the text of each Fern it meets.
	func walk(_ name: String, from start: any Greeting, route: String) -> String {
	    var line = name + ", route \(route): start=\(start.text)"
	    var current = start
	    for (round, step) in route.enumerated() {
	        let leaf = current.leafBuilder.instantiate()
	        current = step == "i" ? leaf.again : leaf.greeting
	        line += " | \(round + 1) \(step == "i" ? "again" : "greeting")=\(current.text) leaf=\(leaf.name)"
	    }
	    return line
	}
	let both = Root.SafeDIOverrides(greeting: F(title: "G"), fern: F(title: "F"))
	let custom = Root.SafeDIOverrides(greeting: F { leafBuilder, title in Fern(leafBuilder: leafBuilder, title: "custom greeting " + title) }, fern: F { leafBuilder, title in Fern(leafBuilder: leafBuilder, title: "custom fern " + title) })
	for route in ["iii", "sss", "isi", "sis"] {
	    print(walk("Root.mock fern", from: Root.mock().fern, route: route))
	    print(walk("Root.mock greeting", from: Root.mock().greeting, route: route))
	    print(walk("Root.mock F/G fern", from: Root.mock(safeDIOverrides: both).fern, route: route))
	    print(walk("Root.mock F/G greeting", from: Root.mock(safeDIOverrides: both).greeting, route: route))
	    print(walk("Root.mock custom fern", from: Root.mock(safeDIOverrides: custom).fern, route: route))
	    print(walk("Root.mock custom greeting", from: Root.mock(safeDIOverrides: custom).greeting, route: route))
	    print(walk("Fern.mock title M", from: Fern.mock(title: "M"), route: route))
	    print(walk("Root.mock leaf's again LA, fern", from: Root.mock(safeDIOverrides: .init(leafBuilder: .init(again: F(title: "LA")))).fern, route: route))
	    print(walk("Root.mock leaf's greeting LG, greeting", from: Root.mock(safeDIOverrides: .init(leafBuilder: .init(greeting: F(title: "LG")))).greeting, route: route))
	}
	let leaf = Leaf.mock(safeDIOverrides: .init(greeting: F(title: "G"), again: F(title: "A")))
	print(walk("Leaf.mock A/G again", from: leaf.again, route: "isi"))
	print(walk("Leaf.mock A/G greeting", from: leaf.greeting, route: "sis"))
	"""#

	private static let sameWayFixture = #"""
	public protocol TopProtocol: AnyObject {
	    var title: String { get }
	    var middleBuilder: Instantiator<Middle> { get }
	}

	@Instantiable(fulfillingAdditionalTypes: [TopProtocol.self])
	public final class Top: Instantiable, TopProtocol {
	    public init(middleBuilder: Instantiator<Middle>, title: String = "init") {
	        self.middleBuilder = middleBuilder
	        self.title = title
	    }
	    @Instantiated public let middleBuilder: Instantiator<Middle>
	    public let title: String
	}

	@Instantiable(fulfillingAdditionalTypes: [TopProtocol.self], mockOnly: true, customMockName: "fake")
	extension Top {
	    static func fake(middleBuilder: Instantiator<Middle> = Instantiator { Middle.mock() }, title: String = "fake") -> TopProtocol {
	        Top(middleBuilder: middleBuilder, title: "made by fake, " + title)
	    }
	}

	@Instantiable(generateMock: true)
	public final class Middle: Instantiable {
	    public init(topBuilder: Instantiator<Top>, topP: TopProtocol) {
	        self.topBuilder = topBuilder
	        self.topP = topP
	    }
	    @Instantiated let topBuilder: Instantiator<Top>
	    @Instantiated let topP: TopProtocol
	}
	"""#

	private static let sameWayReversedFixture = #"""
	public protocol TopProtocol: AnyObject {
	    var title: String { get }
	    var middleBuilder: Instantiator<Middle> { get }
	}

	@Instantiable(fulfillingAdditionalTypes: [TopProtocol.self])
	public final class Top: Instantiable, TopProtocol {
	    public init(middleBuilder: Instantiator<Middle>, title: String = "init") {
	        self.middleBuilder = middleBuilder
	        self.title = title
	    }
	    public let title: String
	    @Instantiated public let middleBuilder: Instantiator<Middle>
	}

	@Instantiable(fulfillingAdditionalTypes: [TopProtocol.self], mockOnly: true, customMockName: "fake")
	extension Top {
	    static func fake(middleBuilder: Instantiator<Middle> = Instantiator { Middle.mock() }, title: String = "fake") -> TopProtocol {
	        Top(middleBuilder: middleBuilder, title: "made by fake, " + title)
	    }
	}

	@Instantiable(generateMock: true)
	public final class Middle: Instantiable {
	    public init(topBuilder: Instantiator<Top>, topP: TopProtocol) {
	        self.topBuilder = topBuilder
	        self.topP = topP
	    }
	    @Instantiated let topP: TopProtocol
	    @Instantiated let topBuilder: Instantiator<Top>
	}
	"""#

	private static let sameWayProgram = #"""
	typealias T = Top.SafeDIMockConfiguration
	// Goes round the loop three times from a Middle, each time through `topBuilder` (Top built with its initializer) or
	// `topP` (Top built with its mock method `fake`), as `route` says, and prints the title of each Top it meets.
	func walk(_ name: String, from start: Middle, route: String) -> String {
	    var line = name + ", route \(route):"
	    var middle = start
	    for (round, step) in route.enumerated() {
	        let top: any TopProtocol = step == "i" ? middle.topBuilder.instantiate() : middle.topP
	        line += " | \(round + 1) \(step == "i" ? "init" : "fake")=\(top.title)"
	        middle = top.middleBuilder.instantiate()
	    }
	    return line
	}
	let both = Middle.SafeDIOverrides(topBuilder: T(title: "I"), topP: T(title: "F"))
	let custom = Middle.SafeDIOverrides(topBuilder: T { middleBuilder, title in Top(middleBuilder: middleBuilder, title: "custom init " + title) }, topP: T { middleBuilder, title in Top(middleBuilder: middleBuilder, title: "custom fake " + title) })
	for route in ["iii", "fff", "ifi", "fif", "iff", "fii"] {
	    print(walk("Middle.mock", from: Middle.mock(), route: route))
	    print(walk("Middle.mock I", from: Middle.mock(safeDIOverrides: .init(topBuilder: T(title: "I"))), route: route))
	    print(walk("Middle.mock F", from: Middle.mock(safeDIOverrides: .init(topP: T(title: "F"))), route: route))
	    print(walk("Middle.mock I/F", from: Middle.mock(safeDIOverrides: both), route: route))
	    print(walk("Middle.mock custom", from: Middle.mock(safeDIOverrides: custom), route: route))
	}
	"""#

	private static let sameWayReversedProgram = #"""
	typealias T = Top.SafeDIMockConfiguration
	// Goes round the loop three times from a Middle, each time through `topBuilder` (Top built with its initializer) or
	// `topP` (Top built with its mock method `fake`), as `route` says, and prints the title of each Top it meets.
	func walk(_ name: String, from start: Middle, route: String) -> String {
	    var line = name + ", route \(route):"
	    var middle = start
	    for (round, step) in route.enumerated() {
	        let top: any TopProtocol = step == "i" ? middle.topBuilder.instantiate() : middle.topP
	        line += " | \(round + 1) \(step == "i" ? "init" : "fake")=\(top.title)"
	        middle = top.middleBuilder.instantiate()
	    }
	    return line
	}
	let both = Middle.SafeDIOverrides(topP: T(title: "F"), topBuilder: T(title: "I"))
	let custom = Middle.SafeDIOverrides(topP: T { middleBuilder, title in Top(middleBuilder: middleBuilder, title: "custom fake " + title) }, topBuilder: T { middleBuilder, title in Top(middleBuilder: middleBuilder, title: "custom init " + title) })
	for route in ["iii", "fff", "ifi", "fif", "iff", "fii"] {
	    print(walk("Middle.mock", from: Middle.mock(), route: route))
	    print(walk("Middle.mock I", from: Middle.mock(safeDIOverrides: .init(topBuilder: T(title: "I"))), route: route))
	    print(walk("Middle.mock F", from: Middle.mock(safeDIOverrides: .init(topP: T(title: "F"))), route: route))
	    print(walk("Middle.mock I/F", from: Middle.mock(safeDIOverrides: both), route: route))
	    print(walk("Middle.mock custom", from: Middle.mock(safeDIOverrides: custom), route: route))
	}
	"""#

	private static let group4OptionalOverrideArrivesNilFixture = #"""
	public protocol Detecting: Sendable {}
	@Instantiable
	public final class Feed: Instantiable, Sendable {
	    public init(detecting: (any Detecting)?) { self.detecting = detecting }
	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	}
	@Instantiable
	public final class Row: Instantiable, Sendable {
	    public init(feed: Feed) { self.feed = feed }
	    @Instantiated public let feed: Feed
	}
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable, Sendable {
	    public init(feed: Feed, rowBuilder: SendableInstantiator<Row>) { self.feed = feed; self.rowBuilder = rowBuilder }
	    @Instantiated public let feed: Feed
	    @Instantiated public let rowBuilder: SendableInstantiator<Row>
	}
	"""#

	private static let group4OptionalOverrideArrivesNilReversedFixture = #"""
	public protocol Detecting: Sendable {}
	@Instantiable
	public final class Feed: Instantiable, Sendable {
	    public init(detecting: (any Detecting)?) { self.detecting = detecting }
	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	}
	@Instantiable
	public final class Row: Instantiable, Sendable {
	    public init(feed: Feed) { self.feed = feed }
	    @Instantiated public let feed: Feed
	}
	@Instantiable(generateMock: true)
	public final class Screen: Instantiable, Sendable {
	    public init(feed: Feed, rowBuilder: SendableInstantiator<Row>) { self.feed = feed; self.rowBuilder = rowBuilder }
	    @Instantiated public let rowBuilder: SendableInstantiator<Row>
	    @Instantiated public let feed: Feed
	}
	"""#

	private static let group4OptionalOverrideArrivesNilProgram = #"""
	func same(_ n: String, _ a: AnyObject?, _ b: AnyObject?) { print(n + ":", a == nil ? "nil" : a === b ? "the passed one" : "another one") }
	final class D: Detecting {}
	let d = D(); let s = Screen.mock(safeDIOverrides: .init(detecting: d))
	same("screen's feed", s.feed.detecting as AnyObject?, d); same("row's feed", s.rowBuilder.instantiate().feed.detecting as AnyObject?, d)
	let n = Screen.mock(); same("nothing passed", n.rowBuilder.instantiate().feed.detecting as AnyObject?, nil)
	"""#

	private static let group4OptionalOverrideArrivesNilOneTypeFixture = #"""
	@Instantiable(generateMock: true)
	public final class Node: Instantiable, @unchecked Sendable {
	    public init(nodeBuilder: SendableInstantiator<Node>, detector: (any Detecting)?) {
	        self.nodeBuilder = nodeBuilder
	        self.detector = detector
	    }

	    @Received public let nodeBuilder: SendableInstantiator<Node>

	    @Instantiated(onlyIfAvailable: true) public let detector: (any Detecting)?
	}

	public protocol Detecting: Sendable {}
	"""#

	private static let group4OptionalOverrideArrivesNilOneTypeReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Node: Instantiable, @unchecked Sendable {
	    public init(nodeBuilder: SendableInstantiator<Node>, detector: (any Detecting)?) {
	        self.nodeBuilder = nodeBuilder
	        self.detector = detector
	    }

	    @Received public let nodeBuilder: SendableInstantiator<Node>

	    @Instantiated(onlyIfAvailable: true) public let detector: (any Detecting)?
	}

	public protocol Detecting: Sendable {}
	"""#

	private static let group4OptionalOverrideArrivesNilOneTypeProgram = #"""
	func same(_ n: String, _ a: AnyObject?, _ b: AnyObject?) { print(n + ":", a == nil ? "nil" : a === b ? "the passed one" : "another one") }
	final class D: Detecting {}
	let d = D(); let s = Node.mock(safeDIOverrides: .init(detector: d))
	same("the mocked node", s.detector as AnyObject?, d); let t = s.nodeBuilder.instantiate(); same("round 2", t.detector as AnyObject?, d); same("round 3", t.nodeBuilder.instantiate().detector as AnyObject?, d)
	"""#

	private static let cutLoopFixture = #"""
	@Instantiable(generateMock: true)
	public final class Parser: Instantiable, Sendable {
	    public init(clientBuilder: SendableInstantiator<Client>) { self.clientBuilder = clientBuilder }
	    @Instantiated let clientBuilder: SendableInstantiator<Client>
	}

	@Instantiable(generateMock: true)
	public final class Client: Instantiable, Sendable {
	    public init(screen: Screen, name: String = "client") { self.screen = screen; self.name = name }
	    @Instantiated let screen: Screen
	    let name: String
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable, Sendable {
	    public init(parserBuilder: SendableInstantiator<Parser>, title: String = "screen") { self.parserBuilder = parserBuilder; self.title = title }
	    @Instantiated let parserBuilder: SendableInstantiator<Parser>
	    let title: String
	}
	"""#

	private static let cutLoopReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Parser: Instantiable, Sendable {
	    public init(clientBuilder: SendableInstantiator<Client>) { self.clientBuilder = clientBuilder }
	    @Instantiated let clientBuilder: SendableInstantiator<Client>
	}

	@Instantiable(generateMock: true)
	public final class Client: Instantiable, Sendable {
	    public init(screen: Screen, name: String = "client") { self.screen = screen; self.name = name }
	    let name: String
	    @Instantiated let screen: Screen
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable, Sendable {
	    public init(parserBuilder: SendableInstantiator<Parser>, title: String = "screen") { self.parserBuilder = parserBuilder; self.title = title }
	    let title: String
	    @Instantiated let parserBuilder: SendableInstantiator<Parser>
	}
	"""#

	private static let cutLoopAboveFixture = #"""
	@Instantiable(generateMock: true)
	public final class AboveFirst: Instantiable {
	    public init(middle: Middle) { self.middle = middle }
	    @Instantiated let middle: Middle
	}

	@Instantiable(generateMock: true)
	public final class AboveSecond: Instantiable {
	    public init(middle: Middle) { self.middle = middle }
	    @Instantiated let middle: Middle
	}

	@Instantiable
	public final class Middle: Instantiable {
	    public init(parser: Parser) { self.parser = parser }
	    @Instantiated let parser: Parser
	}
	"""#

	private static let cutLoopAboveReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class AboveFirst: Instantiable {
	    public init(middle: Middle) { self.middle = middle }
	    @Instantiated let middle: Middle
	}

	@Instantiable(generateMock: true)
	public final class AboveSecond: Instantiable {
	    public init(middle: Middle) { self.middle = middle }
	    @Instantiated let middle: Middle
	}

	@Instantiable
	public final class Middle: Instantiable {
	    public init(parser: Parser) { self.parser = parser }
	    @Instantiated let parser: Parser
	}
	"""#

	private static let cutLoopAloneConfiguration = #"""
	extension Client {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            screen: Screen.SafeDIMockConfiguration = .init(),
	            name: @autoclosure @escaping @Sendable () -> String = "client",
	            _ safeDIBuilder: (@Sendable (Screen, String) -> Client)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screen: screen,
	                name: name,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
	        var name: @Sendable () -> String { __safeDI_storage.name }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (Screen, String) -> Client)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                screen: Screen.SafeDIMockConfiguration,
	                name: @escaping @Sendable () -> String,
	                safeDIBuilder: (@Sendable (Screen, String) -> Client)?
	            ) {
	                self.screen = screen
	                self.name = name
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let screen: Screen.SafeDIMockConfiguration
	            let name: @Sendable () -> String
	            let safeDIBuilder: (@Sendable (Screen, String) -> Client)?
	        }
	    }
	}

	extension Parser {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)?
	            ) {
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)?
	        }
	    }
	}

	extension Screen {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            parserBuilder: Parser.SafeDIMockConfiguration = .init(),
	            title: @autoclosure @escaping @Sendable () -> String = "screen",
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                parserBuilder: parserBuilder,
	                title: title,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var parserBuilder: Parser.SafeDIMockConfiguration { __safeDI_storage.parserBuilder }
	        var title: @Sendable () -> String { __safeDI_storage.title }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                parserBuilder: Parser.SafeDIMockConfiguration,
	                title: @escaping @Sendable () -> String,
	                safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)?
	            ) {
	                self.parserBuilder = parserBuilder
	                self.title = title
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let parserBuilder: Parser.SafeDIMockConfiguration
	            let title: @Sendable () -> String
	            let safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)?
	        }
	    }
	}
	"""# + "\n"

	private static let cutLoopAloneReversedConfiguration = #"""
	extension Client {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            screen: Screen.SafeDIMockConfiguration = .init(),
	            name: @autoclosure @escaping @Sendable () -> String = "client",
	            _ safeDIBuilder: (@Sendable (Screen, String) -> Client)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screen: screen,
	                name: name,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
	        var name: @Sendable () -> String { __safeDI_storage.name }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (Screen, String) -> Client)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                screen: Screen.SafeDIMockConfiguration,
	                name: @escaping @Sendable () -> String,
	                safeDIBuilder: (@Sendable (Screen, String) -> Client)?
	            ) {
	                self.screen = screen
	                self.name = name
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let screen: Screen.SafeDIMockConfiguration
	            let name: @Sendable () -> String
	            let safeDIBuilder: (@Sendable (Screen, String) -> Client)?
	        }
	    }
	}

	extension Parser {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)?
	            ) {
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)?
	        }
	    }
	}

	extension Screen {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            parserBuilder: Parser.SafeDIMockConfiguration = .init(),
	            title: @autoclosure @escaping @Sendable () -> String = "screen",
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                parserBuilder: parserBuilder,
	                title: title,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var parserBuilder: Parser.SafeDIMockConfiguration { __safeDI_storage.parserBuilder }
	        var title: @Sendable () -> String { __safeDI_storage.title }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                parserBuilder: Parser.SafeDIMockConfiguration,
	                title: @escaping @Sendable () -> String,
	                safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)?
	            ) {
	                self.parserBuilder = parserBuilder
	                self.title = title
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let parserBuilder: Parser.SafeDIMockConfiguration
	            let title: @Sendable () -> String
	            let safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)?
	        }
	    }
	}
	"""# + "\n"

	private static let cutLoopEnteredConfiguration = #"""
	extension Client {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            screen: Screen.SafeDIMockConfiguration = .init(),
	            name: @autoclosure @escaping @Sendable () -> String = "client",
	            _ safeDIBuilder: (@Sendable (Screen, String) -> Client)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screen: screen,
	                name: name,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
	        var name: @Sendable () -> String { __safeDI_storage.name }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (Screen, String) -> Client)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                screen: Screen.SafeDIMockConfiguration,
	                name: @escaping @Sendable () -> String,
	                safeDIBuilder: (@Sendable (Screen, String) -> Client)?
	            ) {
	                self.screen = screen
	                self.name = name
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let screen: Screen.SafeDIMockConfiguration
	            let name: @Sendable () -> String
	            let safeDIBuilder: (@Sendable (Screen, String) -> Client)?
	        }
	    }
	}

	extension Middle {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            parser: Parser.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: ((Parser) -> Middle)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                parser: parser,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var parser: Parser.SafeDIMockConfiguration { __safeDI_storage.parser }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Parser) -> Middle)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                parser: Parser.SafeDIMockConfiguration,
	                safeDIBuilder: ((Parser) -> Middle)?
	            ) {
	                self.parser = parser
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let parser: Parser.SafeDIMockConfiguration
	            let safeDIBuilder: ((Parser) -> Middle)?
	        }
	    }
	}

	extension Parser {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            clientBuilder: Client.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                clientBuilder: clientBuilder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var clientBuilder: Client.SafeDIMockConfiguration { __safeDI_storage.clientBuilder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                clientBuilder: Client.SafeDIMockConfiguration,
	                safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)?
	            ) {
	                self.clientBuilder = clientBuilder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let clientBuilder: Client.SafeDIMockConfiguration
	            let safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)?
	        }
	    }
	}

	extension Screen {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            title: @autoclosure @escaping @Sendable () -> String = "screen",
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                title: title,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var title: @Sendable () -> String { __safeDI_storage.title }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                title: @escaping @Sendable () -> String,
	                safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)?
	            ) {
	                self.title = title
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let title: @Sendable () -> String
	            let safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)?
	        }
	    }
	}
	"""# + "\n"

	private static let cutLoopEnteredReversedConfiguration = #"""
	extension Client {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            screen: Screen.SafeDIMockConfiguration = .init(),
	            name: @autoclosure @escaping @Sendable () -> String = "client",
	            _ safeDIBuilder: (@Sendable (Screen, String) -> Client)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screen: screen,
	                name: name,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
	        var name: @Sendable () -> String { __safeDI_storage.name }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (Screen, String) -> Client)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                screen: Screen.SafeDIMockConfiguration,
	                name: @escaping @Sendable () -> String,
	                safeDIBuilder: (@Sendable (Screen, String) -> Client)?
	            ) {
	                self.screen = screen
	                self.name = name
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let screen: Screen.SafeDIMockConfiguration
	            let name: @Sendable () -> String
	            let safeDIBuilder: (@Sendable (Screen, String) -> Client)?
	        }
	    }
	}

	extension Middle {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            parser: Parser.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: ((Parser) -> Middle)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                parser: parser,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var parser: Parser.SafeDIMockConfiguration { __safeDI_storage.parser }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Parser) -> Middle)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                parser: Parser.SafeDIMockConfiguration,
	                safeDIBuilder: ((Parser) -> Middle)?
	            ) {
	                self.parser = parser
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let parser: Parser.SafeDIMockConfiguration
	            let safeDIBuilder: ((Parser) -> Middle)?
	        }
	    }
	}

	extension Parser {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            clientBuilder: Client.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                clientBuilder: clientBuilder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var clientBuilder: Client.SafeDIMockConfiguration { __safeDI_storage.clientBuilder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                clientBuilder: Client.SafeDIMockConfiguration,
	                safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)?
	            ) {
	                self.clientBuilder = clientBuilder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let clientBuilder: Client.SafeDIMockConfiguration
	            let safeDIBuilder: (@Sendable (SendableInstantiator<Client>) -> Parser)?
	        }
	    }
	}

	extension Screen {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            title: @autoclosure @escaping @Sendable () -> String = "screen",
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                title: title,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var title: @Sendable () -> String { __safeDI_storage.title }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                title: @escaping @Sendable () -> String,
	                safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)?
	            ) {
	                self.title = title
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let title: @Sendable () -> String
	            let safeDIBuilder: (@Sendable (SendableInstantiator<Parser>, String) -> Screen)?
	        }
	    }
	}
	"""# + "\n"
}
