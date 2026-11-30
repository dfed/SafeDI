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
/// and whose world answers (`FillFindingsObservation`). A kind joins the list in the change that makes `answer` report it.
///
/// The one judge of a call's fills (`DependencyTreeGenerator.caseJudgement`) is handed values made of the world: what
/// each fill binds, from the call's record (`ScopeGeneratorUnderConstruction.callFills`), and what its tree reads, from
/// the declarations beneath the fill's node (`readers(beneath:in:work:)`), each visited once however many paths reach it.
enum FillFindingsFromFacts {
	/// The kinds of finding the world answers: those the judge finds at one receive of a fill's tree.
	static let answeredKindNames: Set<String> = [
		"declarationBoundAfterSite",
		"declarationBoundOnCycleReentry",
		"declarationBoundOnPathToReenteringCall",
		"fieldHeldOnlyOptionally",
		"fieldNotReadable",
		"fieldOfReenteringPlace",
		"parameterReceivedInAnotherForm",
		"receivesInstantiatorBuildingSite",
	]

	/// What a root's world answers of its fills' findings.
	enum Answer {
		/// The findings of the kinds in `answeredKindNames`, as the tree's check reports them
		/// (`DependencyTreeGenerator.fillFindings(inTreesRootedAt:callerModule:compilesGeneratedMocks:)`), and the
		/// declarations the answer visited, which grow with the world's declarations times the properties its fills' trees
		/// receive, never with its paths.
		case findings([DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding], work: Int)
		/// The world does not answer this root yet, and why: a shape of call or fill whose values the world does not make.
		/// Every reason is gone before a root with a filled call builds no tree.
		case declined(Decline)
	}

	/// Why a world answers none of a root's findings.
	enum Decline: String {
		case fillHoldsCall = "a fill holds a call"
		case fillClosesCycleAndBuildsSeamAgain = "a fill that builds its seam again closes a cycle"
		case fillHandedMemo = "a route hands a fill a memo"
		case fillReadsCallersOwnValue = "a fill may read a value of its caller"
		case declarationBoundFromCallersArgument = "a place leaves uncarried a declaration bound from an argument of its caller"
		case fillBuildsDeclarationOfSeamsPath = "a fill builds a declaration of the path to its place"
		case fillWithoutNode = "the world holds no one node for a fill"
	}

	/// The answer of `world` for its root's fills.
	static func answer(in world: TypeFactsGraph, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool) -> Answer {
		var merge = DependencyTreeGenerator.FillFindingsMerge()
		var seamTreeReceives = DependencyTreeGenerator.SeamTreeReceives()
		var work = 0
		let calls: [DeclarationID]
		switch callsOutsideFills(in: world, work: &work) {
		case let .calls(found):
			calls = found
		case let .declined(decline):
			return .declined(decline)
		}
		for call in calls {
			let entries: [DependencyTreeGenerator.CaseJudgementEntry]
			switch judgedFills(of: call, in: world, work: &work) {
			case let .entries(made):
				entries = made
			case let .declined(decline):
				return .declined(decline)
			}
			let scope = world.scope(of: call)
			var labelsReceivedBySite = [SeamSignature.Hole.Site: Set<String>]()
			for entry in entries where labelsReceivedBySite[entry.hole.site] == nil {
				var labels = Set<String>()
				for case let .receive(receive) in entry.fill.reads()?.reads ?? [] {
					labels.insert(receive.property.label)
				}
				labelsReceivedBySite[entry.hole.site] = labels
			}
			let receivedLabels = labelsReceivedBySite
			let judgedCall = DependencyTreeGenerator.JudgedCall(calledBuilders: scope.calledBuilders, labelsReceivedByFillJudgingPlace: { receivedLabels[$0] })
			for finding in DependencyTreeGenerator.caseJudgement(of: entries, call: judgedCall, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, seamTreeReceives: &seamTreeReceives) where answeredKindNames.contains(finding.kindName) {
				merge.record(finding)
			}
		}
		return .findings(merge.findings(completedBy: seamTreeReceives), work: work)
	}

	/// The fills of one call as the judge reads them, or why the world cannot make them yet.
	private enum JudgedFills {
		case entries([DependencyTreeGenerator.CaseJudgementEntry])
		case declined(Decline)
	}

	/// The calls the judge reads the fills of, or why the world does not judge them yet.
	private enum CallsOutsideFills {
		case calls([DeclarationID])
		case declined(Decline)
	}

	/// The calls of `world` outside every fill that pass fills, in the order of their declarations, or why the world does
	/// not judge them.
	///
	/// The tree judges the fills of each call its walk meets (`DependencyTreeGenerator.fillFindings(inTreesRootedAt:…)`).
	/// A call inside a fill that passes on only fills of the calls enclosing it re-enters them: it declares no fill of its
	/// own, so it has nothing to judge, and what it hides from the fills it re-enters is in the hidings each of them is
	/// judged with (`TypeFactsGraph.fillReentryHidings(ofFillsOf:enclosingKeys:pathLabels:work:)`). Any other call inside a
	/// fill is judged with what that fill hands it, which the world does not make yet (`fillHoldsCall`). A call outside every
	/// fill is judged once, however many routes reach it there: what the judge reads (the call's places, its fills' trees,
	/// and what the calls inside them hide) is the call's own, the same on every route, and the tree merges the findings
	/// each route repeats (`DependencyTreeGenerator.FillFindingsMerge`). So one declaration of the world that is both a call
	/// outside every fill and, inside its own fill, the call that re-enters it, which the tree meets once on each lap, is
	/// judged once with the hidings of its re-entry.
	private static func callsOutsideFills(in world: TypeFactsGraph, work: inout Int) -> CallsOutsideFills {
		struct Visit: Hashable {
			let declaration: DeclarationID
			let enclosingKeys: Set<String>
		}
		var calls = Set<DeclarationID>()
		var visited = Set<Visit>()
		var visits = [Visit(declaration: world.rootDeclaration, enclosingKeys: [])]
		while let visit = visits.popLast() {
			guard visit.declaration >= 0, visited.insert(visit).inserted else { continue }
			work += 1
			let fillEdges = world.reentryFillEdges(of: visit.declaration)
			if visit.enclosingKeys.isEmpty {
				if !fillEdges.isEmpty {
					calls.insert(visit.declaration)
				}
			} else {
				let scope = world.scope(of: visit.declaration)
				let reentersEnclosingFills = !fillEdges.isEmpty && fillEdges.allSatisfy { visit.enclosingKeys.contains($0.key) }
				guard (scope.seamCall == nil && scope.publicMockCall == nil) || reentersEnclosingFills else { return .declined(.fillHoldsCall) }
			}
			let keysInsideCall = visit.enclosingKeys.union(fillEdges.map(\.key))
			var children = [Visit]()
			for child in world.edges(from: visit.declaration).dropLast(fillEdges.count) where world.graph.nodes[Int(child)].key.leaf == .none {
				children.append(Visit(declaration: child, enclosingKeys: visit.enclosingKeys))
			}
			for fillEdge in fillEdges where !visit.enclosingKeys.contains(fillEdge.key) {
				children.append(Visit(declaration: fillEdge.target, enclosingKeys: keysInsideCall))
			}
			visits.append(contentsOf: children.reversed())
		}
		return .calls(calls.sorted())
	}

	/// What the judge reads of each fill `call` passes, in the order of the call's fill arguments, or why the world does
	/// not make it.
	private static func judgedFills(of call: DeclarationID, in world: TypeFactsGraph, work: inout Int) -> JudgedFills {
		let scope = world.scope(of: call)
		let holeArguments = scope.holeArguments
		var log = ConstructionLog(recording: false)
		let callFills = ScopeGeneratorUnderConstruction.callFills(
			of: scope,
			holeArguments: holeArguments,
			callPath: [],
			enclosingFills: [:],
			enclosingFillNames: .init([]),
			enclosingCarriedInnerScopes: [:],
			seamHoles: SeamHoles(),
			childNearestDeclarations: NearestDeclarations(),
			fillLabelsReadOnlyAsPlaceField: [:],
			fillSendableWrapperReads: [:],
			log: &log,
		)
		let handsMemo = callFills.dispatchers.contains { dispatcher in
			dispatcher.cases.contains { $0.carriesDeferredFields && $0.values?.contains(where: \.isDeferredParameter) == true }
		}
		guard !handsMemo else { return .declined(.fillHandedMemo) }
		let places = callFills.fills.map(\.fill.hole)
		guard !LevelFunctionRecordsObservation.readsCallersOwnValue(call, places: places, in: world) else { return .declined(.fillReadsCallersOwnValue) }
		guard !places.contains(where: { $0.uncarriedDeclarations.contains(where: \.isBoundFromCallersArgument) }) else { return .declined(.declarationBoundFromCallersArgument) }
		// The node of each fill, by the key of the place it fills, as `FillFacts.of(call:in:levelsOfCallingTree:)` finds it.
		let edges = world.edges(from: call)
		var fillNodeByKey = [String: DeclarationID]()
		for index in world.fillIndices(ofEdgesIn: edges.indices) {
			let worldFill = world.fill(index)
			// Neither subscript can trap: the world makes a fill of each `.fill` among this call's `holeArguments`, recording its
			// index there as `holeIndex` (`TypeFactsGraph`), and `fillIndices(ofEdgesIn:)` returns only fills whose edge is
			// among `edges`.
			guard case let .fill(hole, _, _) = holeArguments[Int(worldFill.holeIndex)], fillNodeByKey.updateValue(edges[Int(worldFill.edge)], forKey: ScopeGenerator.fillKey(of: hole)) == nil else { return .declined(.fillWithoutNode) }
		}
		var judged = [(fill: ScopeGeneratorUnderConstruction.Fill, boundFill: ScopeGeneratorUnderConstruction.Fill, boundFields: [SeamSignature.Hole.Field], reads: DependencyTreeGenerator.FillTreeReads)]()
		var receivedLabels = Set<String>()
		for (fill, _, _) in callFills.fills {
			guard let node = fillNodeByKey[fill.key] else { return .declined(.fillWithoutNode) }
			let (boundFill, boundFields) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
			guard !buildsDeclarationOfSeamsPath(beneath: node, fillingPlaceOf: fill.hole, in: world, work: &work) else { return .declined(.fillBuildsDeclarationOfSeamsPath) }
			let reads = readers(beneath: node, in: world, work: &work)
			for case let .receive(receive) in reads.reads {
				receivedLabels.insert(receive.property.label)
			}
			judged.append((fill, boundFill, boundFields, reads))
		}
		// The judge reads what the calls inside the fills hide of the labels the fills' trees receive alone
		// (`DependencyTreeGenerator.caseJudgement`), so the declarations on the paths to them are folded for those labels.
		let hidings: [String: DependencyTreeGenerator.FillReentryHidings]
		switch world.fillReentryHidings(ofFillsOf: call, enclosingKeys: [], pathLabels: receivedLabels, work: &work) {
		case let .hidings(found):
			hidings = found
		case .closesCycle:
			return .declined(.fillClosesCycleAndBuildsSeamAgain)
		}
		var entries = [DependencyTreeGenerator.CaseJudgementEntry]()
		for (fill, boundFill, boundFields, reads) in judged {
			entries.append(.init(
				hole: boundFill.hole,
				fill: .init(
					emitsCode: fill.emitsCode,
					fields: boundFill.fields,
					boundFields: boundFields,
					memoOriginsByLabel: [:],
					plainMemoRoutesOfSendableWrapperReads: [:],
					bindsMemoServingWrapperRead: { _ in false },
					reads: { reads },
					judgementReads: { _ in reads },
				),
				// A public mock's call re-entered inside its fills hands its level functions what the re-entering call reads of its
				// own scope, so only the called mocks' copies of the place hide anything, as the tree judges it.
				hidden: scope.publicMockCall == nil ? hidings[fill.key] ?? .init() : .init(calledCopyDeclarations: hidings[fill.key]?.calledCopyDeclarations ?? [:]),
			))
		}
		return .entries(entries)
	}

	/// Whether the tree of the fill whose node is `fill` builds a property labeled as a declaration of the path to
	/// `hole`'s place: a cycle the fill may close on the seam's path, which the world does not judge yet.
	private static func buildsDeclarationOfSeamsPath(beneath fill: DeclarationID, fillingPlaceOf hole: SeamSignature.Hole, in world: TypeFactsGraph, work: inout Int) -> Bool {
		let labelsOfPath = Set(hole.fillPropertyStack.map(\.label) + hole.declaredSitePath.map(\.property.label))
		var pending = Array(edgesBuiltInFill(from: fill, in: world))
		var visited = Set(pending)
		while let declaration = pending.popLast() {
			work += 1
			if let property = world.property(of: declaration), labelsOfPath.contains(property.label), isScope(declaration, in: world) {
				return true
			}
			for target in edgesBuiltInFill(from: declaration, in: world) where visited.insert(target).inserted {
				pending.append(target)
			}
		}
		return false
	}

	/// The declarations `declaration` builds inside a fill, without the fills it passes: a call inside a fill of a root the
	/// world answers passes on only fills of the calls enclosing it (`callsOutsideFills(in:work:)`), which re-enters them by
	/// name, so the fill's tree builds none of them again.
	private static func edgesBuiltInFill(from declaration: DeclarationID, in world: TypeFactsGraph) -> ArraySlice<DeclarationID> {
		let edges = world.edges(from: declaration)
		// The fill edges are last (`TypeFactsGraph.reentryFillEdges(of:)`), one fill of the world each.
		return edges.dropLast(world.fillIndices(ofEdgesIn: edges.indices).count)
	}

	/// Whether `declaration` builds a scope: no alias and no hole, which its scope declares and which builds none.
	private static func isScope(_ declaration: DeclarationID, in world: TypeFactsGraph) -> Bool {
		switch world.kind(of: declaration) {
		case .alias, .hole:
			false
		case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
			true
		}
	}

	/// The receives the tree of the fill whose node is `fill` resolves outside the fill, as `FillTreeReads.init(walking:)`
	/// reads them of the fill's generator tree, each receive once however many paths of the tree reach its type: a receive
	/// of a property is read outside the fill where some path from the fill's node to its type crosses no declaration
	/// that provides the property. The declarations beneath the fill are visited once to list the properties their types
	/// receive, and once more per such property, from the fill's node down to each declaration that provides it, so the
	/// work grows with the declarations beneath the fill times the properties they receive, never with the paths.
	/// The readers are in the order a walk of the declarations first meets their types, each type before the types it
	/// builds, a type's receives in declaration order.
	private static func readers(beneath fill: DeclarationID, in world: TypeFactsGraph, work: inout Int) -> DependencyTreeGenerator.FillTreeReads {
		// The declarations beneath the fill that build a scope, in the order a walk first meets them.
		var scopes = [DeclarationID]()
		// The declaration of the scope that builds each scope beneath the fill, which every walk to it meets first: each of
		// them builds one type, since the world keys a declaration by the type that declares it.
		var parentByScope = [DeclarationID: DeclarationID]()
		var pending = [fill]
		var visited: Set = [fill]
		while let declaration = pending.popLast() {
			work += 1
			guard isScope(declaration, in: world) else { continue }
			scopes.append(declaration)
			for target in edgesBuiltInFill(from: declaration, in: world).reversed() where visited.insert(target).inserted {
				parentByScope[target] = declaration
				pending.append(target)
			}
		}
		// What each receives, with what its scope provides the declarations beneath it.
		struct Receive {
			let scope: DeclarationID
			let property: Property
			let dependency: Dependency
			let onlyIfAvailable: Bool
			let isAlias: Bool
			let passingCall: DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.PassingCall?
		}
		var receives = [Receive]()
		var providedByScope = [DeclarationID: Set<Property>]()
		for scope in scopes {
			let constructionScope = world.scope(of: scope)
			let instantiable = constructionScope.instantiable
			providedByScope[scope] = constructionScope.propertiesToDeclare.union(instantiable.forwardedReceivableProperties)
			// A seam's call receives what it passes on to the seam's tree, as the call its parent makes
			// (`FillTreeReads.init(walking:)`): a call inside the fill re-enters one of the fills of the calls enclosing it.
			let passingCall: DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.PassingCall? = if constructionScope.seamCall != nil, let parent = parentByScope[scope], let property = world.property(of: scope) {
				.init(callingType: world.scope(of: parent).instantiable.concreteInstantiable, property: property, declarationLocation: world.scope(of: parent).instantiable.dependencies.first { $0.property == property }?.declarationLocation)
			} else {
				nil
			}
			for dependency in instantiable.dependencies {
				switch dependency.source {
				case let .received(onlyIfAvailable):
					receives.append(Receive(scope: scope, property: dependency.property, dependency: dependency, onlyIfAvailable: onlyIfAvailable, isAlias: false, passingCall: passingCall))
				case let .aliased(fulfillingProperty, _, onlyIfAvailable):
					receives.append(Receive(scope: scope, property: fulfillingProperty, dependency: dependency, onlyIfAvailable: onlyIfAvailable, isAlias: true, passingCall: nil))
				case .instantiated, .forwarded:
					continue
				}
			}
		}
		func provides(_ scope: DeclarationID, _ property: Property) -> Bool {
			guard let provided = providedByScope[scope] else { return false }
			return provided.contains(property) || (property.typeDescription.isOptional && provided.contains(property.asUnwrappedProperty))
		}
		// The scopes each received property reaches from the fill's node with no declaration that provides it above them,
		// and those among them that provide it, whose own alias of it reads their own.
		var reachedByProperty = [Property: (above: Set<DeclarationID>, providing: Set<DeclarationID>)]()
		for receive in receives where reachedByProperty[receive.property] == nil {
			var reached: Set = [fill]
			var providing = Set<DeclarationID>()
			var toVisit = [fill]
			while let declaration = toVisit.popLast() {
				work += 1
				guard !provides(declaration, receive.property) else {
					providing.insert(declaration)
					continue
				}
				for target in edgesBuiltInFill(from: declaration, in: world) where providedByScope[target] != nil && reached.insert(target).inserted {
					toVisit.append(target)
				}
			}
			reachedByProperty[receive.property] = (reached, providing)
		}
		func type(of receive: Receive) -> TypeDescription {
			world.scope(of: receive.scope).instantiable.concreteInstantiable
		}
		let reads = receives.compactMap { receive -> DependencyTreeGenerator.FillTreeReads.Read? in
			guard let reached = reachedByProperty[receive.property], reached.above.contains(receive.scope), !(receive.isAlias && reached.providing.contains(receive.scope)) else { return nil }
			return .receive(.init(
				property: receive.property,
				readerType: type(of: receive),
				declarationLocation: receive.dependency.declarationLocation,
				onlyIfAvailable: receive.onlyIfAvailable,
				passingCall: receive.passingCall,
				fillAncestors: [],
			))
		}
		// No finding of a kind the world answers names the first reader of an instance: only a `SendableLazilyInstantiated`
		// read beside a plain memo does (`sendableWrapperReadBesidePlainMemo`), and the world declines a call that hands a memo.
		return DependencyTreeGenerator.FillTreeReads(reads: reads, openScopes: [], findsFirstReader: { _ in nil })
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
	/// The findings the root's world answers; none where it declines.
	public let facts: [Finding]
	/// Why the root's world answers none of its findings (`FillFindingsFromFacts.Decline`), or `nil` where it answers.
	public let declined: String?
	/// The declarations the world's answer visited, which a test counts the growth of; 0 where it declines.
	public let factsWork: Int
	/// What the calls inside each seam call's fills hide from those fills (`DependencyTreeGenerator.FillReentryHidings`), as
	/// the root's tree finds it, one printed block per call, sorted.
	public let treeReentryHidings: [String]
	/// The same, as the root's world answers it (`TypeFactsGraph.projectedFillReentryHidings`).
	public let factsReentryHidings: [String]

	public init(root: String, answeredKindNames: [String], tree: [Finding], facts: [Finding], declined: String? = nil, factsWork: Int = 0, treeReentryHidings: [String] = [], factsReentryHidings: [String] = []) {
		self.root = root
		self.answeredKindNames = answeredKindNames
		self.tree = tree
		self.facts = facts
		self.declined = declined
		self.factsWork = factsWork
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
			let facts: [FillFindingsComparison.Finding]
			let declined: String?
			let factsWork: Int
			switch comparesFindings ? FillFindingsFromFacts.answer(in: world, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks) : .findings([], work: 0) {
			case let .findings(findings, work):
				facts = findings.map { FillFindingsComparison.Finding($0) }
				declined = nil
				factsWork = work
			case let .declined(decline):
				facts = []
				declined = decline.rawValue
				factsWork = 0
			}
			observer(FillFindingsComparison(
				root: root,
				answeredKindNames: FillFindingsFromFacts.answeredKindNames.sorted(),
				tree: comparesFindings ? DependencyTreeGenerator.fillFindings(inTreesRootedAt: [tree], callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks).map { FillFindingsComparison.Finding($0) } : [],
				facts: facts,
				declined: declined,
				factsWork: factsWork,
				treeReentryHidings: DependencyTreeGenerator.projectedFillReentryHidings(inTreeRootedAt: tree),
				factsReentryHidings: world.projectedFillReentryHidings,
			))
		}
	}
}
