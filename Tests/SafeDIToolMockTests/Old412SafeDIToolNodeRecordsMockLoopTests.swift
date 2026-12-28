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

/// An internal mock root whose tree holds a loop of builders, laid out from the node records of its world
/// (`NodeRecords+Loops.swift`): each member's function begins by making again the members its tree receives, a loop the
/// root declares whose members are handed nothing keeps the walk's bytes, a loop at a level below it hands its members
/// the level's configuration (approved difference 16), and the values equal the walk's with an override at every member.
struct Old412SafeDIToolNodeRecordsMockLoopTests: ~Copyable {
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

	/// `D` and `B` build each other, `B` through a `SendableInstantiator`, and `D` builds `C`, which builds `C` and `D` again
	/// and instantiates `token` only if available, which nothing fulfills. The world cannot tell whether a path builds `C`
	/// outside every `@Sendable` function; the layout builds the `C` the root’s `D` reaches in plain builder functions, which
	/// read the override `mock()` takes of `token`, and every other inside `@Sendable` ones, which bind it to `nil`. So
	/// `mock()` takes the override, defaulting to `nil`, and every `C` a plain function builds is handed the token it is set to.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideOfUnavailableDependencyToEveryTypeBuiltOutsideSendableFunction_whenWorldCannotTellWhetherPathBuildsTypeOutsideOne() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.mixedSendableCycleReadingOverrideFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let set = "Root.mock(safeDIOverrides: .init(token: Token(marker: \"set\")))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.mixedSendableCycleReadingOverrideFixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "root's C", expression: "\(set).dBuilder.instantiate().cBuilder.instantiate().token?.marker"),
				DifferentialValueProbe(name: "C's C", expression: "\(set).dBuilder.instantiate().cBuilder.instantiate().cBuilder.instantiate().token?.marker"),
				DifferentialValueProbe(name: "C's D's C", expression: "\(set).dBuilder.instantiate().cBuilder.instantiate().dBuilder.instantiate().cBuilder.instantiate().token?.marker"),
				DifferentialValueProbe(name: "B's C", expression: "\(set).bBuilder.instantiate().dBuilder.instantiate().cBuilder.instantiate().token?.marker"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe root's C
		String "set"
		probe C's C
		String "set"
		probe C's D's C
		String "set"
		probe B's C
		nil

		""")
	}

	/// The graph above, called as a caller written for 2.4.5’s mock, which took no override of `token`, calls it: naming every
	/// override that mock took, in its order. The override of `token` defaults to `nil`, so the call compiles.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesCallWrittenForMockWithoutOverride_whenMockTakesOverrideOfUnavailableDependencyOnlyUncertainVisitNames() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.mixedSendableCycleReadingOverrideFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.mixedSendableCycleReadingOverrideFixture, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe(name: "2.4.5's call", expression: "Root.mock(safeDIOverrides: .init(bBuilder: .init(), dBuilder: .init())).dBuilder.instantiate().cBuilder.instantiate().token?.marker")],
			filesToDelete: &filesToDelete,
		)
		guard let description else { return }
		#expect(description == """
		probe 2.4.5's call
		nil

		""")
	}

	/// As above, with each type of the chain also building `One`: a path leaves the chain at `One` as well as at `Three`, so
	/// the search keeps its types, the component holding `Two` holds more declarations than the world searches exactly
	/// (`MockTreeNamesFromWorld.exactSearchComponentLimit`), so the world refuses to name the root
	/// (`MockTreeNamesFromWorld.Refusal.hiddenOnCycle`), and the root keeps its tree, which the generator no longer builds.
	@Test
	mutating func mock_refusesRootItsWorldDoesNotName_whenComponentTooLargeToSearchHoldsDeclarationOfLabelOnSomePathsToCreator() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(one: Instantiator<One>, three: Instantiator<Three>) {
			        self.one = one
			        self.three = three
			    }
			    @Instantiated let one: Instantiator<One>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"One.swift": """
			public final class Engine {}

			@Instantiable
			public final class One: Instantiable {
			    public init(two: Instantiator<Two>, engine: Engine) {
			        self.two = two
			        self.engine = engine
			    }
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let engine: Engine
			}
			""",
			"Two.swift": """
			@Instantiable
			public final class Two: Instantiable {
			    public init(two: Instantiator<Two>, three: Instantiator<Three>, engine: Toolbox) {
			        self.two = two
			        self.three = three
			        self.engine = engine
			    }
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let engine: Toolbox
			}
			""",
			"Three.swift": """
			@Instantiable
			public final class Three: Instantiable {
			    public init(one: Instantiator<One>, two: Instantiator<Two>, p1: Instantiator<P1>) {
			        self.one = one
			        self.two = two
			        self.p1 = p1
			    }
			    @Instantiated let one: Instantiator<One>
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let p1: Instantiator<P1>
			}
			""",
			"Toolbox.swift": """
			@Instantiable
			public final class Toolbox: Instantiable {
			    public init() {}
			}
			""",
			"P1.swift": """
			@Instantiable
			public final class P1: Instantiable {
			    public init(p2: Instantiator<P2>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p2 = p2
			        self.three = three
			    }
			    @Instantiated let p2: Instantiator<P2>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P2.swift": """
			@Instantiable
			public final class P2: Instantiable {
			    public init(p3: Instantiator<P3>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p3 = p3
			        self.three = three
			    }
			    @Instantiated let p3: Instantiator<P3>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P3.swift": """
			@Instantiable
			public final class P3: Instantiable {
			    public init(p4: Instantiator<P4>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p4 = p4
			        self.three = three
			    }
			    @Instantiated let p4: Instantiator<P4>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P4.swift": """
			@Instantiable
			public final class P4: Instantiable {
			    public init(p5: Instantiator<P5>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p5 = p5
			        self.three = three
			    }
			    @Instantiated let p5: Instantiator<P5>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P5.swift": """
			@Instantiable
			public final class P5: Instantiable {
			    public init(p6: Instantiator<P6>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p6 = p6
			        self.three = three
			    }
			    @Instantiated let p6: Instantiator<P6>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P6.swift": """
			@Instantiable
			public final class P6: Instantiable {
			    public init(p7: Instantiator<P7>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p7 = p7
			        self.three = three
			    }
			    @Instantiated let p7: Instantiator<P7>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P7.swift": """
			@Instantiable
			public final class P7: Instantiable {
			    public init(p8: Instantiator<P8>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p8 = p8
			        self.three = three
			    }
			    @Instantiated let p8: Instantiator<P8>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P8.swift": """
			@Instantiable
			public final class P8: Instantiable {
			    public init(p9: Instantiator<P9>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p9 = p9
			        self.three = three
			    }
			    @Instantiated let p9: Instantiator<P9>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P9.swift": """
			@Instantiable
			public final class P9: Instantiable {
			    public init(three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.three = three
			    }
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
		]
		var messages = [String]()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock keeps tree (treeNames). Please file an issue with this graph."])
	}

	/// `A` and `S` are on a cycle passing no `Sendable` wrapper, in a component that also holds `S`’s cycle through `B`’s
	/// `SendableInstantiator`, and `A` calls `Plug`’s public mock, whose `plugApi` the module fills. The mock root builds `A`
	/// first, outside every `@Sendable` function, and the world cannot tell whether every path builds the call inside one,
	/// which decides the family of the builder it fills: the world refuses to name the root
	/// (`MockTreeNamesFromWorld.Refusal.sendableCycle`).
	@Test
	mutating func mock_refusesRootItsWorldDoesNotName_whenTypeOfMixedSendableCycleCallsPublicMockThatFillsBuilder() async {
		let messages = await errorMessagesOfMixedSendableCycleCallingPublicMock(receivingItems: false)
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock keeps tree (treeNames). Please file an issue with this graph."])
	}

	/// The graph of
	/// `mock_refusesRootItsWorldDoesNotName_whenTypeOfMixedSendableCycleCallsPublicMockThatFillsBuilder`, with `Root` and `B`
	/// receiving `items: Instantiator<Value>`: `B` is built in `S`’s `SendableInstantiator`, so its `@Sendable` builder
	/// function captures `items`. The root’s world does not name its tree, and its world built whole still finds the capture,
	/// which is the error.
	@Test
	mutating func mock_throwsCaptureError_whenRootItsWorldDoesNotNameBecauseTypeOfMixedSendableCycleCallsPublicMockThatFillsBuilder() async {
		let messages = await errorMessagesOfMixedSendableCycleCallingPublicMock(receivingItems: true)
		#expect(messages == ["@Received property `items: Instantiator<Value>` cannot be received inside a `@Sendable` function in chain: Root -> S -> B. SafeDI builds `sBuilder: Instantiator<S>` on `Root` in a `@Sendable` function (a `@Sendable` builder function in the tree of `S` builds it again), which cannot capture `items: Instantiator<Value>`, which the tree of `Root` receives from outside it, because `Instantiator<Value>` is not `Sendable`. Declare `items` as `SendableInstantiator<Value>` where it is declared and where it is received as `Instantiator<Value>` to fix. `SendableInstantiator<Value>` builds `Value` in a `@Sendable` function, so what the tree of `Value` receives from outside that function must be `Sendable` too."])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The fixtures of the value cells: a loop at a level below the root, and one at the root with a configured member.
	private static let valueFixtures: [String: [String: String]] = [
		"rootTypeIsMember": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: Instantiator<B>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>?, cBuilder: Instantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?
			    @Instantiated public let cBuilder: Instantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>

			    public var marker = "built"
			}
			""",
		],
		"rootTypeIsMemberBuiltAfterItsMate": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: Instantiator<B>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>?, cBuilder: Instantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?
			    @Instantiated public let cBuilder: Instantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: Instantiator<B>
			    @Instantiated public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"sendableRootTypeIsMemberBuiltAfterItsMate": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>?, cBuilder: SendableInstantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?
			    @Instantiated public let cBuilder: SendableInstantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"sendableMemberBuiltAfterItsMateBeneathRoot": [
			"A.swift": """
			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"R.swift": """
			@Instantiable(generateMock: true)
			public struct R: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>?, cBuilder: SendableInstantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?
			    @Instantiated public let cBuilder: SendableInstantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"sendableMembersAtRootAndAtLevelOfAnotherType": [
			"L.swift": """
			@Instantiable
			public struct L: Instantiable, Marked, Sendable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"R.swift": """
			@Instantiable(generateMock: true)
			public struct R: Instantiable, Marked {
			    public init(level: L, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.level = level
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let level: L
			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct A: Instantiable, Marked, Sendable {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked, Sendable {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"sendableMateBuiltAfterMemberAtRoot": [
			"A.swift": """
			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"R.swift": """
			@Instantiable(generateMock: true)
			public struct R: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>?, cBuilder: SendableInstantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?
			    @Instantiated public let cBuilder: SendableInstantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"leftOutAtLevelOnCycle": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked {
			    public init(holderBuilder: Instantiator<Holder>, bBuilder: Instantiator<B>?) {
			        self.holderBuilder = holderBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let holderBuilder: Instantiator<Holder>
			    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Holder: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>

			    public var marker = "built"
			}
			""",
		],
		"sendableLevelOnCycle": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked, Sendable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked, Sendable {
			    public init(bBuilder: SendableInstantiator<B>?) {
			        self.bBuilder = bBuilder
			    }

			    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?

			    public var marker = "built"
			}
			""",
		],
		"selfAtLevelOnCycle": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>?) {
			        self.bBuilder = bBuilder
			        self.cBuilder = cBuilder
			    }

			    @Instantiated public let bBuilder: Instantiator<B>
			    @Received(onlyIfAvailable: true) public let cBuilder: Instantiator<C>?

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }

			    @Instantiated public let cBuilder: Instantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"cycle": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct Screen: Instantiable, Marked {
			    public init(stepBuilder: Instantiator<Step>, detail: Detail) {
			        self.stepBuilder = stepBuilder
			        self.detail = detail
			    }

			    @Instantiated public let stepBuilder: Instantiator<Step>
			    @Instantiated public let detail: Detail

			    public var marker = "built"
			}

			@Instantiable
			public struct Detail: Instantiable, Marked {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Received public let screenBuilder: Instantiator<Screen>

			    public var marker = "built"
			}

			@Instantiable
			public struct Step: Instantiable, Marked {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated public let screenBuilder: Instantiator<Screen>

			    public var marker = "built"
			}
			""",
		],
		"level": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated public let holder: Holder
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct Holder: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.cBuilder = cBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>
			    @Instantiated public let cBuilder: Instantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			    }

			    @Received public let bBuilder: Instantiator<B>
			    @Instantiated public let leaf: Leaf

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>
			    @Received public let cBuilder: Instantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Leaf: Instantiable, Marked {
			    public init() {}

			    public var marker = "built"
			}
			""",
		],
		"sendableLevel": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated public let holder: Holder
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct Holder: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.cBuilder = cBuilder
			    }

			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let cBuilder: SendableInstantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>, leaf: Leaf) {
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			    }

			    @Received public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let leaf: Leaf

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>, cBuilder: SendableInstantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received public let aBuilder: SendableInstantiator<A>
			    @Received public let cBuilder: SendableInstantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Leaf: Instantiable, Marked {
			    public init() {}

			    public var marker = "built"
			}
			""",
		],
		"root": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			    }

			    @Received public let bBuilder: Instantiator<B>
			    @Instantiated public let leaf: Leaf

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Leaf: Instantiable, Marked {
			    public init() {}

			    public var marker = "built"
			}
			""",
		],
		"twoLevels": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(holder: Holder, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.holder = holder
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let holder: Holder
			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>
			}

			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			    }

			    @Received public let bBuilder: Instantiator<B>
			    @Instantiated public let leaf: Leaf

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Leaf: Instantiable, Marked {
			    public init() {}

			    public var marker = "built"
			}
			""",
		],
		"twoTypes": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(first: First, second: Second) {
			        self.first = first
			        self.second = second
			    }

			    @Instantiated public let first: First
			    @Instantiated public let second: Second
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct First: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>
			}

			@Instantiable
			public struct Second: Instantiable {
			    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: Instantiator<B>
			    @Instantiated public let aBuilder: Instantiator<A>
			}

			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			    }

			    @Received public let bBuilder: Instantiator<B>
			    @Instantiated public let leaf: Leaf

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Leaf: Instantiable, Marked {
			    public init() {}

			    public var marker = "built"
			}
			""",
		],
	]

	/// What each value cell evaluates, and the markers its overrides set.
	private static let valueProbes: [String: (probes: [DifferentialValueProbe], markers: [String])] = [
		"rootTypeIsMember": (
			[
				DifferentialValueProbe(name: "nothing overridden, the level's member", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(aBuilder: $0, bBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again beside it", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again beside it", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(aBuilder: $0, bBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again, its level, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again, its level, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(aBuilder: $0, bBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again by the member, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again by the member, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(aBuilder: $0, bBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again, lap 3", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again, lap 3", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(aBuilder: $0, bBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			["b", "c", "cA"],
		),
		"rootTypeIsMemberBuiltAfterItsMate": (
			[
				DifferentialValueProbe(name: "nothing overridden, the level's member", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again beside it", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again beside it", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again, its level, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again, its level, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again by the member, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again by the member, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again, lap 3", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again, lap 3", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			["b", "c", "cA"],
		),
		"sendableMemberBuiltAfterItsMateBeneathRoot": (
			[
				DifferentialValueProbe(name: "nothing overridden, the member", expression: "R.mock().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the level's member", expression: "R.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again beside it", expression: "R.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again beside it", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again by the member, lap 2", expression: "R.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again by the member, lap 2", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the level's member, lap 2", expression: "R.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member, lap 2", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			["b", "c", "cA", "rA"],
		),
		"sendableMembersAtRootAndAtLevelOfAnotherType": (
			[
				DifferentialValueProbe(name: "nothing overridden, the level's member", expression: "R.mock().level.aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "level overridden, the level's member", expression: "R.mock(safeDIOverrides: .init(level: .init(aBuilder: { marked(A(bBuilder: $0), \"lA\") }, bBuilder: { marked(B(aBuilder: $0), \"lB\") }))).level.aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "level overridden, the level's member, lap 2", expression: "R.mock(safeDIOverrides: .init(level: .init(aBuilder: { marked(A(bBuilder: $0), \"lA\") }, bBuilder: { marked(B(aBuilder: $0), \"lB\") }))).level.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "root overridden, the root's member", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: { marked(B(aBuilder: $0), \"rB\") })).aBuilder.instantiate().bBuilder.instantiate()"),
			],
			["lA", "lB", "rA", "rB"],
		),
		"sendableMateBuiltAfterMemberAtRoot": (
			[
				DifferentialValueProbe(name: "nothing overridden, the mate the member receives", expression: "R.mock().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "mate overridden, the mate the member receives", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") })).bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "mate overridden, the mate", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") })).aBuilder.instantiate()"),
				DifferentialValueProbe(name: "mate overridden, the member made again, lap 2", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") })).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "mate overridden, the level's mate", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") })).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			["rA"],
		),
		"sendableRootTypeIsMemberBuiltAfterItsMate": (
			[
				DifferentialValueProbe(name: "nothing overridden, the level's member", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again beside it", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again beside it", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again, its level, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again, its level, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again by the member, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again by the member, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again, lap 3", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again, lap 3", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			["b", "c", "cA"],
		),
		"leftOutAtLevelOnCycle": (
			[
				DifferentialValueProbe(name: "all overridden, the level", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the left-out member", expression: "A.mock().holderBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the left-out member", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the left-out member's received builder", expression: "A.mock().holderBuilder.instantiate().aBuilder.instantiate().bBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the left-out member's received builder", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate().aBuilder.instantiate().bBuilder?.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the left-out member made again, lap 2", expression: "A.mock().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the left-out member made again, lap 2", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the left-out member made again, its level", expression: "A.mock().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the left-out member made again, its level", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate()"),
			],
			["holder", "holderB"],
		),
		"sendableLevelOnCycle": (
			[
				DifferentialValueProbe("A.mock().aBuilder.instantiate().bBuilder.instantiate().bBuilder?.instantiate()"),
				DifferentialValueProbe(name: "b overridden at the root, its received builder", expression: "A.mock(safeDIOverrides: .init(bBuilder: { marked(B(bBuilder: $0), \"b\") })).bBuilder.instantiate().bBuilder?.instantiate()"),
				DifferentialValueProbe(name: "b overridden at the root, lap 1", expression: "A.mock(safeDIOverrides: .init(bBuilder: { marked(B(bBuilder: $0), \"b\") })).aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "b overridden at the level, lap 1", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: { marked(B(bBuilder: $0), \"levelB\") }))).aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "b overridden at the level, its received builder", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: { marked(B(bBuilder: $0), \"levelB\") }))).aBuilder.instantiate().bBuilder.instantiate().bBuilder?.instantiate()"),
				DifferentialValueProbe(name: "b overridden at the level, lap 2", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: { marked(B(bBuilder: $0), \"levelB\") }))).aBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "the level overridden, lap 2", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init({ marked(A(aBuilder: $0, bBuilder: $1), \"a\") }))).aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 1", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: { marked(B(bBuilder: $0), \"levelB\") }, { marked(A(aBuilder: $0, bBuilder: $1), \"a\") }), bBuilder: { marked(B(bBuilder: $0), \"b\") })).aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: { marked(B(bBuilder: $0), \"levelB\") }, { marked(A(aBuilder: $0, bBuilder: $1), \"a\") }), bBuilder: { marked(B(bBuilder: $0), \"b\") })).aBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			["a", "b", "levelB"],
		),
		"selfAtLevelOnCycle": (
			[
				DifferentialValueProbe("A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder?.instantiate()"),
				DifferentialValueProbe(name: "c overridden, rebound by itself", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init({ marked(C(aBuilder: $0), \"c\") })))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder?.instantiate()"),
				DifferentialValueProbe(name: "b overridden, rebound by itself", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init({ marked(B(cBuilder: $0), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, rebound by itself", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init({ marked(C(aBuilder: $0), \"c\") }), { marked(B(cBuilder: $0), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder?.instantiate()"),
				DifferentialValueProbe("A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "c overridden, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init({ marked(C(aBuilder: $0), \"c\") })))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "b overridden, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init({ marked(B(cBuilder: $0), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init({ marked(C(aBuilder: $0), \"c\") }), { marked(B(cBuilder: $0), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "b overridden, .bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init({ marked(B(cBuilder: $0), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			["b", "c"],
		),
		"cycle": (
			[
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().detail"),
				DifferentialValueProbe(name: "detail overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(detail: { marked(Detail(screenBuilder: $0), \"detail\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().detail"),
				DifferentialValueProbe(name: "stepBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(stepBuilder: .init({ marked(Step(screenBuilder: $0), \"stepBuilder\") })))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().detail"),
				DifferentialValueProbe(name: "screenBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init({ marked(Screen(stepBuilder: $0, detail: $1), \"screenBuilder\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().detail"),
				DifferentialValueProbe(name: "all overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(stepBuilder: .init({ marked(Step(screenBuilder: $0), \"stepBuilder\") }), detail: { marked(Detail(screenBuilder: $0), \"detail\") }, { marked(Screen(stepBuilder: $0, detail: $1), \"screenBuilder\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().detail"),
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate()"),
				DifferentialValueProbe(name: "detail overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(detail: { marked(Detail(screenBuilder: $0), \"detail\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate()"),
				DifferentialValueProbe(name: "stepBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(stepBuilder: .init({ marked(Step(screenBuilder: $0), \"stepBuilder\") })))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate()"),
				DifferentialValueProbe(name: "screenBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init({ marked(Screen(stepBuilder: $0, detail: $1), \"screenBuilder\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(stepBuilder: .init({ marked(Step(screenBuilder: $0), \"stepBuilder\") }), detail: { marked(Detail(screenBuilder: $0), \"detail\") }, { marked(Screen(stepBuilder: $0, detail: $1), \"screenBuilder\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate()"),
			],
			["detail", "stepBuilder", "screenBuilder"],
		),
		"level": (
			[
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaf overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaf overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "leaf overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "all overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
			],
			["leaf", "aBuilder", "bBuilder", "cBuilder"],
		),
		"sendableLevel": (
			[
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaf overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaf overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "leaf overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "all overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
			],
			["leaf", "aBuilder", "bBuilder", "cBuilder"],
		),
		"root": (
			[
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaf overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(bBuilder: { marked(B(aBuilder: $0), \"bBuilder\") })).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0), \"bBuilder\") })).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "leaf overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }))).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }))).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(bBuilder: { marked(B(aBuilder: $0), \"bBuilder\") })).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0), \"bBuilder\") })).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
			],
			["leaf", "aBuilder", "bBuilder"],
		),
		"twoLevels": (
			[
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "holder overridden, .holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "root overridden, .holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "both overridden, .holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }), aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "holder overridden, .holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "root overridden, .holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "both overridden, .holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }), aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "holder overridden, .aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "root overridden, .aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "both overridden, .aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }), aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "holder overridden, .bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }))).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "root overridden, .bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "both overridden, .bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }), aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
			],
			["holderLeaf", "holderA", "holderB", "rootLeaf", "rootA", "rootB"],
		),
		"twoTypes": (
			[
				DifferentialValueProbe("Root.mock().first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "first overridden, .first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }))).first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "second overridden, .first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "both overridden, .first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }), second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "first overridden, .first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }))).first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "second overridden, .first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "both overridden, .first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }), second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe("Root.mock().second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "first overridden, .second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }))).second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "second overridden, .second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "both overridden, .second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }), second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "first overridden, .second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }))).second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "second overridden, .second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "both overridden, .second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }), second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
			],
			["firstLeaf", "firstA", "firstB", "secondLeaf", "secondA", "secondB"],
		),
	]

	/// `Host` builds `T1`, which builds `T0`; `T0` and `T5` receive each other's `SendableInstantiator`, and `T5` builds
	/// itself, so `mock()` promotes `t5Builder` and builds it at the root, on a cycle of the mock.
	private static let sendableLoopWhosePromotedMemberIsOnCycle = [
		"Host.swift": """
		@Instantiable(generateMock: true)
		public final class Host: Instantiable {
		    public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		    @Instantiated public let t1Builder: Instantiator<T1>
		}
		""",
		"T0.swift": """
		@Instantiable
		public final class T0: Instantiable, @unchecked Sendable {
		    public init(t5Builder: SendableInstantiator<T5>) { self.t5Builder = t5Builder; marker = "built" }
		    public init(t5Builder: SendableInstantiator<T5>, marker: String) { self.t5Builder = t5Builder; self.marker = marker }
		    @Received public let t5Builder: SendableInstantiator<T5>
		    public let marker: String
		}
		""",
		"T1.swift": """
		@Instantiable
		public final class T1: Instantiable {
		    public init(t0Builder: SendableInstantiator<T0>) { self.t0Builder = t0Builder }
		    @Instantiated public let t0Builder: SendableInstantiator<T0>
		}
		""",
		"T5.swift": """
		@Instantiable
		public final class T5: Instantiable, @unchecked Sendable {
		    public init(t5Builder: Instantiator<T5>, t0Builder: SendableInstantiator<T0>) { self.t5Builder = t5Builder; self.t0Builder = t0Builder; marker = "built" }
		    public init(t5Builder: Instantiator<T5>, t0Builder: SendableInstantiator<T0>, marker: String) { self.t5Builder = t5Builder; self.t0Builder = t0Builder; self.marker = marker }
		    @Instantiated public let t5Builder: Instantiator<T5>
		    @Received public let t0Builder: SendableInstantiator<T0>
		    public let marker: String
		}
		""",
	]

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func loopMembersFoundByWalkingParents(fixture: [String], filesToDelete: inout [URL]) async throws -> Int {
		let workTotals = GenerationWorkTotals()
		_ = try await layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
		var found = 0
		for counted in workTotals.recorded where counted.step == .findingMockLoopMembers {
			found += counted.elementCount
		}
		return found
	}

	private static func layingOutMockRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await body(&filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}

	/// The message of each error generating the mixed `Sendable` cycle of
	/// `mock_refusesRootItsWorldDoesNotName_whenTypeOfMixedSendableCycleCallsPublicMockThatFillsBuilder`, after its location,
	/// with `Root` and `B` receiving `items: Instantiator<Value>` where `receivingItems` holds.
	private mutating func errorMessagesOfMixedSendableCycleCallingPublicMock(receivingItems: Bool) async -> [String] {
		let rootItems = receivingItems ? (parameter: ", items: Instantiator<Value>", assignment: "\n        self.items = items", declaration: "\n    @Received let items: Instantiator<Value>") : (parameter: "", assignment: "", declaration: "")
		let modules = [
			ModuleFixture(name: "Lib", packageName: "Lib", swiftFileContentByFilePath: [
				"LibTypes.swift": """
				import SafeDI

				public protocol PlugApi: Sendable {}

				@Instantiable(generateMock: .public)
				public final class Plug: Instantiable, Sendable {
				    init(plugApi: any PlugApi) {
				        self.plugApi = plugApi
				    }

				    @Instantiated let plugApi: any PlugApi
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Lib
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [PlugApi.self])
				public final class PlugImpl: Instantiable, PlugApi, Sendable {
				    public init() {}
				}

				@Instantiable
				public final class Value: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(aBuilder: Instantiator<A>, sBuilder: Instantiator<S>\(rootItems.parameter)) {
				        self.aBuilder = aBuilder
				        self.sBuilder = sBuilder\(rootItems.assignment)
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let sBuilder: Instantiator<S>\(rootItems.declaration)
				}

				@Instantiable
				public final class A: Instantiable {
				    public init(sBuilder: Instantiator<S>, plug: Plug) {
				        self.sBuilder = sBuilder
				        self.plug = plug
				    }

				    @Instantiated let sBuilder: Instantiator<S>
				    @Instantiated let plug: Plug
				}

				@Instantiable
				public final class S: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: SendableInstantiator<B>) {
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let bBuilder: SendableInstantiator<B>
				}

				@Instantiable
				public final class B: Instantiable {
				    public init(sBuilder: Instantiator<S>\(rootItems.parameter)) {
				        self.sBuilder = sBuilder\(rootItems.assignment)
				    }

				    @Instantiated let sBuilder: Instantiator<S>\(rootItems.declaration)
				}
				""",
			], dependencies: ["Lib"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
			return []
		} catch {
			return "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
	}

	/// The graph of a type `A` and a type `S` on a cycle passing no `Sendable` wrapper, beside `S`'s cycle through `B`'s
	/// `SendableInstantiator`, where `A` instantiates only if available a `Token` nothing fulfills. The mock root builds the
	/// types named in `rootChildren`, in that order, and `S` builds a chain of `chainLength` types whose last builds `A`.
	private static func mixedSendableCycleFixture(rootChildren: [String], chainLength: Int = 0) -> [String: String] {
		func builder(_ type: String) -> String {
			let label = type.prefix(1).lowercased() + type.dropFirst() + "Builder"
			let wrapper = type == "B" ? "SendableInstantiator" : "Instantiator"
			return "\(label): \(wrapper)<\(type)>"
		}
		func declaration(_ type: String, generateMock: Bool = false, children: [String], extraParameters: [String] = [], extraDeclarations: [String] = []) -> String {
			let parameters = (children.map(builder) + extraParameters).joined(separator: ", ")
			let assignments = (children.map { builder($0).components(separatedBy: ":")[0] } + extraParameters.map { $0.components(separatedBy: ":")[0] })
				.map { "        self.\($0) = \($0)" }
				.joined(separator: "\n")
			let properties = (children.map { "    @Instantiated let \(builder($0))" } + extraDeclarations).joined(separator: "\n")
			return """
			@Instantiable\(generateMock ? "(generateMock: true)" : "")
			public final class \(type): Instantiable {
			    public init(\(parameters)) {
			\(assignments)
			    }
			\(properties)
			}
			"""
		}
		let chain = (0..<chainLength).map { "C\($0 + 1)" }
		var fixture = [
			"Token.swift": "public final class Token {}",
			"Root.swift": declaration("Root", generateMock: true, children: rootChildren),
			"A.swift": declaration("A", children: ["S"], extraParameters: ["token: Token?"], extraDeclarations: ["    @Instantiated(onlyIfAvailable: true) let token: Token?"]),
			"S.swift": declaration("S", children: ["A", "B"] + chain.prefix(1)),
			"B.swift": declaration("B", children: ["S"]),
		]
		for (index, type) in chain.enumerated() {
			fixture["\(type).swift"] = declaration(type, children: [index + 1 < chain.count ? chain[index + 1] : "A"])
		}
		return fixture
	}

	private static func permutations(of elements: [String]) -> [[String]] {
		guard elements.count > 1 else { return [elements] }
		var result = [[String]]()
		for (index, element) in elements.enumerated() {
			var rest = elements
			rest.remove(at: index)
			for tail in permutations(of: rest) {
				result.append([element] + tail)
			}
		}
		return result
	}

	/// The graph of `mock_handsOverrideOfUnavailableDependencyToEveryTypeBuiltOutsideSendableFunction_whenWorldCannotTellWhetherPathBuildsTypeOutsideOne`,
	/// whose `Token` carries a marker.
	private static let mixedSendableCycleReadingOverrideFixture = [
		"Token.swift": """
		public final class Token {
		    public init(marker: String) { self.marker = marker }
		    public let marker: String
		}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(bBuilder: Instantiator<B>, dBuilder: Instantiator<D>) { self.bBuilder = bBuilder; self.dBuilder = dBuilder; }
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let dBuilder: Instantiator<D>
		}
		""",
		"A.swift": """
		@Instantiable
		public final class A: Instantiable {
		    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder; }
		    @Instantiated let bBuilder: Instantiator<B>
		}
		""",
		"B.swift": """
		@Instantiable
		public final class B: Instantiable {
		    public init(dBuilder: SendableInstantiator<D>) { self.dBuilder = dBuilder; }
		    @Instantiated let dBuilder: SendableInstantiator<D>
		}
		""",
		"C.swift": """
		@Instantiable
		public final class C: Instantiable {
		    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, dBuilder: Instantiator<D>, token: Token?) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; self.cBuilder = cBuilder; self.dBuilder = dBuilder; self.token = token; }
		    @Instantiated let aBuilder: Instantiator<A>
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let cBuilder: Instantiator<C>
		    @Instantiated let dBuilder: Instantiator<D>
		    @Instantiated(onlyIfAvailable: true) let token: Token?
		}
		""",
		"D.swift": """
		@Instantiable
		public final class D: Instantiable {
		    public init(bBuilder: SendableInstantiator<B>, cBuilder: Instantiator<C>) { self.bBuilder = bBuilder; self.cBuilder = cBuilder; }
		    @Instantiated let bBuilder: SendableInstantiator<B>
		    @Instantiated let cBuilder: Instantiator<C>
		}
		""",
	]

	/// The graph of `mock_readsOverrideOnlyOutsideSendableFunctions_whenRootBuildsTypeThatFunctionDecoratedForItsCallsBuildsToo`.
	private static let rootBuildsTypeLayoutBuildsInSendableFunctionFixture = [
		"Token.swift": """
		public final class Token {}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; self.cBuilder = cBuilder; }
		    @Instantiated let aBuilder: Instantiator<A>
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let cBuilder: Instantiator<C>
		}
		""",
		"A.swift": """
		@Instantiable
		public final class A: Instantiable {
		    public init(eBuilder: Instantiator<E>) { self.eBuilder = eBuilder; }
		    @Instantiated let eBuilder: Instantiator<E>
		}
		""",
		"B.swift": """
		@Instantiable
		public final class B: Instantiable {
		    public init(token: Token?) { self.token = token; }
		    @Instantiated(onlyIfAvailable: true) let token: Token?
		}
		""",
		"C.swift": """
		@Instantiable
		public final class C: Instantiable {
		    public init(aBuilder: Instantiator<A>, dBuilder: Instantiator<D>) { self.aBuilder = aBuilder; self.dBuilder = dBuilder; }
		    @Instantiated let aBuilder: Instantiator<A>
		    @Instantiated let dBuilder: Instantiator<D>
		}
		""",
		"D.swift": """
		@Instantiable
		public final class D: Instantiable {
		    public init(bBuilder: Instantiator<B>, eBuilder: SendableInstantiator<E>) { self.bBuilder = bBuilder; self.eBuilder = eBuilder; }
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let eBuilder: SendableInstantiator<E>
		}
		""",
		"E.swift": """
		@Instantiable
		public final class E: Instantiable {
		    public init(bBuilder: SendableInstantiator<B>, cBuilder: Instantiator<C>) { self.bBuilder = bBuilder; self.cBuilder = cBuilder; }
		    @Instantiated let bBuilder: SendableInstantiator<B>
		    @Instantiated let cBuilder: Instantiator<C>
		}
		""",
	]

	/// The graph of
	/// `mock_readsOverrideOnlyOutsideSendableFunctions_whenRootBuildsTypeThatFunctionDecoratedForItsCallsBuildsTooBeforeCycle`.
	private static var rootBuildsTypeBeforeCycleLayoutBuildsInSendableFunctionFixture: [String: String] {
		var fixture = rootBuildsTypeLayoutBuildsInSendableFunctionFixture
		fixture["Root.swift"] = """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(cBuilder: Instantiator<C>, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) { self.cBuilder = cBuilder; self.bBuilder = bBuilder; self.aBuilder = aBuilder; }
		    @Instantiated let cBuilder: Instantiator<C>
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let aBuilder: Instantiator<A>
		}
		"""
		return fixture
	}

	/// The graph of
	/// `mock_readsOverrideOnlyOutsideSendableFunctions_whenRootReachesTypeOutsideSendableFunctionsBeforeCycleBuildsItInside`.
	private static let typeRootReachesOutsideSendableFunctionFirstFixture = [
		"Token.swift": """
		public final class Token {}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(dBuilder: Instantiator<D>, bBuilder: Instantiator<B>) { self.dBuilder = dBuilder; self.bBuilder = bBuilder; }
		    @Instantiated let dBuilder: Instantiator<D>
		    @Instantiated let bBuilder: Instantiator<B>
		}
		""",
		"A.swift": """
		@Instantiable
		public final class A: Instantiable {
		    public init(token: Token?) { self.token = token; }
		    @Instantiated(onlyIfAvailable: true) let token: Token?
		}
		""",
		"B.swift": """
		@Instantiable
		public final class B: Instantiable {
		    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: SendableInstantiator<C>, eBuilder: SendableInstantiator<E>) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; self.cBuilder = cBuilder; self.eBuilder = eBuilder; }
		    @Instantiated let aBuilder: Instantiator<A>
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let cBuilder: SendableInstantiator<C>
		    @Instantiated let eBuilder: SendableInstantiator<E>
		}
		""",
		"C.swift": """
		@Instantiable
		public final class C: Instantiable {
		    public init(bBuilder: SendableInstantiator<B>, eBuilder: Instantiator<E>) { self.bBuilder = bBuilder; self.eBuilder = eBuilder; }
		    @Instantiated let bBuilder: SendableInstantiator<B>
		    @Instantiated let eBuilder: Instantiator<E>
		}
		""",
		"D.swift": """
		@Instantiable
		public final class D: Instantiable {
		    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; self.cBuilder = cBuilder; }
		    @Instantiated let aBuilder: Instantiator<A>
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let cBuilder: Instantiator<C>
		}
		""",
		"E.swift": """
		@Instantiable
		public final class E: Instantiable {
		    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder; }
		    @Instantiated let bBuilder: Instantiator<B>
		}
		""",
	]
}
