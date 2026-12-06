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
	/// `DependencyTreeGenerator.validateFills(inTreesRootedAt:callerModule:compilesGeneratedMocks:)`: the fills of the
	/// calls of other modules' public mocks.
	case fills
}

/// Which of a mock root's tree checks (`MockRootTreeCheck`) need its generator tree, read from its promotion plan and the
/// facts folded once for its map's records, whatever the number of paths through them: each check left out can find
/// nothing in the tree, so it walks only the trees of the roots that need it. A root none of whose checks needs its tree is one step
/// nearer building no tree at all.
///
/// A label no one parameter of a cycle's function can pass is no check of the tree: the root's world's facts name each
/// (`DependencyTreeGenerator.unpassableCycleLabels(of:)`), whatever the root is made from, where the world is asked
/// (`asksWorldForCycleLabels`).
///
/// - `validateFills` judges only a tree that holds a call of another module's seam or public mock, or a fill
///   (`ScopeGenerator.treeHoldsCallOrFill`), and each is a record of the mock tree (`ScopeRecord.holdsCall`, joined over
///   each record's tree in `PromotionRecordFacts.TreeHoldings`): mocks build seams inline.
/// - A builder function is `@Sendable` only where its property is a `Sendable` wrapper, a fill makes it so, or a cycle
///   closes on it from inside a `@Sendable` function that already is one, so a world no scope of which declares,
///   receives or builds a `Sendable` wrapper, and that holds no fill or place, captures nothing (`mayCaptureWrapper`).
///   Where a scope does, the root's world is folded for its captures (`WorldCaptureFold`), whatever its code is laid out
///   from: no check of captures reads the tree.
///
/// A public mock's calls and their fills keep each of its checks on its tree. Its own hole sites are places whose builders
/// its facts shape, so a public mock that holds only those asks its world for its fills, as a call's are asked.
///
/// The scopes are read only where `readsScopes`: where node records lay the root out
/// (`NodeRecordsObservation.laysOutMockRoots`), and so may leave it with no tree, or a test compares the module's fold
/// with the root's world (`MockRootTreeChecksObservation`). Any other root keeps its tree, and every check walks it, as
/// 2.4.4 did: reading its scopes, and asking its world, would only add to the walks.
///
/// Memory: nine flags and three sets of at most two checks.
struct MockRootTreeChecks: Sendable {
	/// - Parameters:
	///   - plan: The mock root's promotion plan, whose root builds the mocked type's own children and the promoted ones.
	///   - rows: The rows `plan` was made from, whose facts say what each child's tree holds.
	///   - mockRootScope: The mock root's scope made of `plan`, whose walk a test compares the reach of unpassable cycle
	///     labels with.
	///   - isPublicMock: Whether the root is a public mock, whose calls are its tree's alone, and whose own hole sites are
	///     places.
	init(plan: MockRootPromotionPlan, rows: some PromotionRows, mockRootScope: Scope, readsScopes: Bool, isPublicMock: Bool) {
		guard readsScopes else {
			needingTree = Set(MockRootTreeCheck.allCases)
			// The scopes are not read, so the module's fold decides alone whether the world is built for the labels.
			asksWorldForCycleLabels = true
			holdsCall = true
			callsThatNeedTree = true
			self.readsScopes = false
			mayCaptureWrapper = true
			holdsOwnHoleSite = false
			needingTreeBesideFills = needingTree
			asksWorldForFills = false
			recordsRefuseCallersOwnValue = false
			self.isPublicMock = isPublicMock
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
		// A public mock's own hole sites, the root's own and those its children's trees hold, are places, whose builders its
		// facts shape (`DependencyTreeGenerator.publicMockBuilders(of:unbuilt:mockDefaults:publicMockContext:recordFacts:)`), as
		// are the places its calls pass up (`TreeHoldings.passesBuilderUp`): the check of fills is asked of its world, as a
		// call's fills are, and judges no site no call fills.
		let holdsOwnHoleSite = isPublicMock && (holdings.holeSite || holdings.passesBuilderUp || PromotionRecordFacts.TreeHoldings.holdsHole(plan.rootRecord.propertiesToGenerate))
		let holdsFillOrPlace = holdings.fillOrPlace || holdsOwnHoleSite
		// A call that passes a value its leaf receives only if available is answered by the records, which bind the internal
		// mock's override of it, and by the world, which reads the labels a call passes inside a `@Sendable` function, where the
		// mock takes no override (`PublicMockCallReceiveRows.passedInsideSendableFunctions`). A call under another mock
		// condition needs no tree: the records list its error (`callsUnderOtherMockCondition`).
		// A call whose tier omits a parameter needs no tree either: the root's world judges what it omits
		// (`holdsCallOmittingParameter`).
		// A root that holds a call under another mock condition needs no tree for its fills either: the module reports the
		// call (`DependencyTreeGenerator.generateMockCode`) before it checks any root's fills.
		let checksFills = holdsFillOrPlace && !holdings.callUnderOtherMockCondition
		let callsThatNeedTree = checksFills
		// A root whose world is asked for its fills holds no call under another mock condition either. Places of one hole type
		// that the calls of two types pass up are compared by an internal mock's records (`passedUpPlacesToCompare`), and by a
		// public mock's facts, which shape its builders from those places and compare what each builder's places forward
		// (`DependencyTreeGenerator.throwIfPublicMockBuildersPlacesForwardOtherValues(of:places:builders:)`).
		let asksWorldForFills = holdsFillOrPlace && !holdings.placeOrFillBesidePublicMockCalls && !holdings.callUnderOtherMockCondition
		// A label is unpassable only where a scope of the tree declares a label its scopes receive in two forms
		// (`DependencyTreeGenerator.canHoldUnpassableCycleLabel(inTreeRootedAt:)`), or inside a fill, whose receives the
		// function's body makes too but which no scope reaches by an instantiated child, and which the world holds along
		// the fill's edge; elsewhere the world is not asked for its labels. The reach is read only where no fill or place
		// already asks.
		asksWorldForCycleLabels = holdsFillOrPlace
			|| Self.canHoldUnpassableCycleLabel(inMockTreeOf: plan, rows: rows, mockRootScope: mockRootScope)
		var needingTree = Set<MockRootTreeCheck>()
		// A call that fills no builder and passes none up is a leaf whose receives its scope declares: no fill is in the tree
		// for the check of fills, and no `@Sendable` function is in it unless a `Sendable` wrapper is.
		if checksFills {
			needingTree.insert(.fills)
		}
		self.needingTree = needingTree
		holdsCallOmittingParameter = holdings.callThatNeedsTree
		holdsCall = holdings.call
		self.callsThatNeedTree = callsThatNeedTree
		callThatNeedsTree = holdings.callThatNeedsTree || holdings.callUnderOtherMockCondition || (holdings.callPassingOnlyIfAvailable && holdings.sendableWrapper)
		self.readsScopes = true
		mayCaptureWrapper = holdsFillOrPlace || holdings.sendableWrapper
		self.holdsOwnHoleSite = holdsOwnHoleSite
		// What needs the tree once the world answers for the fills: no check the records alone say needs it, since the
		// world answers the labels and the captures of every root.
		needingTreeBesideFills = []
		self.asksWorldForFills = asksWorldForFills
		// A call whose fill reads a value of the caller’s own is refused by the root’s records, by the rule they read at its
		// node (`LevelFunctionRecordsObservation.readsCallersOwnValue`).
		recordsRefuseCallersOwnValue = holdings.callReadsCallersOwnValue
		self.isPublicMock = isPublicMock
		callsUnderOtherMockCondition = holdings.callUnderOtherMockCondition ? Self.callsUnderOtherMockCondition(inMockTreeOf: plan, rows: rows) : []
		passedUpPlacesToCompare = !isPublicMock && holdings.passesUpHoleTypeOfTwoCalledTypes ? Self.placesPassedUp(inMockTreeOf: plan, rows: rows) : []
	}

	/// The places the calls of other modules' public mocks in an internal mock's tree pass up, where the calls of two types
	/// pass up places of one hole type, which the mock takes one builder for, so they must forward the same values
	/// (`DependencyTreeGenerator.placesForwardingOtherValuesErrors`), as `SeamBuilderParameters.placesPassedUp(inMockTreeOf:generator:)`
	/// gives them from the tree: each with the root's property that reaches its call first on its route. Empty elsewhere: a
	/// called type's own places of one hole type are one builder of its own, which its module compared.
	private(set) var passedUpPlacesToCompare = [SeamSignature.Hole]()

	/// The places the calls in the mock tree of `plan` pass up, read from its records: each record once, beneath the first
	/// of the root's properties, in build order, that reaches it, and each fill a record passes.
	private static func placesPassedUp(inMockTreeOf plan: MockRootPromotionPlan, rows: some PromotionRows) -> [SeamSignature.Hole] {
		var rootChildren = rows.instantiatedChildren(of: plan.rootRecord)
		rootChildren.append(contentsOf: plan.promoted.map { (property: $0.property, record: $0.record) })
		var places = [SeamSignature.Hole]()
		var visited = Set<ObjectIdentifier>()
		for (property, record) in rootChildren {
			let declaredProperty = SeamSignature.Hole.DeclaredProperty(
				property: property,
				declaringType: plan.instantiable.concreteInstantiable,
				declarationLocation: plan.instantiable.dependencies.first { $0.property == property }?.declarationLocation,
			)
			var recordsToVisit = [record]
			while let visiting = recordsToVisit.popLast() {
				guard visited.insert(ObjectIdentifier(visiting)).inserted else { continue }
				for case let .passUp(hole) in visiting.holeArguments {
					var place = hole
					place.passedUpRoute = [declaredProperty] + place.passedUpRoute
					places.append(place)
				}
				recordsToVisit.append(contentsOf: rows.holeFills(of: visiting).map(\.record).reversed())
				recordsToVisit.append(contentsOf: rows.instantiatedChildren(of: visiting).map(\.record).reversed())
			}
		}
		GenerationWork.record(visited.count, by: .promotingMockRoot)
		return places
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
	/// (`asksWorldForFills`), and a call in it needs the tree or the check of fills does.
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

	/// Whether the root's world is built at all: a root whose records refuse it builds none, as 2.4.5 built none, whether
	/// or not it would ask its world for its fills (`asksWorldForFills`): its walk lays it out whatever the world answers, so
	/// it keeps its tree (`UnbuiltMockRoot.treeChecksLeavingTreeUnbuilt(_:)`), its tree's checks walk its
	/// tree, its world names nothing, and its walk lays out no records.
	var buildsNoWorld: Bool {
		recordsRefuseCallersOwnValue
	}

	/// Whether a scope of the tree calls another module's seam or public mock, or holds a fill, whose fills only the tree's
	/// walk judges (`validateFills`); `true` where the scopes are not read. The world answers the other two checks of such a
	/// tree: its graph holds each fill's subtree, along the fill's edge (`TypeFactsDeclaration.edges`).
	let holdsCall: Bool

	/// Whether a call in the tree needs it: one that fills a builder or passes one up, a seam's, or a hole's site, in a record
	/// of the tree or inside a fill; `true` where the scopes are not read, and for a public mock that holds a call or a fill,
	/// which its world does not hold yet. A call of another module's public mock is judged from the root's world: the labels
	/// it passes inside a `@Sendable` function (`PublicMockCallReceiveRows.passedInsideSendableFunctions`), and what its tier
	/// omits (`holdsCallOmittingParameter`).
	/// A root none of whose calls does may be left with no tree (`UnbuiltMockRoot.leavingTreeUnbuilt`).
	private(set) var callsThatNeedTree: Bool

	/// Whether a call of another module's public mock in the tree, or inside a fill, omits a parameter of its tier or is of
	/// a module whose mock condition is another (`PromotionRecordFacts.TreeHoldings.callThatNeedsTree`,
	/// `PromotionRecordFacts.TreeHoldings.callUnderOtherMockCondition`), or passes a value its leaf receives only if available
	/// where the tree holds a `Sendable` wrapper, inside whose `@Sendable` function the call may read it
	/// (`callPassingOnlyIfAvailable`), the calls of `callsThatNeedTree`, which keep
	/// every mock root's tree for the call's emission whatever its builders read; `true` where the scopes are not read. A
	/// public mock's plan reads it before it asks the facts for its builder parameters
	/// (`DependencyTreeGenerator.publicMockPlan(ofOwnType:mockScopes:publicMockContext:foreignPublicMockPlans:recordFacts:)`).
	private(set) var callThatNeedsTree = true

	/// Whether a call of another module's public mock in the tree, or inside a fill, reaches a tier that omits a parameter
	/// (`PromotionRecordFacts.TreeHoldings.callThatNeedsTree`): only such a root's world is asked whether the tree holds a
	/// value the tier omits (`TierOmissionsFromFacts.publicMockTierOmissions(world:)`), whether or not the root keeps its
	/// tree; `true` where the scopes are not read.
	private(set) var holdsCallOmittingParameter = true

	/// The checks that need the tree where the root's world answers for its fills (`asksWorldForFills`).
	private let needingTreeBesideFills: Set<MockRootTreeCheck>

	/// Whether the root's world is asked for its fills: every fill in the tree is one a call of another module's public
	/// mock passes, the tree holds no seam's call and no hole's site but a public mock's own, and no call needs the tree
	/// otherwise. An internal mock's call that passes a builder up is asked too: what it passes up is a builder `mock()`
	/// takes. Where the world answers that its filled calls need no tree (`leavingFilledCallsToWorld()`), no check walks
	/// the tree for them.
	let asksWorldForFills: Bool

	/// Whether the scopes were read (`init(plan:rows:mockRootScope:readsScopes:isPublicMock:)`): where they are not, every check walks the tree.
	let readsScopes: Bool

	/// Whether the root is a public mock, whose calls keep its tree as the seam's walk lays them out, so its world answers
	/// none of its fills.
	private let isPublicMock: Bool

	/// Whether the root is a public mock whose tree holds a hole site of its own, at its root or in a child's tree, read from
	/// its records: a root left unbuilt takes the builders its facts shape for those sites only then, so a public mock with
	/// none does no work for them. `false` where the scopes are not read, which keeps the tree.
	let holdsOwnHoleSite: Bool

	/// Records each reason the tree is kept (`TreeFallbackObservation`), one per check.
	func recordFallbacks(root: String) {
		for check in MockRootTreeCheck.allCases where needingTree.contains(check) {
			TreeFallbackObservation.record(.mockTreeCheck(check), root: root)
		}
		if callsThatNeedTree {
			TreeFallbackObservation.record(.mockCallsNeedTree, root: root)
		}
	}

	/// Whether a `@Sendable` function of the root's world may capture a wrapper that is not `Sendable`: a scope declares,
	/// receives or builds a `Sendable` wrapper, or the tree holds a fill or a place; `true` where the scopes are not read.
	/// Only such a root's world is folded
	/// for its captures (`DependencyTreeGenerator.sendableCaptures(of:boundProperties:instancesReadThroughWrapperParameters:worldAnswers:worldBuiltWhole:callPlaces:)`).
	let mayCaptureWrapper: Bool

	/// Whether the root's world answers the `Sendable` capture check where the module's fold may clear it
	/// (`TypeFactsWorldAnswersFold`): its scopes, read, say a function may capture a wrapper.
	var asksWorldForSendableCaptures: Bool {
		mayCaptureWrapper && readsScopes
	}

	/// Whether the root's world is asked for the labels no one parameter of a cycle's function can pass, which the module
	/// reports whatever the root is made from (`MockRootWorldAnswers.unpassableCycleLabels`): where the scopes are read,
	/// only where they or a fill can hold one; elsewhere wherever the module's fold does not clear the question
	/// (`TypeFactsWorldAnswersFold`).
	let asksWorldForCycleLabels: Bool

	/// Whether the root's world must answer the check of fills where the root keeps its tree for another reason: its scopes,
	/// read, say the check needs the tree, and every fill in it is one its calls of other modules' public mocks pass, which
	/// the world judges (`asksWorldForFills`), in an internal mock. A deliberate gap (`mock-node-records-layout.md`): a
	/// public mock's calls keep its tree as the seam's walk lays them out, so its tree's check of fills runs.
	var asksWorldForFillFindings: Bool {
		needingTree.contains(.fills) && asksWorldForFills && readsScopes && !isPublicMock
	}

	/// These checks, with the check of fills left out where the root's world is asked it and its fills find nothing
	/// (`TypeFactsGraph.filledCallsFindNothing(answeredByCall:callParts:callerModule:compilesGeneratedMocks:)`).
	func answering(fromWorld answers: MockRootWorldAnswers) -> MockRootTreeChecks {
		var checks = self
		if asksWorldForFillFindings, answers.findsFillFinding == false {
			checks.needingTree.remove(.fills)
		}
		return checks
	}

	/// These checks, with the root's calls that fill builders left to its world (`asksWorldForFills`): no check walks the
	/// tree for them, and no call needs it, where the world then answers that they need no tree
	/// (`TypeFactsGraph.filledCallsNeedNoTree(answeredByCall:callParts:callerModule:compilesGeneratedMocks:)`), which the root left
	/// unbuilt asks of the world it is named from (`UnbuiltMockRoot.namedFromWorld`). Its `Sendable` captures, a fill's
	/// tree's included, are its world's fold's (`WorldCaptureFold`), never a check of the tree.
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
/// reads them (`MockRootTreeChecksObservation`): no where the module's fold clears the question
/// (`TypeFactsWorldAnswersFold`), else what the world finds.
struct MockRootWorldAnswers: Sendable {
	/// Whether the world's fold finds a `Sendable` capture (`sendableCaptures`) the module's fold does not clear; `nil` where
	/// neither the root's scopes nor a test ask it.
	let findsSendableCapture: Bool?
	/// The labels the world's facts find no one parameter of a cycle's function can pass
	/// (`DependencyTreeGenerator.unpassableCycleLabels(of:)`), none where the fold clears the question or the world holds
	/// no such label; `nil` where the root does not ask it (`MockRootTreeChecks.asksWorldForCycleLabels`).
	let unpassableCycleLabels: [UnpassableCycleLabel]?
	/// Whether the tree's check of fills may find something, as the world judges its fills
	/// (`TypeFactsGraph.filledCallsFindNothing(answeredByCall:callParts:callerModule:compilesGeneratedMocks:)`); `nil` where
	/// the root's scopes do not ask it (`MockRootTreeChecks.asksWorldForFillFindings`).
	let findsFillFinding: Bool?
	/// The world, kept only where a test compares the fill findings it answers with the tree's
	/// (`FillFindingsObservation`); `nil` otherwise.
	let worldComparedForFillFindings: TypeFactsGraph?
	/// The `@Sendable` captures the fold over the world finds (`WorldCaptureFold`), where the root's scopes or a test ask
	/// for them and the module's fold does not clear them; `nil` where they are not asked. Where the module's fold clears
	/// them and a test asks, the fold's own finding.
	let sendableCaptures: [ScopeGenerator.NonSendableWrapperCapture]?
}

/// What a mock root's scopes say of its tree checks (`MockRootTreeChecks`) and what its world answers, handed to the
/// tests, never the tool. Where either is set, the world answers both questions of every mock root.
public enum MockRootTreeChecksObservation {
	/// Handed each mock root's checks its scopes say need its tree, and whether its world finds a `Sendable` capture.
	@TaskLocal public static var reportsChecks: TaskLocalFunction<@Sendable (MockRootTreeChecksReport) -> Void>?
	/// Handed each mock root's world answers beside the module's fold's (`TypeFactsWorldAnswersFold`), each time the world
	/// is asked: a cycle label the fold clears must be one the world answers no to, on every test graph.
	@TaskLocal public static var comparesFold: TaskLocalFunction<@Sendable (MockRootWorldAnswersFoldComparison) -> Void>?

	/// Whether a test reads what a mock root's world answers (`reportsChecks` or `comparesFold`).
	static var readsWorldAnswers: Bool {
		reportsChecks != nil || comparesFold != nil
	}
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
	/// Whether the fold clears the cycle label check, whether the world may hold an unpassable label, the world's `nil`
	/// where no one asks it, and whether the world's facts find one (`DependencyTreeGenerator.unpassableCycleLabels(of:)`),
	/// which each gate before them must let through.
	public let cycleLabel: (foldClears: Bool, worldFinds: Bool?, factsFind: Bool)
}

/// One mock root's tree checks, as its scopes answered them, and what its world finds.
public struct MockRootTreeChecksReport: Sendable {
	/// The mocked type.
	public let root: String
	/// The checks the scopes said need the root's tree.
	public let needingTree: Set<MockRootTreeCheck>
	/// Whether the root's world (`DeclarationsAnsweringReads`) finds a `Sendable` capture; `nil` where the world's check
	/// did not run.
	public let worldFindsSendableCapture: Bool?
}
