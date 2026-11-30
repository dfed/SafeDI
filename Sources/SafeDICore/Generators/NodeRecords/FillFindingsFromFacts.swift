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
		case callReachedSeveralWays = "a call that fills a place is reached on several routes"
		case fillHoldsCall = "a fill holds a call"
		case fillBuildsDeclarationOfSeamsPath = "a fill builds a declaration of the path to its place"
		case fillWithoutNode = "the world holds no one node for a fill"
	}

	/// The answer of `world` for its root's fills.
	static func answer(in world: TypeFactsGraph, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool) -> Answer {
		var merge = DependencyTreeGenerator.FillFindingsMerge()
		var seamTreeReceives = DependencyTreeGenerator.SeamTreeReceives()
		var work = 0
		// What every filled call reads of the world's routes, made the first time a call fills a place.
		var routes: Routes?
		for call in 0..<DeclarationID(world.declarationCount) {
			let edges = world.edges(from: call)
			work += 1
			guard edges.contains(where: { world.construction(of: $0) == .fill }) else { continue }
			let madeRoutes = routes ?? Routes(world: world)
			routes = madeRoutes
			let entries: [DependencyTreeGenerator.CaseJudgementEntry]
			switch judgedFills(of: call, routes: madeRoutes, in: world, work: &work) {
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

	/// What the judgement of a world's filled calls reads of its routes, made once per world.
	private struct Routes {
		init(world: TypeFactsGraph) {
			countByDeclaration = FillFacts.routeCounts(in: world)
			callerSources = FillCallerSources(world: world)
			var variantByDeclaration = [DeclarationID: VariantID]()
			for variant in 0..<VariantID(world.variantCount) where variantByDeclaration[world.declaration(of: variant)] == nil {
				variantByDeclaration[world.declaration(of: variant)] = variant
			}
			self.variantByDeclaration = variantByDeclaration
		}

		/// The number of routes that reach each declaration (`FillFacts.routeCounts(in:)`).
		let countByDeclaration: [Int]
		/// The declarations each call's caller binds (`FillCallerSources`).
		let callerSources: FillCallerSources
		/// The first variant of each declaration a variant is of.
		let variantByDeclaration: [DeclarationID: VariantID]
	}

	/// The fills of one call as the judge reads them, or why the world cannot make them yet.
	private enum JudgedFills {
		case entries([DependencyTreeGenerator.CaseJudgementEntry])
		case declined(Decline)
	}

	/// What the judge reads of each fill `call` passes, in the order of the call's fill arguments, or why the world does
	/// not make it.
	private static func judgedFills(of call: DeclarationID, routes: Routes, in world: TypeFactsGraph, work: inout Int) -> JudgedFills {
		// A call inside a fill needs no reason of its own: the call whose fill holds it declines the root (`fillHoldsCall`).
		guard routes.countByDeclaration[Int(call)] <= 1, !world.isOnCycle(call), let variant = routes.variantByDeclaration[call] else { return .declined(.callReachedSeveralWays) }
		guard !FillFacts.fillsHoldCall(call, in: world) else { return .declined(.fillHoldsCall) }
		let scope = world.scope(of: call)
		let holeArguments = scope.holeArguments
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
		// What the tree beneath each fill node receives from above it, read once per node.
		var readsByNode = [DeclarationID: DependencyTreeGenerator.FillTreeReads]()
		func reads(beneath node: DeclarationID) -> DependencyTreeGenerator.FillTreeReads {
			let made = readsByNode[node] ?? readers(beneath: node, in: world, work: &work)
			readsByNode[node] = made
			return made
		}
		func received(beneath node: DeclarationID) -> Set<Property> {
			Set(reads(beneath: node).reads.compactMap { read in
				guard case let .receive(receive) = read else { return nil }
				return receive.property
			})
		}
		func callFills(leavingOut labelsReadOnlyAsPlaceField: [String: Set<String>]) -> ScopeGeneratorUnderConstruction.CallFills {
			var log = ConstructionLog(recording: false)
			return ScopeGeneratorUnderConstruction.callFills(
				of: scope,
				holeArguments: holeArguments,
				callPath: [],
				enclosingFills: [:],
				enclosingFillNames: .init([]),
				enclosingCarriedInnerScopes: [:],
				seamHoles: SeamHoles(),
				childNearestDeclarations: NearestDeclarations(),
				fillLabelsReadOnlyAsPlaceField: labelsReadOnlyAsPlaceField,
				fillSendableWrapperReads: [:],
				log: &log,
			)
		}
		// An input of the memos a route hands a fill that the tree finds on the pass before, found here from what each fill's
		// tree receives, the rule run again with it, as the per-type facts find it
		// (`FillsOfCall.structBindings(receivedByFillTarget:)`): the labels a fill's tree reads only as the place's field, of
		// which it is handed no memo. The facts' second input, the `SendableLazilyInstantiated` a fill's tree reads beside a
		// label it is handed a memo of, decides only that memo's deferral; no test whose root the world answers changes when it
		// is left out, so it is not found here.
		var made = callFills(leavingOut: [:])
		var labelsReadOnlyAsPlaceField = [String: Set<String>]()
		for (fill, _, _) in made.fills where fill.emitsCode && !fill.labelsHandedAsMemo.isEmpty {
			guard let node = fillNodeByKey[fill.key] else { return .declined(.fillWithoutNode) }
			let receivedProperties = received(beneath: node)
			let placeFields = fill.caseHoles.flatMap(\.fields)
			for field in fill.fields where fill.labelsHandedAsMemo.contains(field.property.label) && ScopeGenerator.FillDispatcher.readsOnlyAsPlaceField(field, placeFields: placeFields, reads: { FillTreeReadFacts.reads($0, among: receivedProperties) }, carriedBySites: []) {
				labelsReadOnlyAsPlaceField[fill.key, default: []].insert(field.property.label)
			}
		}
		if !labelsReadOnlyAsPlaceField.isEmpty {
			made = callFills(leavingOut: labelsReadOnlyAsPlaceField)
		}
		let callFills = made
		var entries = [DependencyTreeGenerator.CaseJudgementEntry]()
		for (callFill, _, _) in callFills.fills {
			guard let node = fillNodeByKey[callFill.key] else { return .declined(.fillWithoutNode) }
			// A declaration the place leaves uncarried, bound from an argument of the call's caller, is the caller's to bind
			// where its nearest declaration where the call declares its fills binds it, as the tree drops it
			// (`ScopeGeneratorUnderConstruction.fillUnderConstruction`). A fill's caller-own values need nothing here: they
			// change only its case's fields (`callersOwnLabels`), which the judge does not read.
			var fill = callFill
			fill.hole.uncarriedDeclarations.removeAll { declaration in
				declaration.isBoundFromCallersArgument && routes.callerSources.binds(declaration.property, whereCallDeclaresFills: call, variant: variant)
			}
			let (boundFill, boundFields) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
			guard !buildsDeclarationOfSeamsPath(beneath: node, fillingPlaceOf: fill.hole, in: world, work: &work) else { return .declined(.fillBuildsDeclarationOfSeamsPath) }
			let fillReads = reads(beneath: node)
			entries.append(.init(
				hole: boundFill.hole,
				fill: .init(
					emitsCode: fill.emitsCode,
					fields: boundFill.fields,
					boundFields: boundFields,
					memoOriginsByLabel: boundFill.memoOriginsByLabel,
					plainMemoRoutesOfSendableWrapperReads: boundFill.plainMemoRoutesOfSendableWrapperReads,
					bindsMemoServingWrapperRead: { property in
						bindsMemo(servingWrapperRead: property, among: boundFields, readBy: fillReads)
					},
					reads: { fillReads },
					judgementReads: { _ in fillReads },
				),
				hidden: DependencyTreeGenerator.FillReentryHidings(),
			))
		}
		return .entries(entries)
	}

	/// Whether a fill whose bound fields are `boundFields` and whose tree reads `reads` binds a memo that serves a read of
	/// `property`, a wrapper, as `ScopeGenerator.fillBoundMemo(servingWrapperRead:)` answers it of the fill's generator.
	private static func bindsMemo(servingWrapperRead property: Property, among boundFields: [SeamSignature.Hole.Field], readBy reads: DependencyTreeGenerator.FillTreeReads) -> Bool {
		guard let instance = property.asLazilyInstantiatedInstanceProperty else { return false }
		let deferral = SeamSignature.Parameter.Deferral.deferred(isSendable: property.propertyType == .sendableLazilyInstantiated)
		return boundFields.contains { field in
			field.property.label == property.label
				&& field.bindsMemo
				&& field.deferral == deferral
				&& field.property.asUnwrappedProperty == instance.asUnwrappedProperty
				&& reads.reads.contains { read in
					guard case let .receive(receive) = read else { return false }
					return receive.property == field.property
				}
		}
	}

	/// Whether the tree of the fill whose node is `fill` builds a property labeled as a declaration of the path to
	/// `hole`'s place: a cycle the fill may close on the seam's path, which the world does not judge yet.
	private static func buildsDeclarationOfSeamsPath(beneath fill: DeclarationID, fillingPlaceOf hole: SeamSignature.Hole, in world: TypeFactsGraph, work: inout Int) -> Bool {
		let labelsOfPath = Set(hole.fillPropertyStack.map(\.label) + hole.declaredSitePath.map(\.property.label))
		var pending = Array(world.edges(from: fill))
		var visited = Set(pending)
		while let declaration = pending.popLast() {
			work += 1
			if let property = world.property(of: declaration), labelsOfPath.contains(property.label), isScope(declaration, in: world) {
				return true
			}
			for target in world.edges(from: declaration) where visited.insert(target).inserted {
				pending.append(target)
			}
		}
		return false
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
		var pending = [fill]
		var visited: Set = [fill]
		while let declaration = pending.popLast() {
			work += 1
			guard isScope(declaration, in: world) else { continue }
			scopes.append(declaration)
			for target in world.edges(from: declaration).reversed() where visited.insert(target).inserted {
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
		}
		var receives = [Receive]()
		var providedByScope = [DeclarationID: Set<Property>]()
		for scope in scopes {
			let constructionScope = world.scope(of: scope)
			let instantiable = constructionScope.instantiable
			providedByScope[scope] = constructionScope.propertiesToDeclare.union(instantiable.forwardedReceivableProperties)
			for dependency in instantiable.dependencies {
				switch dependency.source {
				case let .received(onlyIfAvailable):
					receives.append(Receive(scope: scope, property: dependency.property, dependency: dependency, onlyIfAvailable: onlyIfAvailable, isAlias: false))
				case let .aliased(fulfillingProperty, _, onlyIfAvailable):
					receives.append(Receive(scope: scope, property: fulfillingProperty, dependency: dependency, onlyIfAvailable: onlyIfAvailable, isAlias: true))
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
				for target in world.edges(from: declaration) where providedByScope[target] != nil && reached.insert(target).inserted {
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
				passingCall: nil,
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

	public init(root: String, answeredKindNames: [String], tree: [Finding], facts: [Finding], declined: String? = nil, factsWork: Int = 0) {
		self.root = root
		self.answeredKindNames = answeredKindNames
		self.tree = tree
		self.facts = facts
		self.declined = declined
		self.factsWork = factsWork
	}
}

/// Hands a test each root's fill findings from its tree and from its world. Only a test sets the observer; the tree's
/// check runs as it does without one.
public enum FillFindingsObservation {
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (FillFindingsComparison) -> Void>?

	/// Hands `observer` the findings of `tree`, the generator tree of `root`, beside those `world` answers.
	static func observe(
		root: String,
		tree: ScopeGenerator,
		world: TypeFactsGraph,
		callerModule: ModuleIdentity,
		compilesGeneratedMocks: Bool,
		handingTo observer: @Sendable (FillFindingsComparison) -> Void,
	) {
		// The work of comparing is no run's, so the tests that count a run's work count none of it.
		GenerationWork.$observer.withValue(nil) {
			let facts: [FillFindingsComparison.Finding]
			let declined: String?
			let factsWork: Int
			switch FillFindingsFromFacts.answer(in: world, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks) {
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
				tree: DependencyTreeGenerator.fillFindings(inTreesRootedAt: [tree], callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks).map { FillFindingsComparison.Finding($0) },
				facts: facts,
				declined: declined,
				factsWork: factsWork,
			))
		}
	}
}
