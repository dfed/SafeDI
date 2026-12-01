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

/// A check of a mock root's generator tree that can reject the mock.
public enum MockRootTreeCheck: String, CaseIterable, Hashable, Sendable {
	/// `DependencyTreeGenerator.validateCycleLabelsArePassable(inTreesRootedAt:)`: a label a type a lazy cycle builds
	/// again receives in forms no one value can provide together.
	case cycleLabels = "cycle labels"
	/// `DependencyTreeGenerator.validateFills(inTreesRootedAt:callerModule:compilesGeneratedMocks:)`: the fills of the
	/// calls of other modules' public mocks.
	case fills
	/// `DependencyTreeGenerator.validateSendableBuildersCaptureNoNonSendableWrapper(inTreesRootedAt:)`: a `@Sendable`
	/// builder function that captures a wrapper that is not `Sendable`.
	case sendableCaptures = "Sendable captures"
}

/// Which of a mock root's tree checks (`MockRootTreeCheck`) need its generator tree, read from the scopes of its mock
/// tree alone, once per scope, whatever the number of paths through them: each check left out can find nothing in the
/// tree, so it walks only the trees of the roots that need it. A root none of whose checks needs its tree is one step
/// nearer building no tree at all.
///
/// - A label is unpassable only where a scope of the tree declares a label its scopes receive in two forms
///   (`DependencyTreeGenerator.canHoldUnpassableCycleLabel(inTreeRootedAt:)`), or inside a fill, whose receives the
///   function's body makes too but which no scope reaches by an instantiated child. Where a scope does, or the tree
///   holds a call, the root's world answers instead (`answering(fromWorld:)`): a label is unpassable only where a cycle
///   closes around its declaration and both receives (`TypeFactsGraph.mayHoldUnpassableCycleLabel`), so a world that
///   finds no such label leaves the walk nothing to find, and one that may hold one keeps the walk, which reports it.
/// - `validateFills` judges only a tree that holds a call of another module's seam or public mock, or a fill
///   (`ScopeGenerator.treeHoldsCallOrFill`), and each is a scope of the mock tree: mocks build seams inline.
/// - A builder function is `@Sendable` only where its property is a `Sendable` wrapper, a fill makes it so, or a cycle
///   closes on it from inside a `@Sendable` function that already is one (`ScopeGenerator.buildsInSendableFunction`),
///   so a tree no scope of which declares, receives or builds a `Sendable` wrapper, and that holds no call, has none.
///   Where a scope does, or the tree holds a call, the root's world answers instead
///   (`answering(fromWorld:)`): its capture check finds every capture the tree's walk finds, so a world
///   that finds none leaves the walk nothing to find, and one that finds any keeps the walk, which reports the error.
///
/// A public mock's tree holds holes, whose sites a `Sendable` wrapper can hold, so each of its checks needs its tree.
///
/// The scopes are read only where `readsScopes`: where node records lay the root out
/// (`NodeRecordsObservation.laysOutMockRoots`), and so may leave it with no tree, or a test compares what they say with the
/// tree (`MockRootTreeChecksObservation`). Any other root keeps its tree, and every check walks it, as 2.4.4 did: reading
/// its scopes, and asking its world, would only add to the walks. The oracle that compares them shows that a check the
/// scopes leave out finds nothing, so a root whose scopes are read reports what one whose scopes are not reports.
///
/// The root's scope is read here, and each scope it builds answers for its whole tree from the facts its map folded once
/// (`MockTreeCheckFacts`): what the flags below say, and what
/// `DependencyTreeGenerator.canHoldUnpassableCycleLabel(inTreeRootedAt:)` reads (`UnpassableCycleLabelReach`).
///
/// Memory: the scopes visited and what their trees hold, while the root is read; afterwards four flags.
struct MockRootTreeChecks: Sendable {
	init(mockRootScope: Scope, mapFacts: MockTreeCheckFacts, readsScopes: Bool, isPublicMock: Bool) {
		guard readsScopes else {
			needingTree = Set(MockRootTreeCheck.allCases)
			holdsCall = true
			callsThatNeedTree = true
			self.readsScopes = false
			needingTreeBesideFills = needingTree
			asksWorldForFills = false
			return
		}
		// The root's scope and each scope it builds that the map's fold did not meet are read here; every other scope it
		// builds answers for its whole tree from the fold.
		// The scopes inside the fills of the calls of other modules' public mocks are read for one thing: whether a call
		// there needs the tree. The module's checks of calls walk them
		// (`ScopeGenerator.publicMockCallsUnderOtherMockCondition(ofTreeRootedAt:)`,
		// `ScopeGenerator.publicMockTierOmissions(ofTreeRootedAt:)`), and the world's answer for the fills
		// (`leavingFilledCallsToWorld()`) answers neither. The world answers the other checks of the fills.
		var facts = SubtreeFacts()
		var visitedScopes: Set<Scope> = [mockRootScope]
		var visitedScopesInsideFills = Set<Scope>()
		var scopesToVisit = [(scope: mockRootScope, isInsideFill: false)]
		while let (scope, isInsideFill) = scopesToVisit.popLast() {
			if isInsideFill {
				if let reachesCallNeedingTree = mapFacts.reachesCallNeedingTree(from: scope) {
					facts.formUnion(callsThatNeedTree: reachesCallNeedingTree)
				} else {
					facts.formUnion(callsThatNeedTree: Self.callNeedsTree(scope))
					for builtScope in scope.propertiesToGenerate.compactMap(\.builtScope) where visitedScopesInsideFills.insert(builtScope).inserted {
						scopesToVisit.append((builtScope, true))
					}
					for case let .fill(_, fillScope) in scope.holeArguments where visitedScopesInsideFills.insert(fillScope).inserted {
						scopesToVisit.append((fillScope, true))
					}
				}
			} else if let subtreeFacts = mapFacts.subtreeFacts(of: scope) {
				facts.formUnion(subtreeFacts)
			} else {
				facts.formUnion(SubtreeFacts(ownFactsOf: scope))
				for builtScope in scope.propertiesToGenerate.compactMap(\.builtScope) where visitedScopes.insert(builtScope).inserted {
					scopesToVisit.append((builtScope, false))
				}
				for case let .fill(_, fillScope) in scope.holeArguments where visitedScopesInsideFills.insert(fillScope).inserted {
					scopesToVisit.append((fillScope, true))
				}
			}
		}
		GenerationWork.record(visitedScopes.count + visitedScopesInsideFills.count, by: .promotingMockRoot)
		// A public mock that holds a hole or takes a wrapper, which its world does not hold yet: every check walks its tree,
		// as where the scopes are not read.
		guard !(isPublicMock && facts.holdsHoleOrReceivedLazyWrapper) else {
			needingTree = Set(MockRootTreeCheck.allCases)
			holdsCall = true
			callsThatNeedTree = true
			self.readsScopes = false
			needingTreeBesideFills = needingTree
			asksWorldForFills = false
			return
		}
		let holdsFillOrPlace = facts.holdsFillOrPlace
		let holdsSendableWrapper = facts.holdsSendableWrapper
		let canHoldUnpassableCycleLabel = facts.unpassableCycleLabelReach.canHoldUnpassableCycleLabel
		var needingTree = Set<MockRootTreeCheck>()
		// A call that fills no builder and passes none up is a leaf whose receives its scope declares: the scopes answer for
		// the cycle labels, no fill is in the tree for the check of fills, and no `@Sendable` function is in it unless a
		// `Sendable` wrapper is.
		if holdsFillOrPlace || canHoldUnpassableCycleLabel {
			needingTree.insert(.cycleLabels)
		}
		if holdsFillOrPlace {
			needingTree.insert(.fills)
		}
		if holdsFillOrPlace || holdsSendableWrapper {
			needingTree.insert(.sendableCaptures)
		}
		self.needingTree = needingTree
		holdsCall = facts.holdsCall
		callsThatNeedTree = facts.callsThatNeedTree || holdsFillOrPlace
		self.readsScopes = true
		// What needs the tree once the world answers for the fills: the checks the scopes alone say need it.
		var needingTreeBesideFills = Set<MockRootTreeCheck>()
		if canHoldUnpassableCycleLabel {
			needingTreeBesideFills.insert(.cycleLabels)
		}
		if holdsSendableWrapper {
			needingTreeBesideFills.insert(.sendableCaptures)
		}
		self.needingTreeBesideFills = needingTreeBesideFills
		asksWorldForFills = holdsFillOrPlace && !facts.holdsPlaceOrFillBesidePublicMockCalls && !facts.callsThatNeedTree
	}

	/// Whether the module's checks of calls can report `scope`'s call of another module's public mock: its module's mock
	/// condition is another, or its leaf receives a value only if available, as it does each parameter its tier omits and
	/// each `T? = nil` parameter it takes.
	static func callNeedsTree(_ scope: Scope) -> Bool {
		guard let publicMockCall = scope.publicMockCall else { return false }
		return !publicMockCall.mockConditionsAgree || scope.instantiable.dependencies.contains(where: { $0.source == .received(onlyIfAvailable: true) })
	}

	/// The checks that need the root's generator tree.
	private(set) var needingTree: Set<MockRootTreeCheck>

	/// Whether a scope of the tree calls another module's seam or public mock, or holds a fill, whose fills only the tree's
	/// walk judges (`validateFills`); `true` where the scopes are not read, and for a public mock that holds a hole or takes
	/// a wrapper, which its world does not hold yet. The world answers the other two checks of such a tree: its graph holds
	/// each fill's subtree, along the fill's edge (`TypeFactsDeclaration.edges`).
	let holdsCall: Bool

	/// Whether a call in the tree needs it: one that fills a builder or passes one up, a seam's, a hole's site, or a call of
	/// another module's public mock, in a scope of the tree or inside a fill, that receives a value only if available or
	/// whose module's mock condition is another.
	/// The module's checks of calls report the second (`ScopeGenerator.publicMockCallsUnderOtherMockCondition(ofTreeRootedAt:)`)
	/// and, of the first, a parameter the call's tier omits whose value the tree holds
	/// (`ScopeGenerator.publicMockTierOmissions(ofTreeRootedAt:)`), and `mock()` takes an override, named from the tree, for
	/// a `T? = nil` parameter only calls receive, which the world's names do not hold yet; `true` where the scopes are not
	/// read.
	/// A root none of whose calls does may be left with no tree (`UnbuiltMockRoot.leavingTreeUnbuilt`).
	private(set) var callsThatNeedTree: Bool

	/// The checks that need the tree where the root's world answers for its fills (`asksWorldForFills`).
	private let needingTreeBesideFills: Set<MockRootTreeCheck>

	/// Whether the root's world is asked for its fills: every fill in the tree is one a call of another module's public
	/// mock passes, no call passes a builder up, the tree holds no seam's call and no hole's site, and no call needs the
	/// tree otherwise. Where the world answers that its filled calls need no tree
	/// (`leavingFilledCallsToWorld()`), no check walks the tree for them.
	let asksWorldForFills: Bool

	/// Whether the scopes were read and answer for the tree (`init(mockRootScope:readsScopes:isPublicMock:)`): where they are
	/// not, or a public mock holds a form only its tree holds, every check walks the tree.
	let readsScopes: Bool

	/// Whether the root's world must answer the `Sendable` capture check: its scopes, read, say the check needs the tree.
	var asksWorldForSendableCaptures: Bool {
		needingTree.contains(.sendableCaptures) && readsScopes
	}

	/// Whether the root's world must answer the cycle label check: its scopes, read, say the check needs the tree.
	var asksWorldForCycleLabels: Bool {
		needingTree.contains(.cycleLabels) && readsScopes
	}

	/// These checks, with each check the root's world is asked for left out where the world finds nothing: the `Sendable`
	/// capture check where it finds no capture (`DeclarationsAnsweringReads`), and the cycle label check where it holds no
	/// label a cycle's function could not pass (`TypeFactsGraph.mayHoldUnpassableCycleLabel`).
	func answering(fromWorld answers: MockRootWorldAnswers) -> MockRootTreeChecks {
		var checks = self
		if asksWorldForSendableCaptures, answers.findsSendableCapture == false {
			checks.needingTree.remove(.sendableCaptures)
		}
		if asksWorldForCycleLabels, answers.mayHoldUnpassableCycleLabel == false {
			checks.needingTree.remove(.cycleLabels)
		}
		return checks
	}

	/// These checks, with the root's calls that fill builders left to its world (`asksWorldForFills`): no check walks the
	/// tree for them, and no call needs it, where the world then answers that they need no tree
	/// (`TypeFactsGraph.filledCallsNeedNoTree(answeredByCall:callerModule:compilesGeneratedMocks:)`), which the root left
	/// unbuilt asks of the world it is named from (`UnbuiltMockRoot.namedFromWorld`).
	func leavingFilledCallsToWorld() -> MockRootTreeChecks {
		var checks = self
		checks.needingTree = needingTreeBesideFills
		checks.callsThatNeedTree = false
		return checks
	}

	/// Whether `check` needs the root's generator tree.
	func needsTree(_ check: MockRootTreeCheck) -> Bool {
		needingTree.contains(check)
	}
}

extension MockRootTreeChecks {
	/// What the scopes of a tree hold that the checks read: a scope's own, or, joined, every scope's of a tree.
	struct SubtreeFacts {
		/// Nothing: the facts of no scope.
		init() {}

		/// What `scope` itself holds.
		/// - Parameters:
		///   - scope: The scope.
		///   - candidateLabels: The only labels whose declarations and forms are kept (`MockTreeCheckFacts.candidateLabels`);
		///     `nil` keeps every label.
		init(ownFactsOf scope: Scope, keepingLabelsIn candidateLabels: Set<String>? = nil) {
			holdsCall = scope.seamCall != nil || scope.publicMockCall != nil || !scope.holeArguments.isEmpty
			holdsFillOrPlace = scope.seamCall != nil || !scope.holeArguments.isEmpty
			let passesBuilderUp = scope.holeArguments.contains { argument in
				switch argument {
				case .fill: false
				case .passUp: true
				}
			}
			holdsPlaceOrFillBesidePublicMockCalls = scope.seamCall != nil || (scope.publicMockCall == nil && !scope.holeArguments.isEmpty) || passesBuilderUp
			callsThatNeedTree = MockRootTreeChecks.callNeedsTree(scope)
			// A public mock's holes and the wrappers it takes as parameters are its tree's alone.
			holdsHoleOrReceivedLazyWrapper = scope.propertiesToGenerate.contains(where: {
				if case .hole = $0 {
					true
				} else {
					false
				}
			})
				|| scope.instantiable.dependencies.contains(where: { $0.source.isReceived && $0.property.propertyType.isLazilyInstantiated })
			holdsSendableWrapper = scope.instantiable.dependencies.contains(where: \.property.propertyType.isSendable)
				|| scope.propertiesToGenerate.contains(where: \.property.propertyType.isSendable)
			unpassableCycleLabelReach.read(scope, keepingLabelsIn: candidateLabels)
		}

		/// Joins whether a call inside a fill of the tree needs the tree (`MockTreeCheckFacts.reachesCallNeedingTree(from:)`).
		mutating func formUnion(callsThatNeedTree otherCallsThatNeedTree: Bool) {
			callsThatNeedTree = callsThatNeedTree || otherCallsThatNeedTree
		}

		/// Joins what `other` holds.
		mutating func formUnion(_ other: SubtreeFacts) {
			holdsCall = holdsCall || other.holdsCall
			holdsFillOrPlace = holdsFillOrPlace || other.holdsFillOrPlace
			holdsPlaceOrFillBesidePublicMockCalls = holdsPlaceOrFillBesidePublicMockCalls || other.holdsPlaceOrFillBesidePublicMockCalls
			callsThatNeedTree = callsThatNeedTree || other.callsThatNeedTree
			holdsHoleOrReceivedLazyWrapper = holdsHoleOrReceivedLazyWrapper || other.holdsHoleOrReceivedLazyWrapper
			holdsSendableWrapper = holdsSendableWrapper || other.holdsSendableWrapper
			unpassableCycleLabelReach.formUnion(other.unpassableCycleLabelReach)
		}

		/// Whether a scope calls a seam or another module's public mock, or holds a fill.
		private(set) var holdsCall = false
		/// Whether a scope calls a seam or holds a fill or a hole's site.
		private(set) var holdsFillOrPlace = false
		/// Whether a scope calls a seam, holds a hole's site, or passes a builder up.
		private(set) var holdsPlaceOrFillBesidePublicMockCalls = false
		/// Whether a call of another module's public mock receives a value only if available or is under another mock
		/// condition: in the scopes, and, for the facts a map folds, inside the fills of their calls too.
		private(set) var callsThatNeedTree = false
		/// Whether a scope holds a hole or receives a `LazilyInstantiated` wrapper, which only a public mock's tree holds.
		private(set) var holdsHoleOrReceivedLazyWrapper = false
		/// Whether a scope declares, receives or builds a `Sendable` wrapper.
		private(set) var holdsSendableWrapper = false
		/// The labels the scopes declare and the forms they receive them in.
		private(set) var unpassableCycleLabelReach = UnpassableCycleLabelReach()
	}
}

/// What a mock root's world answers of the checks of its tree, where its scopes ask it (`MockRootTreeChecks`) or a test
/// compares the tree's checks (`MockRootTreeChecksObservation`): no where the module's fold clears the question
/// (`TypeFactsWorldAnswersFold`), else what the world finds.
struct MockRootWorldAnswers: Sendable {
	/// Whether the world's capture check finds a `Sendable` capture (`DeclarationsAnsweringReads`); `nil` where neither
	/// the root's scopes nor a test ask it.
	let findsSendableCapture: Bool?
	/// Whether the world may hold a label no one parameter of a cycle's function can pass
	/// (`TypeFactsGraph.mayHoldUnpassableCycleLabel`); `nil` where neither the root's scopes nor a test ask it, and where
	/// the tree holds a call or a fill, whose receives the world's rows do not hold.
	let mayHoldUnpassableCycleLabel: Bool?
	/// The world, kept only where a test compares the fill findings it answers with the tree's
	/// (`FillFindingsObservation`); `nil` otherwise.
	let worldComparedForFillFindings: TypeFactsGraph?
}

/// What the tree checks of a mock root found in its generator tree beside what its scopes said needed the tree
/// (`MockRootTreeChecks`), handed to `comparesTree`, which the tests set, never the tool: a check the scopes left out
/// must find nothing in the tree, on every test graph. The tree is checked for what the scopes left out only where it is
/// set.
public enum MockRootTreeChecksObservation {
	@TaskLocal public static var comparesTree: TaskLocalFunction<@Sendable (MockRootTreeChecksComparison) -> Void>?
	/// Handed, where it is set and `comparesTree` is too, each mock root's world answers beside the module's fold's
	/// (`TypeFactsWorldAnswersFold`), each time the world is asked: a question the fold clears must be one the world
	/// answers no to, on every test graph. The tests set it, never the tool.
	@TaskLocal public static var comparesFold: TaskLocalFunction<@Sendable (MockRootWorldAnswersFoldComparison) -> Void>?
}

/// One mock root's world answers, as the module's fold clears them and as its world finds them.
public struct MockRootWorldAnswersFoldComparison: Sendable {
	/// The mocked type.
	public let root: String
	/// Whether the root's scopes ask its world each question, as the tool does without a test.
	public let scopesAsk: (sendableCapture: Bool, cycleLabel: Bool)
	/// Whether the fold clears the `Sendable` capture check, and whether the world finds a capture; the world's is `nil`
	/// where no one asks it.
	public let sendableCapture: (foldClears: Bool, worldFinds: Bool?)
	/// Whether the fold clears the cycle label check, and whether the world may hold an unpassable label; the world's is
	/// `nil` where no one asks it.
	public let cycleLabel: (foldClears: Bool, worldFinds: Bool?)
}

/// One mock root's tree checks, as its scopes answered them and as its tree does.
public struct MockRootTreeChecksComparison: Sendable {
	/// The mocked type.
	public let root: String
	/// The checks the scopes said need the root's tree.
	public let needingTree: Set<MockRootTreeCheck>
	/// The checks that find something in the root's tree, of those the scopes left out.
	public let findingInTreeWithoutNeed: Set<MockRootTreeCheck>
	/// Whether the root's world (`DeclarationsAnsweringReads`) and its tree find a `Sendable` capture; the world's is `nil`
	/// where the world's check did not run.
	public let sendableCaptureFinding: (world: Bool?, tree: Bool)
	/// Whether the root's world may hold, and its tree reports, a label no one parameter of a cycle's function can pass;
	/// the world's is `nil` where its check did not run.
	public let cycleLabelFinding: (world: Bool?, tree: Bool)
}

extension ScopeGenerator {
	/// Whether the tree holds what the check of fills judges or a seam's machinery builds: a fill, a hole's site, a call of a
	/// seam, or a call that passes a builder up. A call of another module's public mock that fills no builder and passes
	/// none up is a leaf with nothing for that check to judge (`MockRootTreeChecks`). Read only where a test compares the
	/// tree's checks (`MockRootTreeChecksObservation`).
	nonisolated var treeHoldsFillOrPlace: Bool {
		var generatorsToVisit = [self]
		while let generator = generatorsToVisit.popLast() {
			guard generator.treeHoldsCallOrFill else { continue }
			guard generator.fillHole == nil, generator.seamCall == nil, !generator.passesUpBuilder, !generator.containsBuildSite else { return true }
			generatorsToVisit += generator.children
		}
		return false
	}
}
