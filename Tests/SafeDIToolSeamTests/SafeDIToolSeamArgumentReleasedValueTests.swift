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

/// What an app holds where it fills or calls another module’s seam or public mock.
/// Each test compiles its types with their generated code, walks what the root or the mock builds, and compares the
/// print with the one the code of published SafeDI 2.4.6 gave for the same types, which the test spells out
/// (`expectReleasedValues`). None reads how the generator writes its code, so all hold for any generator that builds the
/// same values. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and these tests judge nothing.
struct SafeDIToolSeamArgumentReleasedValueTests: ~Copyable {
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

	/// `Home`, a seam, builds `Leaf` beneath an `Instantiator` and beneath a `SendableInstantiator`, and the app fills the `Api` that
	/// `Leaf` holds.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEveryPlace_whenSeamBuildsOneTypeByAPlainAndByASendableBuilder() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Api: Sendable {}",
						releasedValueType(named: "Clock", conformances: ", Sendable"),
						releasedValueType(named: "Leaf", conformances: ", Sendable", declarations: ["@Instantiated public let clock: Clock", "@Instantiated public let api: any Api"]),
						releasedValueType(named: "Plain", declarations: ["@Instantiated public let leaf: Leaf"]),
						releasedValueType(named: "Shared", conformances: ", Sendable", declarations: ["@Instantiated public let leaf: Leaf"]),
						releasedValueType(named: "Home", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let plainBuilder: Instantiator<Plain>", "@Instantiated public let sharedBuilder: SendableInstantiator<Shared>"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api"),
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
			Home#1: plainBuilder=builder sharedBuilder=builder
			Home#1.plainBuilder() = Plain#1
			Plain#1: leaf=Leaf#1
			Leaf#1: clock=Clock#1 api=LiveApi#1
			Home#1.sharedBuilder() = Shared#1
			Shared#1: leaf=Leaf#2
			Leaf#2: clock=Clock#2 api=LiveApi#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// As above, with `Home`’s builders declared in the other order.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEveryPlace_whenSeamDeclaresItsSendableBuilderBeforeItsPlainOne() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Api: Sendable {}",
						releasedValueType(named: "Clock", conformances: ", Sendable"),
						releasedValueType(named: "Leaf", conformances: ", Sendable", declarations: ["@Instantiated public let clock: Clock", "@Instantiated public let api: any Api"]),
						releasedValueType(named: "Plain", declarations: ["@Instantiated public let leaf: Leaf"]),
						releasedValueType(named: "Shared", conformances: ", Sendable", declarations: ["@Instantiated public let leaf: Leaf"]),
						releasedValueType(named: "Home", attribute: "generateDependencyTree: true", declarations: ["@Instantiated public let sharedBuilder: SendableInstantiator<Shared>", "@Instantiated public let plainBuilder: Instantiator<Plain>"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "LiveApi", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api"),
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
			Home#1: sharedBuilder=builder plainBuilder=builder
			Home#1.sharedBuilder() = Shared#1
			Shared#1: leaf=Leaf#1
			Leaf#1: clock=Clock#1 api=LiveApi#1
			Home#1.plainBuilder() = Plain#1
			Plain#1: leaf=Leaf#2
			Leaf#2: clock=Clock#2 api=LiveApi#2
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf`, a seam, requires `theme`, receives `style` only if available, and builds itself again. `Styled` declares both, and
	/// `Plain` only the theme.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsWhatEachCallerHasRoundTheLoop_whenSeamRequiresOneLabelAndReceivesAnotherOnlyIfAvailable() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						releasedValueType(named: "Leaf", attribute: "generateDependencyTree: true", declarations: ["@Received public let theme: Theme", "@Received(onlyIfAvailable: true) public let style: Style?", "@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
						releasedValueType(named: "Style"),
						releasedValueType(named: "Theme"),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let styled: Styled", "@Instantiated public let plain: Plain"]),
						releasedValueType(importing: "Feature", named: "Styled", declarations: ["@Instantiated public let theme: Theme", "@Instantiated public let style: Style", "@Instantiated public let leaf: Leaf"]),
						releasedValueType(importing: "Feature", named: "Plain", declarations: ["@Instantiated public let theme: Theme", "@Instantiated public let leaf: Leaf"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root() = Root#1
			Root#1: styled=Styled#1 plain=Plain#1
			Styled#1: theme=Theme#1 style=Style#1 leaf=Leaf#1
			Leaf#1: theme=Theme#1 style=Style#1 leafBuilder=builder
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: theme=Theme#1 style=Style#1 leafBuilder=builder
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: theme=Theme#1 style=Style#1 leafBuilder=builder
			Plain#1: theme=Theme#2 leaf=Leaf#4
			Leaf#4: theme=Theme#2 style=nil leafBuilder=builder
			Leaf#4.leafBuilder() = Leaf#5
			Leaf#5: theme=Theme#2 style=nil leafBuilder=builder
			Leaf#5.leafBuilder() = Leaf#6
			Leaf#6: theme=Theme#2 style=nil leafBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Detail`’s public mock builds `Panel` by a `SendableInstantiator`, and the app fills the `Api` that `Panel` holds with a type that
	/// receives the `id` that `Detail` forwards.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_fillsAPlaceInASendableBuilder_whenRootsMockCallsAnotherModulesPublicMock() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(
					name: "Feature",
					packageName: "Shop",
					swiftFileContent: [
						"public protocol Api: Sendable {}",
						releasedValueType(named: "Panel", conformances: ", Sendable", declarations: ["@Instantiated public let api: any Api"]),
						releasedValueType(named: "Detail", attribute: "generateMock: .public", declarations: ["@Forwarded public let id: Int", "@Instantiated public let panelBuilder: SendableInstantiator<Panel>"]),
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Other",
					swiftFileContent: [
						releasedValueType(importing: "Feature", named: "Live", attribute: "fulfillingAdditionalTypes: [Api.self]", conformances: ", Api", declarations: ["@Received public let id: Int"]),
						releasedValueType(importing: "Feature", named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"]),
					],
					dependencies: ["Feature"],
				),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("Root.mock().detailBuilder.instantiate(7)", Root.mock().detailBuilder.instantiate(7))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: detailBuilder=builder
			Root.mock().detailBuilder.instantiate(7) = Detail#1
			Detail#1: id=7 panelBuilder=builder
			Detail#1.panelBuilder() = Panel#1
			Panel#1: api=Live#1
			Live#1: id=7
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
