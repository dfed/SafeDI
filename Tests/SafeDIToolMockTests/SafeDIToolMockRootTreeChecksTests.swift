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
/// check walks only the trees that need it. The executors' oracle (`MockRootTreeChecksOracle`) holds every test to the
/// answers' soundness; these tests pin what the scopes answer for each shape.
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

	@Test(arguments: MockLayout.allCases)
	mutating func mock_needsNoTreeForAnyCheck_whenEveryTypeOfRingOfInstantiatorsIsMocked(layout: MockLayout) async throws {
		let needingTreeByRoot = try await needingTreeByRoot(layout: layout, of: [
			Self.ringType(named: "RingA", building: "RingB"),
			Self.ringType(named: "RingB", building: "RingC"),
			Self.ringType(named: "RingC", building: "RingA"),
		])
		switch layout {
		case .byTheWalk:
			#expect(needingTreeByRoot == ["RingA": [], "RingB": [], "RingC": []])
		case .laidOut:
			// A root laid out from node records compares no tree check.
			#expect(needingTreeByRoot == [:])
		}
	}

	@Test(arguments: MockLayout.allCases)
	mutating func mock_needsNoTreeForAnyCheck_whenWorldFindsNoCaptureInTreeBuildingSendableInstantiator(layout: MockLayout) async throws {
		let needingTreeByRoot = try await needingTreeByRoot(layout: layout, of: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detailBuilder: SendableInstantiator<Detail>) {
			        self.detailBuilder = detailBuilder
			    }

			    @Instantiated let detailBuilder: SendableInstantiator<Detail>
			}
			""",
			"""
			@Instantiable
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
		])
		switch layout {
		case .byTheWalk:
			#expect(needingTreeByRoot == ["Screen": []])
		case .laidOut:
			// A root laid out from node records compares no tree check.
			#expect(needingTreeByRoot == [:])
		}
	}

	@Test
	mutating func mock_buildsNoTreeForCaptureItsWorldReports_whenWorldFindsSendableBuilderCapturingInstantiator() async throws {
		let needingTreeByRoot = try await needingTreeByRoot(
			of: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(gizmoBuilder: Instantiator<Gizmo>, detailBuilder: SendableInstantiator<Detail>) {
				        self.gizmoBuilder = gizmoBuilder
				        self.detailBuilder = detailBuilder
				    }

				    @Instantiated let gizmoBuilder: Instantiator<Gizmo>
				    @Instantiated let detailBuilder: SendableInstantiator<Detail>
				}
				""",
				"""
				@Instantiable
				public final class Detail: Instantiable {
				    public init(gizmoBuilder: Instantiator<Gizmo>) {
				        self.gizmoBuilder = gizmoBuilder
				    }

				    @Received let gizmoBuilder: Instantiator<Gizmo>
				}
				""",
				"""
				@Instantiable
				public final class Gizmo: Instantiable {
				    public init() {}
				}
				""",
			],
			throwsError: true,
		)
		// The world reports the capture, so the root is left with no tree, and no check of a tree is compared.
		#expect(needingTreeByRoot == [:])
	}

	@Test
	mutating func mock_buildsNoTreeForCaptureItsWorldReports_whenOnlyPromotedChildsTreeHoldsSendableBuilderCapturingInstantiator() async throws {
		// `Screen` declares no `Sendable` wrapper: only the tree of `Panel`, which its mock promotes, holds one, so the
		// root's holdings come from the promoted child's record.
		let needingTreeByRoot = try await needingTreeByRoot(
			of: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(panel: Panel) {
				        self.panel = panel
				    }

				    @Received let panel: Panel
				}
				""",
				Self.panelType(building: "Detail"),
				Self.detailType,
				Self.gizmoType,
			],
			throwsError: true,
		)
		// The world reports the capture, so the root is left with no tree, and no check of a tree is compared.
		#expect(needingTreeByRoot == [:])
	}

	@Test
	mutating func mock_buildsNoTreeForCaptureItsWorldReports_whenPromotedChildReachesSendableBuilderCapturingInstantiatorThroughRingOfInstantiators() async throws {
		// `Panel`, which `Screen`'s mock promotes, builds `Hub`, which builds `Panel` again: one cycle of records, whose
		// member `Hub` holds the `Sendable` wrapper, so `Panel`'s holdings are joined over the cycle.
		let needingTreeByRoot = try await needingTreeByRoot(
			of: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(panel: Panel) {
				        self.panel = panel
				    }

				    @Received let panel: Panel
				}
				""",
				"""
				@Instantiable
				public final class Panel: Instantiable {
				    public init(hubBuilder: Instantiator<Hub>) {
				        self.hubBuilder = hubBuilder
				    }

				    @Instantiated let hubBuilder: Instantiator<Hub>
				}
				""",
				"""
				@Instantiable
				public final class Hub: Instantiable {
				    public init(panelBuilder: Instantiator<Panel>, gizmoBuilder: Instantiator<Gizmo>, detailBuilder: SendableInstantiator<Detail>) {
				        self.panelBuilder = panelBuilder
				        self.gizmoBuilder = gizmoBuilder
				        self.detailBuilder = detailBuilder
				    }

				    @Instantiated let panelBuilder: Instantiator<Panel>
				    @Instantiated let gizmoBuilder: Instantiator<Gizmo>
				    @Instantiated let detailBuilder: SendableInstantiator<Detail>
				}
				""",
				Self.detailType,
				Self.gizmoType,
			],
			throwsError: true,
		)
		// The world reports the capture, so the root is left with no tree, and no check of a tree is compared.
		#expect(needingTreeByRoot == [:])
	}

	@Test(arguments: MockLayout.allCases)
	mutating func mock_needsNoTreeForCycleLabels_whenTreeDeclaresLabelItReceivesInTwoFormsOnNoCycle(layout: MockLayout) async throws {
		// `Screen` declares `token`, which its children receive as `Token` and as `Token?`, but no cycle closes around the
		// declaration, so the world holds no label a cycle's function could not pass.
		let needingTreeByRoot = try await needingTreeByRoot(layout: layout, of: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Token, panel: Panel, badge: Badge) {
			        self.token = token
			        self.panel = panel
			        self.badge = badge
			    }

			    @Instantiated let token: Token
			    @Instantiated let panel: Panel
			    @Instantiated let badge: Badge
			}
			""",
			"""
			@Instantiable
			public final class Panel: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"""
			@Instantiable
			public final class Badge: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		])
		switch layout {
		case .byTheWalk:
			#expect(needingTreeByRoot == ["Screen": []])
		case .laidOut:
			// A root laid out from node records compares no tree check.
			#expect(needingTreeByRoot == [:])
		}
	}

	@Test(arguments: MockLayout.allCases)
	mutating func mock_findsNoUnpassableCycleLabel_whenLazyCycleReceivesInTwoFormsLabelDeclaredAboveIt(layout: MockLayout) async throws {
		// `Root` declares `token` above a lazy cycle of `S1` and `S2`, which receive it as `Token` and as `Token?`: the cycle
		// declares only its builders, so its functions pass `token` from above whatever its forms.
		let findings = try await cycleLabelFindingByRoot(layout: layout, of: """
		@Instantiable(generateMock: true) public final class Root: Instantiable {
		    @Instantiated let token: Token
		    @Instantiated let s1Builder: Instantiator<S1>
		    public init(token: Token, s1Builder: Instantiator<S1>) { self.token = token; self.s1Builder = s1Builder }
		}

		@Instantiable public final class Token: Instantiable { public init() {} }

		@Instantiable public final class S1: Instantiable {
		    @Received let token: Token
		    @Instantiated let s2Builder: Instantiator<S2>
		    public init(token: Token, s2Builder: Instantiator<S2>) { self.token = token; self.s2Builder = s2Builder }
		}

		@Instantiable public final class S2: Instantiable {
		    @Received(onlyIfAvailable: true) let token: Token?
		    @Instantiated let s1Builder: Instantiator<S1>
		    public init(token: Token?, s1Builder: Instantiator<S1>) { self.token = token; self.s1Builder = s1Builder }
		}
		""")
		// The root's scopes ask its world whatever its layout, and its facts find no label.
		#expect(findings == ["Root": CycleLabelFinding(asksWorld: true, world: false, factsFind: false)])
	}

	@Test
	mutating func mock_findsNoUnpassableCycleLabel_whenLazyCycleRedeclaresLabelItsFunctionReceivesInFormsOneParameterPasses() async throws {
		// `A` requires `x: X` and `B` beneath it receives `x: X?`, and `S` declares `x` again on the cycle that closes on
		// `A`: one parameter `x: X` passes both forms, whichever of them the function's body receives or requires, so the
		// world holds no label no one parameter passes, and its facts find none.
		let findings = try await cycleLabelFindingByRoot(layout: .byTheWalk, of: """
		@Instantiable(generateMock: true) public final class Root: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: X, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}

		@Instantiable public final class X: Instantiable { public init() {} }

		@Instantiable public final class A: Instantiable {
		    @Received let x: X
		    @Instantiated let b: B
		    @Instantiated let sBuilder: Instantiator<S>
		    public init(x: X, b: B, sBuilder: Instantiator<S>) { self.x = x; self.b = b; self.sBuilder = sBuilder }
		}

		@Instantiable public final class B: Instantiable {
		    @Received(onlyIfAvailable: true) let x: X?
		    public init(x: X?) { self.x = x }
		}

		@Instantiable public final class S: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: X, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}
		""")
		#expect(findings == ["Root": CycleLabelFinding(asksWorld: true, world: false, factsFind: false)])
	}

	@Test
	mutating func mock_findsNoUnpassableCycleLabel_whenLazyCycleRedeclaresLabelItsFunctionReceivesInFormsNoOneParameterPassesUnlessOneIsRequired() async throws {
		// `A` requires `x: LazilyInstantiated<X>` and `B` beneath it receives `x: X?`, and `S` declares `x` again on the
		// cycle that closes on `A`: a body that received both forms and required neither would have no one parameter for
		// them, since an optional wrapper offers no instance, and the world cannot tell, so it may hold a label no one
		// parameter passes. Its facts judge it, and find the required `x: LazilyInstantiated<X>` passes both.
		let findings = try await cycleLabelFindingByRoot(layout: .byTheWalk, of: """
		@Instantiable(generateMock: true) public final class Root: Instantiable {
		    @Instantiated let x: LazilyInstantiated<X>
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: LazilyInstantiated<X>, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}

		@Instantiable public final class X: Instantiable { public init() {} }

		@Instantiable public final class A: Instantiable {
		    @Received let x: LazilyInstantiated<X>
		    @Instantiated let b: B
		    @Instantiated let sBuilder: Instantiator<S>
		    public init(x: LazilyInstantiated<X>, b: B, sBuilder: Instantiator<S>) { self.x = x; self.b = b; self.sBuilder = sBuilder }
		}

		@Instantiable public final class B: Instantiable {
		    @Received(onlyIfAvailable: true) let x: X?
		    public init(x: X?) { self.x = x }
		}

		@Instantiable public final class S: Instantiable {
		    @Instantiated let x: LazilyInstantiated<X>
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: LazilyInstantiated<X>, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}
		""")
		#expect(findings == ["Root": CycleLabelFinding(asksWorld: true, world: true, factsFind: false)])
	}

	@Test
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
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootTreeChecksComparison.self)
		var didThrow = false
		do {
			_ = try await layout.generating {
				try await MockRootTreeChecksObservation.$comparesTree.withValue(TaskLocalFunction { continuation.yield($0) }) {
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
		for await comparison in comparisons {
			needingTreeByRoot[comparison.root] = comparison.needingTree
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
				// The world answers the fold's comparison only where a test compares the tree's checks too.
				try await MockRootTreeChecksObservation.$comparesTree.withValue(TaskLocalFunction { _ in }) {
					try await MockRootTreeChecksObservation.$comparesFold.withValue(TaskLocalFunction { continuation.yield($0) }) {
						try await executeSafeDIToolTest(
							swiftFileContent: [swiftFileContent],
							buildSwiftOutputDirectory: true,
							filesToDelete: &filesToDelete,
						)
					}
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
