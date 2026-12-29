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

/// Which value a type beneath a mock holds: an override, the mock’s own, or `nil` where a required receive of the label in
/// another form hides it.
/// Each test compiles its types with their generated code, walks what the root or the mock builds, and compares the
/// print with the one the code of published SafeDI 2.4.6 gave for the same types, which the test spells out
/// (`expectReleasedValues`). None reads how the generator writes its code, so all hold for any generator that builds the
/// same values. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and these tests judge nothing.
struct SafeDIToolMockArgumentReleasedValueTests: ~Copyable {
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

	/// `Leaf` is built beneath `Plain`, which an `Instantiator` builds, and beneath `Shared`, which a `SendableInstantiator` builds. An
	/// override at either place changes only that place.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsEachPlacesOverride_whenOneTypeIsBuiltByAPlainAndByASendableBuilder() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let plainBuilder: Instantiator<Plain>", "@Instantiated let sharedBuilder: SendableInstantiator<Shared>"]),
				releasedValueType(named: "Plain", declarations: ["@Instantiated let leaf: Leaf"]),
				releasedValueType(named: "Shared", conformances: ", Sendable", declarations: ["@Instantiated let leaf: Leaf"]),
				releasedValueType(named: "Leaf", conformances: ", Sendable"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			let plainLeaf = walk.passed(Leaf())
			walk.show("Plain's leaf overridden", Root.mock(safeDIOverrides: .init(plainBuilder: .init(leaf: { plainLeaf }))))
			let sharedLeaf = walk.passed(Leaf())
			walk.show("Shared's leaf overridden", Root.mock(safeDIOverrides: .init(sharedBuilder: .init(leaf: { sharedLeaf }))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: plainBuilder=builder sharedBuilder=builder
			Root#1.plainBuilder() = Plain#1
			Plain#1: leaf=Leaf#1
			Root#1.sharedBuilder() = Shared#1
			Shared#1: leaf=Leaf#2
			Plain's leaf overridden = Root#2
			Root#2: plainBuilder=builder sharedBuilder=builder
			Root#2.plainBuilder() = Plain#2
			Plain#2: leaf=Leaf passed
			Root#2.sharedBuilder() = Shared#2
			Shared#2: leaf=Leaf#3
			Shared's leaf overridden = Root#3
			Root#3: plainBuilder=builder sharedBuilder=builder
			Root#3.plainBuilder() = Plain#3
			Plain#3: leaf=Leaf#4
			Root#3.sharedBuilder() = Shared#3
			Shared#3: leaf=Leaf passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` receives `theme` only if available and builds itself again, and its mock is called without a theme and with one.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTheOverrideRoundTheLoop_whenTheMockedTypeReceivesItOnlyIfAvailable() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Leaf", attribute: "generateMock: true", declarations: ["@Received(onlyIfAvailable: true) let theme: Theme?", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Leaf.mock()", Leaf.mock())
			walk.show("Leaf.mock with theme", Leaf.mock(safeDIOverrides: .init(theme: walk.passed(Theme()))))
			"""#,
			printed: #"""
			Leaf.mock() = Leaf#1
			Leaf#1: theme=nil leafBuilder=builder
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: theme=nil leafBuilder=builder
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: theme=nil leafBuilder=builder
			Leaf.mock with theme = Leaf#4
			Leaf#4: theme=Theme passed leafBuilder=builder
			Leaf#4.leafBuilder() = Leaf#5
			Leaf#5: theme=Theme passed leafBuilder=builder
			Leaf#5.leafBuilder() = Leaf#6
			Leaf#6: theme=Theme passed leafBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` requires `theme` and receives `style` only if available, and builds itself again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsBothOverridesRoundTheLoop_whenTheMockedTypeRequiresOneAndReceivesTheOtherOnlyIfAvailable() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Leaf", attribute: "generateMock: true", declarations: ["@Received let theme: Theme", "@Received(onlyIfAvailable: true) let style: Style?", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
				releasedValueType(named: "Style"),
				releasedValueType(named: "Theme"),
			],
			showing: #"""
			walk.show("Leaf.mock()", Leaf.mock())
			walk.show("Leaf.mock with style", Leaf.mock(safeDIOverrides: .init(style: walk.passed(Style()))))
			walk.show("Leaf.mock with theme", Leaf.mock(safeDIOverrides: .init(theme: { walk.passed(Theme()) })))
			"""#,
			printed: #"""
			Leaf.mock() = Leaf#1
			Leaf#1: theme=Theme#1 style=nil leafBuilder=builder
			Leaf#1.leafBuilder() = Leaf#2
			Leaf#2: theme=Theme#1 style=nil leafBuilder=builder
			Leaf#2.leafBuilder() = Leaf#3
			Leaf#3: theme=Theme#1 style=nil leafBuilder=builder
			Leaf.mock with style = Leaf#4
			Leaf#4: theme=Theme#2 style=Style passed leafBuilder=builder
			Leaf#4.leafBuilder() = Leaf#5
			Leaf#5: theme=Theme#2 style=Style passed leafBuilder=builder
			Leaf#5.leafBuilder() = Leaf#6
			Leaf#6: theme=Theme#2 style=Style passed leafBuilder=builder
			Leaf.mock with theme = Leaf#7
			Leaf#7: theme=Theme passed style=nil leafBuilder=builder
			Leaf#7.leafBuilder() = Leaf#8
			Leaf#8: theme=Theme passed style=nil leafBuilder=builder
			Leaf#8.leafBuilder() = Leaf#9
			Leaf#9: theme=Theme passed style=nil leafBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Leaf` receives `token` only if available, and its own child requires it as a builder.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNil_whenAChildOfTheReaderRequiresTheLabelInAnotherForm() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let leaf: Leaf"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let token: Token?", "@Instantiated let child: Child"]),
				releasedValueType(named: "Child", declarations: ["@Received let token: Instantiator<Token>"]),
				releasedValueType(named: "Token"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: leaf=Leaf#1
			Leaf#1: token=nil child=Child#1
			Child#1: token=builder
			Child#1.token() = Token#1
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Root` requires `token` as a builder and `source`, whose `Leaf` receives `token` only if available; `Holder` builds `Source`
	/// again. The `Leaf` of the required `source` holds the override, and the one beneath `Holder`, which `Root`’s builder hides
	/// `token` from, holds `nil`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTheOverrideToTheRequiredSourceOnly_whenTheMockedTypeRequiresTheLabelInAnotherForm() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Received let token: Instantiator<Token>", "@Received let source: Source", "@Instantiated let holder: Holder"]),
				releasedValueType(named: "Holder", declarations: ["@Instantiated let source: Source"]),
				releasedValueType(named: "Source", declarations: ["@Instantiated let leaf: Leaf"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
				releasedValueType(named: "Token"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("Root.mock with token_Token", Root.mock(safeDIOverrides: .init(token_Token: walk.passed(Token()))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: token=builder source=Source#1 holder=Holder#1
			Root#1.token() = Token#1
			Source#1: leaf=Leaf#1
			Leaf#1: token=nil
			Holder#1: source=Source#2
			Source#2: leaf=Leaf#2
			Leaf#2: token=nil
			Root.mock with token_Token = Root#2
			Root#2: token=builder source=Source#3 holder=Holder#2
			Root#2.token() = Token#2
			Source#3: leaf=Leaf#3
			Leaf#3: token=Token passed
			Holder#2: source=Source#4
			Source#4: leaf=Leaf#4
			Leaf#4: token=nil
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Holder` requires `token` as a builder, which hides the mock’s `token` from the `Leaf` beneath it. The `Leaf` of the `source`
	/// that `Root` requires holds the override.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTheOverrideOnlyWhereNoRequiredReceiveHidesIt_whenATypeBeneathTheMockedOneRequiresAnotherForm() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Received let source: Source", "@Instantiated let holder: Holder"]),
				releasedValueType(named: "Holder", declarations: ["@Received let token: Instantiator<Token>", "@Instantiated let source: Source"]),
				releasedValueType(named: "Source", declarations: ["@Instantiated let leaf: Leaf"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
				releasedValueType(named: "Token"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("Root.mock with token_Token", Root.mock(safeDIOverrides: .init(token_Token: walk.passed(Token()))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: source=Source#1 holder=Holder#1
			Source#1: leaf=Leaf#1
			Leaf#1: token=nil
			Holder#1: token=builder source=Source#2
			Holder#1.token() = Token#1
			Source#2: leaf=Leaf#2
			Leaf#2: token=nil
			Root.mock with token_Token = Root#2
			Root#2: source=Source#3 holder=Holder#2
			Source#3: leaf=Leaf#3
			Leaf#3: token=Token passed
			Holder#2: token=builder source=Source#4
			Holder#2.token() = Token#2
			Source#4: leaf=Leaf#4
			Leaf#4: token=nil
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `A` builds `Leaf`, which receives `token` only if available, and `B`, which requires `token` as a builder and builds `A` again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTheOverrideOnEveryLap_whenARequiredReceiveInAnotherFormIsAboveTheReaderFromTheSecondLapOn() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "A", declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let b: B"]),
				releasedValueType(named: "B", declarations: ["@Received let token: Instantiator<Token>", "@Instantiated let aBuilder: Instantiator<A>"]),
				releasedValueType(named: "Leaf", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
				releasedValueType(named: "Token"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("Root.mock with token_Token", Root.mock(safeDIOverrides: .init(token_Token: walk.passed(Token()))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: aBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: leaf=Leaf#1 b=B#1
			Leaf#1: token=nil
			B#1: token=builder aBuilder=builder
			B#1.token() = Token#1
			B#1.aBuilder() = A#2
			A#2: leaf=Leaf#2 b=B#2
			Leaf#2: token=nil
			B#2: token=builder aBuilder=builder
			B#2.token() = Token#2
			B#2.aBuilder() = A#3
			A#3: leaf=Leaf#3 b=B#3
			Leaf#3: token=nil
			B#3: token=builder aBuilder=builder
			B#3.token() = Token#3
			Root.mock with token_Token = Root#2
			Root#2: aBuilder=builder
			Root#2.aBuilder() = A#4
			A#4: leaf=Leaf#4 b=B#4
			Leaf#4: token=Token passed
			B#4: token=builder aBuilder=builder
			B#4.token() = Token#4
			B#4.aBuilder() = A#5
			A#5: leaf=Leaf#5 b=B#5
			Leaf#5: token=Token passed
			B#5: token=builder aBuilder=builder
			B#5.token() = Token#5
			B#5.aBuilder() = A#6
			A#6: leaf=Leaf#6 b=B#6
			Leaf#6: token=Token passed
			B#6: token=builder aBuilder=builder
			B#6.token() = Token#6
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Root` requires twenty labels as builders, in one order and its reverse, and `Leaf` receives each only if available.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNilForEveryLabel_whenTheMockedTypeRequiresTwentyLabelsInAnotherForm(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.twentyLabelsFixture(reversed: reversed),
			showing: #"""
			walk.show("Root.mock().leaf", Root.mock().leaf)
			"""#,
			printed: #"""
			Root.mock().leaf = Leaf#1
			Leaf#1: token0=nil token1=nil token2=nil token3=nil token4=nil token5=nil token6=nil token7=nil token8=nil token9=nil token10=nil token11=nil token12=nil token13=nil token14=nil token15=nil token16=nil token17=nil token18=nil token19=nil
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Of each layer’s two types, the left requires the layer’s token by value, which hides its builder from the `Reader` beneath,
	/// and the right requires nothing. `Leaf` makes the mock hold both forms of each token.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_hidesEachLabelBeneathItsOwnLayerOnly_whenEachLayerRequiresOneLabelOnOneSide() async throws {
		try await expectReleasedValues(
			of: Self.layersFixture(layerCount: 2),
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: leaf=Leaf#1 left0=Left0#1 right0=Right0#1
			Leaf#1: first=First#1 second=Second#1
			First#1: token0=Token0#1 token1=Token1#1
			Second#1: token0=builder token1=builder
			Second#1.token0() = Token0#2
			Second#1.token1() = Token1#2
			Left0#1: token0=Token0#1 left1=Left1#1 right1=Right1#1
			Left1#1: token1=Token1#1 reader=Reader#1
			Reader#1: token0=nil token1=nil
			Right1#1: reader=Reader#2
			Reader#2: token0=nil token1=builder
			Reader#2.token1() = Token1#3
			Right0#1: left1=Left1#2 right1=Right1#2
			Left1#2: token1=Token1#1 reader=Reader#3
			Reader#3: token0=builder token1=nil
			Reader#3.token0() = Token0#3
			Right1#2: reader=Reader#4
			Reader#4: token0=builder token1=builder
			Reader#4.token0() = Token0#4
			Reader#4.token1() = Token1#4
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Reader` is reached beneath every subset of hidden tokens, and the mock’s code grows with the layers, not with the subsets.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_growsWithTheLayers_whenEachLayerRequiresOneLabelOnOneSide() async throws {
		var lineCounts = [Int]()
		for layerCount in [2, 4, 8] {
			let output = try await executeSafeDIToolTest(
				swiftFileContent: Self.layersFixture(layerCount: layerCount),
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
			let code = try #require(output.generatedFiles?["Root+SafeDIMock.swift"])
			lineCounts.append(code.split(separator: "\n").count)
		}

		// Twice as many more of them add at most twice as many more lines.
		#expect(lineCounts[2] - lineCounts[1] <= 2 * (lineCounts[1] - lineCounts[0]), "\(lineCounts)")
	}

	/// `Feature0` receives `mark`, each feature builds the next, and the last declares `mark` and builds `Feature0` again. The loop is
	/// deeper than the stack of a test’s thread holds recursion for.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachLapItsOwnValue_whenLoopRunsThroughTwoHundredTypes() async throws {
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
			show(Root.mock())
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

	private static func twentyLabelsFixture(reversed: Bool) -> [String] {
		let labels = (0..<20).map { "token\($0)" }
		return [
			releasedValueType(named: "Root", attribute: "generateMock: true", declarations: (reversed ? labels.reversed() : labels).map { "@Received let \($0): Instantiator<Token>" } + ["@Instantiated let leaf: Leaf"]),
			releasedValueType(named: "Leaf", declarations: labels.map { "@Received(onlyIfAvailable: true) let \($0): Token?" }),
			releasedValueType(named: "Token"),
		]
	}

	private static func layersFixture(layerCount: Int) -> [String] {
		let layers = 0..<layerCount
		return [
			releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let left0: Left0", "@Instantiated let right0: Right0"]),
			releasedValueType(named: "Leaf", declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
			releasedValueType(named: "First", declarations: layers.map { "@Received let token\($0): Token\($0)" }),
			releasedValueType(named: "Second", declarations: layers.map { "@Received let token\($0): Instantiator<Token\($0)>" }),
			releasedValueType(named: "Reader", declarations: layers.map { "@Received(onlyIfAvailable: true) let token\($0): Instantiator<Token\($0)>?" }),
		] + layers.flatMap { layer in
			let next = layer == layerCount - 1
				? ["@Instantiated let reader: Reader"]
				: ["@Instantiated let left\(layer + 1): Left\(layer + 1)", "@Instantiated let right\(layer + 1): Right\(layer + 1)"]
			return [
				releasedValueType(named: "Token\(layer)"),
				releasedValueType(named: "Left\(layer)", declarations: ["@Received let token\(layer): Token\(layer)"] + next),
				releasedValueType(named: "Right\(layer)", declarations: next),
			]
		}
	}

	private static func deepCycleFixture(depth: Int) -> [String] {
		[
			releasedValueType(named: "Root", attribute: "isRoot: true, generateMock: true", declarations: ["@Instantiated let mark: Mark", "@Instantiated let feature0Builder: Instantiator<Feature0>"]),
			releasedValueType(named: "Mark"),
			releasedValueType(named: "Feature0", declarations: ["@Received let mark: Mark", "@Instantiated let feature1: Feature1"]),
			releasedValueType(named: "Feature\(depth - 1)", declarations: ["@Instantiated let mark: Mark", "@Instantiated let feature0Builder: Instantiator<Feature0>"]),
		] + (1..<depth - 1).map { releasedValueType(named: "Feature\($0)", declarations: ["@Instantiated let feature\($0 + 1): Feature\($0 + 1)"]) }
	}
}
