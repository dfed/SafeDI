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
		case fillClosesCycleAndBuildsSeamAgain = "a fill that builds its seam again closes a cycle"
		case fillHandedMemo = "a route hands a fill a memo"
		case fillBuildsDeclarationOfSeamsPath = "a fill builds a declaration of the path to its place"
		case fillWithoutNode = "the world holds no one node for a fill"
	}

	/// The answer of `world` for its root's fills.
	///
	/// The tree judges the fills of each call its walk meets (`DependencyTreeGenerator.fillFindings(inTreesRootedAt:…)`),
	/// with the keys of the fills of the calls enclosing it. A call that passes on only fills of the calls enclosing it
	/// re-enters them: it declares no fill of its own, so it has nothing to judge, and what it hides from the fills it
	/// re-enters is in the hidings each of them is judged with (`TypeFactsGraph.fillReentryHidings(ofFillsOf:…)`). Every
	/// other call is judged once for each set of enclosing fills a walk meets it inside, as `TypeFactsGraph.reentryCalls`
	/// meets it, and each set of what the fills of public mock calls enclosing it hide from the fills of public mock calls
	/// nested in them, however many routes reach it there: what the judge reads (the call's places, its fills' trees, and
	/// what the calls inside them hide) is the call's own, the same on every route, but for the declarations its caller
	/// binds, which are judged once per set of routes that binds the same
	/// (`judgedFills(of:enclosingKeys:inheritedCalledCopyDeclarations:routes:in:work:)`), and the tree merges the findings
	/// each route repeats (`DependencyTreeGenerator.FillFindingsMerge`).
	static func answer(in world: TypeFactsGraph, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool) -> Answer {
		var merge = DependencyTreeGenerator.FillFindingsMerge()
		var seamTreeReceives = DependencyTreeGenerator.SeamTreeReceives()
		var work = 0
		// What every filled call reads of the world's routes, made the first time a call fills a place.
		var routes: Routes?
		/// A declaration with the keys of the fills of the calls enclosing it, and what the fills of public mock calls
		/// enclosing it hide from the fills of public mock calls nested in them, of each label no scope between declares
		/// (`inheritedCalledCopyDeclarations` in the tree's `fillFindings(inTreesRootedAt:…)`): a public mock call nested in
		/// a fill of an enclosing one hands its fills what they read of the caller's scope from that enclosing fill's.
		struct Visit: Hashable {
			let declaration: DeclarationID
			let enclosingKeys: Set<String>
			let inheritedCalledCopyDeclarations: [String: [SeamSignature.Hole.UncarriedDeclaration]]
		}
		var visited = Set<Visit>()
		var visits = [Visit(declaration: world.rootDeclaration, enclosingKeys: [], inheritedCalledCopyDeclarations: [:])]
		while let visit = visits.popLast() {
			guard visit.declaration >= 0, visited.insert(visit).inserted else { continue }
			work += 1
			let call = visit.declaration
			let enclosingKeys = visit.enclosingKeys
			var inherited = visit.inheritedCalledCopyDeclarations
			if !inherited.isEmpty {
				for declaration in world.reentryScopeDeclarations(of: call) {
					work += 1
					inherited[declaration.property.label] = nil
				}
			}
			let fillEdges = world.reentryFillEdges(of: call)
			var children = [Visit]()
			for child in world.edges(from: call).dropLast(fillEdges.count) where world.graph.nodes[Int(child)].key.leaf == .none {
				children.append(Visit(declaration: child, enclosingKeys: enclosingKeys, inheritedCalledCopyDeclarations: inherited))
			}
			let ownFillEdges = fillEdges.filter { !enclosingKeys.contains($0.key) }
			guard !ownFillEdges.isEmpty else {
				visits.append(contentsOf: children.reversed())
				continue
			}
			let madeRoutes = routes ?? Routes(world: world)
			routes = madeRoutes
			let judged: JudgedFills.Made
			switch judgedFills(of: call, enclosingKeys: enclosingKeys, inheritedCalledCopyDeclarations: inherited, routes: madeRoutes, in: world, work: &work) {
			case let .judgements(made):
				judged = made
			case let .declined(decline):
				return .declined(decline)
			}
			let judgements = judged.judgements
			// A fill of a public mock call passes on to the calls in its tree what it is hidden, the labels already inherited
			// first, less the fields it binds of its place's.
			let keysInsideCall = enclosingKeys.union(fillEdges.map(\.key))
			let isPublicMockCall = world.scope(of: call).publicMockCall != nil
			for fillEdge in ownFillEdges {
				var childInherited = inherited
				if isPublicMockCall {
					for (label, declarations) in judged.hidings[fillEdge.key]?.calledCopyDeclarations ?? [:] where childInherited[label] == nil {
						work += 1
						childInherited[label] = declarations
					}
				}
				if !childInherited.isEmpty {
					for label in judged.placeFieldLabelsBoundByFillKey[fillEdge.key] ?? [] {
						work += 1
						childInherited[label] = nil
					}
				}
				children.append(Visit(declaration: fillEdge.target, enclosingKeys: keysInsideCall, inheritedCalledCopyDeclarations: childInherited))
			}
			visits.append(contentsOf: children.reversed())
			let scope = world.scope(of: call)
			for entries in judgements {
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
		}
		return .findings(merge.findings(completedBy: seamTreeReceives), work: work)
	}

	/// What the judgement of a world's filled calls reads of its routes, made once per world.
	private struct Routes {
		init(world: TypeFactsGraph) {
			callerSources = FillCallerSources(world: world)
			var variantsByDeclaration = [DeclarationID: [VariantID]]()
			for variant in 0..<VariantID(world.variantCount) {
				variantsByDeclaration[world.declaration(of: variant), default: []].append(variant)
			}
			self.variantsByDeclaration = variantsByDeclaration
		}

		/// The declarations each call's caller binds (`FillCallerSources`).
		let callerSources: FillCallerSources
		/// The variants of each declaration, in their order.
		let variantsByDeclaration: [DeclarationID: [VariantID]]
	}

	/// The fills of one call as the judge reads them, one judgement per set of routes whose caller binds the same, or why
	/// the world cannot make them yet.
	private enum JudgedFills {
		/// The judgements, with what the calls inside the fills hide from each fill and the labels of its place's fields
		/// each fill binds, by the fill's key.
		struct Made {
			let judgements: [[DependencyTreeGenerator.CaseJudgementEntry]]
			let hidings: [String: DependencyTreeGenerator.FillReentryHidings]
			let placeFieldLabelsBoundByFillKey: [String: [String]]
		}

		case judgements(Made)
		case declined(Decline)
	}

	/// What the judge reads of each fill `call` passes, in the order of the call's fill arguments, inside the fills of the
	/// calls enclosing it whose keys are `enclosingKeys`, or why the world does not make it: one judgement for each set of
	/// the call's variants whose caller binds the same of what its places leave uncarried, in the order of their first
	/// variants. A fill of a public mock call is also hidden `inheritedCalledCopyDeclarations` of the labels its own calls
	/// hide nothing of, as the tree merges them.
	private static func judgedFills(of call: DeclarationID, enclosingKeys: Set<String>, inheritedCalledCopyDeclarations: [String: [SeamSignature.Hole.UncarriedDeclaration]], routes: Routes, in world: TypeFactsGraph, work: inout Int) -> JudgedFills {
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
		guard let fillNodeByKey = fillNodesByKey(of: call, in: world) else { return .declined(.fillWithoutNode) }
		// The fills a call inside these fills passes by name, which re-enters them and builds none of their trees again.
		let reenteredKeys = enclosingKeys.union(fillNodeByKey.keys)
		var judged = [(fill: ScopeGeneratorUnderConstruction.Fill, reads: DependencyTreeGenerator.FillTreeReads)]()
		var receivedLabels = Set<String>()
		for (fill, _, _) in callFills.fills {
			guard let node = fillNodeByKey[fill.key] else { return .declined(.fillWithoutNode) }
			guard !buildsDeclarationOfSeamsPath(beneath: node, fillingPlaceOf: fill.hole, reenteringKeys: reenteredKeys, in: world, work: &work) else { return .declined(.fillBuildsDeclarationOfSeamsPath) }
			guard let reads = readers(beneath: node, reenteringKeys: reenteredKeys, in: world, work: &work) else { return .declined(.fillWithoutNode) }
			for case let .receive(receive) in reads.reads {
				receivedLabels.insert(receive.property.label)
			}
			judged.append((fill, reads))
		}
		// The judge reads what the calls inside the fills hide of the labels the fills' trees receive alone
		// (`DependencyTreeGenerator.caseJudgement`), so the declarations on the paths to them are folded for those labels.
		let hidings: [String: DependencyTreeGenerator.FillReentryHidings]
		switch world.fillReentryHidings(ofFillsOf: call, enclosingKeys: enclosingKeys, pathLabels: receivedLabels, work: &work) {
		case let .hidings(found):
			hidings = found
		case .closesCycle:
			return .declined(.fillClosesCycleAndBuildsSeamAgain)
		}
		// A declaration a place leaves uncarried, bound from an argument of the call's caller, is the caller's to bind where
		// its nearest declaration where the call declares its fills binds it, as the tree drops it
		// (`ScopeGeneratorUnderConstruction.fillUnderConstruction`); which ones that is can differ between the routes to the
		// call. A fill's caller-own values need nothing here: they change only its case's fields (`callersOwnLabels`), which
		// the judge does not read.
		let boundFromCallersArgument = judged.map { fill, _ in
			fill.hole.uncarriedDeclarations.indices.filter { fill.hole.uncarriedDeclarations[$0].isBoundFromCallersArgument }
		}
		var droppedSets = [judged.map { _ in [Int]() }]
		if boundFromCallersArgument.contains(where: { !$0.isEmpty }) {
			droppedSets = []
			for variant in routes.variantsByDeclaration[call] ?? [] {
				let dropped = zip(judged, boundFromCallersArgument).map { judgedFill, indices in
					indices.filter { index in
						work += 1
						return routes.callerSources.binds(judgedFill.fill.hole.uncarriedDeclarations[index].property, whereCallDeclaresFills: call, variant: variant)
					}
				}
				if !droppedSets.contains(dropped) {
					droppedSets.append(dropped)
				}
			}
		}
		var placeFieldLabelsBoundByFillKey = [String: [String]]()
		let judgements = droppedSets.map { dropped in
			zip(judged, dropped).map { judgedFill, droppedIndices in
				var fill = judgedFill.fill
				for index in droppedIndices.reversed() {
					fill.hole.uncarriedDeclarations.remove(at: index)
				}
				let (boundFill, boundFields) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
				let reads = judgedFill.reads
				if placeFieldLabelsBoundByFillKey[fill.key] == nil {
					placeFieldLabelsBoundByFillKey[fill.key] = boundFields.map(\.property.label).filter { label in boundFill.hole.fields.contains { $0.property.label == label } }
				}
				var hidden = scope.publicMockCall == nil ? hidings[fill.key] ?? .init() : .init(calledCopyDeclarations: hidings[fill.key]?.calledCopyDeclarations ?? [:])
				if scope.publicMockCall != nil {
					for (label, declarations) in inheritedCalledCopyDeclarations where hidden.calledCopyDeclarations[label] == nil {
						hidden.calledCopyDeclarations[label] = declarations
					}
				}
				return DependencyTreeGenerator.CaseJudgementEntry(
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
					// A public mock's call re-entered inside its fills hands its level functions what the re-entering call reads of
					// its own scope, so only the called mocks' copies of the place hide anything, as the tree judges it.
					hidden: hidden,
				)
			}
		}
		return .judgements(.init(judgements: judgements, hidings: hidings, placeFieldLabelsBoundByFillKey: placeFieldLabelsBoundByFillKey))
	}

	/// The node of each fill `call` passes, by the key of the place it fills, as `FillFacts.of(call:in:levelsOfCallingTree:)`
	/// finds it, or `nil` where two of its fills have one key.
	private static func fillNodesByKey(of call: DeclarationID, in world: TypeFactsGraph) -> [String: DeclarationID]? {
		let holeArguments = world.scope(of: call).holeArguments
		let edges = world.edges(from: call)
		var fillNodeByKey = [String: DeclarationID]()
		for index in world.fillIndices(ofEdgesIn: edges.indices) {
			let worldFill = world.fill(index)
			// Neither subscript can trap: the world makes a fill of each `.fill` among this call's `holeArguments`, recording its
			// index there as `holeIndex` (`TypeFactsGraph`), and `fillIndices(ofEdgesIn:)` returns only fills whose edge is
			// among `edges`.
			guard case let .fill(hole, _, _) = holeArguments[Int(worldFill.holeIndex)], fillNodeByKey.updateValue(edges[Int(worldFill.edge)], forKey: ScopeGenerator.fillKey(of: hole)) == nil else { return nil }
		}
		return fillNodeByKey
	}

	/// The declarations `declaration` builds in the tree of a fill, without the fills it passes whose keys are among
	/// `reenteringKeys`: a call that passes such a fill re-enters it by name, which builds none of its tree again.
	private static func edgesBuilt(from declaration: DeclarationID, reenteringKeys: Set<String>, in world: TypeFactsGraph) -> [DeclarationID] {
		let edges = world.edges(from: declaration)
		// The fill edges are last (`TypeFactsGraph.reentryFillEdges(of:)`), one fill of the world each.
		let fillCount = world.fillIndices(ofEdgesIn: edges.indices).count
		guard fillCount > 0 else { return Array(edges) }
		return Array(edges.dropLast(fillCount)) + world.reentryFillEdges(of: declaration).filter { !reenteringKeys.contains($0.key) }.map(\.target)
	}

	/// What each fill `call`, a call in the tree of another call's fill, passes declares for its own tree, by the fill's
	/// node: the forms of the fields it binds and the property it builds (`ScopeGenerator.fieldForms(of:boundLabels:)`,
	/// `propertiesBeingBuilt(byFillOf:)`), as the fill's generator declares them; `nil` where the world holds no one node
	/// for a fill.
	private static func declaredByFills(of call: DeclarationID, in world: TypeFactsGraph) -> [DeclarationID: Set<Property>]? {
		let scope = world.scope(of: call)
		guard let fillNodeByKey = fillNodesByKey(of: call, in: world) else { return nil }
		var log = ConstructionLog(recording: false)
		let callFills = ScopeGeneratorUnderConstruction.callFills(
			of: scope,
			holeArguments: scope.holeArguments,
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
		var declaredByNode = [DeclarationID: Set<Property>]()
		for (fill, _, _) in callFills.fills {
			guard let node = fillNodeByKey[fill.key] else { return nil }
			let (boundFill, _) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
			declaredByNode[node] = ScopeGenerator.fieldForms(of: boundFill.fields, boundLabels: boundFill.boundLabels).union(ScopeGenerator.propertiesBeingBuilt(byFillOf: boundFill.hole))
		}
		return declaredByNode
	}

	/// Whether the tree of the fill whose node is `fill` builds a property labeled as a declaration of the path to
	/// `hole`'s place: a cycle the fill may close on the seam's path, which the world does not judge yet.
	private static func buildsDeclarationOfSeamsPath(beneath fill: DeclarationID, fillingPlaceOf hole: SeamSignature.Hole, reenteringKeys: Set<String>, in world: TypeFactsGraph, work: inout Int) -> Bool {
		let labelsOfPath = Set(hole.fillPropertyStack.map(\.label) + hole.declaredSitePath.map(\.property.label))
		var pending = edgesBuilt(from: fill, reenteringKeys: reenteringKeys, in: world)
		var visited = Set(pending)
		while let declaration = pending.popLast() {
			work += 1
			if let property = world.property(of: declaration), labelsOfPath.contains(property.label), isScope(declaration, in: world) {
				return true
			}
			for target in edgesBuilt(from: declaration, reenteringKeys: reenteringKeys, in: world) where visited.insert(target).inserted {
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
	///
	/// A call the tree holds is a scope like any other, whose leaf receives what the call passes on, read by the call as
	/// the tree names it (`PassingCall`) where it is a seam's. A fill a call passes is no scope of its own: its tree is this
	/// tree's, beneath what the fill declares (`declaredByFills(of:in:)`), which no path into the fill's node crosses
	/// without, but for a fill whose key is among `reenteringKeys`, which the call re-enters by name and whose tree it
	/// builds none of again (`edgesBuilt(from:reenteringKeys:in:)`). `nil` where the world holds no one node for a fill of
	/// such a call.
	private static func readers(beneath fill: DeclarationID, reenteringKeys: Set<String>, in world: TypeFactsGraph, work: inout Int) -> DependencyTreeGenerator.FillTreeReads? {
		// What each declaration beneath the fill builds there, read of the world once.
		var edgesBuiltByDeclaration = [DeclarationID: [DeclarationID]]()
		func built(from declaration: DeclarationID) -> [DeclarationID] {
			if let edges = edgesBuiltByDeclaration[declaration] {
				return edges
			} else {
				let edges = edgesBuilt(from: declaration, reenteringKeys: reenteringKeys, in: world)
				edgesBuiltByDeclaration[declaration] = edges
				return edges
			}
		}
		// The declarations beneath the fill that build a scope, in the order a walk first meets them, with what each fill of
		// a call among them declares, and the declaration of the scope that builds each, which every walk to it meets first:
		// each builds one type, since the world keys a declaration by the type that declares it.
		var scopes = [DeclarationID]()
		var declaredByFillNode = [DeclarationID: Set<Property>]()
		var parentByScope = [DeclarationID: DeclarationID]()
		var pending = [fill]
		var visited: Set = [fill]
		while let declaration = pending.popLast() {
			work += 1
			guard isScope(declaration, in: world) else { continue }
			scopes.append(declaration)
			let targets = built(from: declaration)
			if world.edges(from: declaration).contains(where: { world.construction(of: $0) == .fill }) {
				guard let declaredByNode = declaredByFills(of: declaration, in: world) else { return nil }
				work += declaredByNode.count
				for (node, declared) in declaredByNode where targets.contains(node) {
					// One node filled by two calls is declared the same fields by both, or the world holds no one node for the fill.
					guard declaredByFillNode.updateValue(declared, forKey: node).map({ $0 == declared }) ?? true else { return nil }
				}
			}
			for target in targets.reversed() where visited.insert(target).inserted {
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
			// (`FillTreeReads.init(walking:)`).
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
		func holds(_ provided: Set<Property>?, _ property: Property) -> Bool {
			guard let provided else { return false }
			return provided.contains(property) || (property.typeDescription.isOptional && provided.contains(property.asUnwrappedProperty))
		}
		func provides(_ scope: DeclarationID, _ property: Property) -> Bool {
			holds(providedByScope[scope], property)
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
				// A fill's node is entered only beneath what the fill declares.
				for target in built(from: declaration) where providedByScope[target] != nil && !holds(declaredByFillNode[target], receive.property) && reached.insert(target).inserted {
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
