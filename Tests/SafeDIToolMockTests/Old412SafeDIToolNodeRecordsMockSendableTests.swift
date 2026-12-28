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

/// An internal mock root whose nodes include ones built in a `@Sendable` function of their own, laid out from the node
/// records of its world (`NodeRecords+MockSendable.swift`): each such function's override is read into a local before
/// it, which the function captures where the root builds it and is handed elsewhere, and the values equal those the
/// mock's walk builds, with an override at every place.
struct Old412SafeDIToolNodeRecordsMockSendableTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesTheMock_whenASendableBuilderPassesTheLazyWrapperItsLoopFunctionTakes() async throws {
		// `Opener` holds `leaf` lazily and builds `Hub` again, whose `SendableInstantiator<Reader>` makes `Reader`, whose
		// `Inner` receives `leaf` only if available. The mock's `Reader` function takes the wrapper its calls hold, and the
		// `@Sendable` closure of `readerBuilder` would capture it, which Swift 6.2 rejects ("capture of non-Sendable type
		// 'LazilyInstantiated<Leaf>' in a '@Sendable' closure"): the mock is refused, as no type of the parameter compiles.
		// The line before this change generated that code, which does not compile with Swift 6.2; releases 2.4.5 and 2.4.6
		// refuse the graph ("cannot be received inside a `@Sendable` function").
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(hub: Hub, hubBuilder: SendableInstantiator<Hub>) { self.hub = hub; self.hubBuilder = hubBuilder }
			    @Instantiated let hub: Hub
			    @Instantiated let hubBuilder: SendableInstantiator<Hub>
			}
			""",
			"Hub.swift": """
			@Instantiable
			public final class Hub: Instantiable {
			    public init(readerBuilder: SendableInstantiator<Reader>, providerBuilder: Instantiator<Provider>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder }
			    @Instantiated let readerBuilder: SendableInstantiator<Reader>
			    @Instantiated let providerBuilder: Instantiator<Provider>
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(openerBuilder: Instantiator<Opener>, innerBuilder: Instantiator<Inner>) { self.openerBuilder = openerBuilder; self.innerBuilder = innerBuilder }
			    @Instantiated let openerBuilder: Instantiator<Opener>
			    @Instantiated let innerBuilder: Instantiator<Inner>
			}
			""",
			"Inner.swift": """
			@Instantiable
			public final class Inner: Instantiable {
			    public init(leaf: Leaf?) { self.leaf = leaf }
			    @Received(onlyIfAvailable: true) let leaf: Leaf?
			}
			""",
			"Opener.swift": """
			@Instantiable
			public final class Opener: Instantiable {
			    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
			    @Instantiated let hub: Hub
			    @Instantiated let leaf: LazilyInstantiated<Leaf>
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Provider.swift": """
			@Instantiable
			public final class Provider: Instantiable {
			    public init(readerBuilder: SendableInstantiator<Reader>, leaf: Leaf) { self.readerBuilder = readerBuilder; self.leaf = leaf }
			    @Instantiated let readerBuilder: SendableInstantiator<Reader>
			    @Instantiated let leaf: Leaf
			}
			""",
		]
		var messages = [String]()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
			}
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: "/").last ?? String(line)
			}
		}
		#expect(messages == ["Root.swift:1:1: error: SafeDI cannot yet generate code for `Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesTheMock_whenASendableBuilderReadsTheLazyWrappersInstanceItsLoopFunctionTakes() async throws {
		// `Opener` holds `leaf` lazily and builds `Hub` again through a `SendableInstantiator`, whose `Reader` builds
		// `Inner1`, which receives `leaf` only if available. The mock's `Hub` function takes the instance, and the `@Sendable`
		// closure of `Opener`'s `hub` would read `leaf.instance` inside it, capturing the `LazilyInstantiated`, which Swift
		// 6.2 rejects ("capture of non-Sendable type 'LazilyInstantiated<Leaf>' in a '@Sendable' closure"): the mock is
		// refused. The line before this change generated that code, which does not compile; release 2.4.5 refuses the
		// graph.
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(hub: Hub) { self.hub = hub }
			    @Instantiated let hub: Hub
			}
			""",
			"Hub.swift": """
			@Instantiable
			public final class Hub: Instantiable, @unchecked Sendable {
			    public init(readerBuilder: SendableInstantiator<Reader>) { self.readerBuilder = readerBuilder }
			    @Instantiated let readerBuilder: SendableInstantiator<Reader>
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable, @unchecked Sendable {
			    public init(opener: SendableInstantiator<Opener>, inner1: Instantiator<Inner1>) { self.opener = opener; self.inner1 = inner1 }
			    @Instantiated let opener: SendableInstantiator<Opener>
			    @Instantiated let inner1: Instantiator<Inner1>
			}
			""",
			"Inner1.swift": """
			@Instantiable
			public final class Inner1: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf?) { self.leaf = leaf }
			    @Received(onlyIfAvailable: true) let leaf: Leaf?
			}
			""",
			"Opener.swift": """
			@Instantiable
			public final class Opener: Instantiable, @unchecked Sendable {
			    public init(leaf: LazilyInstantiated<Leaf>, hub: SendableInstantiator<Hub>) { self.leaf = leaf; self.hub = hub }
			    @Instantiated let leaf: LazilyInstantiated<Leaf>
			    @Instantiated let hub: SendableInstantiator<Hub>
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		var messages = [String]()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
			}
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: "/").last ?? String(line)
			}
		}
		#expect(messages == ["Root.swift:1:1: error: SafeDI cannot yet generate code for `Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// What SafeDI 2.4.5 generates for the fixture of
	/// `mock_buildsTwoFourFivesValues_whenSendableBuilderOnCycleIsBuiltBeneathSendableBuilderOfItsLabel`, from its release binary.
	private static let twoFourFiveSendableBuilderOfItsLabelOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Hub {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            childBuilder: Panel.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                childBuilder: childBuilder
	            )
	        }

	        var childBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.childBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                childBuilder: Panel.SafeDIMockConfiguration
	            ) {
	                self.childBuilder = childBuilder
	            }

	            let childBuilder: Panel.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        leaf: Leaf,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Hub {
	        let __safeDI_childBuilder__overrides = safeDIOverrides.childBuilder
	        @Sendable nonisolated func __safeDI_childBuilder() -> Panel {
	            @Sendable nonisolated func __safeDI_childBuilder() -> Leaf {
	                @Sendable nonisolated func __safeDI_leafBuilder() -> Leaf {
	                    let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	                    let anyLeafAlias: AnyLeaf? = (leaf as Leaf?).map { AnyLeaf($0) } // Declared as Leaf.anyLeafAlias
	                    return if let safeDIBuilder = __safeDI_childBuilder__overrides.childBuilder.safeDIBuilder { safeDIBuilder(leafBuilder, anyLeafAlias) } else { Leaf.customMock(leafBuilder: leafBuilder, anyLeafAlias: anyLeafAlias) }
	                }
	                let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	                let anyLeafAlias: AnyLeaf? = (leaf as Leaf?).map { AnyLeaf($0) } // Declared as Leaf.anyLeafAlias
	                return if let safeDIBuilder = __safeDI_childBuilder__overrides.childBuilder.safeDIBuilder { safeDIBuilder(leafBuilder, anyLeafAlias) } else { Leaf.customMock(leafBuilder: leafBuilder, anyLeafAlias: anyLeafAlias) }
	            }
	            let childBuilder = SendableInstantiator<Leaf>(__safeDI_childBuilder)
	            return if let safeDIBuilder = __safeDI_childBuilder__overrides.safeDIBuilder { safeDIBuilder(childBuilder) } else { Panel(childBuilder: childBuilder) }
	        }
	        let childBuilder = SendableInstantiator<Panel>(__safeDI_childBuilder)
	        return Hub(leaf: leaf, childBuilder: childBuilder)
	    }
	}
	#endif

	#if DEBUG
	extension Leaf {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            leafBuilder: Leaf.SafeDIMockConfiguration = .init(),
	            leaf: Leaf? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                leafBuilder: leafBuilder
	            )
	            self.leaf = leaf
	        }

	        var leafBuilder: Leaf.SafeDIMockConfiguration { __safeDI_storage.leafBuilder }
	        let leaf: Leaf?

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                leafBuilder: Leaf.SafeDIMockConfiguration
	            ) {
	                self.leafBuilder = leafBuilder
	            }

	            let leafBuilder: Leaf.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Leaf {
	        let leaf: Leaf? = safeDIOverrides.leaf
	        let __safeDI_leafBuilder__overrides = safeDIOverrides.leafBuilder
	        @Sendable nonisolated func __safeDI_leafBuilder() -> Leaf {
	            let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	            let anyLeafAlias: AnyLeaf? = (leaf as Leaf?).map { AnyLeaf($0) } // Declared as Leaf.anyLeafAlias
	            return if let safeDIBuilder = __safeDI_leafBuilder__overrides.safeDIBuilder { safeDIBuilder(leafBuilder, anyLeafAlias) } else { Leaf.customMock(leafBuilder: leafBuilder, anyLeafAlias: anyLeafAlias) }
	        }
	        let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	        let anyLeafAlias: AnyLeaf? = (leaf as Leaf?).map { AnyLeaf($0) } // Declared as Leaf.anyLeafAlias
	        return Leaf.customMock(leafBuilder: leafBuilder, anyLeafAlias: anyLeafAlias)
	    }
	}
	#endif

	#if DEBUG
	extension Leaf {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Leaf>, AnyLeaf?) -> Leaf)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Leaf>, AnyLeaf?) -> Leaf)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                safeDIBuilder: (@Sendable (SendableInstantiator<Leaf>, AnyLeaf?) -> Leaf)?
	            ) {
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let safeDIBuilder: (@Sendable (SendableInstantiator<Leaf>, AnyLeaf?) -> Leaf)?
	        }
	    }
	}
	#endif

	#if DEBUG
	extension Panel {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            childBuilder: Leaf.SafeDIMockConfiguration = .init(),
	            leaf: Leaf? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                childBuilder: childBuilder
	            )
	            self.leaf = leaf
	        }

	        var childBuilder: Leaf.SafeDIMockConfiguration { __safeDI_storage.childBuilder }
	        let leaf: Leaf?

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                childBuilder: Leaf.SafeDIMockConfiguration
	            ) {
	                self.childBuilder = childBuilder
	            }

	            let childBuilder: Leaf.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Panel {
	        let leaf: Leaf? = safeDIOverrides.leaf
	        let __safeDI_childBuilder__overrides = safeDIOverrides.childBuilder
	        @Sendable nonisolated func __safeDI_childBuilder() -> Leaf {
	            @Sendable nonisolated func __safeDI_leafBuilder() -> Leaf {
	                let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	                let anyLeafAlias: AnyLeaf? = (leaf as Leaf?).map { AnyLeaf($0) } // Declared as Leaf.anyLeafAlias
	                return if let safeDIBuilder = __safeDI_childBuilder__overrides.safeDIBuilder { safeDIBuilder(leafBuilder, anyLeafAlias) } else { Leaf.customMock(leafBuilder: leafBuilder, anyLeafAlias: anyLeafAlias) }
	            }
	            let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	            let anyLeafAlias: AnyLeaf? = (leaf as Leaf?).map { AnyLeaf($0) } // Declared as Leaf.anyLeafAlias
	            return if let safeDIBuilder = __safeDI_childBuilder__overrides.safeDIBuilder { safeDIBuilder(leafBuilder, anyLeafAlias) } else { Leaf.customMock(leafBuilder: leafBuilder, anyLeafAlias: anyLeafAlias) }
	        }
	        let childBuilder = SendableInstantiator<Leaf>(__safeDI_childBuilder)
	        return Panel(childBuilder: childBuilder)
	    }
	}
	#endif

	#if DEBUG
	extension Panel {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            childBuilder: Leaf.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<Leaf>) -> Panel)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                childBuilder: childBuilder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var childBuilder: Leaf.SafeDIMockConfiguration { __safeDI_storage.childBuilder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<Leaf>) -> Panel)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                childBuilder: Leaf.SafeDIMockConfiguration,
	                safeDIBuilder: (@Sendable (SendableInstantiator<Leaf>) -> Panel)?
	            ) {
	                self.childBuilder = childBuilder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let childBuilder: Leaf.SafeDIMockConfiguration
	            let safeDIBuilder: (@Sendable (SendableInstantiator<Leaf>) -> Panel)?
	        }
	    }
	}
	#endif
	"""

	/// The root builds a configured `@Sendable` builder whose type receives a value the root builds, one that forwards a
	/// value and has no configuration, an erased one whose function returns the concrete type, and one erased to its
	/// property's type.
	private static let rootFixture = [
		"Root.swift": """
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(shared: Shared, childBuilder: SendableInstantiator<Child>, namedBuilder: SendableInstantiator<Named>, anyBuilder: SendableErasedInstantiator<(), LeafProtocol>, wrappedBuilder: SendableErasedInstantiator<(), AnyLeaf>) {
		        self.shared = shared
		        self.childBuilder = childBuilder
		        self.namedBuilder = namedBuilder
		        self.anyBuilder = anyBuilder
		        self.wrappedBuilder = wrappedBuilder
		    }

		    @Instantiated let shared: Shared
		    @Instantiated let childBuilder: SendableInstantiator<Child>
		    @Instantiated let namedBuilder: SendableInstantiator<Named>
		    @Instantiated(fulfilledByType: "Leaf") let anyBuilder: SendableErasedInstantiator<(), LeafProtocol>
		    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) let wrappedBuilder: SendableErasedInstantiator<(), AnyLeaf>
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
		public struct Shared: Instantiable, Sendable, Marked {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable
		public struct Child: Instantiable, Sendable, Marked {
		    public init(shared: Shared, leaf: Leaf) {
		        self.shared = shared
		        self.leaf = leaf
		    }

		    @Received let shared: Shared
		    @Instantiated let leaf: Leaf
		    public var marker = "built"
		}

		@Instantiable
		public struct Named: Instantiable, Sendable, Marked {
		    public init(name: String) {
		        self.name = name
		    }

		    @Forwarded let name: String
		    public var marker = "built"
		}

		public protocol LeafProtocol: Sendable {}

		@Instantiable(fulfillingAdditionalTypes: [LeafProtocol.self])
		public struct Leaf: Instantiable, LeafProtocol, Marked {
		    public init() {}

		    public var marker = "built"
		}

		public struct AnyLeaf: Sendable, Marked {
		    public init(_ leaf: Leaf) {
		        self.leaf = leaf
		    }

		    let leaf: Leaf
		    public var marker = "built"
		}
		""",
	]

	/// A plain builder's type builds a configured `@Sendable` builder.
	private static let nestedFixture = [
		"Root.swift": """
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(childBuilder: Instantiator<Child>) {
		        self.childBuilder = childBuilder
		    }

		    @Instantiated let childBuilder: Instantiator<Child>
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
		public struct Child: Instantiable, Marked {
		    public init(leafBuilder: SendableInstantiator<Leaf>) {
		        self.leafBuilder = leafBuilder
		    }

		    @Instantiated let leafBuilder: SendableInstantiator<Leaf>
		    public var marker = "built"
		}

		@Instantiable
		public struct Leaf: Instantiable, Sendable, Marked {
		    public init(inner: Inner) {
		        self.inner = inner
		    }

		    @Instantiated let inner: Inner
		    public var marker = "built"
		}

		@Instantiable
		public struct Inner: Instantiable, Sendable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
	]

	/// A child of two `@Sendable` nodes, whose override each reads into a local of its own.
	private static let childOfTwoSendableNodesFixture = [
		"Root.swift": """
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(firstBuilder: SendableInstantiator<Middle>, secondBuilder: SendableInstantiator<Middle>) {
		        self.firstBuilder = firstBuilder
		        self.secondBuilder = secondBuilder
		    }

		    @Instantiated let firstBuilder: SendableInstantiator<Middle>
		    @Instantiated let secondBuilder: SendableInstantiator<Middle>
		}

		@Instantiable
		public struct Middle: Instantiable {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }

		    @Instantiated let leaf: Leaf
		    public var marker = ""
		}

		@Instantiable
		public struct Leaf: Instantiable {
		    public init() {}
		    public var marker = ""
		}
		""",
	]

	/// A child of a `@Sendable` node and of a node built in a plain function.
	private static let childOfSendableAndPlainNodesFixture = [
		"Root.swift": """
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(leftBuilder: Instantiator<Left>, rightBuilder: SendableInstantiator<Right>) {
		        self.leftBuilder = leftBuilder
		        self.rightBuilder = rightBuilder
		    }

		    @Instantiated let leftBuilder: Instantiator<Left>
		    @Instantiated let rightBuilder: SendableInstantiator<Right>
		}

		@Instantiable
		public struct Left: Instantiable {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }

		    @Instantiated let leaf: Leaf
		    public var marker = ""
		}

		@Instantiable
		public struct Right: Instantiable {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }

		    @Instantiated let leaf: Leaf
		    public var marker = ""
		}

		@Instantiable
		public struct Leaf: Instantiable {
		    public init() {}
		    public var marker = ""
		}
		""",
	]

	/// A builder of two `@Sendable` nodes, built in a function of its own.
	private static let builderOfTwoSendableNodesFixture = [
		"Root.swift": """
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(firstBuilder: SendableInstantiator<Middle>, secondBuilder: SendableInstantiator<Middle>) {
		        self.firstBuilder = firstBuilder
		        self.secondBuilder = secondBuilder
		    }

		    @Instantiated let firstBuilder: SendableInstantiator<Middle>
		    @Instantiated let secondBuilder: SendableInstantiator<Middle>
		}

		@Instantiable
		public struct Middle: Instantiable {
		    public init(leafBuilder: Instantiator<Leaf>) {
		        self.leafBuilder = leafBuilder
		    }

		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public var marker = ""
		}

		@Instantiable
		public struct Leaf: Instantiable {
		    public init() {}
		    public var marker = ""
		}
		""",
	]

	/// A builder of a `@Sendable` node and of a node built in a plain function, built in a function of its own.
	private static let builderOfSendableAndPlainNodesFixture = [
		"Root.swift": """
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(leftBuilder: Instantiator<Left>, rightBuilder: SendableInstantiator<Right>) {
		        self.leftBuilder = leftBuilder
		        self.rightBuilder = rightBuilder
		    }

		    @Instantiated let leftBuilder: Instantiator<Left>
		    @Instantiated let rightBuilder: SendableInstantiator<Right>
		}

		@Instantiable
		public struct Left: Instantiable {
		    public init(leafBuilder: Instantiator<Leaf>) {
		        self.leafBuilder = leafBuilder
		    }

		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public var marker = ""
		}

		@Instantiable
		public struct Right: Instantiable {
		    public init(leafBuilder: Instantiator<Leaf>) {
		        self.leafBuilder = leafBuilder
		    }

		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public var marker = ""
		}

		@Instantiable
		public struct Leaf: Instantiable {
		    public init() {}
		    public var marker = ""
		}
		""",
	]

	/// The mock each fixture of a child of a `@Sendable` node with another parent is laid out as.
	private static let familyFunctionsMocks: [String: String] = [
		// Each body builds the child in place of its own parent's local, as the walk writes it.
		"two sendable parents": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            firstBuilder: Middle.SafeDIMockConfiguration = .init(),
		            secondBuilder: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                firstBuilder: firstBuilder,
		                secondBuilder: secondBuilder
		            )
		        }

		        var firstBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.firstBuilder }
		        var secondBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.secondBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                firstBuilder: Middle.SafeDIMockConfiguration,
		                secondBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.firstBuilder = firstBuilder
		                self.secondBuilder = secondBuilder
		            }

		            let firstBuilder: Middle.SafeDIMockConfiguration
		            let secondBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_firstBuilder__overrides = safeDIOverrides.firstBuilder
		        @Sendable nonisolated func __safeDI_firstBuilder() -> Middle {
		            let leaf = if let safeDIBuilder = __safeDI_firstBuilder__overrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_firstBuilder__overrides.safeDIBuilder { safeDIBuilder(leaf) } else { Middle(leaf: leaf) }
		        }
		        let firstBuilder = SendableInstantiator<Middle>(__safeDI_firstBuilder)
		        let __safeDI_secondBuilder__overrides = safeDIOverrides.secondBuilder
		        @Sendable nonisolated func __safeDI_secondBuilder() -> Middle {
		            let leaf = if let safeDIBuilder = __safeDI_secondBuilder__overrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_secondBuilder__overrides.safeDIBuilder { safeDIBuilder(leaf) } else { Middle(leaf: leaf) }
		        }
		        let secondBuilder = SendableInstantiator<Middle>(__safeDI_secondBuilder)
		        return Root(firstBuilder: firstBuilder, secondBuilder: secondBuilder)
		    }
		}
		#endif
		""",
		// The plain parent's function is handed its overrides, which its child reads (approved difference 1+2).
		"sendable and plain parents": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leftBuilder: Left.SafeDIMockConfiguration = .init(),
		            rightBuilder: Right.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leftBuilder: leftBuilder,
		                rightBuilder: rightBuilder
		            )
		        }

		        var leftBuilder: Left.SafeDIMockConfiguration { __safeDI_storage.leftBuilder }
		        var rightBuilder: Right.SafeDIMockConfiguration { __safeDI_storage.rightBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leftBuilder: Left.SafeDIMockConfiguration,
		                rightBuilder: Right.SafeDIMockConfiguration
		            ) {
		                self.leftBuilder = leftBuilder
		                self.rightBuilder = rightBuilder
		            }

		            let leftBuilder: Left.SafeDIMockConfiguration
		            let rightBuilder: Right.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_leftBuilder(safeDIOverrides: Left.SafeDIMockConfiguration) -> Left {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf) } else { Left(leaf: leaf) }
		        }
		        let leftBuilder = Instantiator<Left> {
		            __safeDI_leftBuilder(safeDIOverrides: safeDIOverrides.leftBuilder)
		        }
		        let __safeDI_rightBuilder__overrides = safeDIOverrides.rightBuilder
		        @Sendable nonisolated func __safeDI_rightBuilder() -> Right {
		            let leaf = if let safeDIBuilder = __safeDI_rightBuilder__overrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_rightBuilder__overrides.safeDIBuilder { safeDIBuilder(leaf) } else { Right(leaf: leaf) }
		        }
		        let rightBuilder = SendableInstantiator<Right>(__safeDI_rightBuilder)
		        return Root(leftBuilder: leftBuilder, rightBuilder: rightBuilder)
		    }
		}
		#endif
		""",
		// One `@Sendable` function builds the child for both parents, each handing its own configuration (approved difference 41).
		"builder of two sendable parents": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            firstBuilder: Middle.SafeDIMockConfiguration = .init(),
		            secondBuilder: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                firstBuilder: firstBuilder,
		                secondBuilder: secondBuilder
		            )
		        }

		        var firstBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.firstBuilder }
		        var secondBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.secondBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                firstBuilder: Middle.SafeDIMockConfiguration,
		                secondBuilder: Middle.SafeDIMockConfiguration
		            ) {
		                self.firstBuilder = firstBuilder
		                self.secondBuilder = secondBuilder
		            }

		            let firstBuilder: Middle.SafeDIMockConfiguration
		            let secondBuilder: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_firstBuilder__overrides = safeDIOverrides.firstBuilder
		        @Sendable nonisolated func __safeDI_leafBuilder(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        @Sendable nonisolated func __safeDI_firstBuilder() -> Middle {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIOverrides: __safeDI_firstBuilder__overrides.leafBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_firstBuilder__overrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { Middle(leafBuilder: leafBuilder) }
		        }
		        let firstBuilder = SendableInstantiator<Middle>(__safeDI_firstBuilder)
		        let __safeDI_secondBuilder__overrides = safeDIOverrides.secondBuilder
		        @Sendable nonisolated func __safeDI_secondBuilder() -> Middle {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIOverrides: __safeDI_secondBuilder__overrides.leafBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_secondBuilder__overrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { Middle(leafBuilder: leafBuilder) }
		        }
		        let secondBuilder = SendableInstantiator<Middle>(__safeDI_secondBuilder)
		        return Root(firstBuilder: firstBuilder, secondBuilder: secondBuilder)
		    }
		}
		#endif
		""",
		// One function per family builds the child, each handed its parent's configuration: the `@Sendable` one inside the
		// `@Sendable` function and the plain one elsewhere (approved difference 41).
		"builder of sendable and plain parents": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leftBuilder: Left.SafeDIMockConfiguration = .init(),
		            rightBuilder: Right.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leftBuilder: leftBuilder,
		                rightBuilder: rightBuilder
		            )
		        }

		        var leftBuilder: Left.SafeDIMockConfiguration { __safeDI_storage.leftBuilder }
		        var rightBuilder: Right.SafeDIMockConfiguration { __safeDI_storage.rightBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leftBuilder: Left.SafeDIMockConfiguration,
		                rightBuilder: Right.SafeDIMockConfiguration
		            ) {
		                self.leftBuilder = leftBuilder
		                self.rightBuilder = rightBuilder
		            }

		            let leftBuilder: Left.SafeDIMockConfiguration
		            let rightBuilder: Right.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_leafBuilder(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        func __safeDI_leftBuilder(safeDIOverrides: Left.SafeDIMockConfiguration) -> Left {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIOverrides: safeDIOverrides.leafBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { Left(leafBuilder: leafBuilder) }
		        }
		        let leftBuilder = Instantiator<Left> {
		            __safeDI_leftBuilder(safeDIOverrides: safeDIOverrides.leftBuilder)
		        }
		        let __safeDI_rightBuilder__overrides = safeDIOverrides.rightBuilder
		        @Sendable nonisolated func __safeDI_leafBuilder_(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        @Sendable nonisolated func __safeDI_rightBuilder() -> Right {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder_(safeDIOverrides: __safeDI_rightBuilder__overrides.leafBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_rightBuilder__overrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { Right(leafBuilder: leafBuilder) }
		        }
		        let rightBuilder = SendableInstantiator<Right>(__safeDI_rightBuilder)
		        return Root(leftBuilder: leftBuilder, rightBuilder: rightBuilder)
		    }
		}
		#endif
		""",
	]

	/// What each fixture of a child of a `@Sendable` node with another parent evaluates, with an override at each depth
	/// beneath each parent, and the markers its overrides set.
	private static let familyFunctionsValueProbes: [String: (probes: [DifferentialValueProbe], markers: [String])] = {
		let overriddenSendableParents = """
		Root.mock(safeDIOverrides: .init(\
		firstBuilder: .init(leaf: { var leaf = Leaf(); leaf.marker = "first.leaf"; return leaf }), \
		secondBuilder: .init(leaf: { var leaf = Leaf(); leaf.marker = "second.leaf"; return leaf }, { leaf in var middle = Middle(leaf: leaf); middle.marker = "second"; return middle })\
		))
		"""
		let overriddenSendableAndPlainParents = """
		Root.mock(safeDIOverrides: .init(\
		leftBuilder: .init(leaf: { var leaf = Leaf(); leaf.marker = "left.leaf"; return leaf }), \
		rightBuilder: .init(leaf: { var leaf = Leaf(); leaf.marker = "right.leaf"; return leaf }, { leaf in var right = Right(leaf: leaf); right.marker = "right"; return right })\
		))
		"""
		let overriddenSendableBuilders = """
		Root.mock(safeDIOverrides: .init(\
		firstBuilder: .init(leafBuilder: { var leaf = Leaf(); leaf.marker = "first.leafBuilder"; return leaf }), \
		secondBuilder: .init(leafBuilder: { var leaf = Leaf(); leaf.marker = "second.leafBuilder"; return leaf }, { leafBuilder in var middle = Middle(leafBuilder: leafBuilder); middle.marker = "second"; return middle })\
		))
		"""
		let overriddenSendableAndPlainBuilders = """
		Root.mock(safeDIOverrides: .init(\
		leftBuilder: .init(leafBuilder: { var leaf = Leaf(); leaf.marker = "left.leafBuilder"; return leaf }), \
		rightBuilder: .init(leafBuilder: { var leaf = Leaf(); leaf.marker = "right.leafBuilder"; return leaf }, { leafBuilder in var right = Right(leafBuilder: leafBuilder); right.marker = "right"; return right })\
		))
		"""
		return [
			"builder of two sendable parents": (
				[
					DifferentialValueProbe("Root.mock().firstBuilder.instantiate().leafBuilder.instantiate()"),
					DifferentialValueProbe("Root.mock().secondBuilder.instantiate().leafBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden first", expression: "\(overriddenSendableBuilders).firstBuilder.instantiate().leafBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden second", expression: "\(overriddenSendableBuilders).secondBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden second leaf", expression: "\(overriddenSendableBuilders).secondBuilder.instantiate().leafBuilder.instantiate()"),
				],
				["first.leafBuilder", "second.leafBuilder", "second"],
			),
			"builder of sendable and plain parents": (
				[
					DifferentialValueProbe("Root.mock().leftBuilder.instantiate().leafBuilder.instantiate()"),
					DifferentialValueProbe("Root.mock().rightBuilder.instantiate().leafBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden left", expression: "\(overriddenSendableAndPlainBuilders).leftBuilder.instantiate().leafBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden right", expression: "\(overriddenSendableAndPlainBuilders).rightBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden right leaf", expression: "\(overriddenSendableAndPlainBuilders).rightBuilder.instantiate().leafBuilder.instantiate()"),
				],
				["left.leafBuilder", "right.leafBuilder", "right"],
			),
			"two sendable parents": (
				[
					DifferentialValueProbe("Root.mock().firstBuilder.instantiate()"),
					DifferentialValueProbe("Root.mock().secondBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden first", expression: "\(overriddenSendableParents).firstBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden second", expression: "\(overriddenSendableParents).secondBuilder.instantiate()"),
				],
				["first.leaf", "second.leaf", "second"],
			),
			"sendable and plain parents": (
				[
					DifferentialValueProbe("Root.mock().leftBuilder.instantiate()"),
					DifferentialValueProbe("Root.mock().rightBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden left", expression: "\(overriddenSendableAndPlainParents).leftBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden right", expression: "\(overriddenSendableAndPlainParents).rightBuilder.instantiate()"),
				],
				["left.leaf", "right.leaf", "right"],
			),
		]
	}()

	/// What each fixture's value test evaluates, and the markers its overrides set.
	private static let valueProbes: [String: (probes: [DifferentialValueProbe], markers: [String])] = {
		let overriddenRoot = """
		Root.mock(safeDIOverrides: .init(\
		shared: { marked(Shared(), "shared") }, \
		childBuilder: .init(leaf: { marked(Leaf(), "childBuilder.leaf") }, { marked(Child(shared: $0, leaf: $1), "childBuilder") }), \
		namedBuilder: { marked(Named(name: $0), "namedBuilder") }, \
		anyBuilder: { marked(Leaf(), "anyBuilder") }, \
		wrappedBuilder: { marked(AnyLeaf(Leaf()), "wrappedBuilder") }\
		))
		"""
		let overriddenNested = """
		Root.mock(safeDIOverrides: .init(\
		childBuilder: .init(\
		leafBuilder: .init(inner: { marked(Inner(), "childBuilder.leafBuilder.inner") }, { marked(Leaf(inner: $0), "childBuilder.leafBuilder") }), \
		{ marked(Child(leafBuilder: $0), "childBuilder") })\
		))
		"""
		return [
			"root": (
				[
					DifferentialValueProbe("Root.mock()"),
					DifferentialValueProbe("Root.mock().childBuilder.instantiate()"),
					DifferentialValueProbe("Root.mock().namedBuilder.instantiate(\"first\")"),
					DifferentialValueProbe("Root.mock().anyBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden root", expression: overriddenRoot),
					DifferentialValueProbe(name: "overridden child", expression: "\(overriddenRoot).childBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden named", expression: "\(overriddenRoot).namedBuilder.instantiate(\"first\")"),
					DifferentialValueProbe(name: "overridden any", expression: "\(overriddenRoot).anyBuilder.instantiate()"),
					DifferentialValueProbe("Root.mock().wrappedBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden wrapped", expression: "\(overriddenRoot).wrappedBuilder.instantiate()"),
				],
				["shared", "childBuilder.leaf", "childBuilder", "namedBuilder", "anyBuilder", "wrappedBuilder"],
			),
			"nested": (
				[
					DifferentialValueProbe("Root.mock().childBuilder.instantiate()"),
					DifferentialValueProbe("Root.mock().childBuilder.instantiate().leafBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden child", expression: "\(overriddenNested).childBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden leaf", expression: "\(overriddenNested).childBuilder.instantiate().leafBuilder.instantiate()"),
				],
				["childBuilder.leafBuilder.inner", "childBuilder.leafBuilder", "childBuilder"],
			),
		]
	}()

	/// What `body` returns with every internal mock root node records accept laid out from them, and the report of each
	/// root of the run.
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
}
