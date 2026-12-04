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
/// the declarations beneath the fill's node (`treeReads(beneath:closedOnDeclaration:labelsBuiltOnRoutes:in:work:)`),
/// each visited once however many paths reach it, and once per set of the scopes above it that a route builds.
enum FillFindingsFromFacts {
	/// The kinds of finding the world answers: those the judge finds at one receive of a fill's tree, and the fields of a
	/// case nested by type whose places differ in form (`findingsOfCasesNestedByType(filledBy:entries:labelsReceivedBySite:callerModule:)`).
	/// `placeInsideFillOfCaseOfBothRootEnums` is not answered yet: it is reported only on a seam's own root.
	static let answeredKindNames: Set<String> = [
		"closesCycleInSeamTree",
		"declarationBoundAfterSite",
		"declarationBoundOnCycleReentry",
		"declarationBoundOnPathToReenteringCall",
		"declarationHiddenByField",
		"fieldFormsDifferBetweenPlaces",
		"fieldHeldOnlyOptionally",
		"fieldNotReadable",
		"fieldOfReenteringPlace",
		"parameterReceivedInAnotherForm",
		"publicMockHandsOptionalWrapperOfRequiredValue",
		"receivesInstantiatorBuildingSite",
		"sendableWrapperReadBesidePlainMemo",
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
		case fillOfRouteBuiltScopeHoldsCycleOrFill = "a fill that builds a scope of its place’s path holds a cycle or a call’s fill"
		case fillBindingPlainMemoHoldsCycleOrFill = "a fill that binds a seam’s plain memo holds a cycle or a call’s fill"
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
	///
	/// Where `startingCall` names one, the walk starts there instead of at the world's root: the answer is then that
	/// call's fills' and those of every call in their trees.
	static func answer(in world: TypeFactsGraph, beneath startingCall: DeclarationID? = nil, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool) -> Answer {
		var routes: Routes?
		return answer(in: world, beneath: startingCall, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, routes: &routes)
	}

	/// The answer of `world` beneath `startingCall` (`answer(in:beneath:callerModule:compilesGeneratedMocks:)`), reading
	/// `routes`, what every filled call of the world reads of its routes, made the first time a call fills a place and kept
	/// for every answer of the world after it: made for each answer, a world asked beneath each of its calls made them once
	/// per call.
	static func answer(in world: TypeFactsGraph, beneath startingCall: DeclarationID?, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, routes: inout Routes?) -> Answer {
		switch judged(in: world, beneath: startingCall, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, routes: &routes) {
		case let .judged(judged):
			.findings(judged.findings.map(judged.seamTreeReceives.completing), work: judged.work)
		case let .declined(decline):
			.declined(decline)
		}
	}

	/// The findings of a root's fills that the world answers, which a run reports in place of the root's tree's
	/// (`DependencyTreeGenerator.FillFindingsFromFactsRoot`), each not yet completed by what the fills'
	/// trees receive of a seam's parameters, which the module's other roots add to (`DependencyTreeGenerator.SeamTreeReceives`).
	struct Recorded: Sendable {
		/// The findings, merged as the tree's check merges a root's (`DependencyTreeGenerator.FillFindingsMerge`), in its order.
		let findings: [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding]
		/// What the fills' trees receive of each seam's parameters, which completes a seam's two forms of a label.
		let seamTreeReceives: DependencyTreeGenerator.SeamTreeReceives
	}

	/// The findings of `world`'s fills, where the world answers every finding its root's tree would report and finds one:
	/// `nil` where it declines, finds none, or its fills' trees read what the world does not make, or the judge finds a
	/// finding of a kind it does not answer, so that only the tree can say what is reported;
	/// and `nil` where an erased instantiator of the world may not forward the properties of the type it builds, whose
	/// error the tree's build throws before any fill is judged (`ErasedInstantiatorForwardedPropertiesMismatchError`),
	/// checked seeing through no other module, so a fill's place the tree accepts through its hole's modules keeps the tree.
	static func reportedInPlaceOfTree(in world: TypeFactsGraph, callerModule: ModuleIdentity, declaredTypeNames: DeclaredTypeNames) -> Recorded? {
		for declaration in 0..<DeclarationID(world.declarationCount) {
			switch world.kind(of: declaration) {
			case .erasedInstantiator, .sendableErasedInstantiator:
				guard let property = world.property(of: declaration),
				      property.firstGenericMatchesForwardedProperties(of: world.scope(of: declaration).instantiable, declaringModuleNames: [], declaredTypeNames: declaredTypeNames)
				else { return nil }
			case .constant, .instantiator, .sendableInstantiator, .lazy, .sendableLazy, .alias, .hole:
				break
			}
		}
		var routes: Routes?
		guard case let .judged(judged) = judged(in: world, beneath: nil, callerModule: callerModule, compilesGeneratedMocks: true, routes: &routes),
		      !judged.findings.isEmpty,
		      !judged.readsWhatAnUnansweredKindReads
		else { return nil }
		return Recorded(findings: judged.findings, seamTreeReceives: judged.seamTreeReceives)
	}

	/// The findings of a root's fills as the world judges them, before what the fills' trees receive of a seam's
	/// parameters completes them, or why the world declines.
	private enum Judgement {
		struct Judged {
			let findings: [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding]
			let seamTreeReceives: DependencyTreeGenerator.SeamTreeReceives
			let work: Int
			/// Whether the world does not make a fill's tree's reads, or the judge finds a finding of a kind the world does
			/// not answer.
			let readsWhatAnUnansweredKindReads: Bool
		}

		case judged(Judged)
		case declined(Decline)
	}

	private static func judged(in world: TypeFactsGraph, beneath startingCall: DeclarationID?, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, routes: inout Routes?) -> Judgement {
		var merge = DependencyTreeGenerator.FillFindingsMerge()
		var readsWhatAnUnansweredKindReads = false
		var seamTreeReceives = DependencyTreeGenerator.SeamTreeReceives()
		var work = 0
		/// A declaration with the keys of the fills of the calls enclosing it, and what the fills of public mock calls
		/// enclosing it hide from the fills of public mock calls nested in them, of each label no scope between declares
		/// (`inheritedCalledCopyDeclarations` in the tree's `fillFindings(inTreesRootedAt:…)`): a public mock call nested in
		/// a fill of an enclosing one hands its fills what they read of the caller's scope from that enclosing fill's.
		struct Visit: Equatable {
			let declaration: DeclarationID
			let enclosingKeys: Set<String>
			let inheritedCalledCopyDeclarations: [String: [SeamSignature.Hole.UncarriedDeclaration]]
		}
		// The visits made, by declaration: a declaration is nearly always visited once, so a visit is compared with the few
		// of its own declaration rather than hashed, which hashes every key and label it carries.
		var visitsByDeclaration = [DeclarationID: [Visit]]()
		var declaredByFills = DeclaredByFillsMemo()
		var visits = [Visit(declaration: startingCall ?? world.rootDeclaration, enclosingKeys: [], inheritedCalledCopyDeclarations: [:])]
		while let visit = visits.popLast() {
			guard visit.declaration >= 0, !(visitsByDeclaration[visit.declaration]?.contains(visit) ?? false) else { continue }
			visitsByDeclaration[visit.declaration, default: []].append(visit)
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
			let madeFills: JudgedFills.Made
			switch judgedFills(of: call, enclosingKeys: enclosingKeys, inheritedCalledCopyDeclarations: inherited, routes: madeRoutes, declaredByFills: &declaredByFills, in: world, work: &work) {
			case let .judgements(made):
				madeFills = made
			case let .declined(decline):
				return .declined(decline)
			}
			let judgements = madeFills.judgements
			// A fill of a public mock call passes on to the calls in its tree what it is hidden, the labels already inherited
			// first, less the fields it binds of its place's.
			let keysInsideCall = enclosingKeys.union(fillEdges.map(\.key))
			let isPublicMockCall = world.scope(of: call).publicMockCall != nil
			for fillEdge in ownFillEdges {
				var childInherited = inherited
				if isPublicMockCall {
					for (label, declarations) in madeFills.hidings[fillEdge.key]?.calledCopyDeclarations ?? [:] where childInherited[label] == nil {
						work += 1
						childInherited[label] = declarations
					}
				}
				if !childInherited.isEmpty {
					for label in madeFills.placeFieldLabelsBoundByFillKey[fillEdge.key] ?? [] {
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
					let reads = entry.fill.reads()
					if reads == nil {
						readsWhatAnUnansweredKindReads = true
					}
					for case let .receive(receive) in reads?.reads ?? [] {
						labels.insert(receive.property.label)
					}
					labelsReceivedBySite[entry.hole.site] = labels
				}
				for finding in findingsOfCasesNestedByType(filledBy: scope, entries: entries, labelsReceivedBySite: labelsReceivedBySite, callerModule: callerModule) {
					merge.record(finding)
				}
				let receivedLabels = labelsReceivedBySite
				let judgedCall = DependencyTreeGenerator.JudgedCall(calledBuilders: scope.calledBuilders, labelsReceivedByFillJudgingPlace: { receivedLabels[$0] })
				for finding in DependencyTreeGenerator.caseJudgement(of: entries, call: judgedCall, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, seamTreeReceives: &seamTreeReceives) {
					if answeredKindNames.contains(finding.kindName) {
						merge.record(finding)
					} else {
						readsWhatAnUnansweredKindReads = true
					}
				}
			}
		}
		// Completed by no receives, which leaves each finding as it was recorded.
		return .judged(.init(findings: merge.findings(completedBy: DependencyTreeGenerator.SeamTreeReceives()), seamTreeReceives: seamTreeReceives, work: work, readsWhatAnUnansweredKindReads: readsWhatAnUnansweredKindReads))
	}

	/// What the judgement of a world's filled calls reads of its routes, made once per world.
	struct Routes {
		init(world: TypeFactsGraph) {
			callerSources = FillCallerSources(world: world)
			var variantsByDeclaration = [DeclarationID: [VariantID]]()
			for variant in 0..<VariantID(world.variantCount) {
				variantsByDeclaration[world.declaration(of: variant), default: []].append(variant)
			}
			self.variantsByDeclaration = variantsByDeclaration
			// A call re-enters a fill of a call enclosing it by passing that fill's key on, so a key no second declaration
			// passes is re-entered by no call but its own, on a cycle through it.
			var passingDeclarationByKey = [String: DeclarationID]()
			var keysPassedBySeveralDeclarations = Set<String>()
			for declaration in 0..<DeclarationID(world.declarationCount) {
				for fillEdge in world.reentryFillEdges(of: declaration) {
					if let passingDeclaration = passingDeclarationByKey[fillEdge.key] {
						if passingDeclaration != declaration {
							keysPassedBySeveralDeclarations.insert(fillEdge.key)
						}
					} else {
						passingDeclarationByKey[fillEdge.key] = declaration
					}
				}
			}
			self.keysPassedBySeveralDeclarations = keysPassedBySeveralDeclarations
		}

		/// The declarations each call's caller binds (`FillCallerSources`).
		let callerSources: FillCallerSources
		/// The variants of each declaration, in their order.
		let variantsByDeclaration: [DeclarationID: [VariantID]]
		/// The keys of the fills more than one declaration of the world passes: the only fills a call other than the one that
		/// declares them can re-enter.
		let keysPassedBySeveralDeclarations: Set<String>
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
	private static func judgedFills(of call: DeclarationID, enclosingKeys: Set<String>, inheritedCalledCopyDeclarations: [String: [SeamSignature.Hole.UncarriedDeclaration]], routes: Routes, declaredByFills: inout DeclaredByFillsMemo, in world: TypeFactsGraph, work: inout Int) -> JudgedFills {
		let scope = world.scope(of: call)
		let holeArguments = scope.holeArguments
		guard let fillNodeByKey = fillNodesByKey(of: call, in: world) else { return .declined(.fillWithoutNode) }
		// The fills a call inside these fills passes by name, which re-enters them and builds none of their trees again.
		let reenteredKeys = enclosingKeys.union(fillNodeByKey.keys)
		// The labels some route of the called places builds a scope of, at which a scope of a fill closes a cycle where a
		// route's path builds its property for its type (`closingAtSomeRoute` of `DependencyTreeGenerator.caseJudgement`).
		var labelsBuiltOnRoutes = Set<String>()
		for level in scope.calledBuilders?.places.levels ?? [] {
			if let nextProperty = level.key.nextProperty {
				labelsBuiltOnRoutes.insert(nextProperty.label)
			}
			for entry in level.fillBaseStack {
				labelsBuiltOnRoutes.insert(entry.property.label)
			}
		}
		// What each fill's trees read beneath its node, read once per fill.
		var readsByKey = [String: FillReads]()
		func readsOfFill(_ fill: ScopeGeneratorUnderConstruction.Fill, beneath node: DeclarationID) -> FillReads {
			let made = readsByKey[fill.key] ?? fillReads(beneath: node, filling: fill.hole, emitsCode: fill.emitsCode, labelsBuiltOnRoutes: labelsBuiltOnRoutes, reenteringKeys: reenteredKeys, declaredByFills: &declaredByFills, in: world, work: &work)
			readsByKey[fill.key] = made
			return made
		}
		// What each fill's own tree receives from above it, or `nil` where the world does not make its reads.
		func receivedProperties(of fill: ScopeGeneratorUnderConstruction.Fill, beneath node: DeclarationID) -> Set<Property>? {
			guard case let .reads(fillTreeReads, _) = readsOfFill(fill, beneath: node) else { return nil }
			return Set(fillTreeReads.reads.compactMap { read -> Property? in
				guard case let .receive(receive) = read else { return nil }
				return receive.property
			})
		}
		let madeDispatchers = world.callDispatchers(ofCall: call)
		func callFills(leavingOut labelsReadOnlyAsPlaceField: [String: Set<String>], readingSendableWrapper sendableWrapperReads: [String: [String: Property]]) -> ScopeGeneratorUnderConstruction.CallFills {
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
				fillSendableWrapperReads: sendableWrapperReads,
				// The call's dispatchers as the world's store made them once for its record: the call passes no enclosing fill.
				madeDispatchers: madeDispatchers,
				log: &log,
			)
		}
		// The inputs of the memos a route hands a fill that the tree finds on the pass before, found here from what each fill's
		// tree receives, the rule run again with each, as the per-type facts find them
		// (`FillsOfCall.structBindings(receivedByFillTarget:)`): the labels a fill's tree reads only as the place's field, of
		// which it is handed no memo, and then the `SendableLazilyInstantiated` a fill's tree reads beside a label it is handed
		// a memo of, which that wrapper takes as the memo.
		var madeFills = declaredByFills.plainCallFills(of: call, in: world)
		var labelsReadOnlyAsPlaceField = [String: Set<String>]()
		for (fill, _, _) in madeFills.fills where fill.emitsCode && !fill.labelsHandedAsMemo.isEmpty {
			guard let node = fillNodeByKey[fill.key] else { return .declined(.fillWithoutNode) }
			guard let received = receivedProperties(of: fill, beneath: node) else { continue }
			let placeFields = fill.caseHoles.flatMap(\.fields)
			for field in fill.fields where fill.labelsHandedAsMemo.contains(field.property.label) && ScopeGenerator.FillDispatcher.readsOnlyAsPlaceField(field, placeFields: placeFields, reads: { FillTreeReadFacts.reads($0, among: received) }, carriedBySites: []) {
				labelsReadOnlyAsPlaceField[fill.key, default: []].insert(field.property.label)
			}
		}
		if !labelsReadOnlyAsPlaceField.isEmpty {
			madeFills = callFills(leavingOut: labelsReadOnlyAsPlaceField, readingSendableWrapper: [:])
		}
		var sendableWrapperReads = [String: [String: Property]]()
		for (fill, _, _) in madeFills.fills where fill.emitsCode && !fill.labelsHandedAsMemo.isEmpty {
			guard let node = fillNodeByKey[fill.key], let received = receivedProperties(of: fill, beneath: node) else { continue }
			let instancePropertyByLabel = ScopeGenerator.FillDispatcher.sendableWrapperReads(ofLabelsHandedAsMemo: fill.labelsHandedAsMemo, labelsReadOnlyAsPlaceField: labelsReadOnlyAsPlaceField[fill.key] ?? [], among: received)
			if !instancePropertyByLabel.isEmpty {
				sendableWrapperReads[fill.key] = instancePropertyByLabel
			}
		}
		if !sendableWrapperReads.isEmpty {
			madeFills = callFills(leavingOut: labelsReadOnlyAsPlaceField, readingSendableWrapper: sendableWrapperReads)
		}
		var judged = [(fill: ScopeGeneratorUnderConstruction.Fill, reads: DependencyTreeGenerator.FillTreeReads, judgementReads: (Bool) -> DependencyTreeGenerator.FillTreeReads)]()
		var receivedLabels = Set<String>()
		for (fill, _, _) in madeFills.fills {
			guard let node = fillNodeByKey[fill.key] else { return .declined(.fillWithoutNode) }
			switch readsOfFill(fill, beneath: node) {
			case let .reads(reads, judgementReads):
				for case let .receive(receive) in reads.reads {
					receivedLabels.insert(receive.property.label)
				}
				judged.append((fill, reads, judgementReads))
			case let .declined(decline):
				return .declined(decline)
			}
		}
		// The judge reads what the calls inside the fills hide of the labels the fills' trees receive alone
		// (`DependencyTreeGenerator.caseJudgement`), so the declarations on the paths to them are folded for those labels.
		let hidings: [String: DependencyTreeGenerator.FillReentryHidings]
		// A call no other declaration passes an own fill of, and off every cycle, is re-entered by no call inside its fills,
		// which then hide nothing: the fold, which walks every state beneath the fills, finds none.
		let ownKeys = Set(fillNodeByKey.keys).subtracting(enclosingKeys)
		let fold: TypeFactsGraph.ReentryHidingsFold = if world.isOnCycle(call) || !routes.keysPassedBySeveralDeclarations.isDisjoint(with: ownKeys) {
			world.fillReentryHidings(ofFillsOf: call, enclosingKeys: enclosingKeys, pathLabels: receivedLabels, work: &work)
		} else {
			.hidings([:])
		}
		switch fold {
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
		let boundFromCallersArgument = judged.map { judgedFill in
			judgedFill.fill.hole.uncarriedDeclarations.indices.filter { judgedFill.fill.hole.uncarriedDeclarations[$0].isBoundFromCallersArgument }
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
		// A deferred parameter's field a fill binds as a `LazilyInstantiated` memo, whose label its tree reads inside a
		// `@Sendable` function, it binds by value instead (`ScopeGenerator.fillDeferredLabelsReadInsideSendableFunction`, which
		// the tree finds on the pass before), so the routes that hand it a plain memo are judged as the tree judges them
		// (`sendableWrapperReadBesidePlainMemo`). Only a fill whose tree reads a `SendableLazilyInstantiated` of the caller's
		// can be judged otherwise for it, so no other fill is walked, or declined.
		var deferredLabelsBoundByValueByKey = [String: Set<String>]()
		for judgedFill in judged where deferredLabelsBoundByValueByKey[judgedFill.fill.key] == nil && judgedFill.reads.reads.contains(where: \.readsSendableLazilyInstantiated) {
			let (_, boundFields) = ScopeGeneratorUnderConstruction.boundFill(judgedFill.fill, readsDeferredFieldsFromStruct: judgedFill.fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
			let nonSendableMemoLabels = Set(boundFields.filter { $0.deferral == .deferred(isSendable: false) }.map(\.property.label))
			guard !nonSendableMemoLabels.isEmpty else { continue }
			guard let node = fillNodeByKey[judgedFill.fill.key] else { return .declined(.fillWithoutNode) }
			guard let labelsRead = labelsReadInsideSendableFunction(among: nonSendableMemoLabels, beneath: node, in: world, work: &work) else { return .declined(.fillBindingPlainMemoHoldsCycleOrFill) }
			deferredLabelsBoundByValueByKey[judgedFill.fill.key] = labelsRead
		}
		var placeFieldLabelsBoundByFillKey = [String: [String]]()
		let judgements = droppedSets.map { dropped in
			zip(judged, dropped).map { judgedFill, droppedIndices in
				var fill = judgedFill.fill
				for index in droppedIndices.reversed() {
					fill.hole.uncarriedDeclarations.remove(at: index)
				}
				let (boundFill, boundFields) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: deferredLabelsBoundByValueByKey[fill.key] ?? [])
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
						memoOriginsByLabel: boundFill.memoOriginsByLabel,
						plainMemoRoutesOfSendableWrapperReads: boundFill.plainMemoRoutesOfSendableWrapperReads,
						bindsMemoServingWrapperRead: { property in
							bindsMemo(servingWrapperRead: property, among: boundFields, readBy: reads)
						},
						reads: { reads },
						judgementReads: judgedFill.judgementReads,
					),
					// A public mock's call re-entered inside its fills hands its level functions what the re-entering call reads of
					// its own scope, so only the called mocks' copies of the place hide anything, as the tree judges it.
					hidden: hidden,
				)
			}
		}
		return .judgements(.init(judgements: judgements, hidings: hidings, placeFieldLabelsBoundByFillKey: placeFieldLabelsBoundByFillKey))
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

	/// Each call's fills as its generator makes them with no memo left out, and what they declare for their trees
	/// (`declaredByFills(of:callFills:in:)`), made once per call of one answer: every call's fill tree that holds a call
	/// reads what it declares, and the call's own judgement reads its fills, so a call nested k deep was made again at
	/// each of the k calls around it.
	private struct DeclaredByFillsMemo {
		private var callFillsByCall = [DeclarationID: ScopeGeneratorUnderConstruction.CallFills]()
		private var declaredByCall = [DeclarationID: [DeclarationID: Set<Property>]]()

		/// The fills `call` passes, as its generator makes them with no memo left out.
		mutating func plainCallFills(of call: DeclarationID, in world: TypeFactsGraph) -> ScopeGeneratorUnderConstruction.CallFills {
			if let callFills = callFillsByCall[call] {
				return callFills
			} else {
				let scope = world.scope(of: call)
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
					madeDispatchers: world.callDispatchers(ofCall: call),
					log: &log,
				)
				callFillsByCall[call] = callFills
				return callFills
			}
		}

		/// What each fill `call` passes declares for its tree, or `nil` where the world holds no one node for a fill,
		/// which ends the answer.
		mutating func of(_ call: DeclarationID, in world: TypeFactsGraph) -> [DeclarationID: Set<Property>]? {
			if let declared = declaredByCall[call] {
				return declared
			} else {
				let declared = FillFindingsFromFacts.declaredByFills(of: call, callFills: plainCallFills(of: call, in: world), in: world)
				declaredByCall[call] = declared
				return declared
			}
		}
	}

	/// What each fill `call`, a call in the tree of another call's fill, passes declares for its own tree, by the fill's
	/// node: the forms of the fields it binds and the property it builds (`ScopeGenerator.fieldForms(of:boundLabels:)`,
	/// `propertiesBeingBuilt(byFillOf:)`), as the fill's generator declares them; `nil` where the world holds no one node
	/// for a fill.
	private static func declaredByFills(of call: DeclarationID, callFills: ScopeGeneratorUnderConstruction.CallFills, in world: TypeFactsGraph) -> [DeclarationID: Set<Property>]? {
		let scope = world.scope(of: call)
		guard let fillNodeByKey = fillNodesByKey(of: call, in: world) else { return nil }
		var declaredByNode = [DeclarationID: Set<Property>]()
		for (fill, _, _) in callFills.fills {
			guard let node = fillNodeByKey[fill.key] else { return nil }
			let (boundFill, _) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
			declaredByNode[node] = ScopeGenerator.fieldForms(of: boundFill.fields, boundLabels: boundFill.boundLabels).union(ScopeGenerator.propertiesBeingBuilt(byFillOf: boundFill.hole))
		}
		return declaredByNode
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

	/// What the judge reads of the tree of a fill, or why the world does not make it.
	private enum FillReads {
		case reads(DependencyTreeGenerator.FillTreeReads, judgementReads: (Bool) -> DependencyTreeGenerator.FillTreeReads)
		case declined(Decline)
	}

	/// What the judge reads of the tree of the fill whose node is `fill`: the fill's own tree (`JudgedFill.reads`), whose
	/// scopes that build a declaration of the path to `hole`'s place close a cycle there and build nothing, and the tree
	/// its case is judged by (`JudgedFill.judgementReads`), built with none of them closing where the fill's code is
	/// generated (`ScopeGenerator.fillJudgementTree`), with its open scopes where asked.
	private static func fillReads(
		beneath fill: DeclarationID,
		filling hole: SeamSignature.Hole,
		emitsCode: Bool,
		labelsBuiltOnRoutes: Set<String>,
		reenteringKeys: Set<String>,
		declaredByFills: inout DeclaredByFillsMemo,
		in world: TypeFactsGraph,
		work: inout Int,
	) -> FillReads {
		// The declarations of the path, as cycle validation sees them, each with the type it is built for.
		var pathDeclarationByIdentity = [ScopeGenerator.BuiltDeclaration: ScopeGenerator.BuiltDeclaration]()
		for (property, concreteType) in zip(hole.fillPropertyStack, hole.fillConcreteTypeStack) {
			let identity = ScopeGenerator.BuiltDeclaration(property: property.asValidatedForDependencyCycles, concreteType: concreteType)
			if pathDeclarationByIdentity[identity] == nil {
				pathDeclarationByIdentity[identity] = ScopeGenerator.BuiltDeclaration(property: property, concreteType: concreteType)
			}
		}
		// A scope beneath the fill closes a cycle on the path where it builds a declaration of it, as cycle validation sees
		// it, for the path's type (`ScopeRecord`'s `closesCycleOnFillPath`); a call place closes on nothing.
		func closedOnDeclaration(of declaration: DeclarationID, building property: Property) -> ScopeGenerator.BuiltDeclaration? {
			let scope = world.scope(of: declaration)
			guard !scope.isCallPlace else { return nil }
			return pathDeclarationByIdentity[ScopeGenerator.BuiltDeclaration(property: property.asValidatedForDependencyCycles, concreteType: scope.instantiable.concreteInstantiable)]
		}
		let own: TreeReads
		switch treeReads(beneath: fill, closedOnDeclaration: pathDeclarationByIdentity.isEmpty ? { _, _ in nil } : closedOnDeclaration, labelsBuiltOnRoutes: labelsBuiltOnRoutes, reenteringKeys: reenteringKeys, declaredByFills: &declaredByFills, in: world, work: &work) {
		case let .reads(made):
			own = made
		case let .declined(decline):
			return .declined(decline)
		}
		let judged: TreeReads
		if emitsCode, own.closesCycleOnPath {
			// The tree that builds the closers holds what the one that prunes them holds, and more of it, so it declines only
			// where a cycle or a call's fill beneath a closer meets a scope a route builds.
			guard case let .reads(made) = treeReads(beneath: fill, closedOnDeclaration: { _, _ in nil }, labelsBuiltOnRoutes: labelsBuiltOnRoutes, reenteringKeys: reenteringKeys, declaredByFills: &declaredByFills, in: world, work: &work) else { return .declined(.fillOfRouteBuiltScopeHoldsCycleOrFill) }
			judged = made
		} else {
			judged = own
		}
		// Only a `SendableLazilyInstantiated` read beside a plain memo names the first reader of an instance
		// (`sendableWrapperReadBesidePlainMemo`), found only where that finding is reported.
		let findsFirstReader = { (instance: Property) in firstReader(of: instance, beneath: fill, reenteringKeys: reenteringKeys, in: world) }
		let reads = DependencyTreeGenerator.FillTreeReads(reads: own.reads, openScopes: [], findsFirstReader: findsFirstReader)
		let judgementReads = DependencyTreeGenerator.FillTreeReads(reads: judged.reads, openScopes: [], findsFirstReader: findsFirstReader)
		let judgementReadsWithOpenScopes = DependencyTreeGenerator.FillTreeReads(reads: judged.reads, openScopes: judged.openScopes, findsFirstReader: findsFirstReader)
		return .reads(reads, judgementReads: { $0 ? judgementReadsWithOpenScopes : judgementReads })
	}

	/// The receive of `instance`, or of a wrapper of it, that the declarations beneath `fill` declare first in source order,
	/// as `DependencyTreeGenerator.FillTreeReads` finds it in the fill's generator tree. Each declaration is visited once.
	private static func firstReader(of instance: Property, beneath fill: DeclarationID, reenteringKeys: Set<String>, in world: TypeFactsGraph) -> DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.InstanceReader? {
		var readers = [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.InstanceReader]()
		var pending = [fill]
		var visited: Set<DeclarationID> = [fill]
		while let declaration = pending.popLast() {
			let instantiable = world.scope(of: declaration).instantiable
			for dependency in instantiable.dependencies {
				let receivedProperty: Property? = switch dependency.source {
				case .received:
					dependency.property
				case let .aliased(fulfillingProperty, _, _):
					fulfillingProperty
				case .instantiated, .forwarded:
					nil
				}
				if let receivedProperty, receivedProperty.asUnwrappedProperty == instance {
					readers.append(.init(property: receivedProperty, type: instantiable.concreteInstantiable, declarationLocation: dependency.declarationLocation))
				}
			}
			for child in edgesBuilt(from: declaration, reenteringKeys: reenteringKeys, in: world) where visited.insert(child).inserted {
				pending.append(child)
			}
		}
		return readers.min { [$0.declarationLocation].lexicographicallyPrecedes([$1.declarationLocation], by: Dependency.DeclarationLocation.precedesInSourceOrder) }
	}

	/// The labels among `labels` the tree of the fill whose node is `fill` reads inside a `@Sendable` function, or hands a
	/// seam call that takes them `@Sendable`, where no declaration beneath the fill hides them, as
	/// `ScopeGenerator.labelsReadInsideSendableFunction(among:)` reads them of the fill's generator tree: the fill's own
	/// function is not one of those functions. `nil` where a declaration beneath the fill is on a cycle of the world, whose
	/// closers the tree reads nothing of, or where a call beneath it has a fill, which the walk does not enter yet. For each
	/// label, each declaration is visited at most twice, inside a `@Sendable` function and outside one, and no further than
	/// a declaration that declares the label, so the work grows with the labels times the declarations beneath the fill.
	private static func labelsReadInsideSendableFunction(among labels: Set<String>, beneath fill: DeclarationID, in world: TypeFactsGraph, work: inout Int) -> Set<String>? {
		var labelsRead = Set<String>()
		for label in labels.sorted() {
			var pending = [(declaration: fill, insideSendableFunction: NodeRecords.buildsInSendableFunction(fill, in: world))]
			var visitedInsideSendableFunction = Set<DeclarationID>()
			var visitedOutsideSendableFunction = Set<DeclarationID>()
			while let (declaration, insideSendableFunction) = pending.popLast() {
				guard insideSendableFunction ? visitedInsideSendableFunction.insert(declaration).inserted : visitedOutsideSendableFunction.insert(declaration).inserted else { continue }
				work += 1
				// A fill of a call beneath the fill is not followed yet: the world declines the root.
				guard !world.isOnCycle(declaration), world.fillIndices(ofEdgesIn: world.edges(from: declaration).indices).isEmpty else { return nil }
				let scope = world.scope(of: declaration)
				let instantiable = scope.instantiable
				let providedLabels = Set(scope.propertiesToDeclare.union(instantiable.forwardedReceivableProperties).map(\.label))
				// A seam's call reads what it passes where the call is, and a parameter it takes `@Sendable` inside a `@Sendable`
				// autoclosure.
				var readsLabel = scope.seamCall?.parameters.contains { $0.property.label == label && (insideSendableFunction || $0.deferral == .deferred(isSendable: true)) } ?? false
				if insideSendableFunction {
					for dependency in instantiable.dependencies {
						if case .received = dependency.source {
							readsLabel = readsLabel || dependency.property.label == label
						} else if case let .aliased(fulfillingProperty, _, _) = dependency.source {
							// An alias that keeps its fulfilling property's label is not in scope where that property is read.
							readsLabel = readsLabel || fulfillingProperty.label == label && (fulfillingProperty.label == dependency.property.label || !providedLabels.contains(label))
						}
					}
				}
				if readsLabel {
					labelsRead.insert(label)
					break
				}
				guard !providedLabels.contains(label) else { continue }
				for target in world.edges(from: declaration) {
					pending.append((target, insideSendableFunction || NodeRecords.buildsInSendableFunction(target, in: world)))
				}
			}
		}
		return labelsRead
	}

	/// The reads of one tree of a fill, its open scopes, and whether a scope of it closes a cycle on the path to the place.
	private struct TreeReads {
		let reads: [DependencyTreeGenerator.FillTreeReads.Read]
		let openScopes: [DependencyTreeGenerator.FillTreeReads.OpenScope]
		let closesCycleOnPath: Bool
	}

	/// The reads of one tree of a fill, or why the world does not make them.
	private enum TreeReadsOrDecline {
		case reads(TreeReads)
		case declined(Decline)
	}

	/// The reads of the tree of the fill whose node is `fill`, as `FillTreeReads.init(walking:recordsOpenScopes:)` reads
	/// them of the fill's generator tree, each receive once per set of scopes above it that some route of the call's
	/// places may build (a label of `labelsBuiltOnRoutes`), however many paths of the tree reach its type: a receive of a
	/// property is read outside the fill where some path from the fill's node to its type crosses no declaration that
	/// provides the property. A scope `closedOnDeclaration` names closes a cycle on the path to the fill's place: the tree
	/// reads it as a closer and builds nothing beneath it. The declarations beneath the fill are visited once to list the
	/// properties their types receive, and once more per such property, from the fill's node down to each declaration
	/// that provides it, carrying the sets of route-built scopes above, so the work grows with the declarations beneath
	/// the fill times the properties they receive times those sets, never with the paths. The readers are in the order a
	/// walk of the declarations first meets their types, each type before the types it builds, a type's receives in
	/// declaration order.
	///
	/// A call the tree holds is a scope like any other, whose leaf receives what the call passes on. Its read names no
	/// call that passes it (`PassingCall`): only the finding of a call that re-enters the seam prints one
	/// (`fieldOfReenteringPlace`) or reads one (`SeamTreeReceives.add`'s `calledSeam`), and the world declines a root that
	/// holds such a call. A fill a call passes is no scope of its own: its tree is this tree's, beneath what the fill
	/// declares (`declaredByFills(of:callFills:in:)`), which no path into the fill's node crosses without.
	///
	/// A cycle of the world beneath the fill closes where it re-enters the one scope of it the fill's paths enter first,
	/// as cycle validation closes it on the scope above that it repeats. Where route-built scopes are beneath the fill, the
	/// world declines a cycle entered at two scopes, and a scope it reaches both inside and outside a call's fill; and
	/// wherever the fill closes a cycle on its path, a call's fill, whose closers are its own fill's to judge.
	private static func treeReads(
		beneath fill: DeclarationID,
		closedOnDeclaration: (DeclarationID, Property) -> ScopeGenerator.BuiltDeclaration?,
		labelsBuiltOnRoutes: Set<String>,
		reenteringKeys: Set<String>,
		declaredByFills: inout DeclaredByFillsMemo,
		in world: TypeFactsGraph,
		work: inout Int,
	) -> TreeReadsOrDecline {
		typealias FillAncestor = DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.FillAncestor
		func type(of declaration: DeclarationID) -> TypeDescription {
			world.scope(of: declaration).instantiable.concreteInstantiable
		}
		func declarationLocation(of property: Property, declaredBy source: DeclarationID) -> Dependency.DeclarationLocation? {
			world.scope(of: source).instantiable.dependencies.first { $0.property == property }?.declarationLocation
		}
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
		// The declarations beneath the fill that build a scope, in the order a walk first meets them, each with the scopes
		// that declare it, with what each fill of a call among them declares, the scopes that close a cycle on the path,
		// each with the scope that first declares it, and the declaration of the scope that builds each, which every walk to
		// it meets first: each builds one type, since the world keys a declaration by the type that declares it.
		var scopes = [DeclarationID]()
		var sourcesByScope = [DeclarationID: [DeclarationID]]()
		var declaredByFillNode = [DeclarationID: Set<Property>]()
		var closers = [(property: Property, source: DeclarationID, closedOn: ScopeGenerator.BuiltDeclaration)]()
		var parentByScope = [DeclarationID: DeclarationID]()
		var pending = [fill]
		var visited: Set = [fill]
		while let declaration = pending.popLast() {
			work += 1
			guard isScope(declaration, in: world) else { continue }
			scopes.append(declaration)
			let targets = built(from: declaration)
			if world.edges(from: declaration).contains(where: { world.construction(of: $0) == .fill }) {
				guard let declaredByNode = declaredByFills.of(declaration, in: world) else { return .declined(.fillWithoutNode) }
				work += declaredByNode.count
				for (node, declared) in declaredByNode where targets.contains(node) {
					// One node two calls fill is one declaration of the world beneath both fills: a receive there leaves the
					// fills wherever one of them declares no form it reads, so the node holds what every fill declares.
					declaredByFillNode[node] = declaredByFillNode[node].map { $0.intersection(declared) } ?? declared
				}
			}
			for target in targets.reversed() {
				if isScope(target, in: world), let property = world.property(of: target), let closedOn = closedOnDeclaration(target, property) {
					if visited.insert(target).inserted {
						closers.append((property, declaration, closedOn))
					}
					continue
				}
				if isScope(target, in: world) {
					sourcesByScope[target, default: []].append(declaration)
				}
				if visited.insert(target).inserted {
					parentByScope[target] = declaration
					pending.append(target)
				}
			}
		}
		closers.reverse()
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
		// The scopes a route of the call's places may build, by the index of their declaration: only those can be scopes a
		// route closes a cycle at (`closingAtSomeRoute` of `caseJudgement`).
		var ancestorIndexByIdentity = [ScopeGenerator.BuiltDeclaration: Int]()
		var ancestors = [FillAncestor]()
		var ancestorIndexByScope = [DeclarationID: Int]()
		for scope in scopes {
			guard let property = world.property(of: scope), scope == fill || labelsBuiltOnRoutes.contains(property.label) else { continue }
			let builtType = type(of: scope)
			let identity = ScopeGenerator.BuiltDeclaration(property: property, concreteType: builtType)
			if let index = ancestorIndexByIdentity[identity] {
				ancestorIndexByScope[scope] = index
			} else {
				ancestorIndexByIdentity[identity] = ancestors.count
				ancestorIndexByScope[scope] = ancestors.count
				ancestors.append(FillAncestor(property: property, builtType: builtType))
			}
		}
		// The fill's own scope is the first ancestor of every scope beneath it; a set holds the others.
		let fillAncestorIndex = ancestorIndexByScope[fill]
		let tracksRouteBuiltScopes = ancestorIndexByScope.keys.contains { $0 != fill }
		guard declaredByFillNode.isEmpty || closers.isEmpty else { return .declined(.fillOfRouteBuiltScopeHoldsCycleOrFill) }
		// The scopes inside a fill a call beneath the fill passes: the tree walks on into such a fill for receives, but records
		// no open scope there, whose closers are that fill's to judge (`FillTreeReads.init(walking:recordsOpenScopes:)`). A
		// scope the tree reaches both inside and outside such a fill is one declaration of the world for two of the tree's.
		var scopesInsideFills = Set<DeclarationID>()
		if tracksRouteBuiltScopes, !declaredByFillNode.isEmpty {
			var outside: Set = [fill]
			var toVisit = [fill]
			while let declaration = toVisit.popLast() {
				work += 1
				for target in built(from: declaration) where providedByScope[target] != nil && declaredByFillNode[target] == nil && outside.insert(target).inserted {
					toVisit.append(target)
				}
			}
			toVisit = Array(declaredByFillNode.keys)
			scopesInsideFills = Set(toVisit)
			while let declaration = toVisit.popLast() {
				work += 1
				for target in built(from: declaration) where providedByScope[target] != nil && scopesInsideFills.insert(target).inserted {
					toVisit.append(target)
				}
			}
			guard scopesInsideFills.isDisjoint(with: outside) else { return .declined(.fillOfRouteBuiltScopeHoldsCycleOrFill) }
		}
		// The scopes that re-enter a cycle of the world beneath the fill, by the scope they re-enter, and the scopes in an
		// order where each comes after every scope that declares it but those.
		var closingSourcesByScope = [DeclarationID: Set<DeclarationID>]()
		var topologicalScopes = scopes
		if tracksRouteBuiltScopes {
			for component in stronglyConnectedComponents(of: scopes, sourcesByScope: sourcesByScope, built: built, work: &work) {
				let members = Set(component)
				guard members.count > 1 || component.contains(where: { sourcesByScope[$0]?.contains($0) == true }) else { continue }
				let entries = component.filter { member in
					member == fill || (sourcesByScope[member] ?? []).contains { !members.contains($0) }
				}
				guard entries.count == 1, let entry = entries.first else { return .declined(.fillOfRouteBuiltScopeHoldsCycleOrFill) }
				closingSourcesByScope[entry] = Set((sourcesByScope[entry] ?? []).filter(members.contains))
			}
			var remainingSources = [DeclarationID: Int]()
			for (scope, sources) in sourcesByScope {
				remainingSources[scope] = sources.count { !(closingSourcesByScope[scope]?.contains($0) ?? false) }
			}
			var order = [DeclarationID]()
			var ready = [fill]
			while let scope = ready.popLast() {
				work += 1
				order.append(scope)
				for target in built(from: scope) where providedByScope[target] != nil && !(closingSourcesByScope[target]?.contains(scope) ?? false) {
					remainingSources[target, default: 0] -= 1
					if remainingSources[target] == 0 {
						ready.append(target)
					}
				}
			}
			guard order.count == scopes.count else { return .declined(.fillOfRouteBuiltScopeHoldsCycleOrFill) }
			topologicalScopes = order
		}
		/// Whether the tree builds `target` beneath `source`, where `source` builds a scope.
		func builds(_ target: DeclarationID, beneath source: DeclarationID) -> Bool {
			providedByScope[target] != nil && !(closingSourcesByScope[target]?.contains(source) ?? false)
		}
		func fillAncestors(of set: [Int]) -> [FillAncestor] {
			(fillAncestorIndex.map { [ancestors[$0]] } ?? []) + set.filter { $0 != fillAncestorIndex }.map { ancestors[$0] }
		}
		/// The sets of route-built scopes above each scope reached from the fill's node through scopes `passesOn` lets pass
		/// into the scopes `enters` lets in, each set sorted and holding the scope's own.
		func routeBuiltScopesAbove(passingOnFrom passesOn: (DeclarationID) -> Bool, into enters: (DeclarationID) -> Bool) -> [DeclarationID: Set<[Int]>] {
			var setsByScope: [DeclarationID: Set<[Int]>] = [fill: [fillAncestorIndex.map { [$0] } ?? []]]
			for scope in topologicalScopes {
				work += 1
				guard let sets = setsByScope[scope], passesOn(scope) else { continue }
				for target in built(from: scope) where builds(target, beneath: scope) && enters(target) {
					work += sets.count
					for set in sets {
						let withTarget = if let index = ancestorIndexByScope[target], !set.contains(index) {
							(set + [index]).sorted()
						} else {
							set
						}
						setsByScope[target, default: []].insert(withTarget)
					}
				}
			}
			return setsByScope
		}
		// The scopes each received property reaches from the fill's node with no declaration that provides it above them,
		// with the sets above them, and those among them that provide it, whose own alias of it reads their own.
		var reachedByProperty = [Property: (above: [DeclarationID: Set<[Int]>], providing: Set<DeclarationID>)]()
		for receive in receives where reachedByProperty[receive.property] == nil {
			let property = receive.property
			guard !tracksRouteBuiltScopes else {
				// A fill's node is entered only beneath what the fill declares.
				let above = routeBuiltScopesAbove(passingOnFrom: { !provides($0, property) }, into: { !holds(declaredByFillNode[$0], property) })
				reachedByProperty[property] = (above, Set(above.keys.filter { provides($0, property) }))
				continue
			}
			var reached: [DeclarationID: Set<[Int]>] = [fill: [[]]]
			var providing = Set<DeclarationID>()
			var toVisit = [fill]
			while let declaration = toVisit.popLast() {
				work += 1
				guard !provides(declaration, property) else {
					providing.insert(declaration)
					continue
				}
				// A fill's node is entered only beneath what the fill declares.
				for target in built(from: declaration) where providedByScope[target] != nil && !holds(declaredByFillNode[target], property) && reached.updateValue([[]], forKey: target) == nil {
					toVisit.append(target)
				}
			}
			reachedByProperty[property] = (reached, providing)
		}
		var reads = [DependencyTreeGenerator.FillTreeReads.Read]()
		for receive in receives {
			guard let reached = reachedByProperty[receive.property], let sets = reached.above[receive.scope], !(receive.isAlias && reached.providing.contains(receive.scope)) else { continue }
			for set in sets.sorted(by: { $0.lexicographicallyPrecedes($1) }) {
				reads.append(.receive(.init(
					property: receive.property,
					readerType: type(of: receive.scope),
					declarationLocation: receive.dependency.declarationLocation,
					onlyIfAvailable: receive.onlyIfAvailable,
					passingCall: receive.passingCall,
					fillAncestors: fillAncestors(of: set),
				)))
			}
		}
		// A scope declared by the fill's own is beneath one scope of the fill; any other, beneath more.
		func ancestorsAbove(declaredBy source: DeclarationID, set: [Int]) -> [FillAncestor] {
			guard source != fill, let property = world.property(of: source) else { return fillAncestors(of: set) }
			return fillAncestors(of: set) + [FillAncestor(property: property, builtType: type(of: source))]
		}
		for (property, source, closedOn) in closers {
			reads.append(.closer(.init(
				property: property,
				closingType: type(of: source),
				declarationLocation: declarationLocation(of: property, declaredBy: source),
				fillAncestors: ancestorsAbove(declaredBy: source, set: []),
				closedOnDeclaration: closedOn,
			)))
		}
		// No route closes a cycle at an open scope where no route builds a scope beneath the fill.
		var openScopes = [DependencyTreeGenerator.FillTreeReads.OpenScope]()
		if tracksRouteBuiltScopes {
			let setsByScope = routeBuiltScopesAbove(passingOnFrom: { _ in true }, into: { _ in true })
			// Every scope but the fill's own is a dependency of the scope that declares it, so it has a property.
			for (scope, property) in scopes.compactMap({ scope in world.property(of: scope).map { (scope, $0) } }) where scope != fill && !scopesInsideFills.contains(scope) {
				for source in sourcesByScope[scope] ?? [] where builds(scope, beneath: source) {
					for set in (setsByScope[source] ?? []).sorted(by: { $0.lexicographicallyPrecedes($1) }) {
						openScopes.append(.init(
							property: property,
							builtType: type(of: scope),
							closingType: type(of: source),
							declarationLocation: declarationLocation(of: property, declaredBy: source),
							fillAncestors: ancestorsAbove(declaredBy: source, set: set),
						))
					}
				}
			}
		}
		return .reads(TreeReads(reads: reads, openScopes: openScopes, closesCycleOnPath: !closers.isEmpty))
	}

	/// The strongly connected components of the scopes beneath a fill (`scopes`, each declared by `sourcesByScope`), each
	/// in the order Tarjan's walk closes it: every scope once, every edge once.
	private static func stronglyConnectedComponents(of scopes: [DeclarationID], sourcesByScope: [DeclarationID: [DeclarationID]], built: (DeclarationID) -> [DeclarationID], work: inout Int) -> [[DeclarationID]] {
		var indexByScope = [DeclarationID: Int]()
		var lowLinkByScope = [DeclarationID: Int]()
		var onStack = Set<DeclarationID>()
		var stack = [DeclarationID]()
		var components = [[DeclarationID]]()
		for root in scopes where indexByScope[root] == nil {
			var frames = [(scope: root, targets: built(root).filter { sourcesByScope[$0] != nil }[...])]
			indexByScope[root] = indexByScope.count
			lowLinkByScope[root] = indexByScope[root]
			stack.append(root)
			onStack.insert(root)
			while let frame = frames.last {
				work += 1
				if let target = frame.targets.first {
					frames[frames.count - 1].targets = frame.targets.dropFirst()
					if indexByScope[target] == nil {
						indexByScope[target] = indexByScope.count
						lowLinkByScope[target] = indexByScope[target]
						stack.append(target)
						onStack.insert(target)
						frames.append((target, built(target).filter { sourcesByScope[$0] != nil }[...]))
					} else if onStack.contains(target), let targetIndex = indexByScope[target], let lowLink = lowLinkByScope[frame.scope] {
						lowLinkByScope[frame.scope] = min(lowLink, targetIndex)
					}
					continue
				}
				frames.removeLast()
				if let parent = frames.last, let parentLowLink = lowLinkByScope[parent.scope], let lowLink = lowLinkByScope[frame.scope] {
					lowLinkByScope[parent.scope] = min(parentLowLink, lowLink)
				}
				guard lowLinkByScope[frame.scope] == indexByScope[frame.scope] else { continue }
				var component = [DeclarationID]()
				while let member = stack.popLast() {
					onStack.remove(member)
					component.append(member)
					if member == frame.scope {
						break
					}
				}
				components.append(component)
			}
		}
		return components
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

	/// `observer`, read only where a test binds observers (`TestObservation`).
	static var boundObserver: TaskLocalFunction<@Sendable (FillFindingsComparison) -> Void>? {
		TestObservation.bindsObservers ? observer : nil
	}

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
				facts: comparesFindings ? facts : [],
				declined: comparesFindings ? declined : nil,
				factsWork: comparesFindings ? factsWork : 0,
				treeReentryHidings: DependencyTreeGenerator.projectedFillReentryHidings(inTreeRootedAt: tree),
				factsReentryHidings: world.projectedFillReentryHidings,
			))
		}
	}
}

extension DependencyTreeGenerator.FillTreeReads.Read {
	/// Whether the read is a receive of a `SendableLazilyInstantiated`.
	fileprivate var readsSendableLazilyInstantiated: Bool {
		if case let .receive(receive) = self { receive.property.propertyType == .sendableLazilyInstantiated } else { false }
	}
}
