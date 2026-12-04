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
	/// several checks counts once under each.
	case mockTreeCheck(MockRootTreeCheck)
	/// A mock root whose calls need its tree (`MockRootTreeChecks.callsThatNeedTree`).
	case mockCallsNeedTree
	/// A public mock left unbuilt whose facts do not read the builders of its own hole sites, and why
	/// (`DependencyTreeGenerator.publicMockBuilders(of:unbuilt:mockDefaults:publicMockContext:recordFacts:)`).
	case mockPublicMockHolesDeclined(PublicMockHolesDecline)
	/// A mock root built from its tree after its records refused it, with their refusal (`UnbuiltMockRootLowering.refusal`).
	case mockBuiltAfterRecordsRefused(NodeRecordRefusal?)
	/// A production root's tree built to draw the dependency graph (`--dot-file-output`), whatever its code is laid out from.
	case drawnGraphTree
<<<<<<< HEAD
=======
	/// The plan of a public mock computed from its mock root's tree, where its world cannot name the root
	/// (`DependencyTreeGenerator.publicMockPlan(ofOwnType:mockScopes:publicMockContext:foreignPublicMockPlans:recordFacts:)`), and why.
	case publicMockPlanTree(PublicMockPlanTreeReason)
	/// Census only: a tree built at `site` (`Scope.createScopeGenerator`), named or not by another case.
	case treeBuilt(site: String)
<<<<<<< HEAD
>>>>>>> 598b8a285 (Census: record every fallback to the place tree of a build-like run per graph)
=======
	/// Census only: the step of `laidOutRootCode` that could not lay a root out.
	case notLaidOutStep(String)
>>>>>>> 87a83fa30 (Census: name the step at which a root's body is not laid out)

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
		case .mockPublicMockHolesDeclined:
			"public mock holes declined"
		case .mockBuiltAfterRecordsRefused:
			"mock built after records refused"
		case .drawnGraphTree:
			"drawn graph tree"
<<<<<<< HEAD
=======
		case .publicMockPlanTree:
			"public mock plan tree"
		case .treeBuilt:
			"tree built"
<<<<<<< HEAD
>>>>>>> 598b8a285 (Census: record every fallback to the place tree of a build-like run per graph)
=======
		case .notLaidOutStep:
			"not laid out at"
>>>>>>> 87a83fa30 (Census: name the step at which a root's body is not laid out)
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
		case .cycleVariantTreeView, .mockCallsNeedTree, .drawnGraphTree:
			""
		case let .mockKeepsTree(refusal):
			refusal.rawValue
		case let .mockTreeCheck(check):
			check.rawValue
		case let .mockPublicMockHolesDeclined(decline):
			decline.rawValue
		case let .mockBuiltAfterRecordsRefused(refusal):
			refusal?.rawValue ?? "no refusal recorded"
<<<<<<< HEAD
=======
		case let .publicMockPlanTree(reason):
			reason.description
		case let .treeBuilt(site):
			site
		case let .notLaidOutStep(step):
			step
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
>>>>>>> 598b8a285 (Census: record every fallback to the place tree of a build-like run per graph)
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
	/// Built for its code where something reads every tree.
	case readersOfEveryTree([TreeForcer])
	/// Built for its code where its node records refuse its world.
	case recordsRefused(NodeRecordRefusal)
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
		case let .readersOfEveryTree(forcers):
			forcers.map(\.description).joined(separator: ", ")
		case let .recordsRefused(refusal):
			refusal.rawValue
		case .notLaidOut:
			"not laid out"
		}
	}
}

/// Counts every fallback to the place tree (`TreeFallback`), each with the root it was made for, where a test sets
/// `observer`.
enum TreeFallbackObservation {
	@TaskLocal static var observer: TaskLocalFunction<@Sendable (_ root: String, _ fallback: TreeFallback) -> Void>?
}

/// Each mock root a run generates, every one laid out from its records: the `mock root` lines of `--tree-forcers-output`.
struct MockRootReport: Sendable {
	/// The mocked types in the order the run generated them, each once.
	let roots: [String]

	/// - Parameter roots: The mocked types in the order the run generated them; a type generated twice is listed once.
	init(roots: [String]) {
		var listed = Set<String>()
		self.roots = roots.filter { listed.insert($0).inserted }
	}

	/// A line per mock root, `mock root<tab><root><tab>none`: no root walks a tree.
	var lines: [String] {
		roots.map { "mock root\t\($0)\tnone" }
	}
}
