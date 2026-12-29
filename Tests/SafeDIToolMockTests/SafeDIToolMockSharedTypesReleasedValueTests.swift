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

/// What a mock builds where several mocks of one module build the same types: each mock’s objects are its own, and an
/// override reaches the place it is set for and no other.
/// Each test compiles its types with their generated code, walks what the mocks build, and compares the print with the one
/// the code of published SafeDI 2.4.6 gave for the same types (`expectReleasedValues`). Under `SAFEDI_SKIP_COMPILE_CHECK`
/// nothing is compiled and these tests judge nothing.
struct SafeDIToolMockSharedTypesReleasedValueTests: ~Copyable {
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

	/// `Section` builds `x` as a value, and `Holder` beneath it builds `x` lazily. Each screen’s mock gives either its own `Clock`, and an
	/// override of one leaves the other.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsOneClockOfEachForm_whenScreensShareTypeHoldingLabelAsValueAndLazyWrapper() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "AlphaScreen", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "BetaScreen", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "Panel", declarations: ["@Instantiated let section: Section"]),
				releasedValueType(named: "Section", declarations: ["@Instantiated let x: Clock", "@Instantiated let holder: Holder"]),
				releasedValueType(named: "Holder", declarations: ["@Instantiated let x: LazilyInstantiated<Clock>"]),
				releasedValueType(named: "Clock"),
			],
			showing: #"""
			walk.show("AlphaScreen.mock()", AlphaScreen.mock())
			walk.show("BetaScreen.mock()", BetaScreen.mock())
			let value = walk.passed(Clock())
			walk.show("the value overridden", AlphaScreen.mock(safeDIOverrides: .init(panel: .init(section: .init(x: { value })))))
			let lazy = walk.passed(Clock())
			walk.show("the lazy one overridden", BetaScreen.mock(safeDIOverrides: .init(panel: .init(section: .init(holder: .init(x: { lazy }))))))
			"""#,
			printed: #"""
			AlphaScreen.mock() = AlphaScreen#1
			AlphaScreen#1: panel=Panel#1
			Panel#1: section=Section#1
			Section#1: x=Clock#1 holder=Holder#1
			Holder#1: x=lazy#1
			lazy#1.instance = Clock#2
			BetaScreen.mock() = BetaScreen#1
			BetaScreen#1: panel=Panel#2
			Panel#2: section=Section#2
			Section#2: x=Clock#3 holder=Holder#2
			Holder#2: x=lazy#2
			lazy#2.instance = Clock#4
			the value overridden = AlphaScreen#2
			AlphaScreen#2: panel=Panel#3
			Panel#3: section=Section#3
			Section#3: x=Clock passed holder=Holder#3
			Holder#3: x=lazy#3
			lazy#3.instance = Clock#5
			the lazy one overridden = BetaScreen#2
			BetaScreen#2: panel=Panel#4
			Panel#4: section=Section#4
			Section#4: x=Clock#6 holder=Holder#4
			Holder#4: x=lazy#4
			lazy#4.instance = Clock passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each screen builds `x` as a value beside `panel`, whose `holder`, two levels beneath, builds `x` lazily.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsClockOfItsOwnBesideLazyOne_whenScreenBuildsLabelThatSharedTypeBuildsLazily() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "AlphaScreen", attribute: "generateMock: true", declarations: ["@Instantiated let x: Clock", "@Instantiated let panel: Panel"]),
				releasedValueType(named: "BetaScreen", attribute: "generateMock: true", declarations: ["@Instantiated let x: Clock", "@Instantiated let panel: Panel"]),
				releasedValueType(named: "Panel", declarations: ["@Instantiated let section: Section"]),
				releasedValueType(named: "Section", declarations: ["@Instantiated let holder: Holder"]),
				releasedValueType(named: "Holder", declarations: ["@Instantiated let x: LazilyInstantiated<Clock>"]),
				releasedValueType(named: "Clock"),
			],
			showing: #"""
			walk.show("AlphaScreen.mock()", AlphaScreen.mock())
			let value = walk.passed(Clock())
			walk.show("the value overridden", AlphaScreen.mock(safeDIOverrides: .init(x: { value })))
			let lazy = walk.passed(Clock())
			walk.show("the lazy one overridden", BetaScreen.mock(safeDIOverrides: .init(panel: .init(section: .init(holder: .init(x: { lazy }))))))
			"""#,
			printed: #"""
			AlphaScreen.mock() = AlphaScreen#1
			AlphaScreen#1: x=Clock#1 panel=Panel#1
			Panel#1: section=Section#1
			Section#1: holder=Holder#1
			Holder#1: x=lazy#1
			lazy#1.instance = Clock#2
			the value overridden = AlphaScreen#2
			AlphaScreen#2: x=Clock passed panel=Panel#2
			Panel#2: section=Section#2
			Section#2: holder=Holder#2
			Holder#2: x=lazy#2
			lazy#2.instance = Clock#3
			the lazy one overridden = BetaScreen#1
			BetaScreen#1: x=Clock#4 panel=Panel#3
			Panel#3: section=Section#3
			Section#3: holder=Holder#3
			Holder#3: x=lazy#3
			lazy#3.instance = Clock passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Section` builds `x` as a value, and `Holder` beneath it builds `y`, a lazy `Clock` too.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsClockForEachLabel_whenScreensShareTypeHoldingOneTypeUnderTwoLabels() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "AlphaScreen", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "BetaScreen", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "Panel", declarations: ["@Instantiated let section: Section"]),
				releasedValueType(named: "Section", declarations: ["@Instantiated let x: Clock", "@Instantiated let holder: Holder"]),
				releasedValueType(named: "Holder", declarations: ["@Instantiated let y: LazilyInstantiated<Clock>"]),
				releasedValueType(named: "Clock"),
			],
			showing: #"""
			walk.show("AlphaScreen.mock()", AlphaScreen.mock())
			let value = walk.passed(Clock())
			walk.show("x overridden", BetaScreen.mock(safeDIOverrides: .init(panel: .init(section: .init(x: { value })))))
			let lazy = walk.passed(Clock())
			walk.show("y overridden", BetaScreen.mock(safeDIOverrides: .init(panel: .init(section: .init(holder: .init(y: { lazy }))))))
			"""#,
			printed: #"""
			AlphaScreen.mock() = AlphaScreen#1
			AlphaScreen#1: panel=Panel#1
			Panel#1: section=Section#1
			Section#1: x=Clock#1 holder=Holder#1
			Holder#1: y=lazy#1
			lazy#1.instance = Clock#2
			x overridden = BetaScreen#1
			BetaScreen#1: panel=Panel#2
			Panel#2: section=Section#2
			Section#2: x=Clock passed holder=Holder#2
			Holder#2: y=lazy#2
			lazy#2.instance = Clock#3
			y overridden = BetaScreen#2
			BetaScreen#2: panel=Panel#3
			Panel#3: section=Section#3
			Section#3: x=Clock#4 holder=Holder#3
			Holder#3: y=lazy#3
			lazy#3.instance = Clock passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Editor` and `Preview` build each other beneath `Holder`, with `Chart` beneath the loop and `Banner` outside it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsLoopAndWhatStandsBesideIt_whenTwoMocksShareBoth() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Dashboard", attribute: "generateMock: true", declarations: ["@Instantiated let holder: Holder", "@Instantiated let banner: Banner"]),
				releasedValueType(named: "Report", attribute: "generateMock: true", declarations: ["@Instantiated let banner: Banner", "@Instantiated let holder: Holder"]),
				releasedValueType(named: "Holder", declarations: ["@Instantiated let editor: Editor"]),
				releasedValueType(named: "Editor", declarations: ["@Instantiated let previewBuilder: Instantiator<Preview>", "@Instantiated let chart: Chart"]),
				releasedValueType(named: "Preview", declarations: ["@Instantiated let editor: Editor"]),
				releasedValueType(named: "Chart", declarations: ["@Instantiated let legend: Legend"]),
				releasedValueType(named: "Legend"),
				releasedValueType(named: "Banner", declarations: ["@Instantiated let icon: Icon"]),
				releasedValueType(named: "Icon", declarations: ["@Instantiated let badge: Badge"]),
				releasedValueType(named: "Badge"),
			],
			showing: #"""
			walk.show("Dashboard.mock()", Dashboard.mock())
			let legend = walk.passed(Legend())
			walk.show("the first editor’s legend overridden", Dashboard.mock(safeDIOverrides: .init(holder: .init(editor: .init(chart: .init(legend: { legend }))))))
			let badge = walk.passed(Badge())
			walk.show("the badge overridden", Report.mock(safeDIOverrides: .init(banner: .init(icon: .init(badge: { badge })))))
			"""#,
			printed: #"""
			Dashboard.mock() = Dashboard#1
			Dashboard#1: holder=Holder#1 banner=Banner#1
			Holder#1: editor=Editor#1
			Editor#1: previewBuilder=builder chart=Chart#1
			Editor#1.previewBuilder() = Preview#1
			Preview#1: editor=Editor#2
			Editor#2: previewBuilder=builder chart=Chart#2
			Editor#2.previewBuilder() = Preview#2
			Preview#2: editor=Editor#3
			Editor#3: previewBuilder=builder chart=Chart#3
			Chart#3: legend=Legend#1
			Chart#2: legend=Legend#2
			Chart#1: legend=Legend#3
			Banner#1: icon=Icon#1
			Icon#1: badge=Badge#1
			the first editor’s legend overridden = Dashboard#2
			Dashboard#2: holder=Holder#2 banner=Banner#2
			Holder#2: editor=Editor#4
			Editor#4: previewBuilder=builder chart=Chart#4
			Editor#4.previewBuilder() = Preview#3
			Preview#3: editor=Editor#5
			Editor#5: previewBuilder=builder chart=Chart#5
			Editor#5.previewBuilder() = Preview#4
			Preview#4: editor=Editor#6
			Editor#6: previewBuilder=builder chart=Chart#6
			Chart#6: legend=Legend passed
			Chart#5: legend=Legend passed
			Chart#4: legend=Legend passed
			Banner#2: icon=Icon#2
			Icon#2: badge=Badge#2
			the badge overridden = Report#1
			Report#1: banner=Banner#3 holder=Holder#3
			Banner#3: icon=Icon#3
			Icon#3: badge=Badge passed
			Holder#3: editor=Editor#7
			Editor#7: previewBuilder=builder chart=Chart#7
			Editor#7.previewBuilder() = Preview#5
			Preview#5: editor=Editor#8
			Editor#8: previewBuilder=builder chart=Chart#8
			Editor#8.previewBuilder() = Preview#6
			Preview#6: editor=Editor#9
			Editor#9: previewBuilder=builder chart=Chart#9
			Chart#9: legend=Legend#4
			Chart#8: legend=Legend#5
			Chart#7: legend=Legend#6
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Alpha` and `Beta` receive each other’s builders, and `Helper` is built by `Alpha` in the loop and by `Panel` outside it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsSharedHelperInsideAndOutsideLoop_whenLoopOfReceivedBuildersStandsAboveIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let alphaBuilder: Instantiator<Alpha>", "@Instantiated let betaBuilder: Instantiator<Beta>"]),
				releasedValueType(named: "Alpha", declarations: ["@Instantiated let helper: Helper", "@Received let betaBuilder: Instantiator<Beta>"]),
				releasedValueType(named: "Beta", declarations: ["@Received let alphaBuilder: Instantiator<Alpha>"]),
				releasedValueType(named: "Other", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "Panel", declarations: ["@Instantiated let helper: Helper"]),
				releasedValueType(named: "Helper", declarations: ["@Instantiated let clock: Clock"]),
				releasedValueType(named: "Clock"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			let looped = walk.passed(Clock())
			walk.show("Alpha’s clock overridden", Root.mock(safeDIOverrides: .init(alphaBuilder: .init(helper: .init(clock: { looped })))))
			let clock = walk.passed(Clock())
			walk.show("Panel’s clock overridden", Other.mock(safeDIOverrides: .init(panel: .init(helper: .init(clock: { clock })))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: alphaBuilder=builder betaBuilder=builder
			Root#1.alphaBuilder() = Alpha#1
			Alpha#1: helper=Helper#1 betaBuilder=builder
			Helper#1: clock=Clock#1
			Alpha#1.betaBuilder() = Beta#1
			Beta#1: alphaBuilder=builder
			Beta#1.alphaBuilder() = Alpha#2
			Alpha#2: helper=Helper#2 betaBuilder=builder
			Helper#2: clock=Clock#2
			Alpha#2.betaBuilder() = Beta#2
			Beta#2: alphaBuilder=builder
			Beta#2.alphaBuilder() = Alpha#3
			Alpha#3: helper=Helper#3 betaBuilder=builder
			Helper#3: clock=Clock#3
			Root#1.betaBuilder() = Beta#3
			Beta#3: alphaBuilder=builder
			Beta#3.alphaBuilder() = Alpha#4
			Alpha#4: helper=Helper#4 betaBuilder=builder
			Helper#4: clock=Clock#4
			Alpha#4.betaBuilder() = Beta#4
			Beta#4: alphaBuilder=builder
			Beta#4.alphaBuilder() = Alpha#5
			Alpha#5: helper=Helper#5 betaBuilder=builder
			Helper#5: clock=Clock#5
			Alpha#5.betaBuilder() = Beta#5
			Beta#5: alphaBuilder=builder
			Alpha’s clock overridden = Root#2
			Root#2: alphaBuilder=builder betaBuilder=builder
			Root#2.alphaBuilder() = Alpha#6
			Alpha#6: helper=Helper#6 betaBuilder=builder
			Helper#6: clock=Clock passed
			Alpha#6.betaBuilder() = Beta#6
			Beta#6: alphaBuilder=builder
			Beta#6.alphaBuilder() = Alpha#7
			Alpha#7: helper=Helper#7 betaBuilder=builder
			Helper#7: clock=Clock passed
			Alpha#7.betaBuilder() = Beta#7
			Beta#7: alphaBuilder=builder
			Beta#7.alphaBuilder() = Alpha#8
			Alpha#8: helper=Helper#8 betaBuilder=builder
			Helper#8: clock=Clock passed
			Root#2.betaBuilder() = Beta#8
			Beta#8: alphaBuilder=builder
			Beta#8.alphaBuilder() = Alpha#9
			Alpha#9: helper=Helper#9 betaBuilder=builder
			Helper#9: clock=Clock passed
			Alpha#9.betaBuilder() = Beta#9
			Beta#9: alphaBuilder=builder
			Beta#9.alphaBuilder() = Alpha#10
			Alpha#10: helper=Helper#10 betaBuilder=builder
			Helper#10: clock=Clock passed
			Alpha#10.betaBuilder() = Beta#10
			Beta#10: alphaBuilder=builder
			Panel’s clock overridden = Other#1
			Other#1: panel=Panel#1
			Panel#1: helper=Helper#11
			Helper#11: clock=Clock passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Panel` builds `session`. `Feed` requires it and `Widget` receives it only if available. `Page` has a mock too.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSessionToBothReaders_whenOneReceivesItOnlyIfAvailable() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Screen", attribute: "generateMock: true", declarations: ["@Instantiated let page: Page"]),
				releasedValueType(named: "Page", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "Panel", declarations: ["@Instantiated let session: Session", "@Instantiated let widget: Widget", "@Instantiated let feed: Feed"]),
				releasedValueType(named: "Widget", declarations: ["@Received(onlyIfAvailable: true) let session: Session?"]),
				releasedValueType(named: "Feed", declarations: ["@Received let session: Session"]),
				releasedValueType(named: "Session"),
			],
			showing: #"""
			walk.show("Screen.mock()", Screen.mock())
			let session = walk.passed(Session())
			walk.show("the session overridden", Screen.mock(safeDIOverrides: .init(page: .init(panel: .init(session: { session })))))
			walk.show("the session overridden in Page", Page.mock(safeDIOverrides: .init(panel: .init(session: { session }))))
			"""#,
			printed: #"""
			Screen.mock() = Screen#1
			Screen#1: page=Page#1
			Page#1: panel=Panel#1
			Panel#1: session=Session#1 widget=Widget#1 feed=Feed#1
			Widget#1: session=Session#1
			Feed#1: session=Session#1
			the session overridden = Screen#2
			Screen#2: page=Page#2
			Page#2: panel=Panel#2
			Panel#2: session=Session passed widget=Widget#2 feed=Feed#2
			Widget#2: session=Session passed
			Feed#2: session=Session passed
			the session overridden in Page = Page#3
			Page#3: panel=Panel#3
			Panel#3: session=Session passed widget=Widget#3 feed=Feed#3
			Widget#3: session=Session passed
			Feed#3: session=Session passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Panel` builds `session` lazily, and `Widget` receives a `Session` of that label only if available.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderTheLazyValue_whenPanelBuildsItsOnlyIfAvailableLabelLazily() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Screen", attribute: "generateMock: true", declarations: ["@Instantiated let page: Page"]),
				releasedValueType(named: "Page", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "Panel", declarations: ["@Instantiated let session: LazilyInstantiated<Session>", "@Instantiated let widget: Widget"]),
				releasedValueType(named: "Widget", declarations: ["@Received(onlyIfAvailable: true) let session: Session?"]),
				releasedValueType(named: "Session"),
			],
			showing: #"""
			walk.show("Screen.mock()", Screen.mock())
			let session = walk.passed(Session())
			walk.show("the session overridden", Page.mock(safeDIOverrides: .init(panel: .init(session: { session }))))
			"""#,
			printed: #"""
			Screen.mock() = Screen#1
			Screen#1: page=Page#1
			Page#1: panel=Panel#1
			Panel#1: session=lazy#1 widget=Widget#1
			Widget#1: session=Session#1
			lazy#1.instance = Session#1
			the session overridden = Page#2
			Page#2: panel=Panel#2
			Panel#2: session=lazy#2 widget=Widget#2
			Widget#2: session=Session passed
			lazy#2.instance = Session passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Nothing the module sees builds `gadget`, so each public mock takes a builder of it. `Banner` reaches no such place.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPlaceAndWhatStandsBesideIt_whenTwoPublicMocksShareBoth() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Screen", attribute: "generateMock: .public", declarations: ["@Instantiated public let panel: Panel", "@Instantiated public let banner: Banner"]),
				releasedValueType(named: "Sheet", attribute: "generateMock: .public", declarations: ["@Instantiated public let banner: Banner", "@Instantiated public let panel: Panel"]),
				releasedValueType(named: "Panel", declarations: ["@Instantiated public let gadget: Gadget"]),
				"""
				public final class Gadget {
				    public init() {}
				}
				""",
				releasedValueType(named: "Banner", declarations: ["@Instantiated public let icon: Icon"]),
				releasedValueType(named: "Icon"),
			],
			showing: #"""
			let gadget = walk.passed(Gadget())
			walk.show("Screen.mock", Screen.mock(gadgetBuilder: { gadget }))
			let icon = walk.passed(Icon())
			walk.show("the icon overridden", Sheet.mock(gadgetBuilder: { gadget }, safeDIOverrides: .init(banner: .init(icon: { icon }))))
			"""#,
			printed: #"""
			Screen.mock = Screen#1
			Screen#1: panel=Panel#1 banner=Banner#1
			Panel#1: gadget=Gadget passed
			Banner#1: icon=Icon#1
			the icon overridden = Sheet#1
			Sheet#1: banner=Banner#2 panel=Panel#2
			Banner#2: icon=Icon passed
			Panel#2: gadget=Gadget passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Page` builds `Panel`, whose module leaves `api` to its callers, so both mocks call `Panel`’s with a `LiveApi`, which builds `Clock`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatItPassesToAnotherModulesMock_whenTwoMocksShareTheCall() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
					"""
					public protocol Api: AnyObject {}
					""",
					"""
					@Instantiable(generateMock: .public)
					public final class Panel: Instantiable {
					    init(api: any Api) {
					        self.api = api
					    }

					    @Instantiated public let api: any Api
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
					releasedValueType(importing: "Feature", named: "LiveApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api", declarations: ["@Instantiated let clock: Clock"]),
					releasedValueType(importing: "Feature", named: "Clock"),
					releasedValueType(importing: "Feature", named: "Page", declarations: ["@Instantiated let panel: Panel"]),
					releasedValueType(importing: "Feature", named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let page: Page"]),
					releasedValueType(importing: "Feature", named: "Other", attribute: "generateMock: true", declarations: ["@Instantiated let page: Page", "@Instantiated let clock: Clock"]),
				], dependencies: ["Feature"], activeCompilationConditions: ["DEBUG"]),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("Other.mock()", Other.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: page=Page#1
			Page#1: panel=Panel#1
			Panel#1: api=LiveApi#1
			LiveApi#1: clock=Clock#1
			Other.mock() = Other#1
			Other#1: page=Page#2 clock=Clock#2
			Page#2: panel=Panel#2
			Panel#2: api=LiveApi#2
			LiveApi#2: clock=Clock#3
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Loop1` to `Loop4` each build the next, and `Loop4` builds `Loop1`. `Root2` enters at `Loop2`. What its mock builds is the same
	/// whether it is the only mock of the module or each type has one.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsOverrideInEveryRound_whenRootEntersLoopAtItsSecondType(mocksEveryType: Bool) async throws {
		try await expectReleasedValues(
			of: Self.loop(mockingEveryType: mocksEveryType),
			showing: #"""
			walk.show("Root2.mock()", Root2.mock())
			let leaf = walk.passed(Leaf())
			walk.show("Loop4’s leaf overridden", Root2.mock(safeDIOverrides: .init(loop2Builder: .init(loop3Builder: .init(loop4Builder: .init(leaf: { leaf }))))))
			"""#,
			printed: #"""
			Root2.mock() = Root2#1
			Root2#1: loop2Builder=builder
			Root2#1.loop2Builder() = Loop2#1
			Loop2#1: leaf=Leaf#1 loop3Builder=builder
			Loop2#1.loop3Builder() = Loop3#1
			Loop3#1: leaf=Leaf#2 loop4Builder=builder
			Loop3#1.loop4Builder() = Loop4#1
			Loop4#1: leaf=Leaf#3 loop1Builder=builder
			Loop4#1.loop1Builder() = Loop1#1
			Loop1#1: leaf=Leaf#4 loop2Builder=builder
			Loop1#1.loop2Builder() = Loop2#2
			Loop2#2: leaf=Leaf#5 loop3Builder=builder
			Loop2#2.loop3Builder() = Loop3#2
			Loop3#2: leaf=Leaf#6 loop4Builder=builder
			Loop3#2.loop4Builder() = Loop4#2
			Loop4#2: leaf=Leaf#7 loop1Builder=builder
			Loop4#2.loop1Builder() = Loop1#2
			Loop1#2: leaf=Leaf#8 loop2Builder=builder
			Loop1#2.loop2Builder() = Loop2#3
			Loop2#3: leaf=Leaf#9 loop3Builder=builder
			Loop4’s leaf overridden = Root2#2
			Root2#2: loop2Builder=builder
			Root2#2.loop2Builder() = Loop2#4
			Loop2#4: leaf=Leaf#10 loop3Builder=builder
			Loop2#4.loop3Builder() = Loop3#3
			Loop3#3: leaf=Leaf#11 loop4Builder=builder
			Loop3#3.loop4Builder() = Loop4#3
			Loop4#3: leaf=Leaf passed loop1Builder=builder
			Loop4#3.loop1Builder() = Loop1#3
			Loop1#3: leaf=Leaf#12 loop2Builder=builder
			Loop1#3.loop2Builder() = Loop2#5
			Loop2#5: leaf=Leaf#13 loop3Builder=builder
			Loop2#5.loop3Builder() = Loop3#4
			Loop3#4: leaf=Leaf#14 loop4Builder=builder
			Loop3#4.loop4Builder() = Loop4#4
			Loop4#4: leaf=Leaf passed loop1Builder=builder
			Loop4#4.loop1Builder() = Loop1#4
			Loop1#4: leaf=Leaf#15 loop2Builder=builder
			Loop1#4.loop2Builder() = Loop2#6
			Loop2#6: leaf=Leaf#16 loop3Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Panel` and `Store` stand at another depth in each screen, and `Clock` beneath them, in `Box` and in `Late` itself.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsOwnClockForEveryPlace_whenScreensHoldSharedTypesAtDifferentDepths() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Early", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "Late", attribute: "generateMock: true", declarations: ["@Instantiated let store: Store", "@Instantiated let clock: Clock", "@Instantiated let box: Box"]),
				releasedValueType(named: "Panel", declarations: ["@Instantiated let store: Store", "@Instantiated let clock: Clock"]),
				releasedValueType(named: "Box", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "Store", declarations: ["@Instantiated let clock: Clock"]),
				releasedValueType(named: "Clock"),
			],
			showing: #"""
			walk.show("Early.mock()", Early.mock())
			walk.show("Late.mock()", Late.mock())
			let clock = walk.passed(Clock())
			walk.show("the store’s clock overridden", Late.mock(safeDIOverrides: .init(box: .init(panel: .init(store: .init(clock: { clock }))))))
			"""#,
			printed: #"""
			Early.mock() = Early#1
			Early#1: panel=Panel#1
			Panel#1: store=Store#1 clock=Clock#1
			Store#1: clock=Clock#2
			Late.mock() = Late#1
			Late#1: store=Store#2 clock=Clock#3 box=Box#1
			Store#2: clock=Clock#4
			Box#1: panel=Panel#2
			Panel#2: store=Store#3 clock=Clock#5
			Store#3: clock=Clock#6
			the store’s clock overridden = Late#2
			Late#2: store=Store#4 clock=Clock#7 box=Box#2
			Store#4: clock=Clock#8
			Box#2: panel=Panel#3
			Panel#3: store=Store#5 clock=Clock#9
			Store#5: clock=Clock passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Shared` reads three values beneath `Page`. `Near` builds them itself, and `Far` has them built by `Holder`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderItsScreensOwnValues_whenOnlyOneScreenBuildsThemItself() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Near", attribute: "generateMock: true", declarations: ["@Instantiated let value0: Value0", "@Instantiated let value1: Value1", "@Instantiated let value2: Value2", "@Instantiated let page: Page"]),
				releasedValueType(named: "Far", attribute: "generateMock: true", declarations: ["@Instantiated let holder: Holder"]),
				releasedValueType(named: "Holder", declarations: ["@Instantiated let value0: Value0", "@Instantiated let value1: Value1", "@Instantiated let value2: Value2", "@Instantiated let page: Page"]),
				releasedValueType(named: "Page", declarations: ["@Instantiated let shared: Shared"]),
				releasedValueType(named: "Shared", declarations: ["@Received let value0: Value0", "@Received let value1: Value1", "@Received let value2: Value2"]),
				releasedValueType(named: "Value0"),
				releasedValueType(named: "Value1"),
				releasedValueType(named: "Value2"),
			],
			showing: #"""
			walk.show("Near.mock()", Near.mock())
			walk.show("Far.mock()", Far.mock())
			let value = walk.passed(Value1())
			walk.show("a value overridden", Far.mock(safeDIOverrides: .init(holder: .init(value1: { value }))))
			"""#,
			printed: #"""
			Near.mock() = Near#1
			Near#1: value0=Value0#1 value1=Value1#1 value2=Value2#1 page=Page#1
			Page#1: shared=Shared#1
			Shared#1: value0=Value0#1 value1=Value1#1 value2=Value2#1
			Far.mock() = Far#1
			Far#1: holder=Holder#1
			Holder#1: value0=Value0#2 value1=Value1#2 value2=Value2#2 page=Page#2
			Page#2: shared=Shared#2
			Shared#2: value0=Value0#2 value1=Value1#2 value2=Value2#2
			a value overridden = Far#2
			Far#2: holder=Holder#2
			Holder#2: value0=Value0#3 value1=Value1 passed value2=Value2#3 page=Page#3
			Page#3: shared=Shared#3
			Shared#3: value0=Value0#3 value1=Value1 passed value2=Value2#3
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Page` receives a `Session` only if available, and `Screen` builds one of that label lazily, and a `Clock` as `Page` does.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPageNothing_whenScreenBuildsItsOnlyIfAvailableLabelLazily() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Screen", attribute: "generateMock: true", declarations: ["@Instantiated let page: Page", "@Instantiated let session: LazilyInstantiated<Session>", "@Instantiated let clock: Clock"]),
				releasedValueType(named: "Page", declarations: ["@Instantiated let clock: Clock", "@Received(onlyIfAvailable: true) let session: Session?"]),
				releasedValueType(named: "Session"),
				releasedValueType(named: "Clock"),
			],
			showing: #"""
			walk.show("Screen.mock()", Screen.mock())
			"""#,
			printed: #"""
			Screen.mock() = Screen#1
			Screen#1: page=Page#1 session=lazy#1 clock=Clock#1
			Page#1: clock=Clock#2 session=Session#1
			lazy#1.instance = Session#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each screen builds one `Theme`, which `Shared` reads in every `Page` that the `Sendable` builder makes.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPagesAroundTheOneTheme_whenScreensBuildThemThroughSendableBuilder() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Dawn", attribute: "generateMock: true", declarations: ["@Instantiated let theme: Theme", "@Instantiated let pageBuilder: SendableInstantiator<Page>"]),
				releasedValueType(named: "Dusk", attribute: "generateMock: true", declarations: ["@Instantiated let theme: Theme", "@Instantiated let pageBuilder: SendableInstantiator<Page>"]),
				releasedValueType(named: "Page", conformances: ", @unchecked Sendable", declarations: ["@Instantiated let shared: Shared"]),
				releasedValueType(named: "Shared", conformances: ", @unchecked Sendable", declarations: ["@Received let theme: Theme"]),
				releasedValueType(named: "Theme", conformances: ", @unchecked Sendable"),
			],
			showing: #"""
			walk.show("Dawn.mock()", Dawn.mock())
			walk.show("Dusk.mock()", Dusk.mock())
			let theme = walk.passed(Theme())
			walk.show("the theme overridden", Dusk.mock(safeDIOverrides: .init(theme: { theme })))
			"""#,
			printed: #"""
			Dawn.mock() = Dawn#1
			Dawn#1: theme=Theme#1 pageBuilder=builder
			Dawn#1.pageBuilder() = Page#1
			Page#1: shared=Shared#1
			Shared#1: theme=Theme#1
			Dusk.mock() = Dusk#1
			Dusk#1: theme=Theme#2 pageBuilder=builder
			Dusk#1.pageBuilder() = Page#2
			Page#2: shared=Shared#2
			Shared#2: theme=Theme#2
			the theme overridden = Dusk#2
			Dusk#2: theme=Theme passed pageBuilder=builder
			Dusk#2.pageBuilder() = Page#3
			Page#3: shared=Shared#3
			Shared#3: theme=Theme passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `First` and `Third` hold the `Sendable` builder of `Store` in `Panel`, `Second` itself.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsStoreAnewForEachScreen_whenOneScreenHoldsItsSendableBuilderBeneathPanel() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "First", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "Second", attribute: "generateMock: true", declarations: ["@Instantiated let storeBuilder: SendableInstantiator<Store>"]),
				releasedValueType(named: "Third", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel"]),
				releasedValueType(named: "Panel", declarations: ["@Instantiated let storeBuilder: SendableInstantiator<Store>"]),
				releasedValueType(named: "Store", conformances: ", @unchecked Sendable", declarations: ["@Instantiated let clock: Clock"]),
				releasedValueType(named: "Clock", conformances: ", @unchecked Sendable"),
			],
			showing: #"""
			walk.show("First.mock()", First.mock())
			walk.show("Second.mock()", Second.mock())
			walk.show("Third.mock()", Third.mock())
			let clock = walk.passed(Clock())
			walk.show("the clock overridden", Third.mock(safeDIOverrides: .init(panel: .init(storeBuilder: .init(clock: { clock })))))
			"""#,
			printed: #"""
			First.mock() = First#1
			First#1: panel=Panel#1
			Panel#1: storeBuilder=builder
			Panel#1.storeBuilder() = Store#1
			Store#1: clock=Clock#1
			Second.mock() = Second#1
			Second#1: storeBuilder=builder
			Second#1.storeBuilder() = Store#2
			Store#2: clock=Clock#2
			Third.mock() = Third#1
			Third#1: panel=Panel#2
			Panel#2: storeBuilder=builder
			Panel#2.storeBuilder() = Store#3
			Store#3: clock=Clock#3
			the clock overridden = Third#2
			Third#2: panel=Panel#3
			Panel#3: storeBuilder=builder
			Panel#3.storeBuilder() = Store#4
			Store#4: clock=Clock passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Holder`, which a `Sendable` builder makes, and `Plain` both hold a `Panel` and a `Gauge`, each with a `Leaf`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsLeafInsideAndOutsideSendableBuilder_whenPlainParentHoldsItToo() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let holderBuilder: SendableInstantiator<Holder>", "@Instantiated let plain: Plain"]),
				releasedValueType(named: "Screen", attribute: "generateMock: true", declarations: ["@Instantiated let panel: Panel", "@Instantiated let gauge: Gauge"]),
				releasedValueType(named: "Holder", conformances: ", @unchecked Sendable", declarations: ["@Instantiated let panel: Panel", "@Instantiated let gauge: Gauge"]),
				releasedValueType(named: "Plain", declarations: ["@Instantiated let panel: Panel", "@Instantiated let gauge: Gauge"]),
				releasedValueType(named: "Panel", conformances: ", @unchecked Sendable", declarations: ["@Instantiated let leaf: Leaf"]),
				releasedValueType(named: "Gauge", conformances: ", @unchecked Sendable", declarations: ["@Instantiated let leaf: Leaf"]),
				releasedValueType(named: "Leaf", conformances: ", @unchecked Sendable"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("Screen.mock()", Screen.mock())
			let leaf = walk.passed(Leaf())
			walk.show("the gauge’s leaf overridden", Root.mock(safeDIOverrides: .init(holderBuilder: .init(gauge: .init(leaf: { leaf })))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: holderBuilder=builder plain=Plain#1
			Root#1.holderBuilder() = Holder#1
			Holder#1: panel=Panel#1 gauge=Gauge#1
			Panel#1: leaf=Leaf#1
			Gauge#1: leaf=Leaf#2
			Plain#1: panel=Panel#2 gauge=Gauge#2
			Panel#2: leaf=Leaf#3
			Gauge#2: leaf=Leaf#4
			Screen.mock() = Screen#1
			Screen#1: panel=Panel#3 gauge=Gauge#3
			Panel#3: leaf=Leaf#5
			Gauge#3: leaf=Leaf#6
			the gauge’s leaf overridden = Root#2
			Root#2: holderBuilder=builder plain=Plain#2
			Root#2.holderBuilder() = Holder#2
			Holder#2: panel=Panel#4 gauge=Gauge#4
			Panel#4: leaf=Leaf#7
			Gauge#4: leaf=Leaf passed
			Plain#2: panel=Panel#5 gauge=Gauge#5
			Panel#5: leaf=Leaf#8
			Gauge#5: leaf=Leaf#9
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Screen0` holds a `Leaf`, a `Sendable` builder of a type with one, and a `Page` with one beneath `Holder`. `Screen1` holds `Page` beneath `Box`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsLeafForEachHolder_whenScreenHoldsItBesideSendableBuilderAndSharedParent() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Screen0", attribute: "generateMock: true", declarations: ["@Instantiated let holder: Holder", "@Instantiated let leaf: Leaf", "@Instantiated let ringBuilder: SendableInstantiator<Ring>"]),
				releasedValueType(named: "Screen1", attribute: "generateMock: true", declarations: ["@Instantiated let box: Box"]),
				releasedValueType(named: "Box", declarations: ["@Instantiated let page: Page"]),
				releasedValueType(named: "Holder", declarations: ["@Instantiated let page: Page"]),
				releasedValueType(named: "Ring", conformances: ", @unchecked Sendable", declarations: ["@Instantiated let leaf: Leaf"]),
				releasedValueType(named: "Page", declarations: ["@Instantiated let leaf: Leaf"]),
				releasedValueType(named: "Leaf", conformances: ", @unchecked Sendable"),
			],
			showing: #"""
			walk.show("Screen0.mock()", Screen0.mock())
			walk.show("Screen1.mock()", Screen1.mock())
			let leaf = walk.passed(Leaf())
			walk.show("the ring’s leaf overridden", Screen0.mock(safeDIOverrides: .init(ringBuilder: .init(leaf: { leaf }))))
			"""#,
			printed: #"""
			Screen0.mock() = Screen0#1
			Screen0#1: holder=Holder#1 leaf=Leaf#1 ringBuilder=builder
			Holder#1: page=Page#1
			Page#1: leaf=Leaf#2
			Screen0#1.ringBuilder() = Ring#1
			Ring#1: leaf=Leaf#3
			Screen1.mock() = Screen1#1
			Screen1#1: box=Box#1
			Box#1: page=Page#2
			Page#2: leaf=Leaf#4
			the ring’s leaf overridden = Screen0#2
			Screen0#2: holder=Holder#2 leaf=Leaf#5 ringBuilder=builder
			Holder#2: page=Page#3
			Page#3: leaf=Leaf#6
			Screen0#2.ringBuilder() = Ring#2
			Ring#2: leaf=Leaf passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Chain1` requires a builder of `Log`, and `Shared`, two levels above, receives a `Log` only if available.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsLinkItsOwnLogBuilder_whenSharedTypeAboveReceivesLogOnlyIfAvailable() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Screen0", attribute: "generateMock: true", declarations: ["@Instantiated let shared: Shared"]),
				releasedValueType(named: "Screen1", attribute: "generateMock: true", declarations: ["@Instantiated let shared: Shared"]),
				releasedValueType(named: "Shared", declarations: ["@Instantiated let chain0: Chain0", "@Received(onlyIfAvailable: true) let log: Log?"]),
				releasedValueType(named: "Chain0", declarations: ["@Instantiated let chain1: Chain1"]),
				releasedValueType(named: "Chain1", declarations: ["@Instantiated let chain2: Chain2", "@Received let log: Instantiator<Log>"]),
				releasedValueType(named: "Chain2"),
				releasedValueType(named: "Log"),
			],
			showing: #"""
			walk.show("Screen0.mock()", Screen0.mock())
			walk.show("Screen1.mock()", Screen1.mock())
			let log = walk.passed(Log())
			walk.show("the log overridden", Screen1.mock(safeDIOverrides: .init(log: { log })))
			"""#,
			printed: #"""
			Screen0.mock() = Screen0#1
			Screen0#1: shared=Shared#1
			Shared#1: chain0=Chain0#1 log=nil
			Chain0#1: chain1=Chain1#1
			Chain1#1: chain2=Chain2#1 log=builder
			Chain1#1.log() = Log#1
			Screen1.mock() = Screen1#1
			Screen1#1: shared=Shared#2
			Shared#2: chain0=Chain0#2 log=nil
			Chain0#2: chain1=Chain1#2
			Chain1#2: chain2=Chain2#2 log=builder
			Chain1#2.log() = Log#2
			the log overridden = Screen1#2
			Screen1#2: shared=Shared#3
			Shared#3: chain0=Chain0#3 log=nil
			Chain0#3: chain1=Chain1#3
			Chain1#3: chain2=Chain2#3 log=builder
			Chain1#3.log() = Log passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Four types that each hold a `Leaf` and a builder of the next, the last one’s of the first, and a type for each that
	/// holds its builder. All but `Leaf` have a mock where `mockingEveryType` holds, and `Root2` alone otherwise.
	private static func loop(mockingEveryType: Bool) -> [String] {
		(1...4).flatMap { index in
			let next = index % 4 + 1
			return [
				releasedValueType(named: "Root\(index)", attribute: mockingEveryType || index == 2 ? "generateMock: true" : "", declarations: ["@Instantiated let loop\(index)Builder: Instantiator<Loop\(index)>"]),
				releasedValueType(named: "Loop\(index)", attribute: mockingEveryType ? "generateMock: true" : "", declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let loop\(next)Builder: Instantiator<Loop\(next)>"]),
			]
		} + [releasedValueType(named: "Leaf")]
	}
}
