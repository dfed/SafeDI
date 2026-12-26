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

/// What a generated public `mock()` builds where a member of a loop of builders is laid out before a later member that it
/// reads, compared by value with what published SafeDI 2.4.6 built from the same fixture. Under
/// `SAFEDI_SKIP_COMPILE_CHECK` only the generation runs.
struct SafeDIToolPublicMockLaterLoopMemberTests: ~Copyable {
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
	mutating func mock_buildsReleasedValuesOnEveryRound_whenEachMemberOfALoopOfSendableBuildersReceivesTheOther() async throws {
		// `Mid` declares `alsoBuilder` first, whose `A` receives `bBuilder`, a member of the loop that `Mid` declares after it.
		let fixtureFiles = ["App.swift": Self.fixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: #"""
			for (name, mid) in [
			    ("nothing passed", Root.mock().midBuilder.instantiate()),
			    ("both values passed", Root.mock(missingPOptionalBuilder: { Found(name: "plain") }, missingPOptionalSendableBuilder: { Found(name: "Sendable") }).midBuilder.instantiate()),
			    ("both builders overridden", Root.mock(safeDIOverrides: .init(midBuilder: .init(aBuilder: { _, bBuilder in A(missing: Found(name: "aBuilder"), bBuilder: bBuilder) }, alsoBuilder: { _, bBuilder in A(missing: Found(name: "alsoBuilder"), bBuilder: bBuilder) }))).midBuilder.instantiate()),
			] {
			    print("\(name): alsoBuilder \(rounds(from: mid.alsoBuilder.instantiate())) | aBuilder \(rounds(from: mid.aBuilder.instantiate()))")
			}
			"""#,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == """
		nothing passed: alsoBuilder nil, nil | aBuilder nil, nil
		both values passed: alsoBuilder plain, Sendable | aBuilder Sendable, Sendable
		both builders overridden: alsoBuilder alsoBuilder, aBuilder | aBuilder aBuilder, aBuilder

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let fixture = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(midBuilder: Instantiator<Mid>) {
	        self.midBuilder = midBuilder
	    }

	    @Instantiated public let midBuilder: Instantiator<Mid>
	}

	@Instantiable
	public final class Mid: Instantiable, @unchecked Sendable {
	    public init(alsoBuilder: Instantiator<A>, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {
	        self.aBuilder = aBuilder
	        self.bBuilder = bBuilder
	        self.alsoBuilder = alsoBuilder
	    }

	    @Instantiated public let alsoBuilder: Instantiator<A>

	    @Instantiated public let bBuilder: SendableInstantiator<B>

	    @Instantiated public let aBuilder: SendableInstantiator<A>
	}

	@Instantiable(generateDependencyTree: true)
	public final class A: Instantiable, @unchecked Sendable {
	    public init(missing: (any MissingP)?, bBuilder: SendableInstantiator<B>?) {
	        self.bBuilder = bBuilder
	        self.missing = missing
	    }

	    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?

	    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?
	}

	@Instantiable
	public final class B: Instantiable, @unchecked Sendable {
	    public init(aBuilder: SendableInstantiator<A>?) {
	        self.aBuilder = aBuilder
	    }

	    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?
	}

	public protocol MissingP: Sendable {}

	struct Found: MissingP {
	    let name: String
	}

	/// What `value` was made with, `nil` where there is none.
	func name(of value: (any MissingP)?) -> String {
	    (value as? Found)?.name ?? "nil"
	}

	/// The value `a` holds, then the one the `A` holds that the loop makes a round later.
	func rounds(from a: A) -> String {
	    [a, a.bBuilder?.instantiate().aBuilder?.instantiate()].map { name(of: $0?.missing) }.joined(separator: ", ")
	}
	"""
}
