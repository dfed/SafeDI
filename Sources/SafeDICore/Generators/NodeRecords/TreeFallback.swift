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

/// A place where generation still builds the place tree, and why: one case per kind of fallback, each carrying its typed
/// reason, so that a reason with no case does not compile. Counted by `TreeFallbackObservation`, which only a test sets.
/// The counter, its cases and this type expire when the tree is deleted; a kind whose count reaches 0 gets a fatal mode.
enum TreeFallback: Hashable, Sendable {
	/// A production root built and generated from its tree, with what forced it.
	case productionRootTree(TreeForcer)
	/// A root of a module with seams, built from its tree in the seam world, with what forced it.
	case seamWorldRootTree(TreeForcer)
	/// A seam's own root built as a tree, and why.
	case seamOwnRootTree(SeamOwnRootTreeReason)
	/// A cycle variant's body built as a tree inside a root its node records lay out.
	case cycleVariantTreeView
	/// A mock root that keeps its tree before its records are asked, and why.
	case mockKeepsTree(UnbuiltMockRoot.Refusal)
	/// One check of a mock root's tree that its world does not answer (`MockRootTreeChecks.needingTree`); a root that fails
	/// several checks counts once under each. A public mock that keeps its tree for what its world does not hold yet
	/// counts under `mockPublicMockNeedsTree` and under the checks its records alone fail, not under every check.
	case mockTreeCheck(MockRootTreeCheck)
	/// A mock root whose calls need its tree (`MockRootTreeChecks.callsThatNeedTree`).
	case mockCallsNeedTree
	/// A public mock that keeps its tree for what its world does not hold yet: its calls or received wrappers.
	case mockPublicMockNeedsTree
	/// A public mock left unbuilt whose facts do not read the builders of its own hole sites, and why
	/// (`DependencyTreeGenerator.publicMockBuilders(of:unbuilt:mockDefaults:publicMockContext:recordFacts:)`).
	case mockPublicMockHolesDeclined(PublicMockHolesDecline)
	/// A mock root built from its tree after its records refused it, with their refusal (`UnbuiltMockRootLowering.refusal`).
	case mockBuiltAfterRecordsRefused(NodeRecordRefusal?)
	/// A production root's tree built to draw the dependency graph (`--dot-file-output`), whatever its code is laid out from.
	case drawnGraphTree
	/// The plan of a public mock computed from its mock root's tree, where its world cannot name the root
	/// (`DependencyTreeGenerator.publicMockPlan(ofOwnType:mockScopes:publicMockContext:foreignPublicMockPlans:recordFacts:)`), and why.
	case publicMockPlanTree(PublicMockPlanTreeReason)
	/// Census only: a tree built at `site` (`Scope.createScopeGenerator`), named or not by another case.
	case treeBuilt(site: String)
	/// Census only: the step of `laidOutRootCode` that could not lay a root out.
	case notLaidOutStep(String)

	/// The kind of fallback, which a baseline counts by.
	var kind: String {
		switch self {
		case .productionRootTree:
			"production root tree"
		case .seamWorldRootTree:
			"seam-world root tree"
		case .seamOwnRootTree:
			"seam own root tree"
		case .cycleVariantTreeView:
			"cycle variant tree view"
		case .mockKeepsTree:
			"mock keeps tree"
		case .mockTreeCheck:
			"mock tree check"
		case .mockCallsNeedTree:
			"mock calls need tree"
		case .mockPublicMockNeedsTree:
			"public mock needs tree"
		case .mockPublicMockHolesDeclined:
			"public mock holes declined"
		case .mockBuiltAfterRecordsRefused:
			"mock built after records refused"
		case .drawnGraphTree:
			"drawn graph tree"
		case .publicMockPlanTree:
			"public mock plan tree"
		case .treeBuilt:
			"tree built"
		case .notLaidOutStep:
			"not laid out at"
		}
	}

	/// The kind, then its reason in parentheses where it has one.
	var description: String {
		reason.isEmpty ? kind : "\(kind) (\(reason))"
	}

	/// The reason within the kind, which a baseline counts by.
	var reason: String {
		switch self {
		case let .productionRootTree(forcer), let .seamWorldRootTree(forcer):
			forcer.description
		case let .seamOwnRootTree(reason):
			reason.description
		case .cycleVariantTreeView, .mockCallsNeedTree, .mockPublicMockNeedsTree, .drawnGraphTree:
			""
		case let .mockKeepsTree(refusal):
			refusal.rawValue
		case let .mockTreeCheck(check):
			check.rawValue
		case let .mockPublicMockHolesDeclined(decline):
			decline.rawValue
		case let .mockBuiltAfterRecordsRefused(refusal):
			refusal?.rawValue ?? "no refusal recorded"
		case let .treeBuilt(site):
			site
		case let .notLaidOutStep(step):
			step
		case let .publicMockPlanTree(reason):
			reason.description
		}
	}
}

/// Why the plan of a public mock is computed from its mock root's tree (`TreeFallback.publicMockPlanTree`).
enum PublicMockPlanTreeReason: Hashable, Sendable, CustomStringConvertible {
	/// A call of another module's public mock in the tree whose module's mock condition is another, whose tier omits a
	/// parameter, or that passes a value its leaf receives only if available beside a `Sendable` wrapper
	/// (`MockRootTreeChecks.callThatNeedsTree`), which keeps every mock root's tree for the call's emission, whatever its
	/// builders read; or the mock root's scopes were not read.
	case callThatNeedsTree
	/// The tree holds a hole, a call or a fill whose piece of the builder parameters the facts do not read
	/// (`DependencyTreeGenerator.publicMockBuilderDeclines(of:)`, `publicMockBuilders(of:unbuilt:…)`): one reason
	/// per piece that declines, in piece order.
	case declined([PublicMockBuilderDecline])
	/// The mock's world refuses to name its root (`UnbuiltMockRoot.namedFromWorld`).
	case refused(UnbuiltMockRoot.Refusal)

	var description: String {
		switch self {
		case .callThatNeedsTree:
			"call that needs tree"
		case let .declined(declines):
			declines.map(\.description).joined(separator: ", ")
		case let .refused(refusal):
			refusal.rawValue
		}
	}
}

/// Why a seam's own root is built as a tree (`TreeFallback.seamOwnRootTree`): by its signature's pass, or for its code
/// where node records do not lay its initializers out. An `Error` only so that a layout's outcome is a `Result`
/// (`DependencyTreeGenerator.ownSeamRootLayout`): nothing throws it.
enum SeamOwnRootTreeReason: Error, Hashable, Sendable, CustomStringConvertible {
	/// Its signature's pass built it: the tree holds what its facts do not read
	/// (`DependencyTreeGenerator.treeReadFromFacts(of:declaredTypeNames:)`), a test reads every signature from its tree, or
	/// a test observes the places of a seam whose own sites the facts read.
	case signatureReadsTree
	/// Its signature's pass built it after the facts of its tree gave no hole of one of its own sites
	/// (`DependencyTreeGenerator.ownHolesFromFacts`).
	case ownSitesNotReadFromFacts
	/// Its signature's pass built it after the facts of its tree gave no route to a call that passes places up
	/// (`SeamSiteWalk.callsPassingUpPlaces`).
	case passedUpPlacesNotReadFromFacts
	/// Built for its code where a test switched the seam world's layout from node records off
	/// (`NodeRecordsObservation.laysOutSeamWorldRoots`).
	case seamWorldLayoutSwitchedOff
	/// Built for its code where something reads every tree.
	case readersOfEveryTree([TreeForcer])
	/// Built for its code where every member of a cycle of its world is built one way.
	case cycleMemberBuiltOneWay
	/// Built for its code where its world holds a cycle and a declaration reads a value only if available.
	case cycleReadsValueOnlyIfAvailable
	/// Built for its code where its node records refuse its world.
	case recordsRefused(NodeRecordRefusal)
	/// Built for its code where its world holds a cycle its node records made no variant of.
	case cycleWithoutVariants
	/// Built for its code where its node records accept its world but leave a statement of its body out.
	case notLaidOut

	var description: String {
		switch self {
		case .signatureReadsTree:
			"signature reads tree"
		case .ownSitesNotReadFromFacts:
			"own sites not read from facts"
		case .passedUpPlacesNotReadFromFacts:
			"passed-up places not read from facts"
		case .seamWorldLayoutSwitchedOff:
			"seam world layout switched off"
		case let .readersOfEveryTree(forcers):
			forcers.map(\.description).joined(separator: ", ")
		case .cycleMemberBuiltOneWay:
			"cycle member built one way"
		case .cycleReadsValueOnlyIfAvailable:
			"cycle reads value only if available"
		case let .recordsRefused(refusal):
			refusal.rawValue
		case .cycleWithoutVariants:
			"cycle without variants"
		case .notLaidOut:
			"not laid out"
		}
	}
}

/// Counts every fallback to the place tree (`TreeFallback`), each with the root it was made for, where a test sets
/// `observer` or a run lists its mock roots (`--tree-forcers-output`, `MockRootReport`).
enum TreeFallbackObservation {
	@TaskLocal static var observer: TaskLocalFunction<@Sendable (_ root: String, _ fallback: TreeFallback) -> Void>?
	/// Where a mock root's body comes from, as its lowering decides it, where a run lists its mock roots.
	@TaskLocal static var mockRootBodyObserver: TaskLocalFunction<@Sendable (_ root: String, _ body: MockRootBody) -> Void>?
	/// Each mock root whose tree is built (`DependencyTreeGenerator.buildMockRootTree`), for the plan of its mock or for its
	/// code, so that a test can tell a tree built for a named fallback from one built for none.
	@TaskLocal static var mockRootTreeObserver: TaskLocalFunction<@Sendable (_ root: String) -> Void>?

	static func record(_ fallback: TreeFallback, root: String) {
		observer?(root, fallback)
	}

	static func record(_ body: MockRootBody, root: String) {
		mockRootBodyObserver?(root, body)
	}
}

/// A step of a mock root's lowering that decides where its body comes from: a root whose tree is walked
/// (`walksTree`) and whose records do not lay that walk out (`laysOutWalkFromRecords`) keeps the walk's body.
enum MockRootBody: Hashable, Sendable {
	/// The root's tree is walked (`ScopeGenerator.lowerMockRootWithTree(of:context:worldRoot:)`).
	case walksTree
	/// The walk's body is replaced by the one its records lay out (`ScopeGenerator.nodeRecordsMockStatements`).
	case laysOutWalkFromRecords
}

/// Each mock root a run generates, and whether its body is laid out from records or walked from its tree, with the
/// fallbacks (`TreeFallback`) its lowering reached: the `mock root` lines of `--tree-forcers-output`.
struct MockRootReport: Sendable {
	/// Each mock root's type and, where its body is walked from its tree, the fallbacks its lowering reached, sorted.
	let bodies: [(root: String, walkedBecause: [String]?)]

	/// - Parameters:
	///   - roots: The mocked types in the order the run generated them; a type generated twice is listed once.
	///   - fallbacks: Every fallback recorded while the mocks were generated, by root.
	///   - steps: Every step of the mock roots' lowering that decides where a body comes from, by root.
	init(roots: [String], fallbacks: [(root: String, fallback: TreeFallback)], steps: [(root: String, body: MockRootBody)]) {
		var stepsByRoot = [String: Set<MockRootBody>]()
		for step in steps {
			stepsByRoot[step.root, default: []].insert(step.body)
		}
		var fallbacksByRoot = [String: Set<String>]()
		for fallback in fallbacks {
			fallbacksByRoot[fallback.root, default: []].insert(fallback.fallback.description)
		}
		var listed = Set<String>()
		bodies = roots.compactMap { root in
			guard listed.insert(root).inserted else { return nil }
			let rootSteps = stepsByRoot[root] ?? []
			let isWalked = rootSteps.contains(.walksTree) && !rootSteps.contains(.laysOutWalkFromRecords)
			return (root: root, walkedBecause: isWalked ? (fallbacksByRoot[root] ?? []).sorted() : nil)
		}
	}

	/// A line per mock root, `mock root<tab><root><tab><none, or the fallbacks its walk reached>`.
	var lines: [String] {
		bodies.map { body in
			"mock root\t\(body.root)\t\(body.walkedBecause?.joined(separator: ", ") ?? "none")"
		}
	}
}
