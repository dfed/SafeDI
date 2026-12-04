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

/// Which of a mock root's tree checks (`MockRootTreeCheck`) need its generator tree, read from its promotion plan and the
/// facts folded once for its map's records, whatever the number of paths through them: each check left out can find
/// nothing in the tree, so it walks only the trees of the roots that need it. A root none of whose checks needs its tree is one step
/// nearer building no tree at all.
///
/// - A label is unpassable only where a scope of the tree declares a label its scopes receive in two forms
///   (`DependencyTreeGenerator.canHoldUnpassableCycleLabel(inTreeRootedAt:)`), or inside a fill, whose receives the
///   function's body makes too but which no scope reaches by an instantiated child. Where a scope does, or the tree
///   holds a call, the root's world answers instead (`answering(fromWorld:)`): a label is unpassable only where a cycle
///   closes around its declaration and both receives (`TypeFactsGraph.mayHoldUnpassableCycleLabel`), so a world that
///   finds no such label leaves the walk nothing to find, and one that may hold one keeps the walk, which reports it.
/// - `validateFills` judges only a tree that holds a call of another module's seam or public mock, or a fill
///   (`ScopeGenerator.treeHoldsCallOrFill`), and each is a record of the mock tree (`ScopeRecord.holdsCall`, joined over
///   each record's tree in `PromotionRecordFacts.TreeHoldings`): mocks build seams inline.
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
/// Memory: seven flags and two sets of at most three checks.
struct MockRootTreeChecks: Sendable {
	/// - Parameters:
	///   - plan: The mock root's promotion plan, whose root builds the mocked type's own children and the promoted ones.
	///   - rows: The rows `plan` was made from, whose facts say what each child's tree holds.
	///   - mockRootScope: The mock root's scope made of `plan`, whose walk a test compares the reach of unpassable cycle
	///     labels with.
	///   - isPublicMock: Whether the root is a public mock, whose calls and holes are its tree's alone.
	init(plan: MockRootPromotionPlan, rows: some PromotionRows, mockRootScope: Scope, readsScopes: Bool, isPublicMock: Bool) {
		guard readsScopes else {
			needingTree = Set(MockRootTreeCheck.allCases)
			holdsCall = true
			callsThatNeedTree = true
			self.readsScopes = false
			keepsTreeForPublicMock = false
			needingTreeBesideFills = needingTree
			asksWorldForFills = false
			needingTreeByRecords = needingTree
			callsNeedTreeByRecords = true
			recordsRefuseCallersOwnValue = false
			callsUnderOtherMockCondition = []
			return
		}
		// The mock root itself calls no tree; what it holds is its type's dependencies and its children's properties,
		// and each child's tree.
		var holdings = PromotionRecordFacts.TreeHoldings(
			sendableWrapper: plan.instantiable.dependencies.contains(where: \.property.propertyType.isSendable)
				|| plan.ownChildProperties.contains(where: \.propertyType.isSendable)
				|| plan.promoted.contains(where: \.property.propertyType.isSendable),
		)
		var childRecords = rows.instantiatedChildren(of: plan.rootRecord).map(\.record)
		childRecords.append(contentsOf: plan.promoted.map(\.record))
		for childRecord in childRecords {
			holdings.formUnion(rows.treeHoldings(of: childRecord))
		}
		GenerationWork.record(childRecords.count, by: .promotingMockRoot)
		// A public mock's calls and its holes are its tree's alone: the root's own holes, and what its children's trees hold.
		// A wrapper it takes as a parameter its world answers for (`DependencyTreeGenerator.publicMockWorldFindsCaptureOfWrapperParameter(of:promoted:flatParameterMockDefaults:worldAnswersFold:)`).
		let publicMockNeedsTree = isPublicMock && (
			holdings.publicMockTreeOnly
				|| PromotionRecordFacts.TreeHoldings.holdsHole(plan.rootRecord.propertiesToGenerate)
		)
		let holdsFillOrPlace = holdings.fillOrPlace
		// A call that passes a value its leaf receives only if available is answered by the records, which bind the internal
		// mock's override of it, but where the tree holds a `Sendable` wrapper, inside whose `@Sendable` function a call may
		// read it: the mock then takes no override, which only the tree tells. Nor where a place or fill sits beside the call:
		// a place the call passes up reads the label only if available where a value of the called scope hides it, which
		// the records answer with the root's own value. A call under another mock condition needs no tree: the records list
		// its error (`callsUnderOtherMockCondition`).
		let callNeedsTree = holdings.callThatNeedsTree
			|| (holdings.callPassingOnlyIfAvailable && (holdings.sendableWrapper || holdings.placeOrFillBesidePublicMockCalls))
		let callsThatNeedTree = callNeedsTree || holdsFillOrPlace || publicMockNeedsTree
		// A root whose world is asked for its fills holds no call that passes a value received only if available, or is
		// under another mock condition, either.
		let asksWorldForFills = holdsFillOrPlace && !holdings.placeOrFillBesidePublicMockCalls && !holdings.callThatNeedsTree
			&& !holdings.callPassingOnlyIfAvailable && !holdings.callUnderOtherMockCondition && !publicMockNeedsTree
		// The reach of unpassable cycle labels is read only where an answer is used: where no fill or place already keeps
		// the check, or where the world answers for the fills and the check then needs the tree only by that reach.
		let canHoldUnpassableCycleLabel = !holdsFillOrPlace || asksWorldForFills
			? Self.canHoldUnpassableCycleLabel(inMockTreeOf: plan, rows: rows, mockRootScope: mockRootScope)
			: true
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
		if holdsFillOrPlace || holdings.sendableWrapper {
			needingTree.insert(.sendableCaptures)
		}
		// A public mock that keeps its tree for what its world does not hold yet keeps every check of it.
		self.needingTree = publicMockNeedsTree ? Set(MockRootTreeCheck.allCases) : needingTree
		needingTreeByRecords = needingTree
		callsNeedTreeByRecords = callNeedsTree || holdsFillOrPlace
		holdsCall = holdings.call
		self.callsThatNeedTree = callsThatNeedTree
		self.readsScopes = true
		keepsTreeForPublicMock = publicMockNeedsTree
		// What needs the tree once the world answers for the fills: the checks the records alone say need it.
		var needingTreeBesideFills = Set<MockRootTreeCheck>()
		if canHoldUnpassableCycleLabel {
			needingTreeBesideFills.insert(.cycleLabels)
		}
		if holdings.sendableWrapper {
			needingTreeBesideFills.insert(.sendableCaptures)
		}
		self.needingTreeBesideFills = needingTreeBesideFills
		self.asksWorldForFills = asksWorldForFills
		// A call whose fill reads a value of the caller’s own is refused by the root’s records, by the rule they read at its
		// node (`LevelFunctionRecordsObservation.readsCallersOwnValue`).
		recordsRefuseCallersOwnValue = holdings.callReadsCallersOwnValue
		callsUnderOtherMockCondition = holdings.callUnderOtherMockCondition ? Self.callsUnderOtherMockCondition(inMockTreeOf: plan, rows: rows) : []
	}

	/// Whether the tree of `plan` can hold an unpassable cycle label, read from the subtrees folded once per map
	/// (`DependencyTreeGenerator.canHoldUnpassableCycleLabel(inMockTreeOf:rows:)`). Where a test compares it
	/// (`MockRootCycleValidationObservation`), the walk of `mockRootScope` answers too, counting no work.
	private static func canHoldUnpassableCycleLabel(inMockTreeOf plan: MockRootPromotionPlan, rows: some PromotionRows, mockRootScope: Scope) -> Bool {
		let canHold = DependencyTreeGenerator.canHoldUnpassableCycleLabel(inMockTreeOf: plan, rows: rows)
		if let observer = MockRootCycleValidationObservation.comparesWholeWalk {
			observer(MockRootCycleValidationComparison(
				root: plan.instantiable.concreteInstantiable.asSource,
				skippingWalkError: nil,
				wholeWalkError: nil,
				foldedCycleLabelReach: canHold,
				walkedCycleLabelReach: DependencyTreeGenerator.canHoldUnpassableCycleLabel(inTreeRootedAt: mockRootScope),
				recordsAskedOutsideReach: nil,
			))
		}
		return canHold
	}

	/// The checks that need the root's generator tree.
	private(set) var needingTree: Set<MockRootTreeCheck>

	/// Whether the root keeps its tree whatever its world answers of these checks: its world is not asked for its fills
	/// (`asksWorldForFills`), and a call in it needs the tree or the check of fills does, neither of which the world's
	/// answers leave out (`answering(fromWorld:)`).
	var keepsTreeWhateverWorldAnswers: Bool {
		!asksWorldForFills && (callsThatNeedTree || needingTree.contains(.fills))
	}

	/// Whether a call of another module's public mock in the tree, outside every fill, fills a place whose fill reads a
	/// value of the caller's own, which the root's records refuse (`fillReadsCallersOwnValue`); `false` where the scopes are
	/// not read.
	let recordsRefuseCallersOwnValue: Bool

	/// Each call of another module's public mock in the mock tree whose condition the calling module's mocks do not compile
	/// under, with the dependency that leads to it, read from the records as
	/// `ScopeGenerator.publicMockCallsUnderOtherMockCondition(ofTreeRootedAt:)` reads them from the tree, which a root left
	/// unbuilt is in no walk of: empty where the scopes are not read, and the root keeps its tree.
	let callsUnderOtherMockCondition: [ScopeGenerator.PublicMockCallUnderOtherMockCondition]

	/// The calls of `callsUnderOtherMockCondition`, read from the records of `plan`'s tree: the dependency of a record's
	/// type that builds a child leads to the child's call, and the one that leads to a call leads to every call its fills
	/// make, a fill that is itself a call included. Each record is walked once for each dependency that can lead to what its
	/// tree calls.
	private static func callsUnderOtherMockCondition(inMockTreeOf plan: MockRootPromotionPlan, rows: some PromotionRows) -> [ScopeGenerator.PublicMockCallUnderOtherMockCondition] {
		var calls = [ScopeGenerator.PublicMockCallUnderOtherMockCondition]()
		var visited = Set<CallConditionVisitKey>()
		// A stack of its own, since a mock tree can be as deep as the module has types.
		var rootChildren = rows.instantiatedChildren(of: plan.rootRecord).map { (label: Optional($0.property.label), record: $0.record) }
		rootChildren.append(contentsOf: plan.promoted.map { (label: Optional($0.property.label), record: $0.record) })
		var visits = [CallConditionVisit(children: rootChildren, instantiable: plan.instantiable, fillReferenceLocation: nil)]
		while let visit = visits.popLast() {
			for (label, record) in visit.children {
				// Inside a fill, every call is reported where the dependency that leads to the fill's call is declared.
				let referenceLocation: Dependency.DeclarationLocation? = if let fillReferenceLocation = visit.fillReferenceLocation {
					fillReferenceLocation
				} else {
					visit.instantiable.dependencies.first { $0.property.label == label }?.declarationLocation ?? visit.instantiable.declarationLocation
				}
				// A call is reported once for each place that leads to it, and what any other record builds is walked once
				// for each fill it is inside.
				let key = record.publicMockCall == nil
					? CallConditionVisitKey(record: ObjectIdentifier(record), isCall: false, location: visit.fillReferenceLocation)
					: CallConditionVisitKey(record: ObjectIdentifier(record), isCall: true, location: .some(referenceLocation))
				guard visited.insert(key).inserted else { continue }
				if let publicMockCall = record.publicMockCall {
					if !publicMockCall.mockConditionsAgree {
						calls.append(ScopeGenerator.PublicMockCallUnderOtherMockCondition(publicMockCall: publicMockCall, referenceLocation: referenceLocation))
					}
					// The call's fills are its children.
					visits.append(CallConditionVisit(children: rows.holeFills(of: record).map { (label: nil, record: $0.record) }, instantiable: record.instantiable, fillReferenceLocation: .some(referenceLocation)))
				} else {
					visits.append(CallConditionVisit(children: rows.instantiatedChildren(of: record).map { (label: Optional($0.property.label), record: $0.record) }, instantiable: record.instantiable, fillReferenceLocation: visit.fillReferenceLocation))
				}
			}
		}
		return calls
	}

	/// The children of a record that `callsUnderOtherMockCondition(inMockTreeOf:rows:)` walks, each with the label it is
	/// built under (`nil` for a fill), with the type that builds them.
	private struct CallConditionVisit {
		let children: [(label: String?, record: ScopeRecord)]
		let instantiable: Instantiable
		/// The dependency that leads to the call whose fill holds these children, `nil` outside every fill.
		let fillReferenceLocation: Dependency.DeclarationLocation??
	}

	/// A record `callsUnderOtherMockCondition(inMockTreeOf:rows:)` walks, with what leads to the calls its tree makes.
	private struct CallConditionVisitKey: Hashable {
		let record: ObjectIdentifier
		let isCall: Bool
		/// A call's reference location; for any other record, the reference location of the fill it is inside, `nil`
		/// outside every fill.
		let location: Dependency.DeclarationLocation??
	}

	/// Whether the root's world is built at all: a root that keeps its tree whatever its world answers, and whose records
	/// refuse it, builds none, as 2.4.5 built none. Its tree's checks walk its tree, its world names nothing, and its walk
	/// lays out no records.
	var buildsNoWorld: Bool {
		keepsTreeWhateverWorldAnswers && recordsRefuseCallersOwnValue
	}

	/// Whether a scope of the tree calls another module's seam or public mock, or holds a fill, whose fills only the tree's
	/// walk judges (`validateFills`); `true` where the scopes are not read. The world answers the other two checks of such a
	/// tree: its graph holds each fill's subtree, along the fill's edge (`TypeFactsDeclaration.edges`).
	let holdsCall: Bool

	/// Whether a call in the tree needs it: one that fills a builder or passes one up, a seam's, a hole's site, or a call of
	/// another module's public mock, in a record of the tree or inside a fill, that receives a value only if available or
	/// whose module's mock condition is another (`PromotionRecordFacts.TreeHoldings.callThatNeedsTree`).
	/// The module's checks of calls report the second (`ScopeGenerator.publicMockCallsUnderOtherMockCondition(ofTreeRootedAt:)`)
	/// and, of the first, a parameter the call's tier omits whose value the tree holds
	/// (`ScopeGenerator.publicMockTierOmissions(ofTreeRootedAt:)`), and `mock()` takes an override, named from the tree, for
	/// a `T? = nil` parameter only calls receive, which the world's names do not hold yet; `true` where the scopes are not
	/// read, and for a public mock that holds a call, a hole or a fill, which its world does not hold
	/// yet.
	/// A root none of whose calls does may be left with no tree (`UnbuiltMockRoot.leavingTreeUnbuilt`).
	private(set) var callsThatNeedTree: Bool

	/// The checks that need the tree where the root's world answers for its fills (`asksWorldForFills`).
	private let needingTreeBesideFills: Set<MockRootTreeCheck>
	/// The checks the records alone say need the tree, before a public mock that keeps its tree for what its world does
	/// not hold yet keeps every check (`TreeFallback.mockPublicMockNeedsTree`).
	private let needingTreeByRecords: Set<MockRootTreeCheck>
	/// Whether the calls need the tree by the records alone, as `needingTreeByRecords`.
	private let callsNeedTreeByRecords: Bool

	/// Whether the root's world is asked for its fills: every fill in the tree is one a call of another module's public
	/// mock passes, no call passes a builder up, the tree holds no seam's call and no hole's site, and no call needs the
	/// tree otherwise. Where the world answers that its filled calls need no tree
	/// (`leavingFilledCallsToWorld()`), no check walks the tree for them.
	let asksWorldForFills: Bool

	/// Whether the scopes were read (`init(plan:rows:mockRootScope:readsScopes:isPublicMock:)`): where they are not, every check walks the tree.
	let readsScopes: Bool

	/// Whether a public mock keeps its tree for a call, a hole or a fill its world does not hold yet: its tree's
	/// checks answer for it, and its world is asked nothing.
	private let keepsTreeForPublicMock: Bool

	/// Records each reason the tree is kept (`TreeFallbackObservation`), one per check: a public mock that keeps its tree
	/// for what its world does not hold yet is counted under that reason and the checks its records alone fail.
	func recordFallbacks(root: String) {
		let checks = keepsTreeForPublicMock ? needingTreeByRecords : needingTree
		for check in MockRootTreeCheck.allCases where checks.contains(check) {
			TreeFallbackObservation.record(.mockTreeCheck(check), root: root)
		}
		if keepsTreeForPublicMock ? callsNeedTreeByRecords : callsThatNeedTree {
			TreeFallbackObservation.record(.mockCallsNeedTree, root: root)
		}
		if keepsTreeForPublicMock {
			TreeFallbackObservation.record(.mockPublicMockNeedsTree, root: root)
		}
	}

	/// Whether the root's world must answer the `Sendable` capture check: its scopes, read, say the check needs the tree.
	var asksWorldForSendableCaptures: Bool {
		needingTree.contains(.sendableCaptures) && readsScopes && !keepsTreeForPublicMock
	}

	/// Whether the root's world must answer the cycle label check: its scopes, read, say the check needs the tree.
	var asksWorldForCycleLabels: Bool {
		needingTree.contains(.cycleLabels) && readsScopes && !keepsTreeForPublicMock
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
