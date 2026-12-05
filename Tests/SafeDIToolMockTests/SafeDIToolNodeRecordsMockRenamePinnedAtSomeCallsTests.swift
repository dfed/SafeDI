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

/// An internal mock root whose tree builds one type in two places, where a required receive above one place pins the
/// label its rename only if available is fulfilled by and nothing pins the other: production passes the rename `nil`
/// beneath the pin and the declaration elsewhere, and the mock builds the same values, whether its world is laid out
/// from node records or by the walk.
struct SafeDIToolNodeRecordsMockRenamePinnedAtSomeCallsTests: ~Copyable {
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

	@Test(arguments: [
		Self.renamePinnedBeneathPromotedDependencyBesideUnpinnedRename,
		Self.renamePinnedThroughInstantiatorBesideRenameInAnotherPromotedDependency,
		Self.renamePinnedBeneathPromotedDependencyInTypeThatBuildsAChild,
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRequiredReceivePinsRenameOnlyIfAvailableAtOnlySomeCalls(shape: RenamePinnedAtSomeCallsShape) async throws {
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// The rename reads the mock root's name apart, which the pinning variant binds to `nil`: the records lay the root out.
		#expect(reports.filter(\.isMockRoot).map(\.refusal) == [nil], "\(shape.name)")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: shape.files, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: shape.files, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: (["\(shape.mockRoot).mock()"] + shape.laterProbes).map { DifferentialValueProbe($0) },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(shape.name): \(comparison.report)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Source`, which the mock promotes, requires `token` as an instantiator above a `Leaf` whose rename only if available
	/// reads `token`, so that `Leaf` binds `nil` there, as production does; the `Leaf` the mocked type builds beside `Reader`
	/// reads the token. One function for both calls of `Leaf` would bind its rename once.
	private static let renamePinnedBeneathPromotedDependencyBesideUnpinnedRename: RenamePinnedAtSomeCallsShape = .init(
		name: "renamePinnedBeneathPromotedDependencyBesideUnpinnedRename",
		mockRoot: "Screen",
		laterProbes: ["{ let screen = Screen.mock(); return screen.source.leaf.tokenAlias == nil && screen.leaf.tokenAlias != nil }()"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(reader: Reader, leaf: Leaf, source: Source) {
			        self.reader = reader
			        self.leaf = leaf
			        self.source = source
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let leaf: Leaf
			    @Received let source: Source
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(token: Instantiator<Token>, leaf: Leaf) {
			        self.token = token
			        self.leaf = leaf
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let leaf: Leaf
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(tokenAlias: Token?) {
			        self.tokenAlias = tokenAlias
			    }

			    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let tokenAlias: Token?
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// As above, with the pinned `Leaf` built by `Maker`'s instantiator beneath `Source`, and the unpinned `Leaf` built
	/// before `Reader` in `Other`, a second dependency the mock promotes, where production passes it the token.
	private static let renamePinnedThroughInstantiatorBesideRenameInAnotherPromotedDependency: RenamePinnedAtSomeCallsShape = .init(
		name: "renamePinnedThroughInstantiatorBesideRenameInAnotherPromotedDependency",
		mockRoot: "Screen",
		laterProbes: ["{ let screen = Screen.mock(); return screen.source.maker.leafBuilder.instantiate().tokenAlias == nil && screen.other.leaf.tokenAlias != nil }()"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(source: Source, other: Other) {
			        self.source = source
			        self.other = other
			    }

			    @Received let source: Source
			    @Received let other: Other
			}
			""",
			"Other.swift": """
			@Instantiable
			public final class Other: Instantiable {
			    public init(leaf: Leaf, reader: Reader) {
			        self.leaf = leaf
			        self.reader = reader
			    }

			    @Instantiated let leaf: Leaf
			    @Instantiated let reader: Reader
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(token: Instantiator<Token>, maker: Maker) {
			        self.token = token
			        self.maker = maker
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let maker: Maker
			}
			""",
			"Maker.swift": """
			@Instantiable
			public final class Maker: Instantiable {
			    public init(leafBuilder: Instantiator<Leaf>) {
			        self.leafBuilder = leafBuilder
			    }

			    @Instantiated let leafBuilder: Instantiator<Leaf>
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(tokenAlias: Token?) {
			        self.tokenAlias = tokenAlias
			    }

			    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let tokenAlias: Token?
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// As the first shape, with `Leaf` building a child, so that its one function serves both calls and takes the name
	/// apart of `token` as a parameter, which `Source` passes `nil`.
	private static let renamePinnedBeneathPromotedDependencyInTypeThatBuildsAChild: RenamePinnedAtSomeCallsShape = .init(
		name: "renamePinnedBeneathPromotedDependencyInTypeThatBuildsAChild",
		mockRoot: "Screen",
		laterProbes: ["{ let screen = Screen.mock(); return screen.source.leaf.tokenAlias == nil && screen.leaf.tokenAlias === screen.reader.token }()"],
		files: renamePinnedBeneathPromotedDependencyBesideUnpinnedRename.files.merging([
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(tokenAlias: Token?, badge: Badge) {
			        self.tokenAlias = tokenAlias
			        self.badge = badge
			    }

			    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let tokenAlias: Token?
			    @Instantiated let badge: Badge
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable {
			    public init() {}
			}
			""",
		]) { _, new in new },
	)

	/// What `body` returns with every internal mock root node records accept laid out from them, and the report of each
	/// root of the run.
	private static func layingOutMockRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}
}

/// A fixture whose mock root builds one type beneath a pin of its rename’s label and beside none.
struct RenamePinnedAtSomeCallsShape: Sendable, CustomTestStringConvertible {
	let name: String
	let mockRoot: String
	/// Expressions whose values are compared besides the mock root’s.
	var laterProbes: [String] = []
	let files: [String: String]

	var testDescription: String {
		name
	}
}
