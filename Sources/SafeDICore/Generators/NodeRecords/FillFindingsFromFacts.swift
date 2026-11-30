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

/// The findings `DependencyTreeGenerator.validateFills` reports of a root's fills, answered from the root's world in
/// place of its generator tree, one kind at a time: `answeredKindNames` lists the kinds (`FillFinding.kindName`) the
/// world answers so far, and a test compares those kinds' findings with the tree's on every root whose tree is built
/// (`FillFindingsObservation`). A kind joins the list in the change that makes `findings` report it.
enum FillFindingsFromFacts {
	/// The kinds of finding the world answers.
	static let answeredKindNames: Set<String> = []

	/// The findings of the kinds in `answeredKindNames` that the fills of `world`'s calls give, as the tree's check
	/// reports them (`DependencyTreeGenerator.fillFindings(inTreesRootedAt:callerModule:compilesGeneratedMocks:)`).
	static func findings(in _: TypeFactsGraph, callerModule _: ModuleIdentity, compilesGeneratedMocks _: Bool) -> [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding] {
		[]
	}
}

/// One root's fill findings, as its generator tree reports them and as its world answers them, which a test compares
/// for the kinds the world answers. Made for a production root that keeps its tree, but a seam's own root, and for
/// every mock root whose tree is built, before any finding is thrown, so a run that reports a finding is compared too.
public struct FillFindingsComparison: Sendable {
	/// One finding as it is reported: its kind and the diagnostics it prints.
	public struct Finding: Sendable, Equatable {
		public let kindName: String
		public let diagnostics: [String]

		public init(kindName: String, diagnostics: [String]) {
			self.kindName = kindName
			self.diagnostics = diagnostics
		}

		init(_ finding: DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding) {
			kindName = finding.kindName
			diagnostics = finding.sourceDiagnostics.map(\.formatted)
		}
	}

	/// The root, a mock's as "mock of" its mocked type.
	public let root: String
	/// The kinds the world answers, sorted.
	public let answeredKindNames: [String]
	/// Every finding of the root's tree, in the order it reports them.
	public let tree: [Finding]
	/// The findings the root's world answers.
	public let facts: [Finding]
	/// What the calls inside each seam call's fills hide from those fills (`DependencyTreeGenerator.FillReentryHidings`), as
	/// the root's tree finds it, one printed block per call, sorted.
	public let treeReentryHidings: [String]
	/// The same, as the root's world answers it (`TypeFactsGraph.projectedFillReentryHidings`).
	public let factsReentryHidings: [String]

	public init(root: String, answeredKindNames: [String], tree: [Finding], facts: [Finding], treeReentryHidings: [String] = [], factsReentryHidings: [String] = []) {
		self.root = root
		self.answeredKindNames = answeredKindNames
		self.tree = tree
		self.facts = facts
		self.treeReentryHidings = treeReentryHidings
		self.factsReentryHidings = factsReentryHidings
	}
}

/// Hands a test each root's fill findings from its tree and from its world. Only a test sets the observer; the tree's
/// check runs as it does without one.
public enum FillFindingsObservation {
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (FillFindingsComparison) -> Void>?

	/// Hands `observer` the findings of `tree`, the generator tree of `root`, beside those `world` answers. A seam's own
	/// root compares only the hidings of re-entering calls (`comparesFindings` false): its findings stay the tree's.
	static func observe(
		root: String,
		tree: ScopeGenerator,
		world: TypeFactsGraph,
		callerModule: ModuleIdentity,
		compilesGeneratedMocks: Bool,
		comparesFindings: Bool,
		handingTo observer: @Sendable (FillFindingsComparison) -> Void,
	) {
		// The work of comparing is no run's, so the tests that count a run's work count none of it.
		GenerationWork.$observer.withValue(nil) {
			observer(FillFindingsComparison(
				root: root,
				answeredKindNames: FillFindingsFromFacts.answeredKindNames.sorted(),
				tree: comparesFindings ? DependencyTreeGenerator.fillFindings(inTreesRootedAt: [tree], callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks).map { FillFindingsComparison.Finding($0) } : [],
				facts: comparesFindings ? FillFindingsFromFacts.findings(in: world, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks).map { FillFindingsComparison.Finding($0) } : [],
				treeReentryHidings: DependencyTreeGenerator.projectedFillReentryHidings(inTreeRootedAt: tree),
				factsReentryHidings: world.projectedFillReentryHidings,
			))
		}
	}
}
