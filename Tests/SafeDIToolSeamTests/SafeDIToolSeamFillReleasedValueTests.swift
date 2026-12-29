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

/// What an app holds where its types fill the places of another module’s seams, inside a loop or another fill too.
/// Each test compiles its types with their generated code, walks what the root or the mock builds, and compares the
/// print with the one the code of published SafeDI 2.4.6 gave for the same types, which the test spells out
/// (`expectReleasedValues`). None reads how the generator writes its code, so all hold for any generator that builds the
/// same values. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and these tests judge nothing.
struct SafeDIToolSeamFillReleasedValueTests: ~Copyable {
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

	/// `Home` and `Inner` each hold a `service` of their own protocol, and the app’s `LiveService` holds an `Inner`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsTwoPlacesOfOneLabelApart_whenOneSeamIsCalledInsideTheOthersFillAndBesideIt() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Service {}",
						"public protocol Tracker {}",
						releasedValueType(named: "Inner", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let service: any Tracker"]),
						releasedValueType(named: "Home", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let service: any Service"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveService", attribute: "fulfillingAdditionalTypes: [Service.self]", conformances: ", Service", declarations: ["@Instantiated public let inner: Inner"]),
						releasedValueType(importing: "Feature", named: "LiveTracker", attribute: "fulfillingAdditionalTypes: [Tracker.self]", conformances: ", Tracker"),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let home: Home", "@Instantiated public let inner: Inner"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: home=Home#1 inner=Inner#1
			Home#1: service=LiveService#1
			LiveService#1: inner=Inner#2
			Inner#2: service=LiveTracker#1
			Inner#1: service=LiveTracker#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `LiveScreen` fills `Office` and holds the seam `Panel`, whose fill `DefaultApi` receives the root’s `token`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheAppsToken_whenAFillInsideAnotherFillReceivesIt() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Api {}",
						"public protocol Screen {}",
						releasedValueType(named: "Token"),
						releasedValueType(named: "Panel", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let api: any Api"]),
						releasedValueType(named: "Office", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let screen: any Screen"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "DefaultApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api", declarations: ["@Received public let token: Token"]),
						releasedValueType(importing: "Feature", named: "LiveScreen", attribute: "fulfillingAdditionalTypes: [Screen.self]", conformances: ", Screen", declarations: ["@Instantiated public let panel: Panel"]),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let office: Office", "@Instantiated public let token: Token"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: office=Office#1 token=Token#1
			Office#1: screen=LiveScreen#1
			LiveScreen#1: panel=Panel#1
			Panel#1: api=DefaultApi#1
			DefaultApi#1: token=Token#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `LiveGadget` fills `Home` and builds `Home` again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsReleasedValues_whenAFillBuildsItsSeamAgain() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Gadget {}",
						releasedValueType(named: "Home", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let gadget: any Gadget"]),
						releasedValueType(named: "Office", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let gadget: any Gadget"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveGadget", attribute: "fulfillingAdditionalTypes: [Gadget.self]", conformances: ", Gadget", declarations: ["@Instantiated public let homeBuilder: Instantiator<Home>"]),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let home: Home", "@Instantiated public let office: Office"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: home=Home#1 office=Office#1
			Home#1: gadget=LiveGadget#1
			LiveGadget#1: homeBuilder=builder
			LiveGadget#1.homeBuilder() = Home#2
			Home#2: gadget=LiveGadget#2
			LiveGadget#2: homeBuilder=builder
			LiveGadget#2.homeBuilder() = Home#3
			Home#3: gadget=LiveGadget#3
			LiveGadget#3: homeBuilder=builder
			Office#1: gadget=LiveGadget#4
			LiveGadget#4: homeBuilder=builder
			LiveGadget#4.homeBuilder() = Home#4
			Home#4: gadget=LiveGadget#5
			LiveGadget#5: homeBuilder=builder
			LiveGadget#5.homeBuilder() = Home#5
			Home#5: gadget=LiveGadget#6
			LiveGadget#6: homeBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `LiveService` receives the `session` its seam declares before the place, and its `Inner` the `service` being built,
	/// only if available.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheSeamsSessionAndNilForItsPlace_whenAFillsTreeReceivesBoth() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Service {}",
						releasedValueType(named: "Session"),
						releasedValueType(named: "Home", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let session: Session", "@Instantiated public let service: any Service", "@Instantiated public let backup: any Service"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveService", attribute: "fulfillingAdditionalTypes: [Service.self]", conformances: ", Service", declarations: ["@Received public let session: Session", "@Instantiated public let inner: Inner"]),
						releasedValueType(importing: "Feature", named: "Inner", declarations: ["@Received(onlyIfAvailable: true) public let service: (any Service)?"]),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let home: Home"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: home=Home#1
			Home#1: session=Session#1 service=LiveService#1 backup=LiveService#2
			LiveService#1: session=Session#1 inner=Inner#1
			Inner#1: service=nil
			LiveService#2: session=Session#1 inner=Inner#2
			Inner#2: service=LiveService#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Home` holds `any Gadget` and `AnyGadget`, and `LiveGadget` fills both.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsBothPlaces_whenOneIsErasedToAConcreteType() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Gadget {}",
						"""
						public struct AnyGadget: Gadget {
							public init(_ base: any Gadget) {
								self.base = base
							}

							public let base: any Gadget
						}
						""",
						releasedValueType(named: "Home", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let gadget: any Gadget", #"@Instantiated(fulfilledByType: "LiveGadget", erasedToConcreteExistential: true) public let erasedGadget: AnyGadget"#]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveGadget", attribute: "fulfillingAdditionalTypes: [Gadget.self]", conformances: ", Gadget"),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let home: Home"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: home=Home#1
			Home#1: gadget=LiveGadget#1 erasedGadget=AnyGadget(base: App.LiveGadget)
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `DefaultFirst`, a fill in `Middle`, builds the seam `SubB` by a `SendableInstantiator`, which `Top` holds too.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEveryPlace_whenAFillCallsAnotherSeamByASendableBuilder() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol First: Sendable {}",
						"public protocol Second: Sendable {}",
						releasedValueType(named: "SubA", attribute: "generateDependencyTree: true", conformances: ", Sendable", declarations: ["@Instantiated public let first: any First"]),
						releasedValueType(named: "SubB", attribute: "generateDependencyTree: true", conformances: ", Sendable", declarations: ["@Instantiated public let second: any Second"]),
						releasedValueType(named: "Top", attribute: "generateDependencyTree: true", conformances: ", Sendable", declarations: ["@Instantiated public let subA: SubA", "@Instantiated public let subB: SubB"]),
					],
				),
				ModuleFixture(
					name: "Middle",
					packageName: "Between",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "DefaultFirst", attribute: "fulfillingAdditionalTypes: [First.self]", conformances: ", First", declarations: ["@Instantiated public let subBBuilder: SendableInstantiator<SubB>"]),
						releasedValueType(importing: "Feature", named: "DefaultSecond", attribute: "fulfillingAdditionalTypes: [Second.self]", conformances: ", Second"),
						releasedValueType(importing: "Feature", named: "Host", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let top: Top"]),
					],
					dependencies: ["Feature"],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Middle", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let host: Host"]),
					],
					dependencies: ["Feature", "Middle"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: host=Host#1
			Host#1: top=Top#1
			Top#1: subA=SubA#1 subB=SubB#1
			SubA#1: first=DefaultFirst#1
			DefaultFirst#1: subBBuilder=builder
			DefaultFirst#1.subBBuilder() = SubB#2
			SubB#2: second=DefaultSecond#1
			SubB#1: second=DefaultSecond#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `DefaultFirst` builds a loop of `Loop` and `Inner`, closed by a `SendableInstantiator`, and `Loop` holds the seam
	/// `SubB`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEveryPlace_whenASeamIsCalledInALoopWithASendableBuilder() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol First {}",
						"public protocol Second {}",
						releasedValueType(named: "SubA", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let first: any First"]),
						releasedValueType(named: "SubB", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let second: any Second"]),
						releasedValueType(named: "Top", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let subA: SubA", "@Instantiated public let subB: SubB"]),
					],
				),
				ModuleFixture(
					name: "Middle",
					packageName: "Between",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "Loop", declarations: ["@Instantiated public let innerBuilder: SendableInstantiator<Inner>", "@Instantiated public let subB: SubB"]),
						releasedValueType(importing: "Feature", named: "Inner", declarations: ["@Instantiated public let loopBuilder: Instantiator<Loop>"]),
						releasedValueType(importing: "Feature", named: "DefaultFirst", attribute: "fulfillingAdditionalTypes: [First.self]", conformances: ", First", declarations: ["@Instantiated public let loopBuilder: Instantiator<Loop>"]),
						releasedValueType(importing: "Feature", named: "DefaultSecond", attribute: "fulfillingAdditionalTypes: [Second.self]", conformances: ", Second"),
						releasedValueType(importing: "Feature", named: "Host", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let top: Top"]),
					],
					dependencies: ["Feature"],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Middle", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let host: Host"]),
					],
					dependencies: ["Feature", "Middle"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: host=Host#1
			Host#1: top=Top#1
			Top#1: subA=SubA#1 subB=SubB#1
			SubA#1: first=DefaultFirst#1
			DefaultFirst#1: loopBuilder=builder
			DefaultFirst#1.loopBuilder() = Loop#1
			Loop#1: innerBuilder=builder subB=SubB#2
			Loop#1.innerBuilder() = Inner#1
			Inner#1: loopBuilder=builder
			Inner#1.loopBuilder() = Loop#2
			Loop#2: innerBuilder=builder subB=SubB#3
			Loop#2.innerBuilder() = Inner#2
			Inner#2: loopBuilder=builder
			Inner#2.loopBuilder() = Loop#3
			Loop#3: innerBuilder=builder subB=SubB#4
			SubB#4: second=DefaultSecond#1
			SubB#3: second=DefaultSecond#2
			SubB#2: second=DefaultSecond#3
			SubB#1: second=DefaultSecond#4
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `DefaultParcel` declares `credential` and builds `Alpha`, whose loop with `Beta` declares it again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheNearestCredential_whenAFillBuildsALoopWithASendableBuilder() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Parcel {}",
						releasedValueType(named: "Desk", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let parcel: any Parcel"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "Alpha", conformances: ", Sendable", declarations: ["@Received public let credential: Credential", "@Instantiated public let betaBuilder: SendableInstantiator<Beta>"]),
						releasedValueType(importing: "Feature", named: "Beta", declarations: ["@Instantiated public let credential: Credential", "@Instantiated public let alphaBuilder: Instantiator<Alpha>"]),
						releasedValueType(importing: "Feature", named: "Credential", conformances: ", Sendable"),
						releasedValueType(importing: "Feature", named: "DefaultParcel", attribute: "fulfillingAdditionalTypes: [Parcel.self]", conformances: ", Parcel", declarations: ["@Instantiated public let credential: Credential", "@Instantiated public let alphaBuilder: Instantiator<Alpha>"]),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let desk: Desk"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: desk=Desk#1
			Desk#1: parcel=DefaultParcel#1
			DefaultParcel#1: credential=Credential#1 alphaBuilder=builder
			DefaultParcel#1.alphaBuilder() = Alpha#1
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

	/// `First` declares `y` as a value and `Second` lazily above the `Panel` that holds the place, and the fill receives
	/// nothing.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsBothPlaces_whenTheirOwnersDeclareAValueTheFillIgnoresInTwoForms() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Api {}",
						releasedValueType(named: "Y"),
						releasedValueType(named: "Panel", declarations: ["@Instantiated public let api: any Api"]),
						releasedValueType(named: "First", declarations: ["@Instantiated public let y: Y", "@Instantiated public let panel: Panel"]),
						releasedValueType(named: "Second", declarations: ["@Instantiated public let y: LazilyInstantiated<Y>", "@Instantiated public let panel: Panel"]),
						releasedValueType(named: "Office", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "DefaultApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api"),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let office: Office"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: office=Office#1
			Office#1: first=First#1 second=Second#1
			First#1: y=Y#1 panel=Panel#1
			Panel#1: api=DefaultApi#1
			Second#1: y=lazy#1 panel=Panel#2
			Panel#2: api=DefaultApi#2
			lazy#1.instance = Y#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Second` declares `y` and a lazy `z` of the same type, and the fill receives `y`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachFillItsOwnersY_whenOneOwnerAlsoDeclaresALazyValueOfThatType() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Api {}",
						releasedValueType(named: "Y"),
						releasedValueType(named: "Panel", declarations: ["@Instantiated public let api: any Api"]),
						releasedValueType(named: "First", declarations: ["@Instantiated public let y: Y", "@Instantiated public let panel: Panel"]),
						releasedValueType(named: "Second", declarations: ["@Instantiated public let y: Y", "@Instantiated public let z: LazilyInstantiated<Y>", "@Instantiated public let panel: Panel"]),
						releasedValueType(named: "Office", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let first: First", "@Instantiated public let second: Second"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "DefaultApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api", declarations: ["@Received public let y: Y"]),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let office: Office"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: office=Office#1
			Office#1: first=First#1 second=Second#1
			First#1: y=Y#1 panel=Panel#1
			Panel#1: api=DefaultApi#1
			DefaultApi#1: y=Y#1
			Second#1: y=Y#2 z=lazy#1 panel=Panel#2
			Panel#2: api=DefaultApi#2
			DefaultApi#2: y=Y#2
			lazy#1.instance = Y#3
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As `DefaultFirst` above, with `DefaultSecond` holding an `api` only the app fills.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEveryPlace_whenAFillInASendableBuilderHoldsAPlaceTheAppFills() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol First: Sendable {}",
						"public protocol Second: Sendable {}",
						"public protocol Api: Sendable {}",
						releasedValueType(named: "SubA", attribute: "generateDependencyTree: true", conformances: ", Sendable", declarations: ["@Instantiated public let first: any First"]),
						releasedValueType(named: "SubB", attribute: "generateDependencyTree: true", conformances: ", Sendable", declarations: ["@Instantiated public let second: any Second"]),
						releasedValueType(named: "Top", attribute: "generateDependencyTree: true", conformances: ", Sendable", declarations: ["@Instantiated public let subA: SubA", "@Instantiated public let subB: SubB"]),
					],
				),
				ModuleFixture(
					name: "Middle",
					packageName: "Between",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "DefaultFirst", attribute: "fulfillingAdditionalTypes: [First.self]", conformances: ", First", declarations: ["@Instantiated public let subBBuilder: SendableInstantiator<SubB>"]),
						releasedValueType(importing: "Feature", named: "DefaultSecond", attribute: "fulfillingAdditionalTypes: [Second.self]", conformances: ", Second", declarations: ["@Instantiated public let api: any Api"]),
						releasedValueType(importing: "Feature", named: "Host", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let top: Top"]),
					],
					dependencies: ["Feature"],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api"),
						releasedValueType(importing: "Middle", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let host: Host"]),
					],
					dependencies: ["Feature", "Middle"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: host=Host#1
			Host#1: top=Top#1
			Top#1: subA=SubA#1 subB=SubB#1
			SubA#1: first=DefaultFirst#1
			DefaultFirst#1: subBBuilder=builder
			DefaultFirst#1.subBBuilder() = SubB#2
			SubB#2: second=DefaultSecond#1
			DefaultSecond#1: api=LiveApi#1
			SubB#1: second=DefaultSecond#2
			DefaultSecond#2: api=LiveApi#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Hub` reaches the place in `X` by `a_b_c`, by `a_b` then `c`, and by `a` then `b_c`, declared in every order.
	@Test(arguments: [
		["@Instantiated public let a: Y", "@Instantiated public let a_b: Z", "@Instantiated public let a_b_c: X"],
		["@Instantiated public let a: Y", "@Instantiated public let a_b_c: X", "@Instantiated public let a_b: Z"],
		["@Instantiated public let a_b: Z", "@Instantiated public let a: Y", "@Instantiated public let a_b_c: X"],
		["@Instantiated public let a_b: Z", "@Instantiated public let a_b_c: X", "@Instantiated public let a: Y"],
		["@Instantiated public let a_b_c: X", "@Instantiated public let a: Y", "@Instantiated public let a_b: Z"],
		["@Instantiated public let a_b_c: X", "@Instantiated public let a_b: Z", "@Instantiated public let a: Y"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEveryPlace_whenLabelsOnThreeRoutesJoinAlikeInAnyOrder(declarations: [String]) async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Api {}",
						releasedValueType(named: "X", declarations: ["@Instantiated public let api: any Api"]),
						releasedValueType(named: "Z", declarations: ["@Instantiated public let c: X"]),
						releasedValueType(named: "Y", declarations: ["@Instantiated public let b_c: X", "@Instantiated public let b: Z"]),
						releasedValueType(named: "Hub", attribute: "generateDependencyTree: true", declarations: declarations),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api"),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let hub: Hub"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			let root = Root()
			walk.show("a", root.hub.a)
			walk.show("a_b", root.hub.a_b)
			walk.show("a_b_c", root.hub.a_b_c)
			"""#,
			printed: #"""
			a = Y#1
			Y#1: b_c=X#1 b=Z#1
			X#1: api=LiveApi#1
			Z#1: c=X#2
			X#2: api=LiveApi#2
			a_b = Z#2
			Z#2: c=X#3
			X#3: api=LiveApi#3
			a_b_c = X#4
			X#4: api=LiveApi#4
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Hub` holds a chain of four types, the last of which holds the place.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsThePlace_whenItIsBeneathAChainOfTheSeamsTypes() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Api {}",
						releasedValueType(named: "C0", declarations: ["@Instantiated public let next: C1"]),
						releasedValueType(named: "C1", declarations: ["@Instantiated public let next: C2"]),
						releasedValueType(named: "C2", declarations: ["@Instantiated public let next: C3"]),
						releasedValueType(named: "C3", declarations: ["@Instantiated public let api: any Api"]),
						releasedValueType(named: "Hub", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let first: C0"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api"),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let hub: Hub"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: hub=Hub#1
			Hub#1: first=C0#1
			C0#1: next=C1#1
			C1#1: next=C2#1
			C2#1: next=C3#1
			C3#1: api=LiveApi#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Hub` holds a lattice of nine types, each built to its right and beneath it, and each holds the place.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEveryPlace_whenEachTypeOfALatticeHoldsOne() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Api {}",
						releasedValueType(named: "L0x0", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let right: L0x1", "@Instantiated public let down: L1x0"]),
						releasedValueType(named: "L0x1", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let right: L0x2", "@Instantiated public let down: L1x1"]),
						releasedValueType(named: "L0x2", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let down: L1x2"]),
						releasedValueType(named: "L1x0", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let right: L1x1", "@Instantiated public let down: L2x0"]),
						releasedValueType(named: "L1x1", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let right: L1x2", "@Instantiated public let down: L2x1"]),
						releasedValueType(named: "L1x2", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let down: L2x2"]),
						releasedValueType(named: "L2x0", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let right: L2x1"]),
						releasedValueType(named: "L2x1", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let right: L2x2"]),
						releasedValueType(named: "L2x2", declarations: ["@Instantiated public let api: any Api"]),
						releasedValueType(named: "Hub", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let corner: L0x0"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api"),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let hub: Hub"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: hub=Hub#1
			Hub#1: corner=L0x0#1
			L0x0#1: api=LiveApi#1 right=L0x1#1 down=L1x0#1
			L0x1#1: api=LiveApi#2 right=L0x2#1 down=L1x1#1
			L0x2#1: api=LiveApi#3 down=L1x2#1
			L1x2#1: api=LiveApi#4 down=L2x2#1
			L2x2#1: api=LiveApi#5
			L1x1#1: api=LiveApi#6 right=L1x2#2 down=L2x1#1
			L1x2#2: api=LiveApi#7 down=L2x2#2
			L2x2#2: api=LiveApi#8
			L2x1#1: api=LiveApi#9 right=L2x2#3
			L2x2#3: api=LiveApi#10
			L1x0#1: api=LiveApi#11 right=L1x1#2 down=L2x0#1
			L1x1#2: api=LiveApi#12 right=L1x2#3 down=L2x1#2
			L1x2#3: api=LiveApi#13 down=L2x2#4
			L2x2#4: api=LiveApi#14
			L2x1#2: api=LiveApi#15 right=L2x2#5
			L2x2#5: api=LiveApi#16
			L2x0#1: api=LiveApi#17 right=L2x1#3
			L2x1#3: api=LiveApi#18 right=L2x2#6
			L2x2#6: api=LiveApi#19
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As above, with the place in the far corner alone.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsThePlaceOnEveryRoute_whenOnlyTheFarCornerOfALatticeHoldsIt() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Api {}",
						releasedValueType(named: "L0x0", declarations: ["@Instantiated public let right: L0x1", "@Instantiated public let down: L1x0"]),
						releasedValueType(named: "L0x1", declarations: ["@Instantiated public let right: L0x2", "@Instantiated public let down: L1x1"]),
						releasedValueType(named: "L0x2", declarations: ["@Instantiated public let down: L1x2"]),
						releasedValueType(named: "L1x0", declarations: ["@Instantiated public let right: L1x1", "@Instantiated public let down: L2x0"]),
						releasedValueType(named: "L1x1", declarations: ["@Instantiated public let right: L1x2", "@Instantiated public let down: L2x1"]),
						releasedValueType(named: "L1x2", declarations: ["@Instantiated public let down: L2x2"]),
						releasedValueType(named: "L2x0", declarations: ["@Instantiated public let right: L2x1"]),
						releasedValueType(named: "L2x1", declarations: ["@Instantiated public let right: L2x2"]),
						releasedValueType(named: "L2x2", declarations: ["@Instantiated public let api: any Api"]),
						releasedValueType(named: "Hub", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let corner: L0x0"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api"),
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let hub: Hub"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: hub=Hub#1
			Hub#1: corner=L0x0#1
			L0x0#1: right=L0x1#1 down=L1x0#1
			L0x1#1: right=L0x2#1 down=L1x1#1
			L0x2#1: down=L1x2#1
			L1x2#1: down=L2x2#1
			L2x2#1: api=LiveApi#1
			L1x1#1: right=L1x2#2 down=L2x1#1
			L1x2#2: down=L2x2#2
			L2x2#2: api=LiveApi#2
			L2x1#1: right=L2x2#3
			L2x2#3: api=LiveApi#3
			L1x0#1: right=L1x1#2 down=L2x0#1
			L1x1#2: right=L1x2#3 down=L2x1#2
			L1x2#3: down=L2x2#4
			L2x2#4: api=LiveApi#4
			L2x1#2: right=L2x2#5
			L2x2#5: api=LiveApi#5
			L2x0#1: right=L2x1#3
			L2x1#3: right=L2x2#6
			L2x2#6: api=LiveApi#6
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
