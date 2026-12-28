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

/// An internal mock root whose children receive one label as two types, laid out from the node records of its world
/// (`NodeRecords+MockOverrideNotParentField.swift`). `mock()` binds each value under a name that carries its type, and
/// the function of each node that receives the label binds it again under the label, from the name of its type.
struct Old412SafeDIToolNodeRecordsMockOverrideNotParentFieldTests: ~Copyable {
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

	/// Where a type that receives a label named apart only if available is built.
	enum ReceivePlace: CaseIterable {
		/// It reads the form `mock()` names apart, and nothing pins the label.
		case readsName
		/// A required receive beneath it pins the label, and it is built beside no declaration of the label: `nil`.
		case pinnedBesideNoDeclaration
		/// A required receive beneath it pins the label, and the root builds it after the child it promotes for the form
		/// it reads, which it is handed, as the walk hands it a sibling built before it.
		case pinnedBesidePromotedChild
	}

	/// Which places of a type that receives a label named apart only if available a required receive above pins.
	enum PinnedPlace: CaseIterable {
		/// Its only place.
		case everyPlace
		/// One of its two places, which one function builds.
		case onePlaceOfTwo
		/// One of its two places, each built where it is read, by no function of its own.
		case onePlaceOfTwoBuiltInPlace
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `fixture` with a root that builds `Upper` in the second child’s place: `Upper` requires `thing` as the value and
	/// builds `Lower`, which receives `thing` only if available as an `Instantiator`.
	private static let fixtureOfReceivePinnedFromAbove: [String: String] = fixture.merging([
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, upper: Upper) {
		        self.leaf = leaf
		        self.upper = upper
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let upper: Upper
		    public var marker = "built"
		}
		""",
		"Upper.swift": """
		@Instantiable
		public final class Upper: Instantiable, Marked {
		    public init(thing: Thing, lower: Lower) {
		        self.thing = thing
		        self.lower = lower
		    }

		    @Received let thing: Thing
		    @Instantiated let lower: Lower
		    public var marker = "built"
		}
		""",
		"Lower.swift": """
		@Instantiable
		public final class Lower: Instantiable, Marked {
		    public init(thing: Instantiator<Thing>?) {
		        self.thing = thing
		    }

		    @Received(onlyIfAvailable: true) let thing: Instantiator<Thing>?
		    public var marker = "built"
		}
		""",
	]) { $1 }

	/// `fixtureOfReceivePinnedFromAbove` with a root that builds `Lower` itself too, beneath no required receive of the
	/// label, and a `Lower` that builds a child, so that one function builds it in both places.
	private static let fixtureOfReceivePinnedFromAboveInOnePlace: [String: String] = fixtureOfReceivePinnedFromAbove.merging([
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, upper: Upper, lower: Lower) {
		        self.leaf = leaf
		        self.upper = upper
		        self.lower = lower
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let upper: Upper
		    @Instantiated let lower: Lower
		    public var marker = "built"
		}
		""",
		"Lower.swift": """
		@Instantiable
		public final class Lower: Instantiable, Marked {
		    public init(thing: Instantiator<Thing>?, tail: Tail) {
		        self.thing = thing
		        self.tail = tail
		    }

		    @Received(onlyIfAvailable: true) let thing: Instantiator<Thing>?
		    @Instantiated let tail: Tail
		    public var marker = "built"
		}
		""",
		"Tail.swift": """
		@Instantiable
		public final class Tail: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
	]) { $1 }

	/// `fixture` with a root that builds `Third` in the second child’s place: `Third` receives `thing` only if available
	/// as the value and builds `First`, which requires the value.
	private static let fixtureOfReceiveOnlyIfAvailable: [String: String] = fixture.merging([
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, third: Third) {
		        self.leaf = leaf
		        self.third = third
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let third: Third
		    public var marker = "built"
		}
		""",
		"Third.swift": """
		@Instantiable
		public final class Third: Instantiable, Marked {
		    public init(thing: Thing?, first: First) {
		        self.thing = thing
		        self.first = first
		    }

		    @Received(onlyIfAvailable: true) let thing: Thing?
		    @Instantiated let first: First
		    public var marker = "built"
		}
		""",
	]) { $1 }

	/// `fixtureOfReceiveOnlyIfAvailable` with a `Third` that receives `thing` only if available as an `Instantiator`,
	/// which `First`’s required receive of the value beneath it pins, built by `Holder`, which the root builds.
	private static let fixtureOfReceivePinnedWhereverBuilt: [String: String] = fixtureOfReceiveOnlyIfAvailable.merging([
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, holder: Holder) {
		        self.leaf = leaf
		        self.holder = holder
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let holder: Holder
		    public var marker = "built"
		}
		""",
		"Holder.swift": """
		@Instantiable
		public final class Holder: Instantiable, Marked {
		    public init(third: Third) {
		        self.third = third
		    }

		    @Instantiated let third: Third
		    public var marker = "built"
		}
		""",
		"Third.swift": """
		@Instantiable
		public final class Third: Instantiable, Marked {
		    public init(thing: Instantiator<Thing>?, first: First) {
		        self.thing = thing
		        self.first = first
		    }

		    @Received(onlyIfAvailable: true) let thing: Instantiator<Thing>?
		    @Instantiated let first: First
		    public var marker = "built"
		}
		""",
	]) { $1 }

	/// A root whose leaf builds two children that each receive `thing`, one as a value and one as an `Instantiator`, so
	/// `mock()` names the two apart. The root also builds the second child through an `Instantiator`. Each class carries
	/// a marker an override’s closure sets.
	private static let fixture: [String: String] = [
		"Marked.swift": """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, secondBuilder: Instantiator<Second>) {
		        self.leaf = leaf
		        self.secondBuilder = secondBuilder
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let secondBuilder: Instantiator<Second>
		    public var marker = "built"
		}
		""",
		"Leaf.swift": """
		@Instantiable
		public final class Leaf: Instantiable, Marked {
		    public init(first: First, second: Second) {
		        self.first = first
		        self.second = second
		    }

		    @Instantiated let first: First
		    @Instantiated let second: Second
		    public var marker = "built"
		}
		""",
		"First.swift": """
		@Instantiable
		public final class First: Instantiable, Marked {
		    public init(thing: Thing) {
		        self.thing = thing
		    }

		    @Received let thing: Thing
		    public var marker = "built"
		}
		""",
		"Second.swift": """
		@Instantiable
		public final class Second: Instantiable, Marked {
		    public init(thing: Instantiator<Thing>) {
		        self.thing = thing
		    }

		    @Received let thing: Instantiator<Thing>
		    public var marker = "built"
		}
		""",
		"Thing.swift": """
		@Instantiable
		public final class Thing: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
	]

	/// The files that make `fixture` a root that also builds `Inner`, which builds a `thing` of a third type for its child.
	private static let fixtureOfLabelBuiltBelowRoot: [String: String] = [
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, inner: Inner) {
		        self.leaf = leaf
		        self.inner = inner
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let inner: Inner
		    public var marker = "built"
		}
		""",
		"Inner.swift": """
		@Instantiable
		public final class Inner: Instantiable, Marked {
		    public init(thing: Other, user: User) {
		        self.thing = thing
		        self.user = user
		    }

		    @Instantiated let thing: Other
		    @Instantiated let user: User
		    public var marker = "built"
		}
		""",
		"Other.swift": """
		@Instantiable
		public final class Other: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
		"User.swift": """
		@Instantiable
		public final class User: Instantiable, Marked {
		    public init(thing: Other) {
		        self.thing = thing
		    }

		    @Received let thing: Other
		    public var marker = "built"
		}
		""",
	]

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToOwnChildsReceiveOnlyIfAvailable_whenMockedTypesOwnRequiredReceivePinsLabelAsAnotherType() async throws {
		// A deliberate difference from 2.4.5, by the rule on the mocked type’s own required receives in
		// `.claude/rules/mock-root-promotion.md`: `Root` receives `value` as a `Holder` (its rename `renamed`), so for
		// anything `Root` builds the nearest declaration of `value` is a `Holder`, and `Reader`'s `value: Token?` has
		// nothing to read: the mocked type's own required receive of the label as another type pins it, and the mock
		// passes `nil` in either declaration order. 2.4.5 passes `value_Token` where the rename is declared first and
		// `nil` where `reader` is, an answer that depends on declaration order. Production refuses this graph:
		// `Keeper`, in the tree of the `Holder` declared as `value`, receives `value` as a `Token`. `mock()` and
		// `SafeDIOverrides` are 2.4.5's in both orders, and the `value_Token` override still reaches `Keeper`.
		let leaves = [
			"Token.swift": "@Instantiable public final class Token: Instantiable { public init() {} }",
			"Keeper.swift": "@Instantiable public final class Keeper: Instantiable { public init(value: Token) { self.value = value }; @Received let value: Token }",
			"Holder.swift": "@Instantiable public final class Holder: Instantiable { public init(keeper: Keeper) { self.keeper = keeper }; @Instantiated let keeper: Keeper }",
			"Reader.swift": "@Instantiable public final class Reader: Instantiable { public init(value: Token?) { self.value = value }; @Received(onlyIfAvailable: true) let value: Token? }",
		]
		let renameDeclaration = #"@Received(fulfilledByDependencyNamed: "value", ofType: Holder.self) let renamed: Holder"#
		let readerDeclaration = "@Instantiated let reader: Reader"
		func root(declaring declarations: [String]) -> String {
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(renamed: Holder, reader: Reader) { self.renamed = renamed; self.reader = reader }
			    \(declarations.joined(separator: "\n    "))
			}
			"""
		}
		var outputs = [String?]()
		for declarations in [[renameDeclaration, readerDeclaration], [readerDeclaration, renameDeclaration]] {
			let fixture = leaves.merging(["Root.swift": root(declaring: declarations)]) { leaf, _ in leaf }
			let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
			let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
			#expect(root.map(\.everyRefusal) == [[]])
			#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
			outputs.append(output.mockFiles["Root+SafeDIMock.swift"])
		}

		#expect(outputs == [
			generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            value_Token: (() -> Token)? = nil,
			            value_Holder: Holder.SafeDIMockConfiguration = .init(),
			            reader: ((Token?) -> Reader)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                value_Token: value_Token,
			                value_Holder: value_Holder,
			                reader: reader
			            )
			        }

			        var value_Token: (() -> Token)? { __safeDI_storage.value_Token }
			        var value_Holder: Holder.SafeDIMockConfiguration { __safeDI_storage.value_Holder }
			        var reader: ((Token?) -> Reader)? { __safeDI_storage.reader }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                value_Token: (() -> Token)?,
			                value_Holder: Holder.SafeDIMockConfiguration,
			                reader: ((Token?) -> Reader)?
			            ) {
			                self.value_Token = value_Token
			                self.value_Holder = value_Holder
			                self.reader = reader
			            }

			            let value_Token: (() -> Token)?
			            let value_Holder: Holder.SafeDIMockConfiguration
			            let reader: ((Token?) -> Reader)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let value_Token = if let safeDIBuilder = safeDIOverrides.value_Token { safeDIBuilder() } else { Token() }
			        func __safeDI_keeper(safeDIOverrides: ((Token) -> Keeper)?) -> Keeper {
			            let value: Token = value_Token
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(value) } else { Keeper(value: value) }
			        }
			        func __safeDI_value_Holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
			            let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(keeper) } else { Holder(keeper: keeper) }
			        }
			        let value_Holder: Holder = __safeDI_value_Holder(safeDIOverrides: safeDIOverrides.value_Holder)
			        let renamed: Holder = value_Holder // Declared as Root.renamed
			        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(value: nil) }
			        return Root(renamed: renamed, reader: reader)
			    }
			}
			#endif
			""",
			generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            reader: ((Token?) -> Reader)? = nil,
			            value_Token: (() -> Token)? = nil,
			            value_Holder: Holder.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                reader: reader,
			                value_Token: value_Token,
			                value_Holder: value_Holder
			            )
			        }

			        var reader: ((Token?) -> Reader)? { __safeDI_storage.reader }
			        var value_Token: (() -> Token)? { __safeDI_storage.value_Token }
			        var value_Holder: Holder.SafeDIMockConfiguration { __safeDI_storage.value_Holder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                reader: ((Token?) -> Reader)?,
			                value_Token: (() -> Token)?,
			                value_Holder: Holder.SafeDIMockConfiguration
			            ) {
			                self.reader = reader
			                self.value_Token = value_Token
			                self.value_Holder = value_Holder
			            }

			            let reader: ((Token?) -> Reader)?
			            let value_Token: (() -> Token)?
			            let value_Holder: Holder.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(value: nil) }
			        let value_Token = if let safeDIBuilder = safeDIOverrides.value_Token { safeDIBuilder() } else { Token() }
			        func __safeDI_keeper(safeDIOverrides: ((Token) -> Keeper)?) -> Keeper {
			            let value: Token = value_Token
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(value) } else { Keeper(value: value) }
			        }
			        func __safeDI_value_Holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
			            let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(keeper) } else { Holder(keeper: keeper) }
			        }
			        let value_Holder: Holder = __safeDI_value_Holder(safeDIOverrides: safeDIOverrides.value_Holder)
			        let renamed: Holder = value_Holder // Declared as Root.renamed
			        return Root(renamed: renamed, reader: reader)
			    }
			}
			#endif
			""",
		])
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
		return (output, reports.sorted { $0.root < $1.root })
	}
}
