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
	mutating func mock_needsTreeForSendableCapturesAlone_whenWorldFindsSendableBuilderCapturingInstantiator() async throws {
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
		#expect(needingTreeByRoot == ["Screen": [.sendableCaptures]])
	}

	@Test
	mutating func mock_needsTreeForSendableCapturesAlone_whenOnlyPromotedChildsTreeHoldsSendableBuilderCapturingInstantiator() async throws {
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
		#expect(needingTreeByRoot == ["Screen": [.sendableCaptures]])
	}

	@Test
	mutating func mock_needsTreeForSendableCapturesAlone_whenPromotedChildReachesSendableBuilderCapturingInstantiatorThroughRingOfInstantiators() async throws {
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
		#expect(needingTreeByRoot == ["Screen": [.sendableCaptures]])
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
	mutating func mock_needsNoTreeForCycleLabels_whenLazyCycleReceivesInTwoFormsLabelDeclaredAboveIt(layout: MockLayout) async throws {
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
		switch layout {
		case .byTheWalk:
			#expect(findings == ["Root": CycleLabelFinding(needsTree: false, world: false, tree: false)])
		case .laidOut:
			// A root laid out from node records compares no tree check.
			#expect(findings == [:])
		}
	}

	@Test(arguments: MockLayout.allCases)
	mutating func mock_needsNoTreeForCycleLabels_whenLazyCycleRedeclaresLabelItsFunctionReceivesInFormsOneParameterPasses(layout: MockLayout) async throws {
		// `A` requires `x: X` and `B` beneath it receives `x: X?`, and `S` declares `x` again on the cycle that closes on
		// `A`. The scopes and the world judge the forms: whatever a function's body receives of them, one parameter
		// passes it (`x: X` passes both), so no check needs the tree, the world finds no label, and the tree's walk finds
		// none.
		let findings = try await cycleLabelFindingByRoot(layout: layout, of: """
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
		switch layout {
		case .byTheWalk:
			#expect(findings == ["Root": CycleLabelFinding(needsTree: false, world: false, tree: false)])
		case .laidOut:
			// A root laid out from node records compares no tree check.
			#expect(findings == [:])
		}
	}

	@Test(arguments: MockLayout.allCases)
	mutating func mock_needsNoTreeForCycleLabels_whenTwinClosesCycleAroundLabelItsFunctionReceivesInFormsOneParameterPasses(layout: MockLayout) async throws {
		// `M`, built through an instantiator inside `A`, builds `a: A`, which the tree closes on the lazy `a` above it, its
		// twin. `M` declares `x` again between, and `A`'s tree receives `x: X` and `x: X?`. The world, which holds a twin,
		// may hold a label no one parameter passes, but the scopes judge the forms: one parameter passes whatever a
		// function's body receives of them, so no check needs the tree, and the tree's walk finds none. A mock rejects the
		// unpassable forms of this shape as hidden before any tree is checked.
		let findings = try await cycleLabelFindingByRoot(layout: layout, of: """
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
		// The world answers a twin as one that may hold the label (`TypeFactsGraph.mayHoldUnpassableCycleLabel`), which the
		// comparison reports however the mock is laid out.
		#expect(findings == ["Root": CycleLabelFinding(needsTree: false, world: true, tree: false)])
	}

	@Test
	mutating func mock_reportsUnpassableCycleLabelBeforeComparingTreeChecks_whenLazyCycleRedeclaresLabelItsFunctionReceivesInFormsNoOneParameterPasses() async throws {
		// `B` requires `x: X` and `C` receives `x: LazilyInstantiated<X>?` only if available, and `S` declares `x` again on
		// the cycle that closes on `A`: a parameter `x: X` cannot carry the wrapper `C` would get from `S`'s declaration,
		// so the cycle's validation reports the label (`unpassableCycleLabel`) before any mock root's tree checks are
		// compared.
		let findings = try await cycleLabelFindingByRoot(of: """
		@Instantiable(generateMock: true) public final class Root: Instantiable {
		    @Instantiated let x: LazilyInstantiated<X>
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: LazilyInstantiated<X>, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}

		@Instantiable public final class X: Instantiable { public init() {} }

		@Instantiable public final class A: Instantiable {
		    @Instantiated let b: B
		    @Instantiated let c: C
		    @Instantiated let sBuilder: Instantiator<S>
		    public init(b: B, c: C, sBuilder: Instantiator<S>) { self.b = b; self.c = c; self.sBuilder = sBuilder }
		}

		@Instantiable public final class B: Instantiable {
		    @Received let x: X
		    public init(x: X) { self.x = x }
		}

		@Instantiable public final class C: Instantiable {
		    @Received(onlyIfAvailable: true) let x: LazilyInstantiated<X>?
		    public init(x: LazilyInstantiated<X>?) { self.x = x }
		}

		@Instantiable public final class S: Instantiable {
		    @Instantiated let x: LazilyInstantiated<X>
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: LazilyInstantiated<X>, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}
		""", diagnostics: { fixtures in
			"""
			\(fixtures["Root.swift"]):17:5: error: @Received property `x: X` is received in chain: A -> B. A dependency cycle builds `A` again beneath `S`, which declares `x: LazilyInstantiated<X>` with the same label, and SafeDI hands each `A` one value of `x`. `A` and the types it builds receive `x` as `x: LazilyInstantiated<X>?` and `x: X`, which one value cannot carry together. Receive `x: LazilyInstantiated<X>?` and `x: X` under different labels to fix.
			\(fixtures["Root.swift"]):27:5: note: `x: LazilyInstantiated<X>` is declared here
			"""
		})
		#expect(findings == [:])
	}

	@Test(arguments: MockLayout.allCases)
	mutating func mock_needsNoTreeForCycleLabels_whenTreeReceivesLabelInMoreFormsThanAreJudgedOnNoCycle(layout: MockLayout) async throws {
		// Five panels each declare `x` in a type of their own, which a child receives: ten forms with their optional ones,
		// more than the scopes judge (`CycleParameter.maximumJudgedFormCount`), so the scopes may find the label
		// unpassable unjudged; no cycle closes around a declaration, so the world clears the check.
		let panels = (1...5).map { index in
			"""
			@Instantiable public final class Panel\(index): Instantiable {
			    @Instantiated let x: X\(index)
			    @Instantiated let reader: Reader\(index)
			    public init(x: X\(index), reader: Reader\(index)) { self.x = x; self.reader = reader }
			}

			@Instantiable public final class X\(index): Instantiable { public init() {} }

			@Instantiable public final class Reader\(index): Instantiable {
			    @Received let x: X\(index)
			    public init(x: X\(index)) { self.x = x }
			}
			"""
		}
		let findings = try await cycleLabelFindingByRoot(layout: layout, of: """
		@Instantiable(generateMock: true) public final class Screen: Instantiable {
		    @Instantiated let panel1: Panel1
		    @Instantiated let panel2: Panel2
		    @Instantiated let panel3: Panel3
		    @Instantiated let panel4: Panel4
		    @Instantiated let panel5: Panel5
		    public init(panel1: Panel1, panel2: Panel2, panel3: Panel3, panel4: Panel4, panel5: Panel5) {
		        self.panel1 = panel1; self.panel2 = panel2; self.panel3 = panel3; self.panel4 = panel4; self.panel5 = panel5
		    }
		}

		\(panels.joined(separator: "\n\n"))
		""")
		switch layout {
		case .byTheWalk:
			#expect(findings == ["Screen": CycleLabelFinding(needsTree: false, world: false, tree: false)])
		case .laidOut:
			// A root laid out from node records compares no tree check.
			#expect(findings == [:])
		}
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
		/// Whether the cycle label check needs the root's tree.
		let needsTree: Bool
		let world: Bool?
		let tree: Bool
	}

	/// Whether each mock root's cycle label check needs its tree, and what its world and its tree find of a label no one
	/// parameter of a cycle's function can pass, by mocked type, of a run over `swiftFileContent`.
	/// Where `diagnostics` is given, the run must throw exactly those diagnostics, as an unpassable label's error does: its
	/// roots are compared before any tree is checked.
	private mutating func cycleLabelFindingByRoot(layout: MockLayout = .laidOut, of swiftFileContent: String, diagnostics: ((_ fixtures: FixturePaths) -> String)? = nil) async throws -> [String: CycleLabelFinding] {
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootTreeChecksComparison.self)
		let run = { (filesToDelete: inout [URL]) in
			try await layout.generating {
				try await MockRootTreeChecksObservation.$comparesTree.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolTest(
						swiftFileContent: [swiftFileContent],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
					)
				}
			}
		}
		if let diagnostics {
			await assertThrowsError(diagnostics: diagnostics) {
				try await run(&filesToDelete)
			}
		} else {
			_ = try await run(&filesToDelete)
		}
		continuation.finish()
		var findings = [String: CycleLabelFinding]()
		for await comparison in comparisons {
			findings[comparison.root] = CycleLabelFinding(
				needsTree: comparison.needingTree.contains(.cycleLabels),
				world: comparison.cycleLabelFinding.world,
				tree: comparison.cycleLabelFinding.tree,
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
