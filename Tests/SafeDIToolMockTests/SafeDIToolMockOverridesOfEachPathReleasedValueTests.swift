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

/// A type that a mock builds in more than one place takes the overrides passed for the place it stands in, also where one place
/// is inside a `@Sendable` function. Every expected value is what published SafeDI 2.4.6 gives for the same fixture. `reversed`
/// reverses the order of the fixture's files.
@Suite(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"))
struct SafeDIToolMockOverridesOfEachPathReleasedValueTests: ~Copyable {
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverridesOfEachPath_whenPublicMocksLoopBuildsConfiguredChildAgainInsideThreadSafeBuilder(reversed: Bool) async throws {
		// `Node`'s mock builds `Link` itself and again in `nodeBuilder`'s `@Sendable` function. `Tag` and its `Mark` stand beneath
		// both, and each place takes the overrides of its own path.
		try await expect("link’s 5 true, builder’s 7 true 7, default 30", from: """
		public func probe() -> String {
			let handed = Mark(), again = Mark()
			let node = Node.mock(safeDIOverrides: .init(
				nodeBuilder: .init(link: .init(tag: .init(mark: { again }), timeout: 7)),
				link: .init(tag: .init(mark: { handed }), timeout: 5)
			))
			let inner = node.link.nodeBuilder.instantiate()
			return "link’s \\(node.link.timeout) \\(node.link.tag.mark === handed), builder’s \\(inner.link.timeout) \\(inner.link.tag.mark === again) \\(inner.link.nodeBuilder.instantiate().link.timeout), default \\(Node.mock().link.timeout)"
		}
		""", types: [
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
		], reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverridesOfEachPath_whenPublicMockBuildsConfiguredChildItselfAndInsideThreadSafeBuilder(reversed: Bool) async throws {
		// `Root`'s mock builds `badge` itself, and `Model` builds one in `screenBuilder`'s `@Sendable` function, beside a `link` of
		// its own. Each of the three `Tag`s takes the overrides of its own path.
		try await expect("model’s 1, screen’s badge’s 2, root’s badge’s 3", from: """
		public func probe() -> String {
			let root = Root.mock(safeDIOverrides: .init(
				screenBuilder: .init(model: .init(link: .init(tag: .init(marker: "model’s"), timeout: 1), badge: .init(link: .init(tag: .init(marker: "screen’s badge’s"), timeout: 2)))),
				badge: .init(link: .init(tag: .init(marker: "root’s badge’s"), timeout: 3))
			))
			let model = root.screenBuilder.instantiate().model
			return "\\(model.link.tag.marker) \\(model.link.timeout), \\(model.badge.link.tag.marker) \\(model.badge.link.timeout), \\(root.badge.link.tag.marker) \\(root.badge.link.timeout)"
		}
		""", types: [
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
		], reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverridesOfEachLoop_whenThreadSafeLoopOfActorAndPlainLoopBuildTypeInThreadSafeLoopOfItsOwn(reversed: Bool) async throws {
		// `Leaf` builds itself again through a thread-safe builder. `A`'s thread-safe loop beneath the actor `Store` and the plain
		// loop of `C` and `D` both build it, and each round takes the overrides of the loop it stands in.
		try await expect("store’s 7 7 7, c’s 5 5 5, default 3", from: """
		public func probe() -> String {
			let root = Root.mock(safeDIOverrides: .init(
				store: .init(aBuilder: .init(leaf: .init(inner: .init(value: 7)))),
				cBuilder: .init(leaf: .init(inner: .init(value: 5)))
			))
			let a = root.store.aBuilder.instantiate()
			let c = root.cBuilder.instantiate()
			return "store’s \\(a.leaf.inner.value) \\(a.again.instantiate().leaf.inner.value) \\(a.leaf.againBuilder.instantiate().inner.value), c’s \\(c.leaf.inner.value) \\(c.dBuilder.instantiate().cBuilder.instantiate().leaf.inner.value) \\(c.leaf.againBuilder.instantiate().inner.value), default \\(Root.mock().cBuilder.instantiate().leaf.inner.value)"
		}
		""", types: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
				public init(store: Store, cBuilder: Instantiator<C>) {
					self.store = store
					self.cBuilder = cBuilder
				}

				@Instantiated let store: Store
				@Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"""
			@Instantiable
			public actor Store: Instantiable {
				public init(aBuilder: SendableInstantiator<A>) {
					self.aBuilder = aBuilder
				}

				@Instantiated let aBuilder: SendableInstantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, Sendable {
				public init(again: SendableInstantiator<A>, leaf: Leaf) {
					self.again = again
					self.leaf = leaf
				}

				@Instantiated let again: SendableInstantiator<A>
				@Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
				public init(dBuilder: Instantiator<D>, leaf: Leaf) {
					self.dBuilder = dBuilder
					self.leaf = leaf
				}

				@Instantiated let dBuilder: Instantiator<D>
				@Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class D: Instantiable {
				public init(cBuilder: Instantiator<C>) {
					self.cBuilder = cBuilder
				}

				@Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable, Sendable {
				public init(inner: Inner, againBuilder: SendableInstantiator<Leaf>) {
					self.inner = inner
					self.againBuilder = againBuilder
				}

				@Instantiated let inner: Inner
				@Instantiated let againBuilder: SendableInstantiator<Leaf>
			}
			""",
			"""
			@Instantiable
			public final class Inner: Instantiable, Sendable {
				public init(value: Int = 3) {
					self.value = value
				}

				let value: Int
			}
			""",
		], reversed: reversed)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Generates code for a module of `types`, runs `source`'s `probe()` with it, and expects the string it returns.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expect(_ expected: String, from source: String, types: [String], reversed: Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let files = (reversed ? types.reversed() : types) + [source]
		let modules = [ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: files.map { "import SafeDI\n\n" + $0 })]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [DifferentialValueProbe("probe()")], filesToDelete: &filesToDelete)
		#expect(description == "probe probe()\nString \"\(expected)\"\n", sourceLocation: sourceLocation)
	}
}
