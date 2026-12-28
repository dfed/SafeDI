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

/// A seam's or a mock's root whose subtree receives a label as required is always passed it, so a function its tree calls
/// in a lazy loop takes the label's wrapper as the root holds it, not the optional wrapper, and a required read beneath
/// the function reads the wrapper's instance (`TypeFactsReadArrivals.init(world:)`).
struct Old412SafeDIToolSeamRequiredRootReadTests: ~Copyable {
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_seedsRootReadsInWorkLinearInSeams_whenEachSeamAndItsMockHoldsTheLoop() async throws {
		// One, two and four copies of each fixture above, each seam with its own types: noting which labels a root requires is
		// one step per label each seam's and each mock root's subtree requires, so the work grows with the roots and no faster.
		for fixture in [Self.seamFixture, Self.mockedSeamFixture] {
			var work = [Int]()
			for copies in [1, 2, 4] {
				let workTotals = GenerationWorkTotals()
				let content = Self.copies(copies, of: fixture)
				try await GenerationWork.$observer.withValue(workTotals.observer) {
					_ = try await executeSafeDIToolTest(
						swiftFileContent: [content],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
						skipCompileVerification: copies != 1,
						generatesAsRunNoTestObserves: true,
					)
				}
				work.append(workTotals.recorded.filter { $0.step == .seedingRootReadArrivals }.map(\.elementCount).reduce(0, +))
			}
			#expect(work[0] > 0)
			#expect(work == [work[0], 2 * work[0], 4 * work[0]])
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_seedsRootReadsInWorkLinearInLabels_whenInnerRequiresMoreLabelsFromTheSeam() async throws {
		// `Inner` requires one, two and four more labels, each a type of its own that only the seam's caller passes: the work
		// grows by one step per added label of each root that folds arrivals, so linearly in the labels a root requires.
		for fixture in [Self.seamFixture, Self.mockedSeamFixture] {
			var work = [Int]()
			for width in [1, 2, 4] {
				let workTotals = GenerationWorkTotals()
				let content = Self.widened(width, fixture)
				try await GenerationWork.$observer.withValue(workTotals.observer) {
					_ = try await executeSafeDIToolTest(
						swiftFileContent: [content],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
						skipCompileVerification: width != 1,
						generatesAsRunNoTestObserves: true,
					)
				}
				work.append(workTotals.recorded.filter { $0.step == .seedingRootReadArrivals }.map(\.elementCount).reduce(0, +))
			}
			#expect(work[0] > 0)
			#expect(work[2] - work[1] == 2 * (work[1] - work[0]))
			#expect(work[1] > work[0])
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let seamFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let sendableSeamFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable, Sendable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable, Sendable {
	    public init(readerBuilder: SendableInstantiator<Reader>, providerBuilder: SendableInstantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: SendableInstantiator<Reader>
	    @Instantiated let providerBuilder: SendableInstantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable, Sendable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable, Sendable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: SendableInstantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: SendableInstantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable, Sendable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable, Sendable {
	    public init(leaf: SendableLazilyInstantiated<Leaf>, hubBuilder: SendableInstantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: SendableLazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: SendableInstantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable, Sendable {
	    public init() {}
	}
	"""

	private static let mockedSeamFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true, generateMock: true)
	public final class Root: Instantiable {
	    public init(hub: Hub, otherHub: Hub) {
	        self.hub = hub
	        self.otherHub = otherHub
	    }
	    @Instantiated let hub: Hub
	    @Instantiated let otherHub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>) {
	        self.readerBuilder = readerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, inner: Inner) {
	        self.opener = opener
	        self.leaf = leaf
	        self.inner = inner
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let inner: Inner
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hub: Hub) {
	        self.leaf = leaf
	        self.hub = hub
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let revFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(providerBuilder: Instantiator<Provider>, readerBuilder: Instantiator<Reader>) {
	        self.providerBuilder = providerBuilder
	        self.readerBuilder = readerBuilder
	    }
	    @Instantiated let providerBuilder: Instantiator<Provider>
	    @Instantiated let readerBuilder: Instantiator<Reader>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let renamedOnlyIfAvailableFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, renamed: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.renamed = renamed
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let renamed: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let innerRenamedFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(renamed: Leaf) {
	        self.renamed = renamed
	    }
	    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamed: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let nestedLeafFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Space.Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Space.Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Space.Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Space.Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Space.Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Space.Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Space.Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Space.Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	public enum Space {}
	extension Space {
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}

	}
	"""

	private static let readerRequiresFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received let leaf: Leaf
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let rootReceivesFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub, leaf: Leaf) {
	        self.hub = hub
	        self.leaf = leaf
	    }
	    @Instantiated let hub: Hub
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let noLoopFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>) {
	        self.leaf = leaf
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	/// `count` copies of `fixture`, each with its own types: copy `index` suffixes each type's name with `index`.
	private static func copies(_ count: Int, of fixture: String) -> String {
		let typeNames = ["Root", "Hub", "Provider", "Reader", "Inner", "Opener", "Leaf"]
		let declarations = fixture.replacingOccurrences(of: "import SafeDI\n", with: "")
		return "import SafeDI\n" + (0..<count).map { index in
			typeNames.reduce(declarations) { copy, name in
				copy.replacingOccurrences(of: "\\b\(name)\\b", with: "\(name)\(index)", options: .regularExpression)
			}
		}.joined(separator: "\n")
	}

	/// `fixture` whose `Inner` also requires `extra0` to `extra{width - 1}`, each an `Extra` type of its own.
	private static func widened(_ width: Int, _ fixture: String) -> String {
		let labels = (0..<width).map { "extra\($0)" }
		let parameters = labels.enumerated().map { ", \($1): Extra\($0)" }.joined()
		let assignments = labels.map { "\n        self.\($0) = \($0)" }.joined()
		let receives = labels.enumerated().map { "\n    @Received let \($1): Extra\($0)" }.joined()
		let extras = (0..<width).map { "\n@Instantiable\npublic final class Extra\($0): Instantiable {\n    public init() {}\n}" }.joined()
		return fixture
			.replacingOccurrences(of: "public init(leaf: Leaf) {\n        self.leaf = leaf", with: "public init(leaf: Leaf\(parameters)) {\n        self.leaf = leaf\(assignments)")
			.replacingOccurrences(of: "    @Received let leaf: Leaf\n}", with: "    @Received let leaf: Leaf\(receives)\n}") + extras
	}
}
