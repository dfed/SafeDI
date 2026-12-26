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
/// Memory: nine flags and three sets of at most two checks.
struct MockRootTreeChecks: Sendable {
	/// - Parameters:
	///   - plan: The mock root's promotion plan, whose root builds the mocked type's own children and the promoted ones.
	///   - rows: The rows `plan` was made from, whose facts say what each child's tree holds.
	///   - mockRootScope: The mock root's scope made of `plan`, whose walk a test compares the reach of unpassable cycle
	///     labels with.
	///   - isPublicMock: Whether the root is a public mock, whose calls are its tree's alone, and whose own hole sites are
	///     places.
	init(plan: MockRootPromotionPlan, rows: some PromotionRows, mockRootScope: Scope, isPublicMock: Bool) {
		// The mock root itself calls no tree; what it holds is its type's dependencies and its children's properties,
		// and each child's tree.
		var holdings = PromotionRecordFacts.TreeHoldings()
		var childRecords = rows.instantiatedChildren(of: plan.rootRecord).map(\.record)
		childRecords.append(contentsOf: plan.promoted.map(\.record))
		for childRecord in childRecords {
			holdings.formUnion(rows.treeHoldings(of: childRecord))
		}
		GenerationWork.record(childRecords.count, by: .promotingMockRoot)
		// A public mock's own hole sites, the root's own and those its children's trees hold, are places, whose builders its
		// facts shape (`DependencyTreeGenerator.publicMockBuilders(of:names:childrenInBuildOrder:tree:in:mockDefaults:publicMockContext:namesMemberBindings:planParameters:)`), as
		// are the places its calls pass up (`TreeHoldings.holeSite` holds both): the check of fills is asked of its world, as a
		// call's fills are, and judges no site no call fills.
		let holdsOwnHoleSite = isPublicMock && (holdings.holeSite || PromotionRecordFacts.TreeHoldings.holdsHole(plan.rootRecord.propertiesToGenerate))
		let holdsFillOrPlace = holdings.fillOrPlace || holdsOwnHoleSite
		// A call that passes a value its leaf receives only if available is answered by the records, which bind the internal
		// mock's override of it, and by the world, which reads the labels a call passes inside a `@Sendable` function, where the
		// mock takes no override (`PublicMockCallReceiveRows.passedInsideSendableFunctions`). A call under another mock
		// condition needs no tree: the records list its error (`callsUnderOtherMockCondition`).
		// A call whose tier omits a parameter needs no tree either: the root's world judges what it omits
		// (`holdsCallOmittingParameter`).
		// A root that holds a call under another mock condition needs no tree for its fills either: the module reports the
		// call (`DependencyTreeGenerator.generateMockCode`) before it checks any root's fills.
		// A root whose world is asked for its fills holds no call under another mock condition either. Places of one hole type
		// that the calls of two types pass up are compared by an internal mock's records (`passedUpPlacesToCompare`), and by a
		// public mock's facts, which shape its builders from those places and compare what each builder's places forward
		// (`DependencyTreeGenerator.throwIfPublicMockBuildersPlacesForwardOtherValues(of:places:builders:)`).
		// A label is unpassable only where a scope of the tree declares a label its scopes receive in two forms
		// (`DependencyTreeGenerator.canHoldUnpassableCycleLabel(inTreeRootedAt:)`), or inside a fill, whose receives the
		// function's body makes too but which no scope reaches by an instantiated child, and which the world holds along
		// the fill's edge; elsewhere the world is not asked for its labels. The reach is read only where no fill or place
		// already asks.
		asksWorldForCycleLabels = holdsFillOrPlace
			|| Self.canHoldUnpassableCycleLabel(inMockTreeOf: plan, rows: rows, mockRootScope: mockRootScope)
		self.holdsOwnHoleSite = holdsOwnHoleSite
		// What needs the tree once the world answers for the fills: no check the records alone say needs it, since the
		// world answers the labels and the captures of every root.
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

	/// Whether the root is a public mock whose tree holds a hole site of its own, at its root or in a child's tree, read from
	/// its records: a root left unbuilt takes the builders its facts shape for those sites only then, so a public mock with
	/// none does no work for them. `false` where the scopes are not read, which keeps the tree.
	let holdsOwnHoleSite: Bool

	/// Whether the root's world is asked for the labels no one parameter of a cycle's function can pass, which the module
	/// reports whatever the root is made from (`MockRootWorldAnswers.unpassableCycleLabels`): where the scopes are read,
	/// only where they or a fill can hold one; elsewhere wherever the module's fold does not clear the question
	/// (`TypeFactsWorldAnswersFold`).
	let asksWorldForCycleLabels: Bool
}

