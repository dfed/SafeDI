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

/// A mock root's scopes say which checks of its generator tree can find anything there (`MockRootTreeChecks`), so that each
/// check walks only the trees that need it. These tests pin what the scopes answer for each shape; a check left out that
/// would have found something is a mock that compiles where it must not, which the compile checks of the tests report.
struct SafeDIToolMockRootTreeChecksTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(.mocksFromNodeRecords)
	mutating func mock_findsNoUnpassableCycleLabel_whenTwinClosesCycleAroundLabelItsFunctionReceivesInTwoForms() async throws {
		// `M`, built through an instantiator inside `A`, builds `a: A`, which the tree closes on the lazy `a` above it, its
		// twin. `M` declares `x` again between, and `A`'s tree receives `x: X` and `x: X?`: the world may hold a label no
		// one parameter passes, so its facts judge it, and find `x: X` passes both forms. A mock rejects the
		// unpassable forms of this shape as hidden before any tree is checked.
		let findings = try await cycleLabelFindingByRoot(of: """
		@Instantiable(generateMock: true) public final class Root: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let a: LazilyInstantiated<A>
		    public init(x: X, a: LazilyInstantiated<A>) { self.x = x; self.a = a }
		}

		@Instantiable public final class X: Instantiable { public init() {} }

		@Instantiable public final class A: Instantiable {
		    @Received let x: X
		    @Instantiated let b: B
		    @Instantiated let mBuilder: Instantiator<M>
		    public init(x: X, b: B, mBuilder: Instantiator<M>) { self.x = x; self.b = b; self.mBuilder = mBuilder }
		}

		@Instantiable public final class B: Instantiable {
		    @Received(onlyIfAvailable: true) let x: X?
		    public init(x: X?) { self.x = x }
		}

		@Instantiable public final class M: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let a: A
		    public init(x: X, a: A) { self.x = x; self.a = a }
		}
		""")
		#expect(findings == ["Root": CycleLabelFinding(asksWorld: true, world: true, factsFind: false)])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The checks each mock root's scopes say need its tree, by mocked type, of a run over `swiftFileContent`.
	/// Where `throwsError`, the run must throw, as a capture's error does: its roots are compared before any tree is checked.
	private mutating func needingTreeByRoot(layout: MockLayout = .laidOut, of swiftFileContent: [String], throwsError: Bool = false) async throws -> [String: Set<MockRootTreeCheck>] {
		let (reports, continuation) = AsyncStream.makeStream(of: MockRootTreeChecksReport.self)
		var didThrow = false
		do {
			_ = try await layout.generating {
				try await MockRootTreeChecksObservation.$reportsChecks.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolTest(
						swiftFileContent: swiftFileContent,
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
					)
				}
			}
		} catch {
			didThrow = true
		}
		continuation.finish()
		#expect(didThrow == throwsError)
		var needingTreeByRoot = [String: Set<MockRootTreeCheck>]()
		for await report in reports {
			needingTreeByRoot[report.root] = report.needingTree
		}
		return needingTreeByRoot
	}

	private struct CycleLabelFinding: Equatable {
		/// Whether the root's scopes ask its world for its labels.
		let asksWorld: Bool
		/// Whether the world may hold a label no one parameter can pass.
		let world: Bool?
		/// Whether the world's facts find one.
		let factsFind: Bool
	}

	/// Whether each mock root's scopes ask its world for its labels no one parameter of a cycle's function can pass, and
	/// what its world and its facts find of them, by mocked type, of a run over `swiftFileContent`.
	/// Where `throwsError`, the run must throw, as an unpassable label's error does.
	private mutating func cycleLabelFindingByRoot(layout: MockLayout = .laidOut, of swiftFileContent: String, throwsError: Bool = false) async throws -> [String: CycleLabelFinding] {
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootWorldAnswersFoldComparison.self)
		var didThrow = false
		do {
			_ = try await layout.generating {
				try await MockRootTreeChecksObservation.$comparesFold.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolTest(
						swiftFileContent: [swiftFileContent],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
					)
				}
			}
		} catch {
			didThrow = true
		}
		continuation.finish()
		#expect(didThrow == throwsError)
		var findings = [String: CycleLabelFinding]()
		for await comparison in comparisons {
			findings[comparison.root] = CycleLabelFinding(
				asksWorld: comparison.scopesAsk.cycleLabel,
				world: comparison.cycleLabel.worldFinds,
				factsFind: comparison.cycleLabel.factsFind,
			)
		}
		return findings
	}

	private static func panelType(building builtName: String) -> String {
		"""
		@Instantiable
		public final class Panel: Instantiable {
		    public init(gizmoBuilder: Instantiator<Gizmo>, detailBuilder: SendableInstantiator<\(builtName)>) {
		        self.gizmoBuilder = gizmoBuilder
		        self.detailBuilder = detailBuilder
		    }

		    @Instantiated let gizmoBuilder: Instantiator<Gizmo>
		    @Instantiated let detailBuilder: SendableInstantiator<\(builtName)>
		}
		"""
	}

	private static let detailType = """
	@Instantiable
	public final class Detail: Instantiable {
	    public init(gizmoBuilder: Instantiator<Gizmo>) {
	        self.gizmoBuilder = gizmoBuilder
	    }

	    @Received let gizmoBuilder: Instantiator<Gizmo>
	}
	"""

	private static let gizmoType = """
	@Instantiable
	public final class Gizmo: Instantiable {
	    public init() {}
	}
	"""

	private static func ringType(named name: String, building builtName: String) -> String {
		let label = "\(builtName.prefix(1).lowercased())\(builtName.dropFirst())Builder"
		return """
		@Instantiable(generateMock: true)
		public final class \(name): Instantiable {
		    public init(\(label): Instantiator<\(builtName)>) {
		        self.\(label) = \(label)
		    }

		    @Instantiated let \(label): Instantiator<\(builtName)>
		}
		"""
	}
}
