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

/// A member of the mock root's loop of builders that the root binds nowhere (it declares only the member's function) is
/// bound by every other level that builds it. Where such a level is a type the root builds again in a function of its own
/// at the root, that function binds the member, though the root's own place of it binds nothing: the generated mock
/// compiles, and its values equal the walk's.
struct SafeDIToolNodeRecordsMockRootLoopMemberTests: ~Copyable {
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

	/// `A`, the mock root, receives `bBuilder` under another label and builds `C`, which builds `A` again and `B`; `B`
	/// receives `aBuilder`, so `aBuilder` and `bBuilder` are a loop the root holds and binds nowhere. `C`'s function the root
	/// declares for its own `cBuilder` binds `aBuilder`, which `C` is built with.
	@Test
	mutating func mock_bindsRootLoopMemberInFunctionOfLevelTheRootBuilds_whenRootBindsMemberNowhere() async throws {
		let fixture = [
			"A.swift": """
			@Instantiable(generateMock: true)
			public final class A: Instantiable, Sendable {
			    public init(bBuilder2: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, d: D) {
			        self.bBuilder2 = bBuilder2
			        self.cBuilder = cBuilder
			        self.d = d
			    }
			    @Received(fulfilledByDependencyNamed: "bBuilder", ofType: SendableInstantiator<B>.self) public let bBuilder2: SendableInstantiator<B>
			    @Instantiated public let cBuilder: SendableInstantiator<C>
			    @Instantiated public let d: D
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, Sendable {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }
			    @Received public let aBuilder: SendableInstantiator<A>
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable, Sendable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>
			}
			""",
			"D.swift": """
			@Instantiable
			public final class D: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("A.mock()"),
				DifferentialValueProbe("A.mock().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("A.mock().cBuilder.instantiate().aBuilder.instantiate().bBuilder2.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("A.mock().cBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "B overridden at the root", expression: "A.mock(safeDIOverrides: .init(bBuilder: { B(aBuilder: $0) })).cBuilder.instantiate().aBuilder.instantiate().bBuilder2.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Runs `body` with node records laying out mock roots, and returns its output with what the records reported of each
	/// world. The `withValue` calls stay out of line and unoptimized, as `FulfillmentFoldChecks.comparing(_:)` says why.
	@inline(never) @_optimize(none)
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
