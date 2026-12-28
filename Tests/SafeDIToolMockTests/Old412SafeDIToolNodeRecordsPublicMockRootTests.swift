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

struct Old412SafeDIToolNodeRecordsPublicMockRootTests: ~Copyable {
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

	/// A public mock whose `@Sendable` builder builds a `Page` that builds `Panel` twice, each building a `Detail`, held as
	/// `detailType`, beside `otherFiles`.
	private static func pageBuildingPanelTwice(detailInitializer: String, detailType: String = "Detail", otherFiles: [String] = []) -> [String] {
		[
			"""
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, Sendable {
			    public init(pageBuilder: SendableInstantiator<Page>) {
			        self.pageBuilder = pageBuilder
			    }

			    @Instantiated let pageBuilder: SendableInstantiator<Page>
			}
			""",
			"""
			@Instantiable
			public final class Page: Instantiable, Sendable {
			    public init(first: Panel, second: Panel) {
			        self.first = first
			        self.second = second
			    }

			    @Instantiated let first: Panel
			    @Instantiated let second: Panel
			}
			""",
			"""
			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(detail: \(detailType)) {
			        self.detail = detail
			    }

			    @Instantiated let detail: \(detailType)
			}
			""",
			"""
			@Instantiable
			public final class Detail: Instantiable, Sendable {
			    \(detailInitializer)
			}
			""",
		] + otherFiles
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesPublicMockForm_whenSendableFunctionSharesConfiguredChildBuildingANodeThatBuildsAChildWithPlainParent() async throws {
		// As above, but `Tag` builds `Mark`, so `Tag` is no leaf `Link`'s one function can take the overrides of: the
		// `@Sendable` function would hand `Link`'s function a field of a local a public mock never binds, so the records
		// refuse the root.
		let fixture = [
			"""
			@Instantiable(generateMock: .public)
			public final class Node: Instantiable, @unchecked Sendable {
			    public init(link: Link) {
			        self.link = link
			    }

			    @Instantiated let link: Link
			}
			""",
			"""
			@Instantiable
			public final class Link: Instantiable, @unchecked Sendable {
			    public init(nodeBuilder: SendableInstantiator<Node>, tag: Tag, timeout: Int = 30) {
			        self.nodeBuilder = nodeBuilder
			        self.tag = tag
			        self.timeout = timeout
			    }

			    @Received let nodeBuilder: SendableInstantiator<Node>
			    @Instantiated let tag: Tag
			    let timeout: Int
			}
			""",
			"""
			@Instantiable
			public final class Tag: Instantiable, @unchecked Sendable {
			    public init(mark: Mark) {
			        self.mark = mark
			    }

			    @Instantiated let mark: Mark
			}
			""",
			"""
			@Instantiable
			public final class Mark: Instantiable, @unchecked Sendable {
			    public init() {}
			}
			""",
		]
		var messages = [String]()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
		#expect(messages == ["SafeDI cannot yet generate code for `Node`: mock built after records refused (publicMockForm). Please file an issue with this graph."])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesPublicMockForm_whenConfiguredChildSharedWithRootIsBuiltByPlainParentInsideSendableFunction() async throws {
		// `Root`'s public mock builds `badge` itself, and again beneath `screenBuilder`'s `@Sendable` function, in `Model`, a
		// plain configured node with no extraction of its own whose body runs inside that function. That body holds no
		// configuration whose members it could hand `badge`'s function, and `Model` starts no extraction whose locals it
		// could hand instead, so the records refuse the root rather than read a member of a configuration nothing binds.
		let fixture = [
			"""
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(screenBuilder: SendableInstantiator<Screen>, badge: Badge) {
			        self.screenBuilder = screenBuilder
			        self.badge = badge
			    }

			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			    @Instantiated let badge: Badge
			}
			""",
			"""
			@Instantiable
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(model: Model) {
			        self.model = model
			    }

			    @Instantiated let model: Model
			}
			""",
			"""
			@Instantiable
			public final class Model: Instantiable, @unchecked Sendable {
			    public init(link: Link, badge: Badge) {
			        self.link = link
			        self.badge = badge
			    }

			    @Instantiated let link: Link
			    @Instantiated let badge: Badge
			}
			""",
			"""
			@Instantiable
			public final class Badge: Instantiable, @unchecked Sendable {
			    public init(link: Link) {
			        self.link = link
			    }

			    @Instantiated let link: Link
			}
			""",
			"""
			@Instantiable
			public final class Link: Instantiable, @unchecked Sendable {
			    public init(tag: Tag, timeout: Int = 30) {
			        self.tag = tag
			        self.timeout = timeout
			    }

			    @Instantiated let tag: Tag
			    let timeout: Int
			}
			""",
			"""
			@Instantiable
			public final class Tag: Instantiable, @unchecked Sendable {
			    public init(marker: String = "default") {
			        self.marker = marker
			    }

			    public let marker: String
			}
			""",
		]
		var messages = [String]()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (sendable). Please file an issue with this graph."])
	}

	/// `Node`'s public mock, whose `Link` receives the `SendableInstantiator` of `Node` the mock promotes, so `Node` and its
	/// `Token` are built at the root and again inside the instantiator's `@Sendable` function; where `tokenInstantiatesLeaf`,
	/// `Token` instantiates `Leaf`, a protocol nothing `@Instantiable` fulfills, a place of the mock.
	private static func nodeBuiltAgainFixture(tokenInstantiatesLeaf: Bool) -> [String: String] {
		var fixture = [
			"Node.swift": """
			import SafeDI

			@Instantiable(generateMock: .public)
			public final class Node: Instantiable, @unchecked Sendable {
			    public init(token: Token, link: Link) {
			        self.token = token
			        self.link = link
			    }

			    @Instantiated let token: Token
			    @Instantiated let link: Link
			}
			""",
			"Link.swift": """
			import SafeDI

			@Instantiable
			public final class Link: Instantiable, @unchecked Sendable {
			    public init(nodeBuilder: SendableInstantiator<Node>) {
			        self.nodeBuilder = nodeBuilder
			    }

			    @Received let nodeBuilder: SendableInstantiator<Node>
			}
			""",
		]
		if tokenInstantiatesLeaf {
			fixture["Token.swift"] = """
			import SafeDI

			@Instantiable
			public final class Token: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			"""
			fixture["Leaf.swift"] = """
			public protocol Leaf: Sendable {}
			public struct PlainLeaf: Leaf {
			    public init() {}
			}
			public struct SendableLeaf: Leaf {
			    public init() {}
			}
			"""
		} else {
			fixture["Token.swift"] = """
			import SafeDI

			@Instantiable
			public final class Token: Instantiable, @unchecked Sendable {
			    public init() {}
			}
			"""
		}
		return fixture
	}

	/// A public mock of an actor whose argument builds a configured child and an `Instantiator` of one that receives it.
	private static let actorArgumentFixture = [
		"Store.swift": """
		import SafeDI

		@Instantiable(generateMock: .public)
		public actor Store: Instantiable {
		    public init(worker: Worker) {
		        self.worker = worker
		    }

		    @Instantiated let worker: Worker
		}
		""",
		"Worker.swift": """
		import SafeDI

		@Instantiable
		public final class Worker: Instantiable {
		    public init(tracker: Tracker, childBuilder: Instantiator<Child>) {
		        self.tracker = tracker
		        self.childBuilder = childBuilder
		    }

		    @Instantiated let tracker: Tracker
		    @Instantiated let childBuilder: Instantiator<Child>
		}
		""",
		"Values.swift": """
		import SafeDI

		@Instantiable
		public final class Tracker: Instantiable {
		    public init(name: String = "tracker") {
		        self.name = name
		    }

		    let name: String
		}

		@Instantiable
		public final class Child: Instantiable {
		    public init(tracker: Tracker, name: String = "child") {
		        self.tracker = tracker
		        self.name = name
		    }

		    @Received let tracker: Tracker
		    let name: String
		}
		""",
	]

	/// A public mock of an actor whose argument is an `Instantiator` of a type that takes a default-valued parameter.
	private static let actorArgumentOnCycleFixture = [
		"Screen.swift": """
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    public init(store: Store) {
		        self.store = store
		    }

		    @Instantiated let store: Store
		}
		""",
		"Store.swift": """
		import SafeDI

		@Instantiable
		public actor Store: Instantiable {
		    public init(layer: Layer) {
		        self.layer = layer
		    }

		    @Instantiated let layer: Layer
		}
		""",
		"Layer.swift": """
		import SafeDI

		@Instantiable
		public final class Layer: Instantiable {
		    public init(link: Link, name: String = "layer") {
		        self.link = link
		        self.name = name
		    }

		    @Instantiated let link: Link
		    let name: String
		}
		""",
		"Link.swift": """
		import SafeDI

		@Instantiable
		public final class Link: Instantiable {
		    public init(layerBuilder: Instantiator<Layer>, name: String = "link") {
		        self.layerBuilder = layerBuilder
		        self.name = name
		    }

		    @Instantiated let layerBuilder: Instantiator<Layer>
		    let name: String
		}
		""",
	]

	private static let actorInstantiatorArgumentFixture = [
		"Store.swift": """
		import SafeDI

		@Instantiable(generateMock: .public)
		public actor Store: Instantiable {
		    public init(childBuilder: Instantiator<Child>) {
		        self.childBuilder = childBuilder
		    }

		    @Instantiated let childBuilder: Instantiator<Child>
		}
		""",
		"Child.swift": """
		import SafeDI

		@Instantiable
		public final class Child: Instantiable {
		    public init(name: String = "child") {
		        self.name = name
		    }

		    let name: String
		}
		""",
	]

	/// A public mock whose root builds an actor whose argument builds an `Instantiator`.
	private static let actorBeneathRootFixture = [
		"Root.swift": """
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(store: Store) {
		        self.store = store
		    }

		    @Instantiated let store: Store
		}
		""",
		"Store.swift": """
		import SafeDI

		@Instantiable
		public actor Store: Instantiable {
		    public init(worker: Worker) {
		        self.worker = worker
		    }

		    @Instantiated let worker: Worker
		}
		""",
		"Worker.swift": """
		import SafeDI

		@Instantiable
		public final class Worker: Instantiable {
		    public init(childBuilder: Instantiator<Child>) {
		        self.childBuilder = childBuilder
		    }

		    @Instantiated let childBuilder: Instantiator<Child>
		    public var marker = "worker"
		}
		""",
		"Child.swift": """
		import SafeDI

		@Instantiable
		public final class Child: Instantiable {
		    public init() {}

		    public var marker = "child"
		}
		""",
	]

	/// What 2.4.5 generates for `mock_laysOutPublicMockWithReleasedValues_whenSendableFunctionSharesConfiguredChildBuildingALeafWithPlainParent`’s fixture.
	private static let twoFourFiveSharedChildBuildingLeafOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Node {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            nodeBuilder: __safeDI_SafeDICodegenVerification_Node_MockConfiguration = .init(),
	            link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                nodeBuilder: nodeBuilder,
	                link: link
	            )
	        }

	        public var nodeBuilder: __safeDI_SafeDICodegenVerification_Node_MockConfiguration { __safeDI_storage.nodeBuilder }
	        public var link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration { __safeDI_storage.link }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                nodeBuilder: __safeDI_SafeDICodegenVerification_Node_MockConfiguration,
	                link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration
	            ) {
	                self.nodeBuilder = nodeBuilder
	                self.link = link
	            }

	            let nodeBuilder: __safeDI_SafeDICodegenVerification_Node_MockConfiguration
	            let link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration
	        }
	    }

	    public static func mock(
	        nodeBuilder: SendableInstantiator<Node>? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Node {
	        Node.__safeDI_mock(nodeBuilder: nodeBuilder, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        nodeBuilder: SendableInstantiator<Node>? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Node {
	        let __safeDI_nodeBuilder__nodeBuilder_link_safeDIBuilder = safeDIOverrides.nodeBuilder.link.safeDIBuilder
	        let __safeDI_nodeBuilder__nodeBuilder_link_timeout = safeDIOverrides.nodeBuilder.link.timeout
	        let __safeDI_nodeBuilder__nodeBuilder_link_tag_safeDIBuilder = safeDIOverrides.nodeBuilder.link.tag
	        let __safeDI_nodeBuilder__safeDIBuilder = safeDIOverrides.nodeBuilder.safeDIBuilder
	        @Sendable nonisolated func __safeDI_nodeBuilder() -> Node {
	            let nodeBuilder = if let nodeBuilder { nodeBuilder } else { SendableInstantiator<Node>(__safeDI_nodeBuilder) }
	            func __safeDI_link() -> Link {
	                let tag = if let safeDIBuilder = __safeDI_nodeBuilder__nodeBuilder_link_tag_safeDIBuilder { safeDIBuilder() } else { Tag() }
	                return Link.__safeDI_init(nodeBuilder: nodeBuilder, tag: tag, timeout: __safeDI_nodeBuilder__nodeBuilder_link_timeout(), safeDIBuilder: __safeDI_nodeBuilder__nodeBuilder_link_safeDIBuilder)
	            }
	            let link: Link = __safeDI_link()
	            return Node.__safeDI_init(link: link, safeDIBuilder: __safeDI_nodeBuilder__safeDIBuilder)
	        }
	        let nodeBuilder = if let nodeBuilder { nodeBuilder } else { SendableInstantiator<Node>(__safeDI_nodeBuilder) }
	        func __safeDI_link() -> Link {
	            let tag = if let safeDIBuilder = safeDIOverrides.link.tag { safeDIBuilder() } else { Tag() }
	            return Link.__safeDI_init(nodeBuilder: nodeBuilder, tag: tag, timeout: safeDIOverrides.link.timeout(), safeDIBuilder: safeDIOverrides.link.safeDIBuilder)
	        }
	        let link: Link = __safeDI_link()
	        return Node(link: link)
	    }
	}

	extension Node {
	    public enum __safeDI_Node_mock_A2E36B1A0DB8263E {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `Link` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Link_MockConfiguration {
	    public init(
	        tag: (@Sendable () -> Tag)? = nil,
	        timeout: @autoclosure @escaping @Sendable () -> Int? = nil,
	        _ safeDIBuilder: (@Sendable (SendableInstantiator<Node>, Tag, Int) -> Link)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            tag: tag,
	            timeout: timeout,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var tag: (@Sendable () -> Tag)? { __safeDI_storage.tag }
	    /// `nil` keeps the default of `Link`’s `timeout`.
	    public var timeout: @Sendable () -> Int? { __safeDI_storage.timeout }
	    /// Overrides how `Link` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (SendableInstantiator<Node>, Tag, Int) -> Link)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            tag: (@Sendable () -> Tag)?,
	            timeout: @escaping @Sendable () -> Int?,
	            safeDIBuilder: (@Sendable (SendableInstantiator<Node>, Tag, Int) -> Link)?
	        ) {
	            self.tag = tag
	            self.timeout = timeout
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let tag: (@Sendable () -> Tag)?
	        let timeout: @Sendable () -> Int?
	        let safeDIBuilder: (@Sendable (SendableInstantiator<Node>, Tag, Int) -> Link)?
	    }
	}

	extension Link {
	    static func __safeDI_init(nodeBuilder: SendableInstantiator<Node>, tag: Tag, timeout: Int?, safeDIBuilder: (@Sendable (SendableInstantiator<Node>, Tag, Int) -> Link)?) -> Link {
	        let timeout = timeout ?? (30)
	        return if let safeDIBuilder { safeDIBuilder(nodeBuilder, tag, timeout) } else { Link(nodeBuilder: nodeBuilder, tag: tag, timeout: timeout) }
	    }
	}

	/// Configuration for how `Node` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Node_MockConfiguration {
	    public init(
	        link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Link) -> Node)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            link: link,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration { __safeDI_storage.link }
	    /// Overrides how `Node` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Link) -> Node)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration,
	            safeDIBuilder: (@Sendable (Link) -> Node)?
	        ) {
	            self.link = link
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration
	        let safeDIBuilder: (@Sendable (Link) -> Node)?
	    }
	}

	extension Node {
	    static func __safeDI_init(link: Link, safeDIBuilder: (@Sendable (Link) -> Node)?) -> Node {
	        if let safeDIBuilder { safeDIBuilder(link) } else { Node(link: link) }
	    }
	}
	#endif
	"""

	/// What 2.4.5 generates for `mock_laysOutPublicMockWithReleasedValues_whenSendableFunctionSharesConfiguredChildBuildingAConfiguredLeafWithPlainParent`’s fixture.
	private static let twoFourFiveSharedChildBuildingConfiguredLeafOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Node {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            nodeBuilder: __safeDI_SafeDICodegenVerification_Node_MockConfiguration = .init(),
	            link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                nodeBuilder: nodeBuilder,
	                link: link
	            )
	        }

	        public var nodeBuilder: __safeDI_SafeDICodegenVerification_Node_MockConfiguration { __safeDI_storage.nodeBuilder }
	        public var link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration { __safeDI_storage.link }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                nodeBuilder: __safeDI_SafeDICodegenVerification_Node_MockConfiguration,
	                link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration
	            ) {
	                self.nodeBuilder = nodeBuilder
	                self.link = link
	            }

	            let nodeBuilder: __safeDI_SafeDICodegenVerification_Node_MockConfiguration
	            let link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration
	        }
	    }

	    public static func mock(
	        nodeBuilder: SendableInstantiator<Node>? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Node {
	        Node.__safeDI_mock(nodeBuilder: nodeBuilder, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        nodeBuilder: SendableInstantiator<Node>? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Node {
	        let __safeDI_nodeBuilder__nodeBuilder_link_safeDIBuilder = safeDIOverrides.nodeBuilder.link.safeDIBuilder
	        let __safeDI_nodeBuilder__nodeBuilder_link_timeout = safeDIOverrides.nodeBuilder.link.timeout
	        let __safeDI_nodeBuilder__nodeBuilder_link_tag_safeDIBuilder = safeDIOverrides.nodeBuilder.link.tag.safeDIBuilder
	        let __safeDI_nodeBuilder__nodeBuilder_link_tag_marker = safeDIOverrides.nodeBuilder.link.tag.marker
	        let __safeDI_nodeBuilder__safeDIBuilder = safeDIOverrides.nodeBuilder.safeDIBuilder
	        @Sendable nonisolated func __safeDI_nodeBuilder() -> Node {
	            let nodeBuilder = if let nodeBuilder { nodeBuilder } else { SendableInstantiator<Node>(__safeDI_nodeBuilder) }
	            func __safeDI_link() -> Link {
	                func __safeDI_tag() -> Tag {
	                    return Tag.__safeDI_init(marker: __safeDI_nodeBuilder__nodeBuilder_link_tag_marker(), safeDIBuilder: __safeDI_nodeBuilder__nodeBuilder_link_tag_safeDIBuilder)
	                }
	                let tag: Tag = __safeDI_tag()
	                return Link.__safeDI_init(nodeBuilder: nodeBuilder, tag: tag, timeout: __safeDI_nodeBuilder__nodeBuilder_link_timeout(), safeDIBuilder: __safeDI_nodeBuilder__nodeBuilder_link_safeDIBuilder)
	            }
	            let link: Link = __safeDI_link()
	            return Node.__safeDI_init(link: link, safeDIBuilder: __safeDI_nodeBuilder__safeDIBuilder)
	        }
	        let nodeBuilder = if let nodeBuilder { nodeBuilder } else { SendableInstantiator<Node>(__safeDI_nodeBuilder) }
	        func __safeDI_link() -> Link {
	            func __safeDI_tag() -> Tag {
	                return Tag.__safeDI_init(marker: safeDIOverrides.link.tag.marker(), safeDIBuilder: safeDIOverrides.link.tag.safeDIBuilder)
	            }
	            let tag: Tag = __safeDI_tag()
	            return Link.__safeDI_init(nodeBuilder: nodeBuilder, tag: tag, timeout: safeDIOverrides.link.timeout(), safeDIBuilder: safeDIOverrides.link.safeDIBuilder)
	        }
	        let link: Link = __safeDI_link()
	        return Node(link: link)
	    }
	}

	extension Node {
	    public enum __safeDI_Node_mock_A2E36B1A0DB8263E {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `Tag` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Tag_MockConfiguration {
	    public init(
	        marker: @autoclosure @escaping @Sendable () -> String? = nil,
	        _ safeDIBuilder: (@Sendable (String) -> Tag)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            marker: marker,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    /// `nil` keeps the default of `Tag`’s `marker`.
	    public var marker: @Sendable () -> String? { __safeDI_storage.marker }
	    /// Overrides how `Tag` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (String) -> Tag)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            marker: @escaping @Sendable () -> String?,
	            safeDIBuilder: (@Sendable (String) -> Tag)?
	        ) {
	            self.marker = marker
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let marker: @Sendable () -> String?
	        let safeDIBuilder: (@Sendable (String) -> Tag)?
	    }
	}

	extension Tag {
	    static func __safeDI_init(marker: String?, safeDIBuilder: (@Sendable (String) -> Tag)?) -> Tag {
	        let marker = marker ?? ("default")
	        return if let safeDIBuilder { safeDIBuilder(marker) } else { Tag(marker: marker) }
	    }
	}

	/// Configuration for how `Link` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Link_MockConfiguration {
	    public init(
	        tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration = .init(),
	        timeout: @autoclosure @escaping @Sendable () -> Int? = nil,
	        _ safeDIBuilder: (@Sendable (SendableInstantiator<Node>, Tag, Int) -> Link)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            tag: tag,
	            timeout: timeout,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration { __safeDI_storage.tag }
	    /// `nil` keeps the default of `Link`’s `timeout`.
	    public var timeout: @Sendable () -> Int? { __safeDI_storage.timeout }
	    /// Overrides how `Link` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (SendableInstantiator<Node>, Tag, Int) -> Link)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration,
	            timeout: @escaping @Sendable () -> Int?,
	            safeDIBuilder: (@Sendable (SendableInstantiator<Node>, Tag, Int) -> Link)?
	        ) {
	            self.tag = tag
	            self.timeout = timeout
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration
	        let timeout: @Sendable () -> Int?
	        let safeDIBuilder: (@Sendable (SendableInstantiator<Node>, Tag, Int) -> Link)?
	    }
	}

	extension Link {
	    static func __safeDI_init(nodeBuilder: SendableInstantiator<Node>, tag: Tag, timeout: Int?, safeDIBuilder: (@Sendable (SendableInstantiator<Node>, Tag, Int) -> Link)?) -> Link {
	        let timeout = timeout ?? (30)
	        return if let safeDIBuilder { safeDIBuilder(nodeBuilder, tag, timeout) } else { Link(nodeBuilder: nodeBuilder, tag: tag, timeout: timeout) }
	    }
	}

	/// Configuration for how `Node` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Node_MockConfiguration {
	    public init(
	        link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Link) -> Node)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            link: link,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration { __safeDI_storage.link }
	    /// Overrides how `Node` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Link) -> Node)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration,
	            safeDIBuilder: (@Sendable (Link) -> Node)?
	        ) {
	            self.link = link
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration
	        let safeDIBuilder: (@Sendable (Link) -> Node)?
	    }
	}

	extension Node {
	    static func __safeDI_init(link: Link, safeDIBuilder: (@Sendable (Link) -> Node)?) -> Node {
	        if let safeDIBuilder { safeDIBuilder(link) } else { Node(link: link) }
	    }
	}
	#endif
	"""

	private static let twoFourFiveSharedChildBuiltBeneathSendableFunctionsPlainChildOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            childBuilder: __safeDI_SafeDICodegenVerification_Child_MockConfiguration = .init(),
	            screen: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                childBuilder: childBuilder,
	                screen: screen
	            )
	        }

	        public var childBuilder: __safeDI_SafeDICodegenVerification_Child_MockConfiguration { __safeDI_storage.childBuilder }
	        public var screen: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration { __safeDI_storage.screen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                childBuilder: __safeDI_SafeDICodegenVerification_Child_MockConfiguration,
	                screen: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration
	            ) {
	                self.childBuilder = childBuilder
	                self.screen = screen
	            }

	            let childBuilder: __safeDI_SafeDICodegenVerification_Child_MockConfiguration
	            let screen: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        let __safeDI_childBuilder__childBuilder_screenBuilder_safeDIBuilder = safeDIOverrides.childBuilder.screenBuilder.safeDIBuilder
	        let __safeDI_childBuilder__childBuilder_screenBuilder_tag_safeDIBuilder = safeDIOverrides.childBuilder.screenBuilder.tag.safeDIBuilder
	        let __safeDI_childBuilder__childBuilder_screenBuilder_tag_marker = safeDIOverrides.childBuilder.screenBuilder.tag.marker
	        let __safeDI_childBuilder__safeDIBuilder = safeDIOverrides.childBuilder.safeDIBuilder
	        @Sendable nonisolated func __safeDI_childBuilder() -> Child {
	            func __safeDI_screenBuilder() -> Screen {
	                func __safeDI_tag() -> Tag {
	                    return Tag.__safeDI_init(marker: __safeDI_childBuilder__childBuilder_screenBuilder_tag_marker(), safeDIBuilder: __safeDI_childBuilder__childBuilder_screenBuilder_tag_safeDIBuilder)
	                }
	                let tag: Tag = __safeDI_tag()
	                return Screen.__safeDI_init(tag: tag, safeDIBuilder: __safeDI_childBuilder__childBuilder_screenBuilder_safeDIBuilder)
	            }
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	            return Child.__safeDI_init(screenBuilder: screenBuilder, safeDIBuilder: __safeDI_childBuilder__safeDIBuilder)
	        }
	        let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
	        func __safeDI_screen() -> Screen {
	            func __safeDI_tag() -> Tag {
	                return Tag.__safeDI_init(marker: safeDIOverrides.screen.tag.marker(), safeDIBuilder: safeDIOverrides.screen.tag.safeDIBuilder)
	            }
	            let tag: Tag = __safeDI_tag()
	            return Screen.__safeDI_init(tag: tag, safeDIBuilder: safeDIOverrides.screen.safeDIBuilder)
	        }
	        let screen: Screen = __safeDI_screen()
	        return Root(childBuilder: childBuilder, screen: screen)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `Tag` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Tag_MockConfiguration {
	    public init(
	        marker: @autoclosure @escaping @Sendable () -> String? = nil,
	        _ safeDIBuilder: (@Sendable (String) -> Tag)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            marker: marker,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    /// `nil` keeps the default of `Tag`’s `marker`.
	    public var marker: @Sendable () -> String? { __safeDI_storage.marker }
	    /// Overrides how `Tag` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (String) -> Tag)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            marker: @escaping @Sendable () -> String?,
	            safeDIBuilder: (@Sendable (String) -> Tag)?
	        ) {
	            self.marker = marker
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let marker: @Sendable () -> String?
	        let safeDIBuilder: (@Sendable (String) -> Tag)?
	    }
	}

	extension Tag {
	    static func __safeDI_init(marker: String?, safeDIBuilder: (@Sendable (String) -> Tag)?) -> Tag {
	        let marker = marker ?? ("default")
	        return if let safeDIBuilder { safeDIBuilder(marker) } else { Tag(marker: marker) }
	    }
	}

	/// Configuration for how `Screen` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Screen_MockConfiguration {
	    public init(
	        tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Tag) -> Screen)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            tag: tag,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration { __safeDI_storage.tag }
	    /// Overrides how `Screen` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Tag) -> Screen)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration,
	            safeDIBuilder: (@Sendable (Tag) -> Screen)?
	        ) {
	            self.tag = tag
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration
	        let safeDIBuilder: (@Sendable (Tag) -> Screen)?
	    }
	}

	extension Screen {
	    static func __safeDI_init(tag: Tag, safeDIBuilder: (@Sendable (Tag) -> Screen)?) -> Screen {
	        if let safeDIBuilder { safeDIBuilder(tag) } else { Screen(tag: tag) }
	    }
	}

	/// Configuration for how `Child` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Child_MockConfiguration {
	    public init(
	        screenBuilder: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Instantiator<Screen>) -> Child)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            screenBuilder: screenBuilder,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var screenBuilder: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration { __safeDI_storage.screenBuilder }
	    /// Overrides how `Child` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Instantiator<Screen>) -> Child)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            screenBuilder: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration,
	            safeDIBuilder: (@Sendable (Instantiator<Screen>) -> Child)?
	        ) {
	            self.screenBuilder = screenBuilder
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let screenBuilder: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration
	        let safeDIBuilder: (@Sendable (Instantiator<Screen>) -> Child)?
	    }
	}

	extension Child {
	    static func __safeDI_init(screenBuilder: Instantiator<Screen>, safeDIBuilder: (@Sendable (Instantiator<Screen>) -> Child)?) -> Child {
	        if let safeDIBuilder { safeDIBuilder(screenBuilder) } else { Child(screenBuilder: screenBuilder) }
	    }
	}
	#endif
	"""

	private static let twoFourFiveSharedChildOfPlainParentBeneathCycleBuiltForActorArgumentOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            act: __safeDI_Module_Act_MockConfiguration = .init(),
	            aBuilder: __safeDI_Module_A_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                act: act,
	                aBuilder: aBuilder
	            )
	        }

	        public var act: __safeDI_Module_Act_MockConfiguration { __safeDI_storage.act }
	        public var aBuilder: __safeDI_Module_A_MockConfiguration { __safeDI_storage.aBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                act: __safeDI_Module_Act_MockConfiguration,
	                aBuilder: __safeDI_Module_A_MockConfiguration
	            ) {
	                self.act = act
	                self.aBuilder = aBuilder
	            }

	            let act: __safeDI_Module_Act_MockConfiguration
	            let aBuilder: __safeDI_Module_A_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_act() -> Act {
	            let __safeDI_c__act_c_dBuilder_safeDIBuilder = safeDIOverrides.act.c.dBuilder.safeDIBuilder
	            let __safeDI_c__act_c_safeDIBuilder = safeDIOverrides.act.c.safeDIBuilder
	            let __safeDI_c__act_c_dBuilder_b_safeDIBuilder = safeDIOverrides.act.c.dBuilder.b.safeDIBuilder
	            let __safeDI_c__act_c_dBuilder_b_link_safeDIBuilder = safeDIOverrides.act.c.dBuilder.b.link.safeDIBuilder
	            let __safeDI_c__act_c_dBuilder_b_link_timeout = safeDIOverrides.act.c.dBuilder.b.link.timeout
	            func __safeDI_c() -> C {
	                func __safeDI_dBuilder() -> D {
	                    func __safeDI_cBuilder() -> C {
	                        let dBuilder = Instantiator<D>(__safeDI_dBuilder)
	                        return C.__safeDI_init(dBuilder: dBuilder, safeDIBuilder: __safeDI_c__act_c_safeDIBuilder)
	                    }
	                    let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	                    func __safeDI_b() -> B {
	                        func __safeDI_link() -> Link {
	                            return Link.__safeDI_init(timeout: __safeDI_c__act_c_dBuilder_b_link_timeout(), safeDIBuilder: __safeDI_c__act_c_dBuilder_b_link_safeDIBuilder)
	                        }
	                        let link: Link = __safeDI_link()
	                        return B.__safeDI_init(link: link, safeDIBuilder: __safeDI_c__act_c_dBuilder_b_safeDIBuilder)
	                    }
	                    let b: B = __safeDI_b()
	                    return D.__safeDI_init(cBuilder: cBuilder, b: b, safeDIBuilder: __safeDI_c__act_c_dBuilder_safeDIBuilder)
	                }
	                let dBuilder = Instantiator<D>(__safeDI_dBuilder)
	                return C.__safeDI_init(dBuilder: dBuilder, safeDIBuilder: __safeDI_c__act_c_safeDIBuilder)
	            }
	            let c: C = __safeDI_c()
	            return Act.__safeDI_init(c: c, safeDIBuilder: safeDIOverrides.act.safeDIBuilder)
	        }
	        let act: Act = __safeDI_act()
	        let __safeDI_aBuilder__aBuilder_m_safeDIBuilder = safeDIOverrides.aBuilder.m.safeDIBuilder
	        let __safeDI_aBuilder__aBuilder_m_link_safeDIBuilder = safeDIOverrides.aBuilder.m.link.safeDIBuilder
	        let __safeDI_aBuilder__aBuilder_m_link_timeout = safeDIOverrides.aBuilder.m.link.timeout
	        let __safeDI_aBuilder__safeDIBuilder = safeDIOverrides.aBuilder.safeDIBuilder
	        @Sendable nonisolated func __safeDI_aBuilder() -> A {
	            func __safeDI_m() -> M {
	                func __safeDI_link() -> Link {
	                    return Link.__safeDI_init(timeout: __safeDI_aBuilder__aBuilder_m_link_timeout(), safeDIBuilder: __safeDI_aBuilder__aBuilder_m_link_safeDIBuilder)
	                }
	                let link: Link = __safeDI_link()
	                return M.__safeDI_init(link: link, safeDIBuilder: __safeDI_aBuilder__aBuilder_m_safeDIBuilder)
	            }
	            let m: M = __safeDI_m()
	            return A.__safeDI_init(m: m, safeDIBuilder: __safeDI_aBuilder__safeDIBuilder)
	        }
	        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
	        return Root(act: act, aBuilder: aBuilder)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `Link` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_Link_MockConfiguration {
	    public init(
	        timeout: @autoclosure @escaping @Sendable () -> Int? = nil,
	        _ safeDIBuilder: (@Sendable (Int) -> Link)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            timeout: timeout,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    /// `nil` keeps the default of `Link`’s `timeout`.
	    public var timeout: @Sendable () -> Int? { __safeDI_storage.timeout }
	    /// Overrides how `Link` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Int) -> Link)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            timeout: @escaping @Sendable () -> Int?,
	            safeDIBuilder: (@Sendable (Int) -> Link)?
	        ) {
	            self.timeout = timeout
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let timeout: @Sendable () -> Int?
	        let safeDIBuilder: (@Sendable (Int) -> Link)?
	    }
	}

	extension Link {
	    static func __safeDI_init(timeout: Int?, safeDIBuilder: (@Sendable (Int) -> Link)?) -> Link {
	        let timeout = timeout ?? (30)
	        return if let safeDIBuilder { safeDIBuilder(timeout) } else { Link(timeout: timeout) }
	    }
	}

	/// Configuration for how `B` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_B_MockConfiguration {
	    public init(
	        link: __safeDI_Module_Link_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Link) -> B)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            link: link,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var link: __safeDI_Module_Link_MockConfiguration { __safeDI_storage.link }
	    /// Overrides how `B` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Link) -> B)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            link: __safeDI_Module_Link_MockConfiguration,
	            safeDIBuilder: (@Sendable (Link) -> B)?
	        ) {
	            self.link = link
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let link: __safeDI_Module_Link_MockConfiguration
	        let safeDIBuilder: (@Sendable (Link) -> B)?
	    }
	}

	extension B {
	    static func __safeDI_init(link: Link, safeDIBuilder: (@Sendable (Link) -> B)?) -> B {
	        if let safeDIBuilder { safeDIBuilder(link) } else { B(link: link) }
	    }
	}

	/// Configuration for how `D` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_D_MockConfiguration {
	    public init(
	        b: __safeDI_Module_B_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            b: b,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var b: __safeDI_Module_B_MockConfiguration { __safeDI_storage.b }
	    /// Overrides how `D` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            b: __safeDI_Module_B_MockConfiguration,
	            safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)?
	        ) {
	            self.b = b
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let b: __safeDI_Module_B_MockConfiguration
	        let safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)?
	    }
	}

	extension D {
	    static func __safeDI_init(cBuilder: Instantiator<C>, b: B, safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)?) -> D {
	        if let safeDIBuilder { safeDIBuilder(cBuilder, b) } else { D(cBuilder: cBuilder, b: b) }
	    }
	}

	/// Configuration for how `C` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_C_MockConfiguration {
	    public init(
	        dBuilder: __safeDI_Module_D_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Instantiator<D>) -> C)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            dBuilder: dBuilder,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var dBuilder: __safeDI_Module_D_MockConfiguration { __safeDI_storage.dBuilder }
	    /// Overrides how `C` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Instantiator<D>) -> C)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            dBuilder: __safeDI_Module_D_MockConfiguration,
	            safeDIBuilder: (@Sendable (Instantiator<D>) -> C)?
	        ) {
	            self.dBuilder = dBuilder
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let dBuilder: __safeDI_Module_D_MockConfiguration
	        let safeDIBuilder: (@Sendable (Instantiator<D>) -> C)?
	    }
	}

	extension C {
	    static func __safeDI_init(dBuilder: Instantiator<D>, safeDIBuilder: (@Sendable (Instantiator<D>) -> C)?) -> C {
	        if let safeDIBuilder { safeDIBuilder(dBuilder) } else { C(dBuilder: dBuilder) }
	    }
	}

	/// Configuration for how `Act` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_Act_MockConfiguration {
	    public init(
	        c: __safeDI_Module_C_MockConfiguration = .init(),
	        _ safeDIBuilder: ((sending C) -> Act)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            c: c,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var c: __safeDI_Module_C_MockConfiguration { __safeDI_storage.c }
	    /// Overrides how `Act` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: ((sending C) -> Act)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            c: __safeDI_Module_C_MockConfiguration,
	            safeDIBuilder: ((sending C) -> Act)?
	        ) {
	            self.c = c
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let c: __safeDI_Module_C_MockConfiguration
	        let safeDIBuilder: ((sending C) -> Act)?
	    }
	}

	extension Act {
	    static func __safeDI_init(c: sending C, safeDIBuilder: ((sending C) -> Act)?) -> Act {
	        if let safeDIBuilder { safeDIBuilder(c) } else { Act(c: c) }
	    }
	}

	/// Configuration for how `M` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_M_MockConfiguration {
	    public init(
	        link: __safeDI_Module_Link_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Link) -> M)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            link: link,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var link: __safeDI_Module_Link_MockConfiguration { __safeDI_storage.link }
	    /// Overrides how `M` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Link) -> M)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            link: __safeDI_Module_Link_MockConfiguration,
	            safeDIBuilder: (@Sendable (Link) -> M)?
	        ) {
	            self.link = link
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let link: __safeDI_Module_Link_MockConfiguration
	        let safeDIBuilder: (@Sendable (Link) -> M)?
	    }
	}

	extension M {
	    static func __safeDI_init(link: Link, safeDIBuilder: (@Sendable (Link) -> M)?) -> M {
	        if let safeDIBuilder { safeDIBuilder(link) } else { M(link: link) }
	    }
	}

	/// Configuration for how `A` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_A_MockConfiguration {
	    public init(
	        m: __safeDI_Module_M_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (M) -> A)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            m: m,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var m: __safeDI_Module_M_MockConfiguration { __safeDI_storage.m }
	    /// Overrides how `A` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (M) -> A)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            m: __safeDI_Module_M_MockConfiguration,
	            safeDIBuilder: (@Sendable (M) -> A)?
	        ) {
	            self.m = m
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let m: __safeDI_Module_M_MockConfiguration
	        let safeDIBuilder: (@Sendable (M) -> A)?
	    }
	}

	extension A {
	    static func __safeDI_init(m: M, safeDIBuilder: (@Sendable (M) -> A)?) -> A {
	        if let safeDIBuilder { safeDIBuilder(m) } else { A(m: m) }
	    }
	}
	#endif
	"""

	private static let twoFourFiveSharedChildOfPlainParentBeneathCycleAnotherMockSendsActorOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension R2 {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            n: __safeDI_Module_N_MockConfiguration = .init(),
	            aBuilder: __safeDI_Module_A_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                n: n,
	                aBuilder: aBuilder
	            )
	        }

	        public var n: __safeDI_Module_N_MockConfiguration { __safeDI_storage.n }
	        public var aBuilder: __safeDI_Module_A_MockConfiguration { __safeDI_storage.aBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                n: __safeDI_Module_N_MockConfiguration,
	                aBuilder: __safeDI_Module_A_MockConfiguration
	            ) {
	                self.n = n
	                self.aBuilder = aBuilder
	            }

	            let n: __safeDI_Module_N_MockConfiguration
	            let aBuilder: __safeDI_Module_A_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> R2 {
	        R2.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> R2 {
	        func __safeDI_n() -> N {
	            func __safeDI_c() -> C {
	                func __safeDI_dBuilder() -> D {
	                    func __safeDI_cBuilder() -> C {
	                        let dBuilder = Instantiator<D>(__safeDI_dBuilder)
	                        return C.__safeDI_init(dBuilder: dBuilder, safeDIBuilder: safeDIOverrides.n.c.safeDIBuilder)
	                    }
	                    let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	                    func __safeDI_b() -> B {
	                        func __safeDI_link() -> Link {
	                            return Link.__safeDI_init(timeout: safeDIOverrides.n.c.dBuilder.b.link.timeout(), safeDIBuilder: safeDIOverrides.n.c.dBuilder.b.link.safeDIBuilder)
	                        }
	                        let link: Link = __safeDI_link()
	                        return B.__safeDI_init(link: link, safeDIBuilder: safeDIOverrides.n.c.dBuilder.b.safeDIBuilder)
	                    }
	                    let b: B = __safeDI_b()
	                    return D.__safeDI_init(cBuilder: cBuilder, b: b, safeDIBuilder: safeDIOverrides.n.c.dBuilder.safeDIBuilder)
	                }
	                let dBuilder = Instantiator<D>(__safeDI_dBuilder)
	                return C.__safeDI_init(dBuilder: dBuilder, safeDIBuilder: safeDIOverrides.n.c.safeDIBuilder)
	            }
	            let c: C = __safeDI_c()
	            return N.__safeDI_init(c: c, safeDIBuilder: safeDIOverrides.n.safeDIBuilder)
	        }
	        let n: N = __safeDI_n()
	        let __safeDI_aBuilder__aBuilder_m_safeDIBuilder = safeDIOverrides.aBuilder.m.safeDIBuilder
	        let __safeDI_aBuilder__aBuilder_m_link_safeDIBuilder = safeDIOverrides.aBuilder.m.link.safeDIBuilder
	        let __safeDI_aBuilder__aBuilder_m_link_timeout = safeDIOverrides.aBuilder.m.link.timeout
	        let __safeDI_aBuilder__safeDIBuilder = safeDIOverrides.aBuilder.safeDIBuilder
	        @Sendable nonisolated func __safeDI_aBuilder() -> A {
	            func __safeDI_m() -> M {
	                func __safeDI_link() -> Link {
	                    return Link.__safeDI_init(timeout: __safeDI_aBuilder__aBuilder_m_link_timeout(), safeDIBuilder: __safeDI_aBuilder__aBuilder_m_link_safeDIBuilder)
	                }
	                let link: Link = __safeDI_link()
	                return M.__safeDI_init(link: link, safeDIBuilder: __safeDI_aBuilder__aBuilder_m_safeDIBuilder)
	            }
	            let m: M = __safeDI_m()
	            return A.__safeDI_init(m: m, safeDIBuilder: __safeDI_aBuilder__safeDIBuilder)
	        }
	        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
	        return R2(n: n, aBuilder: aBuilder)
	    }
	}

	extension R2 {
	    public enum __safeDI_R2_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            act: __safeDI_Module_Act_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                act: act
	            )
	        }

	        public var act: __safeDI_Module_Act_MockConfiguration { __safeDI_storage.act }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                act: __safeDI_Module_Act_MockConfiguration
	            ) {
	                self.act = act
	            }

	            let act: __safeDI_Module_Act_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_act() -> Act {
	            let __safeDI_c__act_c_dBuilder_safeDIBuilder = safeDIOverrides.act.c.dBuilder.safeDIBuilder
	            let __safeDI_c__act_c_safeDIBuilder = safeDIOverrides.act.c.safeDIBuilder
	            let __safeDI_c__act_c_dBuilder_b_safeDIBuilder = safeDIOverrides.act.c.dBuilder.b.safeDIBuilder
	            let __safeDI_c__act_c_dBuilder_b_link_safeDIBuilder = safeDIOverrides.act.c.dBuilder.b.link.safeDIBuilder
	            let __safeDI_c__act_c_dBuilder_b_link_timeout = safeDIOverrides.act.c.dBuilder.b.link.timeout
	            func __safeDI_c() -> C {
	                func __safeDI_dBuilder() -> D {
	                    func __safeDI_cBuilder() -> C {
	                        let dBuilder = Instantiator<D>(__safeDI_dBuilder)
	                        return C.__safeDI_init(dBuilder: dBuilder, safeDIBuilder: __safeDI_c__act_c_safeDIBuilder)
	                    }
	                    let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	                    func __safeDI_b() -> B {
	                        func __safeDI_link() -> Link {
	                            return Link.__safeDI_init(timeout: __safeDI_c__act_c_dBuilder_b_link_timeout(), safeDIBuilder: __safeDI_c__act_c_dBuilder_b_link_safeDIBuilder)
	                        }
	                        let link: Link = __safeDI_link()
	                        return B.__safeDI_init(link: link, safeDIBuilder: __safeDI_c__act_c_dBuilder_b_safeDIBuilder)
	                    }
	                    let b: B = __safeDI_b()
	                    return D.__safeDI_init(cBuilder: cBuilder, b: b, safeDIBuilder: __safeDI_c__act_c_dBuilder_safeDIBuilder)
	                }
	                let dBuilder = Instantiator<D>(__safeDI_dBuilder)
	                return C.__safeDI_init(dBuilder: dBuilder, safeDIBuilder: __safeDI_c__act_c_safeDIBuilder)
	            }
	            let c: C = __safeDI_c()
	            return Act.__safeDI_init(c: c, safeDIBuilder: safeDIOverrides.act.safeDIBuilder)
	        }
	        let act: Act = __safeDI_act()
	        return Root(act: act)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `Link` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_Link_MockConfiguration {
	    public init(
	        timeout: @autoclosure @escaping @Sendable () -> Int? = nil,
	        _ safeDIBuilder: (@Sendable (Int) -> Link)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            timeout: timeout,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    /// `nil` keeps the default of `Link`’s `timeout`.
	    public var timeout: @Sendable () -> Int? { __safeDI_storage.timeout }
	    /// Overrides how `Link` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Int) -> Link)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            timeout: @escaping @Sendable () -> Int?,
	            safeDIBuilder: (@Sendable (Int) -> Link)?
	        ) {
	            self.timeout = timeout
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let timeout: @Sendable () -> Int?
	        let safeDIBuilder: (@Sendable (Int) -> Link)?
	    }
	}

	extension Link {
	    static func __safeDI_init(timeout: Int?, safeDIBuilder: (@Sendable (Int) -> Link)?) -> Link {
	        let timeout = timeout ?? (30)
	        return if let safeDIBuilder { safeDIBuilder(timeout) } else { Link(timeout: timeout) }
	    }
	}

	/// Configuration for how `B` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_B_MockConfiguration {
	    public init(
	        link: __safeDI_Module_Link_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Link) -> B)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            link: link,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var link: __safeDI_Module_Link_MockConfiguration { __safeDI_storage.link }
	    /// Overrides how `B` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Link) -> B)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            link: __safeDI_Module_Link_MockConfiguration,
	            safeDIBuilder: (@Sendable (Link) -> B)?
	        ) {
	            self.link = link
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let link: __safeDI_Module_Link_MockConfiguration
	        let safeDIBuilder: (@Sendable (Link) -> B)?
	    }
	}

	extension B {
	    static func __safeDI_init(link: Link, safeDIBuilder: (@Sendable (Link) -> B)?) -> B {
	        if let safeDIBuilder { safeDIBuilder(link) } else { B(link: link) }
	    }
	}

	/// Configuration for how `D` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_D_MockConfiguration {
	    public init(
	        b: __safeDI_Module_B_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            b: b,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var b: __safeDI_Module_B_MockConfiguration { __safeDI_storage.b }
	    /// Overrides how `D` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            b: __safeDI_Module_B_MockConfiguration,
	            safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)?
	        ) {
	            self.b = b
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let b: __safeDI_Module_B_MockConfiguration
	        let safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)?
	    }
	}

	extension D {
	    static func __safeDI_init(cBuilder: Instantiator<C>, b: B, safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)?) -> D {
	        if let safeDIBuilder { safeDIBuilder(cBuilder, b) } else { D(cBuilder: cBuilder, b: b) }
	    }
	}

	/// Configuration for how `C` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_C_MockConfiguration {
	    public init(
	        dBuilder: __safeDI_Module_D_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Instantiator<D>) -> C)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            dBuilder: dBuilder,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var dBuilder: __safeDI_Module_D_MockConfiguration { __safeDI_storage.dBuilder }
	    /// Overrides how `C` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Instantiator<D>) -> C)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            dBuilder: __safeDI_Module_D_MockConfiguration,
	            safeDIBuilder: (@Sendable (Instantiator<D>) -> C)?
	        ) {
	            self.dBuilder = dBuilder
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let dBuilder: __safeDI_Module_D_MockConfiguration
	        let safeDIBuilder: (@Sendable (Instantiator<D>) -> C)?
	    }
	}

	extension C {
	    static func __safeDI_init(dBuilder: Instantiator<D>, safeDIBuilder: (@Sendable (Instantiator<D>) -> C)?) -> C {
	        if let safeDIBuilder { safeDIBuilder(dBuilder) } else { C(dBuilder: dBuilder) }
	    }
	}

	/// Configuration for how `N` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_N_MockConfiguration {
	    public init(
	        c: __safeDI_Module_C_MockConfiguration = .init(),
	        _ safeDIBuilder: ((C) -> N)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            c: c,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var c: __safeDI_Module_C_MockConfiguration { __safeDI_storage.c }
	    /// Overrides how `N` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: ((C) -> N)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            c: __safeDI_Module_C_MockConfiguration,
	            safeDIBuilder: ((C) -> N)?
	        ) {
	            self.c = c
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let c: __safeDI_Module_C_MockConfiguration
	        let safeDIBuilder: ((C) -> N)?
	    }
	}

	extension N {
	    static func __safeDI_init(c: C, safeDIBuilder: ((C) -> N)?) -> N {
	        if let safeDIBuilder { safeDIBuilder(c) } else { N(c: c) }
	    }
	}

	/// Configuration for how `M` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_M_MockConfiguration {
	    public init(
	        link: __safeDI_Module_Link_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Link) -> M)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            link: link,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var link: __safeDI_Module_Link_MockConfiguration { __safeDI_storage.link }
	    /// Overrides how `M` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Link) -> M)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            link: __safeDI_Module_Link_MockConfiguration,
	            safeDIBuilder: (@Sendable (Link) -> M)?
	        ) {
	            self.link = link
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let link: __safeDI_Module_Link_MockConfiguration
	        let safeDIBuilder: (@Sendable (Link) -> M)?
	    }
	}

	extension M {
	    static func __safeDI_init(link: Link, safeDIBuilder: (@Sendable (Link) -> M)?) -> M {
	        if let safeDIBuilder { safeDIBuilder(link) } else { M(link: link) }
	    }
	}

	/// Configuration for how `A` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_A_MockConfiguration {
	    public init(
	        m: __safeDI_Module_M_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (M) -> A)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            m: m,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var m: __safeDI_Module_M_MockConfiguration { __safeDI_storage.m }
	    /// Overrides how `A` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (M) -> A)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            m: __safeDI_Module_M_MockConfiguration,
	            safeDIBuilder: (@Sendable (M) -> A)?
	        ) {
	            self.m = m
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let m: __safeDI_Module_M_MockConfiguration
	        let safeDIBuilder: (@Sendable (M) -> A)?
	    }
	}

	extension A {
	    static func __safeDI_init(m: M, safeDIBuilder: (@Sendable (M) -> A)?) -> A {
	        if let safeDIBuilder { safeDIBuilder(m) } else { A(m: m) }
	    }
	}

	/// Configuration for how `Act` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_Act_MockConfiguration {
	    public init(
	        c: __safeDI_Module_C_MockConfiguration = .init(),
	        _ safeDIBuilder: ((sending C) -> Act)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            c: c,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var c: __safeDI_Module_C_MockConfiguration { __safeDI_storage.c }
	    /// Overrides how `Act` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: ((sending C) -> Act)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            c: __safeDI_Module_C_MockConfiguration,
	            safeDIBuilder: ((sending C) -> Act)?
	        ) {
	            self.c = c
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let c: __safeDI_Module_C_MockConfiguration
	        let safeDIBuilder: ((sending C) -> Act)?
	    }
	}

	extension Act {
	    static func __safeDI_init(c: sending C, safeDIBuilder: ((sending C) -> Act)?) -> Act {
	        if let safeDIBuilder { safeDIBuilder(c) } else { Act(c: c) }
	    }
	}
	#endif
	"""

	private static let twoFourFiveConfiguredSendableChildBuildingChildOfItsOwnLabelOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if DEBUG
	extension S {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            t4: __safeDI_T4_MockConfiguration = .init(),
	            t0: __safeDI_T0_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                t4: t4,
	                t0: t0
	            )
	        }

	        public var t4: __safeDI_T4_MockConfiguration { __safeDI_storage.t4 }
	        public var t0: __safeDI_T0_MockConfiguration { __safeDI_storage.t0 }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                t4: __safeDI_T4_MockConfiguration,
	                t0: __safeDI_T0_MockConfiguration
	            ) {
	                self.t4 = t4
	                self.t0 = t0
	            }

	            let t4: __safeDI_T4_MockConfiguration
	            let t0: __safeDI_T0_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S {
	        S.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S {
	        let __safeDI_t4__t4_t4_safeDIBuilder = safeDIOverrides.t4.t4.safeDIBuilder
	        let __safeDI_t4__t4_t4_timeout = safeDIOverrides.t4.t4.timeout
	        let __safeDI_t4__t4_timeout = safeDIOverrides.t4.timeout
	        let __safeDI_t4__safeDIBuilder = safeDIOverrides.t4.safeDIBuilder
	        @Sendable nonisolated func __safeDI_t4() -> T4 {
	            func __safeDI_t4() -> X {
	                return X.__safeDI_init(timeout: __safeDI_t4__t4_t4_timeout(), safeDIBuilder: __safeDI_t4__t4_t4_safeDIBuilder)
	            }
	            let t4: X = __safeDI_t4()
	            return T4.__safeDI_init(t4: t4, timeout: __safeDI_t4__t4_timeout(), safeDIBuilder: __safeDI_t4__safeDIBuilder)
	        }
	        let t4 = SendableInstantiator<T4>(__safeDI_t4)
	        func __safeDI_t0() -> T0 {
	            let __safeDI_t2__t0_t2_t4_safeDIBuilder = safeDIOverrides.t0.t2.t4.safeDIBuilder
	            let __safeDI_t2__t0_t2_t4_timeout = safeDIOverrides.t0.t2.t4.timeout
	            let __safeDI_t2__t0_t2_t4_t4_safeDIBuilder = safeDIOverrides.t0.t2.t4.t4.safeDIBuilder
	            let __safeDI_t2__t0_t2_t4_t4_timeout = safeDIOverrides.t0.t2.t4.t4.timeout
	            let __safeDI_t2__safeDIBuilder = safeDIOverrides.t0.t2.safeDIBuilder
	            func __safeDI_t2() -> T2 {
	                @Sendable nonisolated func __safeDI_t4() -> T4 {
	                    func __safeDI_t4() -> X {
	                        return X.__safeDI_init(timeout: __safeDI_t2__t0_t2_t4_t4_timeout(), safeDIBuilder: __safeDI_t2__t0_t2_t4_t4_safeDIBuilder)
	                    }
	                    let t4: X = __safeDI_t4()
	                    return T4.__safeDI_init(t4: t4, timeout: __safeDI_t2__t0_t2_t4_timeout(), safeDIBuilder: __safeDI_t2__t0_t2_t4_safeDIBuilder)
	                }
	                let t4 = SendableInstantiator<T4>(__safeDI_t4)
	                return T2.__safeDI_init(t4: t4, safeDIBuilder: __safeDI_t2__safeDIBuilder)
	            }
	            let t2: T2 = __safeDI_t2()
	            return T0.__safeDI_init(t2: t2, safeDIBuilder: safeDIOverrides.t0.safeDIBuilder)
	        }
	        let t0: T0 = __safeDI_t0()
	        return S(t4: t4, t0: t0)
	    }
	}

	extension S {
	    public enum __safeDI_S_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `X` is constructed within the public mock trees of this module.
	nonisolated public struct __safeDI_X_MockConfiguration {
	    public init(
	        timeout: @autoclosure @escaping @Sendable () -> Int? = nil,
	        _ safeDIBuilder: (@Sendable (Int) -> X)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            timeout: timeout,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    /// `nil` keeps the default of `X`’s `timeout`.
	    public var timeout: @Sendable () -> Int? { __safeDI_storage.timeout }
	    /// Overrides how `X` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Int) -> X)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            timeout: @escaping @Sendable () -> Int?,
	            safeDIBuilder: (@Sendable (Int) -> X)?
	        ) {
	            self.timeout = timeout
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let timeout: @Sendable () -> Int?
	        let safeDIBuilder: (@Sendable (Int) -> X)?
	    }
	}

	extension X {
	    static func __safeDI_init(timeout: Int?, safeDIBuilder: (@Sendable (Int) -> X)?) -> X {
	        let timeout = timeout ?? (1)
	        return if let safeDIBuilder { safeDIBuilder(timeout) } else { X(timeout: timeout) }
	    }
	}

	/// Configuration for how `T4` is constructed within the public mock trees of this module.
	nonisolated public struct __safeDI_T4_MockConfiguration {
	    public init(
	        t4: __safeDI_X_MockConfiguration = .init(),
	        timeout: @autoclosure @escaping @Sendable () -> Int? = nil,
	        _ safeDIBuilder: (@Sendable (X, Int) -> T4)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            t4: t4,
	            timeout: timeout,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var t4: __safeDI_X_MockConfiguration { __safeDI_storage.t4 }
	    /// `nil` keeps the default of `T4`’s `timeout`.
	    public var timeout: @Sendable () -> Int? { __safeDI_storage.timeout }
	    /// Overrides how `T4` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (X, Int) -> T4)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            t4: __safeDI_X_MockConfiguration,
	            timeout: @escaping @Sendable () -> Int?,
	            safeDIBuilder: (@Sendable (X, Int) -> T4)?
	        ) {
	            self.t4 = t4
	            self.timeout = timeout
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let t4: __safeDI_X_MockConfiguration
	        let timeout: @Sendable () -> Int?
	        let safeDIBuilder: (@Sendable (X, Int) -> T4)?
	    }
	}

	extension T4 {
	    static func __safeDI_init(t4: X, timeout: Int?, safeDIBuilder: (@Sendable (X, Int) -> T4)?) -> T4 {
	        let timeout = timeout ?? (30)
	        return if let safeDIBuilder { safeDIBuilder(t4, timeout) } else { T4(t4: t4, timeout: timeout) }
	    }
	}

	/// Configuration for how `T2` is constructed within the public mock trees of this module.
	nonisolated public struct __safeDI_T2_MockConfiguration {
	    public init(
	        t4: __safeDI_T4_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            t4: t4,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var t4: __safeDI_T4_MockConfiguration { __safeDI_storage.t4 }
	    /// Overrides how `T2` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            t4: __safeDI_T4_MockConfiguration,
	            safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)?
	        ) {
	            self.t4 = t4
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let t4: __safeDI_T4_MockConfiguration
	        let safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)?
	    }
	}

	extension T2 {
	    static func __safeDI_init(t4: SendableInstantiator<T4>, safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)?) -> T2 {
	        if let safeDIBuilder { safeDIBuilder(t4) } else { T2(t4: t4) }
	    }
	}

	/// Configuration for how `T0` is constructed within the public mock trees of this module.
	nonisolated public struct __safeDI_T0_MockConfiguration {
	    public init(
	        t2: __safeDI_T2_MockConfiguration = .init(),
	        _ safeDIBuilder: ((sending T2) -> T0)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            t2: t2,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var t2: __safeDI_T2_MockConfiguration { __safeDI_storage.t2 }
	    /// Overrides how `T0` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: ((sending T2) -> T0)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            t2: __safeDI_T2_MockConfiguration,
	            safeDIBuilder: ((sending T2) -> T0)?
	        ) {
	            self.t2 = t2
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let t2: __safeDI_T2_MockConfiguration
	        let safeDIBuilder: ((sending T2) -> T0)?
	    }
	}

	extension T0 {
	    static func __safeDI_init(t2: sending T2, safeDIBuilder: ((sending T2) -> T0)?) -> T0 {
	        if let safeDIBuilder { safeDIBuilder(t2) } else { T0(t2: t2) }
	    }
	}
	#endif
	"""

	private static let twoFourFiveConfiguredSendableChildOfRootAndActorArgumentOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension S {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            t4Builder: __safeDI_Module_T4_MockConfiguration = .init(),
	            t0: __safeDI_Module_T0_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                t4Builder: t4Builder,
	                t0: t0
	            )
	        }

	        public var t4Builder: __safeDI_Module_T4_MockConfiguration { __safeDI_storage.t4Builder }
	        public var t0: __safeDI_Module_T0_MockConfiguration { __safeDI_storage.t0 }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                t4Builder: __safeDI_Module_T4_MockConfiguration,
	                t0: __safeDI_Module_T0_MockConfiguration
	            ) {
	                self.t4Builder = t4Builder
	                self.t0 = t0
	            }

	            let t4Builder: __safeDI_Module_T4_MockConfiguration
	            let t0: __safeDI_Module_T0_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S {
	        S.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S {
	        let __safeDI_t4Builder__t4Builder_timeout = safeDIOverrides.t4Builder.timeout
	        let __safeDI_t4Builder__safeDIBuilder = safeDIOverrides.t4Builder.safeDIBuilder
	        @Sendable nonisolated func __safeDI_t4Builder() -> T4 {
	            T4.__safeDI_init(timeout: __safeDI_t4Builder__t4Builder_timeout(), safeDIBuilder: __safeDI_t4Builder__safeDIBuilder)
	        }
	        let t4Builder = SendableInstantiator<T4>(__safeDI_t4Builder)
	        func __safeDI_t0() -> T0 {
	            let __safeDI_t2__t0_t2_t4Builder_safeDIBuilder = safeDIOverrides.t0.t2.t4Builder.safeDIBuilder
	            let __safeDI_t2__t0_t2_t4Builder_timeout = safeDIOverrides.t0.t2.t4Builder.timeout
	            let __safeDI_t2__safeDIBuilder = safeDIOverrides.t0.t2.safeDIBuilder
	            func __safeDI_t2() -> T2 {
	                @Sendable nonisolated func __safeDI_t4Builder() -> T4 {
	                    T4.__safeDI_init(timeout: __safeDI_t2__t0_t2_t4Builder_timeout(), safeDIBuilder: __safeDI_t2__t0_t2_t4Builder_safeDIBuilder)
	                }
	                let t4Builder = SendableInstantiator<T4>(__safeDI_t4Builder)
	                return T2.__safeDI_init(t4Builder: t4Builder, safeDIBuilder: __safeDI_t2__safeDIBuilder)
	            }
	            let t2: T2 = __safeDI_t2()
	            return T0.__safeDI_init(t2: t2, safeDIBuilder: safeDIOverrides.t0.safeDIBuilder)
	        }
	        let t0: T0 = __safeDI_t0()
	        return S(t4Builder: t4Builder, t0: t0)
	    }
	}

	extension S {
	    public enum __safeDI_S_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `T4` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_T4_MockConfiguration {
	    public init(
	        timeout: @autoclosure @escaping @Sendable () -> Int? = nil,
	        _ safeDIBuilder: (@Sendable (Int) -> T4)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            timeout: timeout,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    /// `nil` keeps the default of `T4`’s `timeout`.
	    public var timeout: @Sendable () -> Int? { __safeDI_storage.timeout }
	    /// Overrides how `T4` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Int) -> T4)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            timeout: @escaping @Sendable () -> Int?,
	            safeDIBuilder: (@Sendable (Int) -> T4)?
	        ) {
	            self.timeout = timeout
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let timeout: @Sendable () -> Int?
	        let safeDIBuilder: (@Sendable (Int) -> T4)?
	    }
	}

	extension T4 {
	    static func __safeDI_init(timeout: Int?, safeDIBuilder: (@Sendable (Int) -> T4)?) -> T4 {
	        let timeout = timeout ?? (30)
	        return if let safeDIBuilder { safeDIBuilder(timeout) } else { T4(timeout: timeout) }
	    }
	}

	/// Configuration for how `T2` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_T2_MockConfiguration {
	    public init(
	        t4Builder: __safeDI_Module_T4_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            t4Builder: t4Builder,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var t4Builder: __safeDI_Module_T4_MockConfiguration { __safeDI_storage.t4Builder }
	    /// Overrides how `T2` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            t4Builder: __safeDI_Module_T4_MockConfiguration,
	            safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)?
	        ) {
	            self.t4Builder = t4Builder
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let t4Builder: __safeDI_Module_T4_MockConfiguration
	        let safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)?
	    }
	}

	extension T2 {
	    static func __safeDI_init(t4Builder: SendableInstantiator<T4>, safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)?) -> T2 {
	        if let safeDIBuilder { safeDIBuilder(t4Builder) } else { T2(t4Builder: t4Builder) }
	    }
	}

	/// Configuration for how `T0` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_T0_MockConfiguration {
	    public init(
	        t2: __safeDI_Module_T2_MockConfiguration = .init(),
	        _ safeDIBuilder: ((sending T2) -> T0)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            t2: t2,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var t2: __safeDI_Module_T2_MockConfiguration { __safeDI_storage.t2 }
	    /// Overrides how `T0` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: ((sending T2) -> T0)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            t2: __safeDI_Module_T2_MockConfiguration,
	            safeDIBuilder: ((sending T2) -> T0)?
	        ) {
	            self.t2 = t2
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let t2: __safeDI_Module_T2_MockConfiguration
	        let safeDIBuilder: ((sending T2) -> T0)?
	    }
	}

	extension T0 {
	    static func __safeDI_init(t2: sending T2, safeDIBuilder: ((sending T2) -> T0)?) -> T0 {
	        if let safeDIBuilder { safeDIBuilder(t2) } else { T0(t2: t2) }
	    }
	}
	#endif
	"""

	private static let twoFourFiveSendableChildOfRootAndActorArgumentOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension S {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            t4Builder: (@Sendable () -> T4)? = nil,
	            t0: __safeDI_Module_T0_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                t4Builder: t4Builder,
	                t0: t0
	            )
	        }

	        public var t4Builder: (@Sendable () -> T4)? { __safeDI_storage.t4Builder }
	        public var t0: __safeDI_Module_T0_MockConfiguration { __safeDI_storage.t0 }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                t4Builder: (@Sendable () -> T4)?,
	                t0: __safeDI_Module_T0_MockConfiguration
	            ) {
	                self.t4Builder = t4Builder
	                self.t0 = t0
	            }

	            let t4Builder: (@Sendable () -> T4)?
	            let t0: __safeDI_Module_T0_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S {
	        S.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S {
	        let __safeDI_t4Builder__safeDIBuilder = safeDIOverrides.t4Builder
	        @Sendable nonisolated func __safeDI_t4Builder() -> T4 {
	            if let safeDIBuilder = __safeDI_t4Builder__safeDIBuilder { safeDIBuilder() } else { T4() }
	        }
	        let t4Builder = SendableInstantiator<T4>(__safeDI_t4Builder)
	        func __safeDI_t0() -> T0 {
	            let __safeDI_t2__t0_t2_t4Builder_safeDIBuilder = safeDIOverrides.t0.t2.t4Builder
	            let __safeDI_t2__safeDIBuilder = safeDIOverrides.t0.t2.safeDIBuilder
	            func __safeDI_t2() -> T2 {
	                @Sendable nonisolated func __safeDI_t4Builder() -> T4 {
	                    if let safeDIBuilder = __safeDI_t2__t0_t2_t4Builder_safeDIBuilder { safeDIBuilder() } else { T4() }
	                }
	                let t4Builder = SendableInstantiator<T4>(__safeDI_t4Builder)
	                return T2.__safeDI_init(t4Builder: t4Builder, safeDIBuilder: __safeDI_t2__safeDIBuilder)
	            }
	            let t2: T2 = __safeDI_t2()
	            return T0.__safeDI_init(t2: t2, safeDIBuilder: safeDIOverrides.t0.safeDIBuilder)
	        }
	        let t0: T0 = __safeDI_t0()
	        return S(t4Builder: t4Builder, t0: t0)
	    }
	}

	extension S {
	    public enum __safeDI_S_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `T2` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_T2_MockConfiguration {
	    public init(
	        t4Builder: (@Sendable () -> T4)? = nil,
	        _ safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            t4Builder: t4Builder,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var t4Builder: (@Sendable () -> T4)? { __safeDI_storage.t4Builder }
	    /// Overrides how `T2` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            t4Builder: (@Sendable () -> T4)?,
	            safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)?
	        ) {
	            self.t4Builder = t4Builder
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let t4Builder: (@Sendable () -> T4)?
	        let safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)?
	    }
	}

	extension T2 {
	    static func __safeDI_init(t4Builder: SendableInstantiator<T4>, safeDIBuilder: (@Sendable (SendableInstantiator<T4>) -> T2)?) -> T2 {
	        if let safeDIBuilder { safeDIBuilder(t4Builder) } else { T2(t4Builder: t4Builder) }
	    }
	}

	/// Configuration for how `T0` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_T0_MockConfiguration {
	    public init(
	        t2: __safeDI_Module_T2_MockConfiguration = .init(),
	        _ safeDIBuilder: ((sending T2) -> T0)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            t2: t2,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var t2: __safeDI_Module_T2_MockConfiguration { __safeDI_storage.t2 }
	    /// Overrides how `T0` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: ((sending T2) -> T0)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            t2: __safeDI_Module_T2_MockConfiguration,
	            safeDIBuilder: ((sending T2) -> T0)?
	        ) {
	            self.t2 = t2
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let t2: __safeDI_Module_T2_MockConfiguration
	        let safeDIBuilder: ((sending T2) -> T0)?
	    }
	}

	extension T0 {
	    static func __safeDI_init(t2: sending T2, safeDIBuilder: ((sending T2) -> T0)?) -> T0 {
	        if let safeDIBuilder { safeDIBuilder(t2) } else { T0(t2: t2) }
	    }
	}
	#endif
	"""

	private static let twoFourFiveSharedChildOfPlainParentBeneathCycleOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            aBuilder: __safeDI_Module_A_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                aBuilder: aBuilder
	            )
	        }

	        public var aBuilder: __safeDI_Module_A_MockConfiguration { __safeDI_storage.aBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                aBuilder: __safeDI_Module_A_MockConfiguration
	            ) {
	                self.aBuilder = aBuilder
	            }

	            let aBuilder: __safeDI_Module_A_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        let __safeDI_aBuilder__aBuilder_x_safeDIBuilder = safeDIOverrides.aBuilder.x.safeDIBuilder
	        let __safeDI_aBuilder__aBuilder_x_c_safeDIBuilder = safeDIOverrides.aBuilder.x.c.safeDIBuilder
	        let __safeDI_aBuilder__aBuilder_x_c_dBuilder_safeDIBuilder = safeDIOverrides.aBuilder.x.c.dBuilder.safeDIBuilder
	        let __safeDI_aBuilder__aBuilder_x_c_dBuilder_b_safeDIBuilder = safeDIOverrides.aBuilder.x.c.dBuilder.b.safeDIBuilder
	        let __safeDI_aBuilder__aBuilder_x_c_dBuilder_b_link_safeDIBuilder = safeDIOverrides.aBuilder.x.c.dBuilder.b.link.safeDIBuilder
	        let __safeDI_aBuilder__aBuilder_x_c_dBuilder_b_link_timeout = safeDIOverrides.aBuilder.x.c.dBuilder.b.link.timeout
	        let __safeDI_aBuilder__aBuilder_x_link_safeDIBuilder = safeDIOverrides.aBuilder.x.link.safeDIBuilder
	        let __safeDI_aBuilder__aBuilder_x_link_timeout = safeDIOverrides.aBuilder.x.link.timeout
	        let __safeDI_aBuilder__safeDIBuilder = safeDIOverrides.aBuilder.safeDIBuilder
	        @Sendable nonisolated func __safeDI_aBuilder() -> A {
	            func __safeDI_x() -> X {
	                func __safeDI_c() -> C {
	                    func __safeDI_dBuilder() -> D {
	                        func __safeDI_cBuilder() -> C {
	                            let dBuilder = Instantiator<D>(__safeDI_dBuilder)
	                            return C.__safeDI_init(dBuilder: dBuilder, safeDIBuilder: __safeDI_aBuilder__aBuilder_x_c_safeDIBuilder)
	                        }
	                        let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	                        func __safeDI_b() -> B {
	                            func __safeDI_link() -> Link {
	                                return Link.__safeDI_init(timeout: __safeDI_aBuilder__aBuilder_x_c_dBuilder_b_link_timeout(), safeDIBuilder: __safeDI_aBuilder__aBuilder_x_c_dBuilder_b_link_safeDIBuilder)
	                            }
	                            let link: Link = __safeDI_link()
	                            return B.__safeDI_init(link: link, safeDIBuilder: __safeDI_aBuilder__aBuilder_x_c_dBuilder_b_safeDIBuilder)
	                        }
	                        let b: B = __safeDI_b()
	                        return D.__safeDI_init(cBuilder: cBuilder, b: b, safeDIBuilder: __safeDI_aBuilder__aBuilder_x_c_dBuilder_safeDIBuilder)
	                    }
	                    let dBuilder = Instantiator<D>(__safeDI_dBuilder)
	                    return C.__safeDI_init(dBuilder: dBuilder, safeDIBuilder: __safeDI_aBuilder__aBuilder_x_c_safeDIBuilder)
	                }
	                let c: C = __safeDI_c()
	                func __safeDI_link() -> Link {
	                    return Link.__safeDI_init(timeout: __safeDI_aBuilder__aBuilder_x_link_timeout(), safeDIBuilder: __safeDI_aBuilder__aBuilder_x_link_safeDIBuilder)
	                }
	                let link: Link = __safeDI_link()
	                return X.__safeDI_init(c: c, link: link, safeDIBuilder: __safeDI_aBuilder__aBuilder_x_safeDIBuilder)
	            }
	            let x: X = __safeDI_x()
	            return A.__safeDI_init(x: x, safeDIBuilder: __safeDI_aBuilder__safeDIBuilder)
	        }
	        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
	        return Root(aBuilder: aBuilder)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `Link` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_Link_MockConfiguration {
	    public init(
	        timeout: @autoclosure @escaping @Sendable () -> Int? = nil,
	        _ safeDIBuilder: (@Sendable (Int) -> Link)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            timeout: timeout,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    /// `nil` keeps the default of `Link`’s `timeout`.
	    public var timeout: @Sendable () -> Int? { __safeDI_storage.timeout }
	    /// Overrides how `Link` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Int) -> Link)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            timeout: @escaping @Sendable () -> Int?,
	            safeDIBuilder: (@Sendable (Int) -> Link)?
	        ) {
	            self.timeout = timeout
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let timeout: @Sendable () -> Int?
	        let safeDIBuilder: (@Sendable (Int) -> Link)?
	    }
	}

	extension Link {
	    static func __safeDI_init(timeout: Int?, safeDIBuilder: (@Sendable (Int) -> Link)?) -> Link {
	        let timeout = timeout ?? (30)
	        return if let safeDIBuilder { safeDIBuilder(timeout) } else { Link(timeout: timeout) }
	    }
	}

	/// Configuration for how `B` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_B_MockConfiguration {
	    public init(
	        link: __safeDI_Module_Link_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Link) -> B)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            link: link,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var link: __safeDI_Module_Link_MockConfiguration { __safeDI_storage.link }
	    /// Overrides how `B` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Link) -> B)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            link: __safeDI_Module_Link_MockConfiguration,
	            safeDIBuilder: (@Sendable (Link) -> B)?
	        ) {
	            self.link = link
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let link: __safeDI_Module_Link_MockConfiguration
	        let safeDIBuilder: (@Sendable (Link) -> B)?
	    }
	}

	extension B {
	    static func __safeDI_init(link: Link, safeDIBuilder: (@Sendable (Link) -> B)?) -> B {
	        if let safeDIBuilder { safeDIBuilder(link) } else { B(link: link) }
	    }
	}

	/// Configuration for how `D` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_D_MockConfiguration {
	    public init(
	        b: __safeDI_Module_B_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            b: b,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var b: __safeDI_Module_B_MockConfiguration { __safeDI_storage.b }
	    /// Overrides how `D` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            b: __safeDI_Module_B_MockConfiguration,
	            safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)?
	        ) {
	            self.b = b
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let b: __safeDI_Module_B_MockConfiguration
	        let safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)?
	    }
	}

	extension D {
	    static func __safeDI_init(cBuilder: Instantiator<C>, b: B, safeDIBuilder: (@Sendable (Instantiator<C>, B) -> D)?) -> D {
	        if let safeDIBuilder { safeDIBuilder(cBuilder, b) } else { D(cBuilder: cBuilder, b: b) }
	    }
	}

	/// Configuration for how `C` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_C_MockConfiguration {
	    public init(
	        dBuilder: __safeDI_Module_D_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Instantiator<D>) -> C)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            dBuilder: dBuilder,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var dBuilder: __safeDI_Module_D_MockConfiguration { __safeDI_storage.dBuilder }
	    /// Overrides how `C` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Instantiator<D>) -> C)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            dBuilder: __safeDI_Module_D_MockConfiguration,
	            safeDIBuilder: (@Sendable (Instantiator<D>) -> C)?
	        ) {
	            self.dBuilder = dBuilder
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let dBuilder: __safeDI_Module_D_MockConfiguration
	        let safeDIBuilder: (@Sendable (Instantiator<D>) -> C)?
	    }
	}

	extension C {
	    static func __safeDI_init(dBuilder: Instantiator<D>, safeDIBuilder: (@Sendable (Instantiator<D>) -> C)?) -> C {
	        if let safeDIBuilder { safeDIBuilder(dBuilder) } else { C(dBuilder: dBuilder) }
	    }
	}

	/// Configuration for how `X` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_X_MockConfiguration {
	    public init(
	        c: __safeDI_Module_C_MockConfiguration = .init(),
	        link: __safeDI_Module_Link_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (C, Link) -> X)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            c: c,
	            link: link,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var c: __safeDI_Module_C_MockConfiguration { __safeDI_storage.c }
	    public var link: __safeDI_Module_Link_MockConfiguration { __safeDI_storage.link }
	    /// Overrides how `X` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (C, Link) -> X)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            c: __safeDI_Module_C_MockConfiguration,
	            link: __safeDI_Module_Link_MockConfiguration,
	            safeDIBuilder: (@Sendable (C, Link) -> X)?
	        ) {
	            self.c = c
	            self.link = link
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let c: __safeDI_Module_C_MockConfiguration
	        let link: __safeDI_Module_Link_MockConfiguration
	        let safeDIBuilder: (@Sendable (C, Link) -> X)?
	    }
	}

	extension X {
	    static func __safeDI_init(c: C, link: Link, safeDIBuilder: (@Sendable (C, Link) -> X)?) -> X {
	        if let safeDIBuilder { safeDIBuilder(c, link) } else { X(c: c, link: link) }
	    }
	}

	/// Configuration for how `A` is constructed within the public mock trees of module `Module`.
	nonisolated public struct __safeDI_Module_A_MockConfiguration {
	    public init(
	        x: __safeDI_Module_X_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (X) -> A)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            x: x,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var x: __safeDI_Module_X_MockConfiguration { __safeDI_storage.x }
	    /// Overrides how `A` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (X) -> A)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            x: __safeDI_Module_X_MockConfiguration,
	            safeDIBuilder: (@Sendable (X) -> A)?
	        ) {
	            self.x = x
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let x: __safeDI_Module_X_MockConfiguration
	        let safeDIBuilder: (@Sendable (X) -> A)?
	    }
	}

	extension A {
	    static func __safeDI_init(x: X, safeDIBuilder: (@Sendable (X) -> A)?) -> A {
	        if let safeDIBuilder { safeDIBuilder(x) } else { A(x: x) }
	    }
	}
	#endif
	"""

	private static let twoFourFiveSharedSendableChildOfPlainAndSendableParentsOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            panel: __safeDI_SafeDICodegenVerification_Panel_MockConfiguration = .init(),
	            sheetBuilder: __safeDI_SafeDICodegenVerification_Sheet_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                panel: panel,
	                sheetBuilder: sheetBuilder
	            )
	        }

	        public var panel: __safeDI_SafeDICodegenVerification_Panel_MockConfiguration { __safeDI_storage.panel }
	        public var sheetBuilder: __safeDI_SafeDICodegenVerification_Sheet_MockConfiguration { __safeDI_storage.sheetBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                panel: __safeDI_SafeDICodegenVerification_Panel_MockConfiguration,
	                sheetBuilder: __safeDI_SafeDICodegenVerification_Sheet_MockConfiguration
	            ) {
	                self.panel = panel
	                self.sheetBuilder = sheetBuilder
	            }

	            let panel: __safeDI_SafeDICodegenVerification_Panel_MockConfiguration
	            let sheetBuilder: __safeDI_SafeDICodegenVerification_Sheet_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_panel() -> Panel {
	            func __safeDI_sheet() -> Sheet {
	                let __safeDI_badgeBuilder__safeDIBuilder = safeDIOverrides.panel.sheet.badgeBuilder
	                @Sendable nonisolated func __safeDI_badgeBuilder() -> Badge {
	                    if let safeDIBuilder = __safeDI_badgeBuilder__safeDIBuilder { safeDIBuilder() } else { Badge() }
	                }
	                let badgeBuilder = SendableInstantiator<Badge>(__safeDI_badgeBuilder)
	                return Sheet.__safeDI_init(badgeBuilder: badgeBuilder, safeDIBuilder: safeDIOverrides.panel.sheet.safeDIBuilder)
	            }
	            let sheet: Sheet = __safeDI_sheet()
	            return Panel.__safeDI_init(sheet: sheet, safeDIBuilder: safeDIOverrides.panel.safeDIBuilder)
	        }
	        let panel: Panel = __safeDI_panel()
	        let __safeDI_sheetBuilder__sheetBuilder_badgeBuilder_safeDIBuilder = safeDIOverrides.sheetBuilder.badgeBuilder
	        let __safeDI_sheetBuilder__safeDIBuilder = safeDIOverrides.sheetBuilder.safeDIBuilder
	        @Sendable nonisolated func __safeDI_sheetBuilder() -> Sheet {
	            @Sendable nonisolated func __safeDI_badgeBuilder() -> Badge {
	                if let safeDIBuilder = __safeDI_sheetBuilder__sheetBuilder_badgeBuilder_safeDIBuilder { safeDIBuilder() } else { Badge() }
	            }
	            let badgeBuilder = SendableInstantiator<Badge>(__safeDI_badgeBuilder)
	            return Sheet.__safeDI_init(badgeBuilder: badgeBuilder, safeDIBuilder: __safeDI_sheetBuilder__safeDIBuilder)
	        }
	        let sheetBuilder = SendableInstantiator<Sheet>(__safeDI_sheetBuilder)
	        return Root(panel: panel, sheetBuilder: sheetBuilder)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `Sheet` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Sheet_MockConfiguration {
	    public init(
	        badgeBuilder: (@Sendable () -> Badge)? = nil,
	        _ safeDIBuilder: (@Sendable (SendableInstantiator<Badge>) -> Sheet)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            badgeBuilder: badgeBuilder,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var badgeBuilder: (@Sendable () -> Badge)? { __safeDI_storage.badgeBuilder }
	    /// Overrides how `Sheet` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (SendableInstantiator<Badge>) -> Sheet)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            badgeBuilder: (@Sendable () -> Badge)?,
	            safeDIBuilder: (@Sendable (SendableInstantiator<Badge>) -> Sheet)?
	        ) {
	            self.badgeBuilder = badgeBuilder
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let badgeBuilder: (@Sendable () -> Badge)?
	        let safeDIBuilder: (@Sendable (SendableInstantiator<Badge>) -> Sheet)?
	    }
	}

	extension Sheet {
	    static func __safeDI_init(badgeBuilder: SendableInstantiator<Badge>, safeDIBuilder: (@Sendable (SendableInstantiator<Badge>) -> Sheet)?) -> Sheet {
	        if let safeDIBuilder { safeDIBuilder(badgeBuilder) } else { Sheet(badgeBuilder: badgeBuilder) }
	    }
	}

	/// Configuration for how `Panel` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Panel_MockConfiguration {
	    public init(
	        sheet: __safeDI_SafeDICodegenVerification_Sheet_MockConfiguration = .init(),
	        _ safeDIBuilder: ((Sheet) -> Panel)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            sheet: sheet,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var sheet: __safeDI_SafeDICodegenVerification_Sheet_MockConfiguration { __safeDI_storage.sheet }
	    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: ((Sheet) -> Panel)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            sheet: __safeDI_SafeDICodegenVerification_Sheet_MockConfiguration,
	            safeDIBuilder: ((Sheet) -> Panel)?
	        ) {
	            self.sheet = sheet
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let sheet: __safeDI_SafeDICodegenVerification_Sheet_MockConfiguration
	        let safeDIBuilder: ((Sheet) -> Panel)?
	    }
	}

	extension Panel {
	    static func __safeDI_init(sheet: Sheet, safeDIBuilder: ((Sheet) -> Panel)?) -> Panel {
	        if let safeDIBuilder { safeDIBuilder(sheet) } else { Panel(sheet: sheet) }
	    }
	}
	#endif
	"""

	private static let twoFourFiveSharedChildWithNonRootPlainParentOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            screenBuilder: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration = .init(),
	            screen: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screenBuilder: screenBuilder,
	                screen: screen
	            )
	        }

	        public var screenBuilder: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration { __safeDI_storage.screenBuilder }
	        public var screen: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration { __safeDI_storage.screen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                screenBuilder: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration,
	                screen: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration
	            ) {
	                self.screenBuilder = screenBuilder
	                self.screen = screen
	            }

	            let screenBuilder: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration
	            let screen: __safeDI_SafeDICodegenVerification_Screen_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        let __safeDI_screenBuilder__screenBuilder_link_safeDIBuilder = safeDIOverrides.screenBuilder.link.safeDIBuilder
	        let __safeDI_screenBuilder__screenBuilder_link_timeout = safeDIOverrides.screenBuilder.link.timeout
	        let __safeDI_screenBuilder__screenBuilder_link_tag_safeDIBuilder = safeDIOverrides.screenBuilder.link.tag.safeDIBuilder
	        let __safeDI_screenBuilder__screenBuilder_link_tag_marker = safeDIOverrides.screenBuilder.link.tag.marker
	        let __safeDI_screenBuilder__safeDIBuilder = safeDIOverrides.screenBuilder.safeDIBuilder
	        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
	            func __safeDI_link() -> Link {
	                func __safeDI_tag() -> Tag {
	                    return Tag.__safeDI_init(marker: __safeDI_screenBuilder__screenBuilder_link_tag_marker(), safeDIBuilder: __safeDI_screenBuilder__screenBuilder_link_tag_safeDIBuilder)
	                }
	                let tag: Tag = __safeDI_tag()
	                return Link.__safeDI_init(tag: tag, timeout: __safeDI_screenBuilder__screenBuilder_link_timeout(), safeDIBuilder: __safeDI_screenBuilder__screenBuilder_link_safeDIBuilder)
	            }
	            let link: Link = __safeDI_link()
	            return Screen.__safeDI_init(link: link, safeDIBuilder: __safeDI_screenBuilder__safeDIBuilder)
	        }
	        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
	        func __safeDI_screen() -> Screen {
	            func __safeDI_link() -> Link {
	                func __safeDI_tag() -> Tag {
	                    return Tag.__safeDI_init(marker: safeDIOverrides.screen.link.tag.marker(), safeDIBuilder: safeDIOverrides.screen.link.tag.safeDIBuilder)
	                }
	                let tag: Tag = __safeDI_tag()
	                return Link.__safeDI_init(tag: tag, timeout: safeDIOverrides.screen.link.timeout(), safeDIBuilder: safeDIOverrides.screen.link.safeDIBuilder)
	            }
	            let link: Link = __safeDI_link()
	            return Screen.__safeDI_init(link: link, safeDIBuilder: safeDIOverrides.screen.safeDIBuilder)
	        }
	        let screen: Screen = __safeDI_screen()
	        return Root(screenBuilder: screenBuilder, screen: screen)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `Tag` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Tag_MockConfiguration {
	    public init(
	        marker: @autoclosure @escaping @Sendable () -> String? = nil,
	        _ safeDIBuilder: (@Sendable (String) -> Tag)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            marker: marker,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    /// `nil` keeps the default of `Tag`’s `marker`.
	    public var marker: @Sendable () -> String? { __safeDI_storage.marker }
	    /// Overrides how `Tag` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (String) -> Tag)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            marker: @escaping @Sendable () -> String?,
	            safeDIBuilder: (@Sendable (String) -> Tag)?
	        ) {
	            self.marker = marker
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let marker: @Sendable () -> String?
	        let safeDIBuilder: (@Sendable (String) -> Tag)?
	    }
	}

	extension Tag {
	    static func __safeDI_init(marker: String?, safeDIBuilder: (@Sendable (String) -> Tag)?) -> Tag {
	        let marker = marker ?? ("default")
	        return if let safeDIBuilder { safeDIBuilder(marker) } else { Tag(marker: marker) }
	    }
	}

	/// Configuration for how `Link` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Link_MockConfiguration {
	    public init(
	        tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration = .init(),
	        timeout: @autoclosure @escaping @Sendable () -> Int? = nil,
	        _ safeDIBuilder: (@Sendable (Tag, Int) -> Link)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            tag: tag,
	            timeout: timeout,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration { __safeDI_storage.tag }
	    /// `nil` keeps the default of `Link`’s `timeout`.
	    public var timeout: @Sendable () -> Int? { __safeDI_storage.timeout }
	    /// Overrides how `Link` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Tag, Int) -> Link)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration,
	            timeout: @escaping @Sendable () -> Int?,
	            safeDIBuilder: (@Sendable (Tag, Int) -> Link)?
	        ) {
	            self.tag = tag
	            self.timeout = timeout
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let tag: __safeDI_SafeDICodegenVerification_Tag_MockConfiguration
	        let timeout: @Sendable () -> Int?
	        let safeDIBuilder: (@Sendable (Tag, Int) -> Link)?
	    }
	}

	extension Link {
	    static func __safeDI_init(tag: Tag, timeout: Int?, safeDIBuilder: (@Sendable (Tag, Int) -> Link)?) -> Link {
	        let timeout = timeout ?? (30)
	        return if let safeDIBuilder { safeDIBuilder(tag, timeout) } else { Link(tag: tag, timeout: timeout) }
	    }
	}

	/// Configuration for how `Screen` is constructed within the public mock trees of module `SafeDICodegenVerification`.
	nonisolated public struct __safeDI_SafeDICodegenVerification_Screen_MockConfiguration {
	    public init(
	        link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration = .init(),
	        _ safeDIBuilder: (@Sendable (Link) -> Screen)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            link: link,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration { __safeDI_storage.link }
	    /// Overrides how `Screen` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Link) -> Screen)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration,
	            safeDIBuilder: (@Sendable (Link) -> Screen)?
	        ) {
	            self.link = link
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let link: __safeDI_SafeDICodegenVerification_Link_MockConfiguration
	        let safeDIBuilder: (@Sendable (Link) -> Screen)?
	    }
	}

	extension Screen {
	    static func __safeDI_init(link: Link, safeDIBuilder: (@Sendable (Link) -> Screen)?) -> Screen {
	        if let safeDIBuilder { safeDIBuilder(link) } else { Screen(link: link) }
	    }
	}
	#endif
	"""

	private var filesToDelete: [URL]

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
