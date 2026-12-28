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

/// What an app hands a library type it builds, against the same types in one module: a type of `Library` whose tree has
/// places the app fills, or reads values the app declares, holds for `Root()` what it holds where `Root` builds the whole
/// tree inline. Each app is judged with its properties as listed and with every type's properties in reverse, since a value
/// must never depend on which property a type declares first.
struct SafeDIToolSeamCallAgainstOneModuleTests: ~Copyable {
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

	@Test(arguments: labelReadInAnotherForm, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheAppsValue_whenLibraryReadsItsLabelInAnotherForm(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: libraryOpenedAtTwoPlaces, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheNearestValue_whenLibraryIsOpenedAtTwoPlaces(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: labelDeclaredOnBothSides, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheLibrarysValue_whenLibraryAndAppDeclareItsLabel(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: placesBeneathBuilders, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEachBuildersOwnPlace_whenLibraryTypeHoldsSeveralBuilders(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: lazyPlaces, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillWhatOneModuleHands_whenPlaceIsLazy(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: placesReadWhileBuilt, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillNil_whenItReadsThePlaceStillBeingBuiltAndTheLabelIsDeclaredFurtherOutToo(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: labelsReadBesidePlaceBeingBuilt(declaredBy: ["Root"]), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheAppsValue_whenItReadsAnotherLabelThanThePlaceStillBeingBuilt(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: labelsReadBesidePlaceBeingBuilt(declaredBy: ["Home", "Screen"]))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheLibrarysValue_whenLibraryDeclaresAnotherLabelBeforeThePlaceStillBeingBuilt(app: LibraryApp) async throws {
		try await expectSameValuesAsOneModule(app, reversed: false)
	}

	@Test(arguments: valueReceivedFromLibraryAndFromApp, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheNearestValue_whenLibraryReceivesItFromAnotherLibraryAtOnePlaceAndFromTheAppAtAnother(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillEachOpeningsValue_whenFillOpensTheLibraryAgainBeneathAnotherLibraryAndBesideIt(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.newValuePerOpeningAtTwoPlaces, reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheOuterRoundsValue_whenLibraryStillBuildingItsPlaceIsOpenedBeneathAnotherLibraryAndBesideIt(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.placeStillBuiltAtTwoPlaces, reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillEachOpeningsValue_whenLibraryIsOpenedInSendableBuilderAtOnePlaceAndInPlainOneAtAnother(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.sendableAndPlainOpening, reversed: reversed)
	}

	@Test(arguments: placeBesideBuilderBackIntoLoop, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheBuilderBackIntoTheLoop_whenLoopThroughAnotherLibraryDeclaresItBesideThePlace(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: loopsBackIntoPlacesOwnerEnteredTwice(sidebarReadsBadge: false), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheBuilderBackIntoTheLoop_whenLibraryAlsoEntersLoopAtThePlacesOwner(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: loopsBackIntoPlacesOwnerEnteredTwice(sidebarReadsBadge: true), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheBuilderThePlace_whenTypeFurtherAroundLoopReadsIt(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: loopEnteredUnderAnotherLabelThanItsOwn, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheForwardedValue_whenLoopWithTwoWaysRoundIsEnteredUnderAnotherLabel(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: loopsEnteredAtTwoTypes(called: .byRoots), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueBesideThePlace_whenLibraryEntersLoopAtTwoTypes(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: loopsEnteredAtTwoTypes(called: .byMocks), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFillTheValueBesideThePlace_whenPublicMockEntersLoopAtTwoTypes(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	/// The builder beneath the place is built after it, as declared, so the next round's type at the place finds this round's.
	@Test(arguments: loopEnteredAtSeveralTypes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillThePlaceOfTheRoundBefore_whenLibraryEntersLoopAtSeveralTypes(app: LibraryApp) async throws {
		try await expectSameValuesAsOneModule(app, reversed: false)
	}

	@Test(arguments: placeInLoopOfLibrarysTypes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenLoopOfLibrarysTypesBuildsItInAnyPropertyOrder(app: LibraryApp) async throws {
		try await expectSameValuesAsOneModule(app, reversed: false)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheForwardedClosure_whenLoopThatOpensTheLibraryIsEnteredWithAndWithoutIt(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.optionalClosureInLoop, reversed: reversed)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheLazyValue_whenFillOpensTheLibraryAgainInSendableBuilder() async throws {
		try await expectSameValuesAsOneModule(Self.lazyValueBesideSendableBuilder, reversed: false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueBuiltAfterPlace_whenLibraryDeclaresTheLazyValueAfterThePlaceThatReadsIt() async throws {
		// One module builds the lazy value first, for the fill; a library cannot know that a fill reads it.
		let error = try #require(await messages(ofRunning: Self.lazyValueBesideSendableBuilder.modules(reversed: true)))
		#expect(error == [
			"error: `Second` receives `first: any Service`, which `Screen`’s tree builds only after it calls the builder for `Screen`’s `service: any Service` (`service` of `second_ServiceBuilder`), so SafeDI does not hand it to that builder. Declare an @Instantiable type that fulfills `Second` in module `Lib` or a module it lists among its SafeDI dependencies, or declare `first` before `service` in `Screen`.",
			"note: `Screen` declares `first: LazilyInstantiated<any Service>` here.",
		])
	}

	@Test(arguments: labelsOfGeneratedCode, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheAppsValue_whenItsLabelIsNameGeneratedCodeUses(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: labelsOfClosureParameters, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillEachValue_whenOneLabelIsValuesAndTheLabelOfAnother(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesPlacesValuesUnderNamesNoLabelHas_whenRootsLabelIsWhatClosureWouldName() async throws {
		let app = try #require(Self.labelsOfClosureParameters.first { $0.name == "`values_my token`, declared by the root" })
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Lib)
		import Lib
		#endif

		extension Root {
		    public convenience init() {
		        let `values_my token` = Token()
		        func __safeDI_placeBuilder() -> __safeDI_Lib_Screen.__safeDI_PlaceCarrier<__safeDI_Lib_Screen.__safeDI_PlaceBuilt> {
		            .init(holder: __safeDI_holder())
		        }
		        func __safeDI_holder() -> __safeDI_Lib_Screen.__safeDI_PlaceCarrier_Holder<__safeDI_Lib_Screen.__safeDI_PlaceBuilt> {
		            .init(place: { `values__my token` in Fill(`my token`: `values__my token`, `values_my token`: `values_my token`) })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_7A52E13ABBB09E64.self // If this line does not compile, compile the code SafeDI generates for module Lib into Lib: under Bazel, add Lib’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen(__safeDI_placeBuilder: __safeDI_placeBuilder())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(`values_my token`: `values_my token`, screen: screen)
		    }
		}
		""")
	}

	@Test(arguments: labelsBesideNineValues, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillEachValue_whenPlaceOfNineValuesIsBeneathOneLabeledValues(app: LibraryApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: rejectedApps, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsTheErrorOneModuleThrows_whenFillCannotReadItsValue(app: LibraryApp, reversed: Bool) async throws {
		let error = try #require(await messages(ofRunning: app.modules(reversed: reversed)))
		let oneModuleError = try #require(await messages(ofRunning: app.oneModule(reversed: reversed)))
		#expect(error == oneModuleError)
		#expect(error.first == app.rejection)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsLoopLabelError_whenLibrarysLoopCannotHandFillTheLabelInItsForm(reversed: Bool) async throws {
		let app = Self.labelLoopsFunctionTakesInOneForm
		let error = try #require(await messages(ofRunning: app.modules(reversed: reversed)))
		#expect(error.first == (reversed ? app.reversedRejection : app.rejection))
	}

	// MARK: Apps

	/// `Library` reads the root's `a` as a wrapper the root doesn't declare, so gets `nil`; the type at its place reads the
	/// same label in the root's own form, and gets the root's `a`, which is built before `library` for it.
	private static let labelReadInAnotherForm: [LibraryApp] = ["Instantiator", "LazilyInstantiated"].flatMap { wrapper in
		["@Received(onlyIfAvailable: true) let a: Alpha?", "@Received let a: Alpha"].flatMap { read in
			["library: Library", "libraryBuilder: Instantiator<Library>", "library: LazilyInstantiated<Library>"].map { held in
				LibraryApp(
					name: "\(wrapper), \(read), \(held)",
					protocols: ["Place"],
					library: [
						LibraryAppType("Alpha"),
						LibraryAppType("Library", .seam, ["@Received(onlyIfAvailable: true) let a: \(wrapper)<Alpha>?", "@Instantiated let place: any Place"]),
					],
					app: [
						LibraryAppType("Fill", .fulfilling("Place"), [read]),
						LibraryAppType("Root", .root, ["@Instantiated let \(held)", "@Instantiated let a: Alpha"]),
					],
					openUntil: "The label two forms are read in is refused until a library’s generated initializer can take one label in both.",
				)
			}
		}
	}

	/// The library type is built by the app beneath a value its fill reads, and by the library's own type, above it.
	private static let libraryOpenedAtTwoPlaces: [LibraryApp] = [
		LibraryApp(
			name: "one call beneath the value, optional read",
			protocols: ["Badge", "First"],
			library: [
				LibraryAppType("X"),
				LibraryAppType("Screen", .seam, ["@Instantiated let badge: any Badge"]),
				LibraryAppType("Top", .seam, ["@Instantiated let screen: Screen", "@Instantiated let first: any First"]),
			],
			app: [
				LibraryAppType("LiveBadge", .fulfilling("Badge"), ["@Received(onlyIfAvailable: true) let x: X?"]),
				LibraryAppType("LiveFirst", .fulfilling("First"), ["@Instantiated let screen: Screen", "@Instantiated let x: X"]),
				LibraryAppType("Root", .root, ["@Instantiated let top: Top"]),
			],
		),
		LibraryApp(
			name: "one call beneath a nearer value, required read",
			protocols: ["Badge", "First"],
			library: [
				LibraryAppType("X"),
				LibraryAppType("Screen", .seam, ["@Instantiated let badge: any Badge"]),
				LibraryAppType("Top", .seam, ["@Instantiated let screen: Screen", "@Instantiated let first: any First"]),
			],
			app: [
				LibraryAppType("LiveBadge", .fulfilling("Badge"), ["@Received let x: X"]),
				LibraryAppType("LiveFirst", .fulfilling("First"), ["@Instantiated let screen: Screen", "@Instantiated let x: X"]),
				LibraryAppType("Root", .root, ["@Instantiated let top: Top", "@Instantiated let x: X"]),
			],
		),
		LibraryApp(
			name: "the filling type opens the library again beside the value",
			protocols: ["Writing", "Helping"],
			library: [courier],
			app: [
				LibraryAppType("Ledger"),
				LibraryAppType("Helper", .fulfilling("Helping"), ["@Received(onlyIfAvailable: true) let ledger: Ledger?"]),
				LibraryAppType("Writer", .fulfilling("Writing"), ["@Instantiated let courierBuilder: Instantiator<Courier>", "@Instantiated let ledger: Ledger"]),
				LibraryAppType("Root", .root, ["@Instantiated let courier: Courier", "@Instantiated let writerBuilder: Instantiator<Writer>"]),
			],
		),
		LibraryApp(
			name: "the value beside the library reads the library",
			protocols: ["Writing", "Helping"],
			library: [courier],
			app: [
				LibraryAppType("Ledger", .plain, ["@Received let courier: Courier"]),
				LibraryAppType("Helper", .fulfilling("Helping"), ["@Received(onlyIfAvailable: true) let ledger: Ledger?"]),
				LibraryAppType("Writer", .fulfilling("Writing"), ["@Instantiated let courier: Courier", "@Instantiated let ledger: Ledger"]),
				LibraryAppType("Root", .root, ["@Instantiated let writerBuilder: Instantiator<Writer>"]),
			],
		),
		LibraryApp(
			name: "two calls of the app, one beneath a nearer value",
			protocols: ["Place"],
			library: [LibraryAppType("Theme"), LibraryAppType("Screen", .seam, ["@Instantiated let place: any Place"])],
			app: [
				LibraryAppType("Fill", .fulfilling("Place"), ["@Received let theme: Theme"]),
				LibraryAppType("Branch", .plain, ["@Instantiated let screen: Screen", "@Instantiated let theme: Theme"]),
				LibraryAppType("Root", .root, ["@Instantiated let screen: Screen", "@Instantiated let branch: Branch", "@Instantiated let theme: Theme"]),
			],
		),
		LibraryApp(
			name: "two calls of the app, one without the value",
			protocols: ["Place"],
			library: [LibraryAppType("Theme"), LibraryAppType("Screen", .seam, ["@Instantiated let place: any Place"])],
			app: [
				LibraryAppType("Fill", .fulfilling("Place"), ["@Received(onlyIfAvailable: true) let theme: Theme?"]),
				LibraryAppType("Branch", .plain, ["@Instantiated let screen: Screen", "@Instantiated let theme: Theme"]),
				LibraryAppType("Root", .root, ["@Instantiated let screen: Screen", "@Instantiated let branch: Branch"]),
			],
		),
	]

	private static let labelDeclaredOnBothSides: [LibraryApp] = [
		LibraryApp(
			name: "the library's value is nearer",
			protocols: ["Place"],
			library: [LibraryAppType("Theme"), LibraryAppType("Screen", .seam, ["@Instantiated let theme: Theme", "@Instantiated let place: any Place"])],
			app: [
				LibraryAppType("Fill", .fulfilling("Place"), ["@Received let theme: Theme"]),
				LibraryAppType("Root", .root, ["@Instantiated let theme: Theme", "@Instantiated let screen: Screen"]),
			],
		),
	]

	private static let placesBeneathBuilders: [LibraryApp] = [
		LibraryApp(
			name: "two builders of one type, one label the start of the other",
			protocols: ["Place"],
			library: [
				LibraryAppType("Alpha"),
				LibraryAppType("Row", .plain, ["@Instantiated let place: any Place"]),
				LibraryAppType("Screen", .seam, ["@Instantiated let item: Instantiator<Row>", "@Instantiated let itemExtra: Instantiator<Row>", "@Instantiated let a: Alpha"]),
			],
			app: [
				LibraryAppType("Fill", .fulfilling("Place"), ["@Received let a: Alpha"]),
				LibraryAppType("Root", .root, ["@Instantiated let screen: Screen"]),
			],
		),
		LibraryApp(
			name: "only the longer label's type holds the place",
			protocols: ["Place"],
			library: [
				LibraryAppType("Alpha"),
				LibraryAppType("Row"),
				LibraryAppType("OtherRow", .plain, ["@Instantiated let place: any Place"]),
				LibraryAppType("Screen", .seam, ["@Instantiated let item: Instantiator<Row>", "@Instantiated let itemExtra: Instantiator<OtherRow>", "@Instantiated let a: Alpha"]),
			],
			app: [
				LibraryAppType("Fill", .fulfilling("Place"), ["@Received(onlyIfAvailable: true) let a: Alpha?"]),
				LibraryAppType("Root", .root, ["@Instantiated let screen: Screen"]),
			],
		),
	]

	private static let lazyPlaces: [LibraryApp] = [
		LibraryApp(
			name: "the filling type's child reads the place itself",
			protocols: ["Detail"],
			library: [LibraryAppType("Screen", .seam, ["@Instantiated let detail: LazilyInstantiated<any Detail>"])],
			app: detailTypes + [LibraryAppType("Root", .root, ["@Instantiated let screen: Screen"])],
		),
		LibraryApp(
			name: "the root declares the place's label too",
			protocols: ["Detail"],
			library: [LibraryAppType("Screen", .seam, ["@Instantiated let detail: LazilyInstantiated<any Detail>"])],
			app: detailTypes + [LibraryAppType("Root", .root, ["@Instantiated let screen: Screen", "@Instantiated let detail: LazilyInstantiated<any Detail>"])],
		),
	]

	/// What the type that fills `detail` builds reads `detail`, which `Screen` is still building, so it holds `nil`, though the
	/// label is declared further out too: by the `Screen` that opened this one, or by the root.
	private static let placesReadWhileBuilt: [LibraryApp] = {
		let readers = [
			"plain": "@Instantiated let reader: Reader",
			"builder": "@Instantiated let readerBuilder: Instantiator<Reader>",
			"Sendable builder": "@Instantiated let readerBuilder: SendableInstantiator<Reader>",
			"lazy": "@Instantiated let reader: LazilyInstantiated<Reader>",
			"itself": "@Received(onlyIfAvailable: true) let detail: (any Detail)?",
			"rename": "@Instantiated let renamer: Renamer",
		]
		let readerTypes = [
			LibraryAppType("Reader", .plain, ["@Received(onlyIfAvailable: true) let detail: (any Detail)?"]),
			LibraryAppType("Renamer", .plain, ["@Received(fulfilledByDependencyNamed: \"detail\", ofType: (any Detail)?.self, onlyIfAvailable: true) let renamed: (any Detail)?"]),
		]
		let detail = "@Instantiated(fulfilledByType: \"LiveDetail\", onlyIfAvailable: true) let detail: (any Detail)?"
		return readers.sorted { $0.key < $1.key }.flatMap { reader, declaration in
			["any Service", "LazilyInstantiated<any Service>"].map { service in
				LibraryApp(
					name: "\(reader) reader, a loop through \(service)",
					protocols: ["Detail", "Service"],
					library: [LibraryAppType("Screen", .seam, [detail, "@Instantiated let service: \(service)"])],
					app: readerTypes + [
						LibraryAppType("LiveDetail", .conforming("Detail"), [declaration]),
						LibraryAppType("LiveService", .fulfilling("Service"), ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
						LibraryAppType("Root", .root, ["@Instantiated let screen: Screen"]),
					],
				)
			} + [
				LibraryApp(
					name: "\(reader) reader, the root declares the label, a library between",
					protocols: ["Detail"],
					library: [
						LibraryAppType("Panel", .plain, [detail]),
						LibraryAppType("Screen", .seam, ["@Instantiated let panel: Panel"]),
						LibraryAppType("Home", .seam, ["@Instantiated let screen: Screen"]),
					],
					app: readerTypes + [
						LibraryAppType("LiveDetail", .conforming("Detail"), [declaration]),
						LibraryAppType("OtherDetail", .conforming("Detail")),
						LibraryAppType("Root", .root, ["@Instantiated(fulfilledByType: \"OtherDetail\") let detail: any Detail", "@Instantiated let home: Home"]),
					],
				),
			]
		}
	}()

	/// What the type that fills `detail` reads, and a type it builds, is another label than `detail`, which `Screen` is still
	/// building: of `detail`'s type or of another, in each form a value is declared and read in, declared by each of `declarers`: before `detail`, since a library hands a
	/// place what it builds first.
	private static func labelsReadBesidePlaceBeingBuilt(declaredBy declarers: [String]) -> [LibraryApp] {
		let formsDeclaredAndRead = [
			("any P", "@Received(onlyIfAvailable: true) let other: (any P)?"),
			("any P", "@Received let other: any P"),
			("any P", "@Received(onlyIfAvailable: true) let other: LazilyInstantiated<any P>?"),
			("LazilyInstantiated<any P>", "@Received(onlyIfAvailable: true) let other: (any P)?"),
			("LazilyInstantiated<any P>", "@Received let other: LazilyInstantiated<any P>"),
		]
		return declarers.flatMap { declarer in
			["Detail", "Service"].flatMap { type in
				formsDeclaredAndRead.map { declared, read in
					let declaration = "@Instantiated(fulfilledByType: \"Other\(type)\") let other: \(declared)".replacingOccurrences(of: "any P", with: "any \(type)")
					let read = read.replacingOccurrences(of: "any P", with: "any \(type)")
					return LibraryApp(
						name: "\(declarer) declares \(declaration), read by \(read)",
						protocols: ["Detail", "Service"],
						library: [
							LibraryAppType("Screen", .plain, (declarer == "Screen" ? [declaration] : []) + ["@Instantiated(fulfilledByType: \"LiveDetail\", onlyIfAvailable: true) let detail: (any Detail)?"]),
							LibraryAppType("Home", .seam, (declarer == "Home" ? [declaration] : []) + ["@Instantiated let screen: Screen"]),
						],
						app: [
							LibraryAppType("LiveDetail", .conforming("Detail"), [read, "@Instantiated let reader: Reader"]),
							LibraryAppType("Reader", .plain, [read]),
							LibraryAppType("OtherDetail", .conforming("Detail")),
							LibraryAppType("OtherService", .conforming("Service")),
							LibraryAppType("Root", .root, (declarer == "Root" ? [declaration] : []) + ["@Instantiated let home: Home"]),
						],
					)
				}
			}
		}
	}

	/// `Screen` receives `leaf`, which it hands `detail`: from `Home`, a library type that declares one, and from `Root`, which
	/// declares another. So one level of `Screen`'s is formed from a lazy wrapper around a value of the library's, and from
	/// one around a value of its caller's.
	private static let valueReceivedFromLibraryAndFromApp: [LibraryApp] = {
		let receives = ["@Received let leaf: Leaf", "@Received(onlyIfAvailable: true) let leaf: Leaf?"]
		let places = [
			"@Instantiated let detail: any Detail",
			"@Instantiated let detail: LazilyInstantiated<any Detail>",
			"@Instantiated(fulfilledByType: \"LiveDetail\") let detailBuilder: ErasedInstantiator<(), any Detail>",
		]
		return receives.flatMap { receive in
			places.flatMap { place in
				[[], ["@Instantiated let rowBuilder: Instantiator<Row>"]].map { loop in
					LibraryApp(
						name: "\(receive), \(place)\(loop.isEmpty ? "" : ", read in a loop of the library's")",
						protocols: ["Detail"],
						library: [
							LibraryAppType("Leaf"),
							LibraryAppType("Row", .plain, [receive] + loop),
							LibraryAppType("Screen", .seam, ["@Instantiated let row: Row", place]),
							LibraryAppType("Home", .seam, ["@Instantiated let leaf: Leaf", "@Instantiated let screen: Screen"]),
						],
						app: [
							LibraryAppType("LiveDetail", .fulfilling("Detail"), ["@Received(onlyIfAvailable: true) let leaf: Leaf?", "@Instantiated let reader: Reader"]),
							LibraryAppType("Reader", .plain, ["@Received(onlyIfAvailable: true) let leaf: Leaf?"]),
							LibraryAppType("Root", .root, ["@Instantiated let leaf: Leaf", "@Instantiated let screen: Screen", "@Instantiated let home: Home"]),
						],
					)
				}
			}
		}
	}()

	/// `Page`, which fills the place of a lower library's `Frame`, holds a builder of itself and one of `Screen`, which holds
	/// `Frame`. Where the builder of itself comes first, the library's file lists `Screen`'s `detail` with another name for its
	/// enum than the enum has, and the app once handed `nil`.
	private static let placeInLoopOfLibrarysTypes: [LibraryApp] = {
		let next = "@Instantiated let nextBuilder: Instantiator<Page>"
		let screen = "@Instantiated let screenBuilder: Instantiator<Screen>"
		let forms = [
			("@Instantiated let detail: any Detail", "@Received let detail: any Detail"),
			("@Instantiated(onlyIfAvailable: true) let detail: (any Detail)?", "@Received(onlyIfAvailable: true) let detail: (any Detail)?"),
			("@Instantiated let detail: LazilyInstantiated<any Detail>", "@Received let detail: LazilyInstantiated<any Detail>"),
		]
		return forms.flatMap { place, receive in
			[[next, receive, screen], [next, screen, receive], [receive, next, screen], [receive, screen, next], [screen, next, receive], [screen, receive, next]].map { page in
				LibraryApp(
					name: page.joined(separator: ", "),
					protocols: ["Detail", "Content"],
					lowerLibrary: [LibraryAppType("Frame", .seam, ["@Instantiated let content: any Content"])],
					library: [
						LibraryAppType("Screen", .seam, [place, "@Instantiated let frame: Frame"]),
						LibraryAppType("Page", .seamFulfilling("Content"), page),
					],
					app: [
						LibraryAppType("LiveDetail", .fulfilling("Detail")),
						LibraryAppType("Root", .root, [place, "@Instantiated let frame: Frame"]),
					],
				)
			}
		}
	}()

	/// Whether the app’s roots call the library, or the mocks of its types call the library’s public mocks.
	private enum LibraryCaller {
		case byRoots
		case byMocks
	}

	/// Loops of two to four types, `A` to `D`, each entered by a library type at two of them, so that no type of the loop is on
	/// every way into it. One type of the loop declares a place before or after `tag`, and the app’s type there leads to one that
	/// reads the value, required or only if available. Each app holds the 8 to 16 loops of one length that are entered at the same
	/// two types, 140 in all, whose types share no name.
	private static func loopsEnteredAtTwoTypes(called caller: LibraryCaller) -> [LibraryApp] {
		let letters = ["A", "B", "C", "D"]
		return (2...4).flatMap { length in
			(0..<length).flatMap { first in
				((first + 1)..<length).map { second in
					var protocols = [String]()
					var library = [LibraryAppType]()
					var app = [LibraryAppType]()
					var probes = [String]()
					for owner in 0..<length {
						for declaresPlaceFirst in [true, false] {
							for isRequired in [true, false] {
								let suffix = "\(letters[owner])\(declaresPlaceFirst ? "Before" : "After")\(isRequired ? "Required" : "Optional")"
								let place = "@Instantiated let api: any Api\(suffix)"
								let tag = "@Instantiated let tag: Tag\(suffix)"
								let builders = (0..<length).map { "@Instantiated let \(letters[$0].lowercased())Builder: Instantiator<\(letters[$0])\(suffix)>" }
								protocols.append("Api\(suffix)")
								library.append(LibraryAppType("Tag\(suffix)"))
								library += (0..<length).map { index in
									let values = declaresPlaceFirst ? [place, tag] : [tag, place]
									return LibraryAppType(letters[index] + suffix, .plain, (index == owner ? values : []) + [builders[(index + 1) % length]])
								}
								library.append(LibraryAppType("Hub\(suffix)", caller == .byMocks ? .publicMock : .seam, [builders[second], builders[first]]))
								app.append(LibraryAppType("Inner\(suffix)", .plain, [isRequired ? "@Received let tag: Tag\(suffix)" : "@Received(onlyIfAvailable: true) let tag: Tag\(suffix)?"]))
								app.append(LibraryAppType("Live\(suffix)", .fulfilling("Api\(suffix)"), ["@Instantiated let inner: Inner\(suffix)"]))
								app.append(LibraryAppType("Root\(suffix)", caller == .byMocks ? .mocked : .root, ["@Instantiated let hub: Hub\(suffix)"]))
								probes.append("Root\(suffix)\(caller == .byMocks ? ".mock" : "")()")
							}
						}
					}
					return LibraryApp(name: "\(length) types, entered at \(letters[first]) and \(letters[second])", protocols: protocols, library: library, app: app, probes: probes)
				}
			}
		}
	}

	/// `Page`, `Row` and `Cell` open one another in a loop, which `Shelf` enters at several of them, so that no type of the loop is
	/// on every way into it. `Page` declares a place beside a builder that leads to the place only through `Page`, built again, and
	/// the app’s type at the place reads the place’s own label.
	private static let loopEnteredAtSeveralTypes: [LibraryApp] = {
		let page = "@Instantiated let pageBuilder: Instantiator<Page>"
		let row = "@Instantiated let rowBuilder: Instantiator<Row>"
		let cell = "@Instantiated let cellBuilder: Instantiator<Cell>"
		return [[page, row], [page, cell], [row, cell], [page, row, cell]].map { entries in
			LibraryApp(
				name: entries.joined(separator: ", "),
				protocols: ["Badge"],
				library: [
					LibraryAppType("Page", .plain, ["@Instantiated let badge: any Badge", row]),
					LibraryAppType("Row", .plain, [cell]),
					LibraryAppType("Cell", .plain, [page]),
					LibraryAppType("Shelf", .seam, entries),
				],
				app: [
					LibraryAppType("LiveBadge", .fulfilling("Badge"), ["@Instantiated let reader: Reader"]),
					LibraryAppType("Reader", .plain, ["@Received(onlyIfAvailable: true) let badge: (any Badge)?"]),
					LibraryAppType("Root", .root, ["@Instantiated let shelf: Shelf"]),
				],
			)
		}
	}()

	/// `Page`, which fills the place of a lower library’s `Frame`, declares a place, `badge`, beside a builder that leads back to
	/// `Page` alone: `Screen`, a type the lower library generates a tree for, builds `Frame` again. The app’s type at `badge`
	/// receives that builder. `Shelf` enters the loop at `Frame`, at `Screen` or at both, and `plain` leads to no place.
	private static let placeBesideBuilderBackIntoLoop: [LibraryApp] = {
		let frame = "@Instantiated let frameBuilder: SendableInstantiator<Frame>"
		let screen = "@Instantiated let screen: SendableInstantiator<Screen>"
		let places = ["@Instantiated let badge: any Badge", "@Instantiated(onlyIfAvailable: true) let badge: (any Badge)?"]
		return places.flatMap { place in
			[[frame], [screen], [frame, screen], [screen, frame]].map { entries in
				LibraryApp(
					name: ([place] + entries).joined(separator: ", "),
					protocols: ["Badge", "Content"],
					lowerLibrary: [
						LibraryAppType("Screen", .seam, ["@Instantiated let frameBuilder: Instantiator<Frame>"]),
						LibraryAppType("Frame", .plain, ["@Instantiated(fulfilledByType: \"Page\") let contentBuilder: SendableErasedInstantiator<(), any Content>"]),
					],
					library: [
						LibraryAppType("Shelf", .seam, entries),
						LibraryAppType("Page", .conforming("Content"), [place, "@Instantiated let plain: Plain", "@Instantiated let screenBuilder: SendableInstantiator<Screen>"]),
						LibraryAppType("Plain"),
					],
					app: [
						LibraryAppType("LiveBadge", .fulfilling("Badge"), ["@Received let screenBuilder: SendableInstantiator<Screen>"]),
						LibraryAppType("Root", .root, ["@Instantiated let shelf: Shelf"]),
					],
				)
			}
		}
	}()

	/// `Page`, which fills a place of a lower library’s `Frame`, declares a place, `badge`, beside a builder of `Frame`, which leads
	/// back to `Page` alone. `Shelf` enters the loop at `Page`, and at `Frame` as well, in either order. `Sidebar` fills `Frame`’s
	/// other place and builds `Frame` again. The app’s type at `badge` receives the builder where it can: not where `Sidebar`
	/// reads `badge`, which is then built first wherever `Shelf` enters the loop, and not where `Shelf` enters it at `Page` alone,
	/// which keeps the two as declared.
	private static func loopsBackIntoPlacesOwnerEnteredTwice(sidebarReadsBadge: Bool) -> [LibraryApp] {
		let badge = "@Instantiated(onlyIfAvailable: true) let badge: (any Badge)?"
		let frameBuilder = "@Instantiated let frameBuilder: Instantiator<Frame>"
		let pageBuilder = "@Instantiated let pageBuilder: Instantiator<Page>"
		let readsBadge = "@Received(onlyIfAvailable: true) let badge: (any Badge)?"
		let readsBuilder = "@Received(onlyIfAvailable: true) let frameBuilder: Instantiator<Frame>?"
		let entries = [[pageBuilder], [pageBuilder, frameBuilder], [frameBuilder, pageBuilder], [pageBuilder, "@Instantiated let frame: LazilyInstantiated<Frame>"]]
		return entries.flatMap { entries in
			(sidebarReadsBadge || entries.count == 1 ? [[], [readsBadge]] : [[], [readsBadge], [readsBuilder], [readsBadge, readsBuilder]]).map { reads in
				LibraryApp(
					name: "\(entries.joined(separator: ", ")); \(reads.joined(separator: ", "))",
					protocols: ["Badge", "Content", "Panel"],
					lowerLibrary: [
						LibraryAppType("Frame", .seam, [
							"@Instantiated(fulfilledByType: \"Sidebar\") let panelBuilder: ErasedInstantiator<(), any Panel>",
							"@Instantiated(fulfilledByType: \"Page\") let contentBuilder: ErasedInstantiator<(), any Content>",
						]),
					],
					library: [
						LibraryAppType("Shelf", .seam, entries),
						LibraryAppType("Page", .conforming("Content"), [badge, frameBuilder]),
						LibraryAppType("Sidebar", .conforming("Panel"), (sidebarReadsBadge ? [readsBadge] : []) + [frameBuilder]),
					],
					app: [
						LibraryAppType("LiveBadge", .fulfilling("Badge"), reads),
						LibraryAppType("Root", .root, ["@Instantiated let shelf: Shelf"]),
					],
				)
			}
		}
	}

	/// `Shelf` enters a loop at `Page` under a label of its own, and `Panel`, which holds the place, and `Sidebar` each build
	/// `Page` again under another. So no loop closes on `Panel` where `Sidebar` opened its `Page`, though `Panel`’s function is
	/// `@Sendable` and takes `name` on every way.
	private static let loopEnteredUnderAnotherLabelThanItsOwn = ["@Received let name: String", "@Received(onlyIfAvailable: true) let name: String?"].map { read in
		LibraryApp(
			name: read,
			protocols: ["Badge"],
			library: [
				LibraryAppType("Shelf", .seam, ["@Instantiated let firstPageBuilder: SendableInstantiator<Page>"]),
				LibraryAppType("Page", .plain, ["@Forwarded let name: String", "@Instantiated let panel: Panel", "@Instantiated let sidebar: Sidebar"]),
				LibraryAppType("Panel", .plain, ["@Received let name: String", "@Instantiated let pageBuilder: SendableInstantiator<Page>", "@Instantiated let badge: any Badge"]),
				LibraryAppType("Sidebar", .plain, ["@Instantiated let pageBuilder: SendableInstantiator<Page>"]),
			],
			app: [
				LibraryAppType("LiveBadge", .fulfilling("Badge"), [read]),
				LibraryAppType("Root", .root, ["@Instantiated let shelf: Shelf"]),
			],
			probes: ["", ".panel.pageBuilder.instantiate(\"second\")", ".sidebar.pageBuilder.instantiate(\"second\")", ".sidebar.pageBuilder.instantiate(\"second\").panel.pageBuilder.instantiate(\"third\")"].map { way in
				"Root().shelf.firstPageBuilder.instantiate(\"first\")\(way)"
			},
		)
	}

	/// `Screen` is opened with a value of its own each time: by `Root`, through `Home`, and again by the type that fills its
	/// place, in either way's rounds.
	private static let newValuePerOpeningAtTwoPlaces = LibraryApp(
		name: "a value per opening, in the rounds of two ways to one library type",
		protocols: ["Detail"],
		library: [
			LibraryAppType("Screen", .seam, ["@Forwarded let name: String", "@Instantiated let detail: any Detail"]),
			LibraryAppType("Home", .seam, ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
		],
		app: [
			LibraryAppType("LiveDetail", .fulfilling("Detail"), ["@Received let name: String", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let homeBuilder: Instantiator<Home>"]),
			LibraryAppType("Root", .root, ["@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let home: Home"]),
		],
		probes: ["Root().screenBuilder", "Root().home.screenBuilder"].flatMap { opened in
			let first = "\(opened).instantiate(\"first\")"
			let fill = "(\(first).detail as! LiveDetail)"
			return [first, "\(fill).screenBuilder.instantiate(\"second\")", "\(fill).homeBuilder.instantiate().screenBuilder.instantiate(\"second\")"]
		},
	)

	/// The type that fills `detail` opens `Screen` again, by itself and through `Home`, while the `detail` it is built for is
	/// still being built, which a type beneath it reads.
	private static let placeStillBuiltAtTwoPlaces = LibraryApp(
		name: "a place still being built, in the rounds of two ways to one library type",
		protocols: ["Detail"],
		library: [
			LibraryAppType("Screen", .seam, ["@Instantiated(onlyIfAvailable: true) let detail: (any Detail)?"]),
			LibraryAppType("Home", .seam, ["@Instantiated let screen: Screen"]),
		],
		app: [
			LibraryAppType("LiveDetail", .fulfilling("Detail"), ["@Instantiated let reader: Reader", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let homeBuilder: Instantiator<Home>"]),
			LibraryAppType("Reader", .plain, ["@Received(onlyIfAvailable: true) let detail: (any Detail)?"]),
			LibraryAppType("Root", .root, ["@Instantiated let screen: Screen", "@Instantiated let home: Home"]),
		],
	)

	/// `Home` opens `Screen` in a `Sendable` builder, and `Root` in a plain one, each time with a value of its own.
	private static let sendableAndPlainOpening = LibraryApp(
		name: "a value per opening, in a Sendable builder and in a plain one",
		protocols: ["Detail"],
		library: [
			LibraryAppType("Screen", .seam, ["@Forwarded let name: String", "@Instantiated let detail: any Detail"]),
			LibraryAppType("Home", .seam, ["@Instantiated let screenBuilder: SendableInstantiator<Screen>"]),
		],
		app: [
			LibraryAppType("LiveDetail", .fulfilling("Detail"), ["@Received let name: String", "@Instantiated let reader: Reader"]),
			LibraryAppType("Reader", .plain, ["@Received let name: String"]),
			LibraryAppType("Root", .root, ["@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let home: Home"]),
		],
		probes: ["Root().screenBuilder.instantiate(\"first\")", "Root().screenBuilder.instantiate(\"second\")", "Root().home.screenBuilder.instantiate(\"first\")", "Root().home.screenBuilder.instantiate(\"second\")"],
	)

	/// A loop of the app's builders opens the library in every round: `Panel` forwards a closure to the rounds it enters, and
	/// `Drawer` enters the same loop with none, so the fill holds the closure in every round of the one and `nil` in the other's.
	private static let optionalClosureInLoop = LibraryApp(
		name: "a loop hands a closure on, if available",
		protocols: ["Service"],
		library: [LibraryAppType("Home", .seam, ["@Instantiated let service: any Service"])],
		app: [
			LibraryAppType("LocalService", .fulfilling("Service"), ["@Received(onlyIfAvailable: true) let onRefresh: (() -> Void)?"]),
			LibraryAppType("Panel", .plain, ["@Forwarded let onRefresh: () -> Void", "@Instantiated let row: Row"]),
			LibraryAppType("Row", .plain, ["@Instantiated let cellBuilder: Instantiator<Cell>"]),
			LibraryAppType("Cell", .plain, ["@Instantiated let home: Home", "@Instantiated let rowBuilder: Instantiator<Row>"]),
			LibraryAppType("Drawer", .plain, ["@Instantiated let rowBuilder: Instantiator<Row>"]),
			LibraryAppType("Root", .root, ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let drawer: Drawer"]),
		],
		probes: ["Root()", "Root().panelBuilder.instantiate({})"],
	)

	/// A place reads a lazy place as a value, and its fill opens the library again in a `Sendable` builder, which builds a lazy
	/// value of its own and captures none.
	private static let lazyValueBesideSendableBuilder = LibraryApp(
		name: "lazy value beside a Sendable builder",
		protocols: ["Service"],
		library: [
			LibraryAppType("Panel", .seam, ["@Instantiated let screen: Screen"]),
			LibraryAppType("Screen", .seam, ["@Instantiated(fulfilledByType: \"First\") let first: LazilyInstantiated<any Service>", "@Instantiated(fulfilledByType: \"Second\") let service: any Service"]),
		],
		app: [
			LibraryAppType("First", .conforming("Service")),
			LibraryAppType("Second", .conforming("Service"), ["@Received let first: any Service", "@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
			LibraryAppType("Root", .root, ["@Instantiated let screen: Screen"]),
		],
	)

	/// Labels a level function or the closure at a place would use for names of its own.
	private static let labelsOfGeneratedCode: [LibraryApp] = ["values", "built", "forwarded", "instance"].map { label in
		LibraryApp(
			name: label,
			protocols: ["Place"],
			library: [
				LibraryAppType("Mark"),
				LibraryAppType("Other", .plain, ["@Instantiated let place: any Place"]),
				LibraryAppType("Screen", .seam, ["@Instantiated let mark: Mark", "@Instantiated let place: any Place", "@Instantiated let otherBuilder: Instantiator<Other>"]),
			],
			app: [
				LibraryAppType("Settings"),
				LibraryAppType("Fill", .fulfilling("Place"), ["@Received let \(label): Settings", "@Received let mark: Mark"]),
				LibraryAppType("Root", .root, ["@Instantiated let \(label): Settings", "@Instantiated let screen: Screen"]),
			],
		)
	}

	/// `Holder` declares `token` at its place, and `Screen`, above it, declares `values_token`, the name the place's closure
	/// would take `token` under, or that name and the same with one underscore more, or the app's root declares them. All
	/// are of one type, so a closure that hides one of them hands on the wrong instance. The names are chosen from the
	/// facts of the module's types, which every build system hands SafeDI alike, so one integration shows them.
	private static let labelsOfClosureParameters: [LibraryApp] = [("token", ["values_token"], false), ("token", ["values_token", "values__token"], false), ("token", ["values_token", "values__token"], true), ("`my token`", ["`values_my token`"], false), ("`my token`", ["`values_my token`"], true), ("`default`", ["values_default"], false)].map { token, labels, isDeclaredByRoot in
		let declarations = labels.map { "@Instantiated let \($0): Token" }
		return LibraryApp(
			name: "\(labels.joined(separator: ", ")), declared by \(isDeclaredByRoot ? "the root" : "the library")",
			protocols: ["Place"],
			library: [
				LibraryAppType("Token"),
				LibraryAppType("Holder", .plain, ["@Instantiated let \(token): Token", "@Instantiated let place: any Place"]),
				LibraryAppType("Screen", .seam, (isDeclaredByRoot ? [] : declarations) + ["@Instantiated let holder: Holder"]),
			],
			app: [
				LibraryAppType("Fill", .fulfilling("Place"), ["@Received let \(token): Token"] + labels.map { "@Received let \($0): Token" }),
				LibraryAppType("Root", .root, (isDeclaredByRoot ? declarations : []) + ["@Instantiated let screen: Screen"]),
			],
		)
	}

	/// `Holder` declares ten values at its place, so the place's closure takes a struct of them under the name `values`, and
	/// a builder in the place captures what it reads of the struct under `values_token` or, from the values before the
	/// last run, `values1_first`. No code is written under
	/// `valuesInstance_…`, a name that only begins like those. `Screen`, above it, declares a value under each of the names.
	private static let labelsBesideNineValues: [LibraryApp] = ["values", "values_token", "values1_first", "valuesInstance_token", "`values_my token`", "`values1_my first`"].flatMap { label in
		["(fulfilledByType: \"Fill\") let place: any Place", "(fulfilledByType: \"Fill\") let placeBuilder: ErasedInstantiator<(), any Place>"].map { place in
			LibraryApp(
				name: "\(label), \(place)",
				protocols: ["Place"],
				library: [
					LibraryAppType("Token"),
					LibraryAppType("Holder", .plain, ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "token"].map { "@Instantiated let \(label.hasPrefix("`") && ["first", "token"].contains($0) ? "`my \($0)`" : $0): Token" } + ["@Instantiated\(place)"]),
					LibraryAppType("Screen", .seam, ["@Instantiated let \(label): Token", "@Instantiated let holder: Holder"]),
				],
				app: [
					LibraryAppType("Fill", .conforming("Place"), ["@Received let \(label): Token"] + (label.hasPrefix("`") ? ["`my token`", "`my first`"] : ["token", "first"]).map { "@Received let \($0): Token" }),
					LibraryAppType("Root", .root, ["@Instantiated let screen: Screen"]),
				],
			)
		}
	}

	private static let rejectedApps: [LibraryApp] = [
		LibraryApp(
			name: "the fill and the value it reads need each other",
			protocols: ["Writing", "Helping"],
			library: [courier],
			app: [
				LibraryAppType("Ledger", .plain, ["@Received let courier: Courier"]),
				LibraryAppType("Helper", .fulfilling("Helping"), ["@Received let ledger: Ledger"]),
				LibraryAppType("Writer", .fulfilling("Writing"), ["@Instantiated let courier: Courier", "@Instantiated let ledger: Ledger"]),
				LibraryAppType("Root", .root, ["@Instantiated let writerBuilder: Instantiator<Writer>"]),
			],
			rejection: "error: Dependency cycle: `Courier` -> `any Helping` -> `Ledger` -> `Courier`. `Ledger` receives `courier: Courier`, which is still being built when `Ledger` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.",
		),
		LibraryApp(
			name: "the library declares the label with another type",
			protocols: ["Place"],
			library: [LibraryAppType("Theme"), LibraryAppType("Alpha"), LibraryAppType("Screen", .seam, ["@Instantiated let value: Alpha", "@Instantiated let place: any Place"])],
			app: [
				LibraryAppType("Fill", .fulfilling("Place"), ["@Received(onlyIfAvailable: true) let value: Theme?"]),
				LibraryAppType("Root", .root, ["@Instantiated let value: Theme", "@Instantiated let screen: Screen"]),
			],
			rejection: "error: @Received property `value: Theme?` is hidden in chain: Root -> Screen -> Fill. `Screen` declares `value: Alpha` with the same label, so the types below `Screen` receive `value: Alpha` instead. Give `value: Alpha` on `Screen` a different label to fix.",
		),
	]

	/// One module builds it. A library publishes its loop’s function with the label in one form, so an app cannot.
	private static let labelLoopsFunctionTakesInOneForm = LibraryApp(
		name: "the function of a loop in the library cannot take the label in the fill’s form too",
		protocols: ["Api"],
		library: [
			LibraryAppType("Tag"),
			LibraryAppType("Reader", .plain, ["@Received let tag: Tag"]),
			LibraryAppType("Inner", .plain, ["@Instantiated let reader: Reader", "@Instantiated let api: any Api", "@Instantiated let outerBuilder: Instantiator<Outer>"]),
			LibraryAppType("Outer", .plain, ["@Instantiated let tag: LazilyInstantiated<Tag>", "@Instantiated let innerBuilder: Instantiator<Inner>"]),
			LibraryAppType("Hub", .seam, ["@Instantiated let tag: LazilyInstantiated<Tag>", "@Instantiated let innerBuilder: Instantiator<Inner>"]),
		],
		app: [
			LibraryAppType("LiveApi", .fulfilling("Api"), ["@Received(onlyIfAvailable: true) let tag: LazilyInstantiated<Tag>?"]),
			LibraryAppType("Root", .root, ["@Instantiated let hub: Hub"]),
		],
		rejection: "error: @Received property `tag: Tag` is received in chain: Inner -> Reader. A dependency cycle builds `Inner` again beneath `Outer`, which declares `tag: LazilyInstantiated<Tag>` with the same label, and SafeDI hands each `Inner` one value of `tag`. `Inner` and the types it builds receive `tag` as `tag: LazilyInstantiated<Tag>?` and `tag: Tag`, which one value cannot carry together. Receive `tag: LazilyInstantiated<Tag>?` and `tag: Tag` under different labels to fix.",
		reversedRejection: "error: @Received property `tag: LazilyInstantiated<Tag>?` is received in chain: Inner -> LiveApi. A dependency cycle builds `Inner` again beneath `Outer`, which declares `tag: LazilyInstantiated<Tag>` with the same label, and SafeDI hands each `Inner` one value of `tag`. `Inner` and the types it builds receive `tag` as `tag: LazilyInstantiated<Tag>?` and `tag: Tag`, which one value cannot carry together. Receive `tag: LazilyInstantiated<Tag>?` and `tag: Tag` under different labels to fix.",
	)

	/// A library type whose one place opens it again through a builder, and whose other place reads what stands beside it.
	private static let courier = LibraryAppType("Courier", .seam, [
		"@Instantiated(fulfilledByType: \"Writer\") let writerBuilder: ErasedInstantiator<(), any Writing>",
		"@Instantiated(fulfilledByType: \"Helper\") let helper: any Helping",
	])

	private static let detailTypes = [
		LibraryAppType("Part", .plain, ["@Received(onlyIfAvailable: true) let detail: LazilyInstantiated<any Detail>?"]),
		LibraryAppType("LiveDetail", .fulfilling("Detail"), ["@Instantiated let part: Part"]),
	]

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `app`, its library in a module of its own, to build for `Root()` what it builds in one module, and to keep
	/// no more of it alive. An app with an `openUntil` is expected to fail, so the test fails once it no longer does.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		if let reason = app.openUntil {
			await withKnownIssue(Comment(rawValue: reason)) {
				try await Self.compareWithOneModule(app, reversed: reversed, filesToDelete: &files)
			}
		} else {
			try await Self.compareWithOneModule(app, reversed: reversed, filesToDelete: &files)
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func compareWithOneModule(_ app: LibraryApp, reversed: Bool, filesToDelete: inout [URL]) async throws {
		let modules = app.modules(reversed: reversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let oneModule = app.oneModule(reversed: reversed)
		let oneModuleOutput = try await executeSafeDIToolMultiModuleTest(modules: oneModule, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let graph = try DifferentialValueGraph(
			name: app.name,
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: oneModuleOutput, modules: oneModule),
			probes: app.probes.map { DifferentialValueProbe($0) },
			judgesRetention: true,
		)
		let comparison = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first?.result.get())
		#expect(comparison.differences == [])
		#expect(comparison.retentionDifferences == [])
	}

	/// The messages `generate` fails with for `modules`, each without the place it points at, or `nil` where it succeeds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func messages(ofRunning modules: [ModuleFixture]) async throws -> [String]? {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return nil
		} catch let error as SafeDIToolMultiModuleTestError {
			return "\(error.underlyingError)".split(separator: "\n").map { line in
				["error: ", "note: "].lazy.compactMap { line.range(of: $0) }.first.map { String(line[$0.lowerBound...]) } ?? String(line)
			}
		}
	}
}

/// A type of a `LibraryApp`: a public final class with `declarations`.
struct LibraryAppType {
	enum Role {
		case plain
		/// A type the library generates a tree for, which the app calls.
		case seam
		/// A type the library generates a tree for, which fulfills the `String` of a library beneath it.
		case seamFulfilling(String)
		/// A type the library generates a public mock for, which a mock of the app calls.
		case publicMock
		case root
		/// A type the app generates a mock for.
		case mocked
		/// The type of the app that fulfills the library's `String`.
		case fulfilling(String)
		/// A type a property names with `fulfilledByType:`.
		case conforming(String)
	}

	init(_ name: String, _ role: Role = .plain, _ declarations: [String] = []) {
		self.name = name
		self.role = role
		self.declarations = declarations
	}

	let name: String
	let role: Role
	let declarations: [String]

	/// The type's source, its declarations in reverse where `reversed`, and no seam where `isInOneModule`.
	func source(reversed: Bool, isInOneModule: Bool, isSendable: Bool) -> String {
		let sendable = isSendable ? ", @unchecked Sendable" : ""
		let declarations = reversed ? Array(declarations.reversed()) : declarations
		switch role {
		case .plain:
			return seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: sendable)
		case .seam:
			return seamFixtureType(named: name, isSeam: !isInOneModule, isFinalClass: true, declarations: declarations, conformances: sendable)
		case let .seamFulfilling(fulfilled):
			let attribute = isInOneModule ? "@Instantiable" : "@Instantiable(generateDependencyTree: true)"
			return seamFixtureType(named: name, isSeam: !isInOneModule, isFinalClass: true, declarations: declarations, conformances: ", \(fulfilled)\(sendable)")
				.replacingOccurrences(of: "\(attribute)\n", with: "@Instantiable(\(isInOneModule ? "" : "generateDependencyTree: true, ")fulfillingAdditionalTypes: [\(fulfilled).self])\n")
		case .publicMock:
			return seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: sendable)
				.replacingOccurrences(of: "@Instantiable\n", with: isInOneModule ? "@Instantiable\n" : "@Instantiable(generateMock: .public)\n")
		case .mocked:
			return seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: sendable)
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
		case .root:
			return seamFixtureType(named: name, isRoot: true, isFinalClass: true, declarations: declarations, conformances: sendable)
		case let .fulfilling(fulfilled):
			return seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", \(fulfilled)\(sendable)")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilled).self])\n")
		case let .conforming(conformed):
			return seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", \(conformed)\(sendable)")
		}
	}
}

/// An app over a library: `library`'s types and `protocols` in module `Lib`, and `app`'s in module `App`. Where there is a
/// `lowerLibrary`, its types and `protocols` are in module `Base`, which `Lib` builds on.
struct LibraryApp: CustomTestStringConvertible {
	let name: String
	let protocols: [String]
	var lowerLibrary = [LibraryAppType]()
	let library: [LibraryAppType]
	let app: [LibraryAppType]
	/// Why the app fails today, and what makes it work: the entry goes with the change that repairs it.
	var openUntil: String?
	/// The first message `generate` rejects the app with, where it does.
	var rejection: String?
	/// The first message with every type's properties in reverse, where it names another receive than `rejection`.
	var reversedRejection: String?
	/// The expressions whose values are compared.
	var probes = ["Root()"]

	var testDescription: String {
		name
	}

	func modules(reversed: Bool) -> [ModuleFixture] {
		let librarySources = sources(of: library, reversed: reversed, isInOneModule: false)
		let appSources = sources(of: app, reversed: reversed, isInOneModule: false)
		if lowerLibrary.isEmpty {
			return [
				ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContent: protocolSources + librarySources),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: appSources.map { "import Lib\n\n" + $0 }, dependencies: ["Lib"]),
			]
		} else {
			return [
				ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: protocolSources + sources(of: lowerLibrary, reversed: reversed, isInOneModule: false)),
				ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContent: librarySources.map { "import Base\n\n" + $0 }, dependencies: ["Base"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: appSources.map { "import Base\nimport Lib\n\n" + $0 }, dependencies: ["Base", "Lib"]),
			]
		}
	}

	/// Every type in one module, so `Root`'s tree is built inline.
	func oneModule(reversed: Bool) -> [ModuleFixture] {
		[ModuleFixture(name: "App", packageName: "Other", swiftFileContent: protocolSources + sources(of: lowerLibrary + library + app, reversed: reversed, isInOneModule: true))]
	}

	private var protocolSources: [String] {
		protocols.map { "public protocol \($0): AnyObject {}" }
	}

	private func sources(of types: [LibraryAppType], reversed: Bool, isInOneModule: Bool) -> [String] {
		let isSendable = (lowerLibrary + library + app).contains { $0.declarations.contains { $0.contains("Sendable") } }
		return types.map { $0.source(reversed: reversed, isInOneModule: isInOneModule, isSendable: isSendable) }
	}
}
