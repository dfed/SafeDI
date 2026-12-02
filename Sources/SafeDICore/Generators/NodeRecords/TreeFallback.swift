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
	/// A seam's own initializer, which only its tree builds.
	case seamOwnRootTree
	/// A cycle variant's body built as a tree inside a root its node records lay out.
	case cycleVariantTreeView
	/// A mock root's tree built (`createMockRootScopeGenerator`), one per root whatever kept it.
	case mockRootTree
	/// A mock root that keeps its tree before its records are asked, and why.
	case mockKeepsTree(UnbuiltMockRoot.Refusal)
	/// One check of a mock root's tree that its world does not answer (`MockRootTreeChecks.needingTree`); a root that fails
	/// several checks counts once under each. A public mock that keeps its tree for what its world does not hold yet
	/// counts under `mockPublicMockNeedsTree` and under the checks its records alone fail, not under every check.
	case mockTreeCheck(MockRootTreeCheck)
	/// A mock root whose calls need its tree (`MockRootTreeChecks.callsThatNeedTree`).
	case mockCallsNeedTree
	/// A public mock that keeps its tree for what its world does not hold yet: its calls, holes or received wrappers.
	case mockPublicMockNeedsTree
	/// A mock root's world, built whole, whose node records refuse it: the root is built from its tree after.
	case mockRecordsRefused(NodeRecordRefusal)
	/// A mock root built from its tree after its records refused it.
	case mockBuiltAfterRecordsRefused
	/// A production root's tree built to draw the dependency graph (`--dot-file-output`), whatever its code is laid out from.
	case drawnGraphTree

	/// The kind of fallback, which a baseline counts by.
	var kind: String {
		switch self {
		case .productionRootTree:
			"production root tree"
		case .seamWorldRootTree:
			"seam-world root tree"
		case .seamOwnRootTree:
			"seam's own root tree"
		case .cycleVariantTreeView:
			"cycle variant tree view"
		case .mockRootTree:
			"mock root tree"
		case .mockKeepsTree:
			"mock keeps tree"
		case .mockTreeCheck:
			"mock tree check"
		case .mockCallsNeedTree:
			"mock calls need tree"
		case .mockPublicMockNeedsTree:
			"public mock needs tree"
		case .mockRecordsRefused:
			"mock records refused"
		case .mockBuiltAfterRecordsRefused:
			"mock built after records refused"
		case .drawnGraphTree:
			"drawn graph tree"
		}
	}

	/// The reason within the kind, which a baseline counts by.
	var reason: String {
		switch self {
		case let .productionRootTree(forcer), let .seamWorldRootTree(forcer):
			forcer.description
		case .seamOwnRootTree, .cycleVariantTreeView, .mockRootTree, .mockCallsNeedTree, .mockPublicMockNeedsTree, .mockBuiltAfterRecordsRefused, .drawnGraphTree:
			""
		case let .mockKeepsTree(refusal):
			refusal.rawValue
		case let .mockTreeCheck(check):
			check.rawValue
		case let .mockRecordsRefused(refusal):
			refusal.rawValue
		}
	}
}

/// Counts every fallback to the place tree (`TreeFallback`), each with the root it was made for, where a test sets
/// `observer`. Never set by the tool.
enum TreeFallbackObservation {
	@TaskLocal static var observer: TaskLocalFunction<@Sendable (_ root: String, _ fallback: TreeFallback) -> Void>?

	static func record(_ fallback: TreeFallback, root: String) {
		observer?(root, fallback)
	}
}
