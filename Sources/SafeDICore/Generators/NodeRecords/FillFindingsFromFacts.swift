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
/// place of its generator tree.
///
/// The one judge of a call's fills (`DependencyTreeGenerator.caseJudgement`) is handed values made of the world: what
/// each fill binds, from the call's record (`ScopeGeneratorUnderConstruction.callFills`), and what its tree reads, from
/// the declarations beneath the fill's node (`treeReads(beneath:closedOnByIdentity:reenteringKeys:declaredByFills:in:work:)`),
/// each visited once however many paths reach it, and once per set of the scopes above it that a route builds.
enum FillFindingsFromFacts {
	/// What a root's world answers of its fills' findings.
	enum Answer {
		/// The findings, as the tree's check reports them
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
		case fillOfRouteBuiltScopeHoldsCycle = "a fill that builds a scope of its place’s path holds a cycle"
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
	/// each route repeats (`DependencyTreeGenerator.FillFindingsMerge`). In a world whose calls each make their own fills
	/// (`FillJudgeWorld.makesFillsAtEveryCall`) each call is judged once, inside the fills that enclose it on every way to it
	/// (`FillsEnclosingOnEveryWay`).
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
		var declaredByFills = DeclaredByFillsMemo()
		return switch judged(in: world, from: [startingCall ?? world.rootDeclaration], callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, routes: &routes, declaredByFills: &declaredByFills) {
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

		/// `recorded`, what each of a module's roots reports, `nil` for a root without findings, with each cycle a fill closes
		/// named by the shortest way to its place (`FillFinding.namingShortestWay(readFrom:)`), before they are merged with other
		/// roots'. The findings of all the roots are named in one source order, so which of many are searched never follows
		/// the roots' names. A mock root's findings keep the way the library's file tells
		/// (`DependencyTreeGenerator.fillErrors(ofMockRoots:besides:compilesGeneratedMocks:recordFacts:)`), since a mock also
		/// builds what the library's types receive, which `placeWays` doesn't read.
		static func namingShortestWays(in recorded: [Recorded?], readFrom placeWays: SeamPlaceWays) -> [Recorded?] {
			var closedWays = DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.ClosedWays(placeWays: placeWays)
			var namedByRoot = recorded.map { _ in [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding]() }
			let findings = recorded.enumerated().flatMap { root, recorded in (recorded?.findings ?? []).map { (root: root, finding: $0) } }
			for (root, finding) in DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.inSourceOrder(findings) {
				namedByRoot[root].append(finding.namingShortestWay(readFrom: &closedWays))
			}
			return zip(recorded, namedByRoot).map { recorded, findings in
				recorded.map { Recorded(findings: findings, seamTreeReceives: $0.seamTreeReceives) }
			}
		}

		/// These findings of one mock root's fills, named alike: a mock root's error stands alone, though `closedWays` holds
		/// what the module's other mock roots found. As they are where the mocks' calls fill no place (`closedWays` is `nil`).
		func namingShortestWays(readFrom closedWays: inout DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.ClosedWays?) -> Recorded {
			guard var ways = closedWays else { return self }
			// Moved out and back, so that what it holds isn't copied.
			closedWays = nil
			defer { closedWays = ways }
			ways.countSearchesAnew()
			return Recorded(
				findings: findings.sorted { $0.precedesInSourceOrder($1) }.map { $0.namingShortestWay(readFrom: &ways) },
				seamTreeReceives: seamTreeReceives,
			)
		}
	}

	/// The findings of `world`'s fills, where the world answers every finding its root's tree would report and finds one:
	/// `nil` where it declines, finds none, or its fills' trees read what the world does not make, or the judge finds a
	/// finding of a kind it does not answer, so that only the tree can say what is reported;
	/// and `nil` where an erased instantiator of the world may not forward the properties of the type it builds, whose
	/// error the tree's build throws before any fill is judged (`ErasedInstantiatorForwardedPropertiesMismatchError`),
	/// checked seeing through no other module. A fill's place is not read: the root's walk threw its error, seeing through
	/// its hole's modules, before its records were made (`DependencyTreeGenerator.erasedInstantiatorForwardedPropertiesMismatchAtHole`).
	static func reportedInPlaceOfTree(in world: TypeFactsGraph, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, declaredTypeNames: DeclaredTypeNames) -> Recorded? {
		switch report(in: world, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, declaredTypeNames: declaredTypeNames) {
		case let .findings(recorded):
			recorded
		case .declined:
			nil
		}
	}

	/// What a run reports of a world's fills.
	enum Report {
		/// The findings, or `nil` where the world finds none, or an erased instantiator whose error is thrown first.
		case findings(Recorded?)
		/// The world declines to judge its fills.
		case declined
	}

	/// The report of `world`'s fills (`reportedInPlaceOfTree(in:callerModule:compilesGeneratedMocks:declaredTypeNames:)`),
	/// telling a world that finds nothing from one that declines, in one judgement.
	static func report(in world: TypeFactsGraph, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, declaredTypeNames: DeclaredTypeNames) -> Report {
		guard unforwardingErasedInstantiators(in: world, declaredTypeNames: declaredTypeNames).isEmpty else { return .findings(nil) }
		var routes: Routes?
		var declaredByFills = DeclaredByFillsMemo()
		var declines = false
		let recorded = recorded(ofEach: [[world.rootDeclaration]], waysNamedIn: &declaredByFills) { starts, declaredByFills in
			guard case let .judged(judged) = judged(in: world, from: starts, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, routes: &routes, declaredByFills: &declaredByFills) else {
				declines = true
				return nil
			}
			return judged.findings.isEmpty ? nil : Recorded(findings: judged.findings, seamTreeReceives: judged.seamTreeReceives)
		}
		return declines ? .declined : .findings(recorded.compactMap(\.self).first)
	}

	/// What `judge` records of each of `groups`, roots that are judged as one, with the way beneath the fill of the first
	/// cycles in source order named whole (`DeclaredByFillsMemo.namedWays`). Which those are is known once every group is
	/// judged, so a run whose errors leave types out judges its groups once more. The work grows with the groups times the
	/// fills' trees they share, in a run that fails alone.
	private static func recorded(ofEach groups: [[DeclarationID]], waysNamedIn declaredByFills: inout DeclaredByFillsMemo, judge: ([DeclarationID], inout DeclaredByFillsMemo) -> Recorded?) -> [Recorded?] {
		let recorded = groups.map { judge($0, &declaredByFills) }
		let findings = DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.inSourceOrder(recorded.flatMap { $0?.findings ?? [] }.filter { WayEnds(shortenedIn: $0) != nil })
		for case let ends? in findings.lazy.map(WayEnds.init(shortenedIn:)) where declaredByFills.namedWays.count < SeamPlaceWays.mostSearchedClosedWays {
			declaredByFills.namedWays.insert(ends)
		}
		return declaredByFills.namedWays.isEmpty ? recorded : groups.map { judge($0, &declaredByFills) }
	}

	/// A type that fills a place, and the declaration in its tree that closes a cycle: what the way beneath the fill that an
	/// error names leads from and to.
	private struct WayEnds: Hashable {
		init(fillType: TypeDescription, closingType: TypeDescription, closingProperty: Property) {
			self.fillType = fillType
			self.closingType = closingType
			self.closingProperty = closingProperty
		}

		/// The ends of the way `finding` names with types left out, or `nil` where it names a whole way or none.
		init?(shortenedIn finding: DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding) {
			guard case let .closesCycleInSeamTree(closingProperty, closingType, _, fillAncestors, _, _, _) = finding.kind,
			      fillAncestors.contains(where: { $0.unnamedTypesAboveCount > 0 }),
			      let fill = fillAncestors.first
			else { return nil }
			self.init(fillType: fill.builtType, closingType: closingType, closingProperty: closingProperty)
		}

		let fillType: TypeDescription
		let closingType: TypeDescription
		let closingProperty: Property
	}

	/// The findings of the fills of each of `roots`, the roots of a module written from its facts, judged from the module's
	/// one world, in their order: as `reportedInPlaceOfTree(in:callerModule:compilesGeneratedMocks:declaredTypeNames:)` judges each from a world
	/// of its own, and `nil` for a root without findings. The module's world declines none: it holds a node for each fill,
	/// and its calls make their own fills (`FillJudgeWorld.makesFillsAtEveryCall`), so no fill waits for the facts of a
	/// loop. The routes and
	/// what each call's fills declare are made once for the module, so a call several roots reach is made once.
	/// Where no root has findings the declarations the roots reach are walked once for all of them; a run that reports
	/// findings walks each root's again, to tell whose they are. A root that reaches an erased instantiator that may not forward the
	/// properties of the type it builds has no findings, as its own world finds none.
	static func reportedInPlaceOfTrees(ofRoots roots: [DeclarationID], in world: ModuleFillJudgeWorld, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, declaredTypeNames: DeclaredTypeNames) -> [Recorded?] {
		let reachingUnforwardedErasure = declarations(reaching: unforwardingErasedInstantiators(in: world, declaredTypeNames: declaredTypeNames), in: world)
		var routes: Routes?
		var declaredByFills = DeclaredByFillsMemo()
		func judgement(from starts: [DeclarationID], extent: JudgementExtent, declaredByFills: inout DeclaredByFillsMemo) -> Recorded? {
			guard case let .judged(judged) = judged(in: world, from: starts, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, extent: extent, routes: &routes, declaredByFills: &declaredByFills) else { return nil }
			GenerationWork.record(judged.work, by: .readingFillTrees)
			return judged.findings.isEmpty ? nil : Recorded(findings: judged.findings, seamTreeReceives: judged.seamTreeReceives)
		}
		// Several roots are judged as one first, which reads what they share once: a fill some root makes is judged there, so
		// where nothing is found no root has findings. Only a run that reports findings asks which root each is of.
		let judgedRoots = roots.filter { !reachingUnforwardedErasure.contains($0) }
		guard judgedRoots.count == 1 || judgement(from: judgedRoots, extent: .firstFinding, declaredByFills: &declaredByFills) != nil else { return roots.map { _ in nil } }
		return recorded(ofEach: roots.map { [$0] }, waysNamedIn: &declaredByFills) { roots, declaredByFills in
			reachingUnforwardedErasure.isDisjoint(with: roots) ? judgement(from: roots, extent: .everyFinding, declaredByFills: &declaredByFills) : nil
		}
	}

	/// Which fills of `roots` are errors, judged as one, and one reason for each: of every case the first label with a finding
	/// alone, where `reportedInPlaceOfTrees(ofRoots:in:callerModule:compilesGeneratedMocks:declaredTypeNames:)` finds every
	/// label of every root. It is asked first, since most errors it finds go away with the places left `nil` for them
	/// (`PlacesLeftNil`), and an app can hide as many labels from each fill as it has values.
	///
	/// Where `readsFillsMadeAgain` is `false`, a fill is judged without what the fills that calls inside it make again receive of
	/// the values its place leaves out (`FillTrees.reads(_:addingLeftOutReadsBeneath:filling:declaredByFills:in:work:)`).
	static func refusedFills(ofRoots roots: [DeclarationID], in world: ModuleFillJudgeWorld, readsFillsMadeAgain: Bool, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, declaredTypeNames: DeclaredTypeNames) -> Recorded? {
		let reachingUnforwardedErasure = declarations(reaching: unforwardingErasedInstantiators(in: world, declaredTypeNames: declaredTypeNames), in: world)
		var routes: Routes?
		var declaredByFills = DeclaredByFillsMemo(readsFillsMadeAgain: readsFillsMadeAgain)
		return recorded(ofEach: [roots.filter { !reachingUnforwardedErasure.contains($0) }], waysNamedIn: &declaredByFills) { starts, declaredByFills in
			guard case let .judged(judged) = judged(in: world, from: starts, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, extent: .firstFindingOfEachCase, routes: &routes, declaredByFills: &declaredByFills) else { return nil }
			GenerationWork.record(judged.work, by: .readingFillTrees)
			return judged.findings.isEmpty ? nil : Recorded(findings: judged.findings, seamTreeReceives: judged.seamTreeReceives)
		}.compactMap(\.self).first
	}

	/// Whether the fills of each of `roots` have a finding, in their order: which roots
	/// `reportedInPlaceOfTrees(ofRoots:in:callerModule:compilesGeneratedMocks:declaredTypeNames:)` answers findings for. The
	/// roots are judged as one, and one walk up from the calls with findings tells whose they are, so the work grows with
	/// what the roots reach and never with the roots times what they share. No finding is merged with another, so a module
	/// whose roots share fills with many findings takes no longer to ask.
	static func haveFindings(roots: [DeclarationID], in world: ModuleFillJudgeWorld, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, declaredTypeNames: DeclaredTypeNames) -> [Bool] {
		let reachingUnforwardedErasure = declarations(reaching: unforwardingErasedInstantiators(in: world, declaredTypeNames: declaredTypeNames), in: world)
		var routes: Routes?
		var declaredByFills = DeclaredByFillsMemo()
		guard case let .judged(judged) = judged(in: world, from: roots.filter { !reachingUnforwardedErasure.contains($0) }, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, extent: .callsWithFindings, routes: &routes, declaredByFills: &declaredByFills) else { return roots.map { _ in false } }
		GenerationWork.record(judged.work, by: .readingFillTrees)
		let reachingFindings = declarations(reaching: judged.callsWithFindings, in: world)
		return roots.map { !reachingUnforwardedErasure.contains($0) && reachingFindings.contains($0) }
	}

	/// The findings of the fills of all of `roots`, judged from the module's one world as one, and which of the roots have
	/// none, by their positions: for a caller that reports the findings of every root as one error, and so asks of a root
	/// only whether it has any. A root has the findings of each call it reaches, which one walk up from the calls with
	/// findings tells for all of them, so the work grows with the declarations the roots reach and never with the roots times
	/// those. As in `reportedInPlaceOfTrees(ofRoots:in:callerModule:compilesGeneratedMocks:declaredTypeNames:)`, a root that reaches an erased
	/// instantiator that may not forward the properties of the type it builds has none.
	static func reportedTogether(ofRoots roots: [DeclarationID], in world: ModuleFillJudgeWorld, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, declaredTypeNames: DeclaredTypeNames) -> (recorded: Recorded?, positionsOfRootsWithoutFindings: [Int]) {
		let reachingUnforwardedErasure = declarations(reaching: unforwardingErasedInstantiators(in: world, declaredTypeNames: declaredTypeNames), in: world)
		var routes: Routes?
		var declaredByFills = DeclaredByFillsMemo()
		var callsWithFindings = [DeclarationID]()
		let recorded = recorded(ofEach: [roots.filter { !reachingUnforwardedErasure.contains($0) }], waysNamedIn: &declaredByFills) { starts, declaredByFills in
			guard case let .judged(judged) = judged(in: world, from: starts, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, routes: &routes, declaredByFills: &declaredByFills) else { return nil }
			GenerationWork.record(judged.work, by: .readingFillTrees)
			callsWithFindings = judged.callsWithFindings
			return judged.findings.isEmpty ? nil : Recorded(findings: judged.findings, seamTreeReceives: judged.seamTreeReceives)
		}.compactMap(\.self).first
		let reachingFindings = declarations(reaching: callsWithFindings, in: world)
		return (recorded, roots.indices.filter { reachingUnforwardedErasure.contains(roots[$0]) || !reachingFindings.contains(roots[$0]) })
	}

	/// The declarations of `world` from which one of `targets` is reached, those included, found by one walk up from them.
	private static func declarations(reaching targets: [DeclarationID], in world: ModuleFillJudgeWorld) -> Set<DeclarationID> {
		var reaching = Set<DeclarationID>()
		var pending = targets
		while let declaration = pending.popLast() {
			guard reaching.insert(declaration).inserted else { continue }
			pending.append(contentsOf: world.parentDeclarations(of: declaration))
		}
		return reaching
	}

	/// The erased instantiators of `world` but its fills that may not forward the properties of the type each builds,
	/// checked seeing through no other module, in declaration order.
	private static func unforwardingErasedInstantiators(in world: some FillJudgeWorld, declaredTypeNames: DeclaredTypeNames) -> [DeclarationID] {
		var found = [DeclarationID]()
		for declaration in 0..<DeclarationID(world.declarationCount) where world.construction(of: declaration) != .fill {
			switch world.kind(of: declaration) {
			case .erasedInstantiator, .sendableErasedInstantiator:
				if let property = world.property(of: declaration),
				   property.firstGenericMatchesForwardedProperties(of: world.scope(of: declaration).instantiable, declaringModuleNames: [], declaredTypeNames: declaredTypeNames)
				{
					continue
				} else {
					found.append(declaration)
				}
			case .constant, .instantiator, .sendableInstantiator, .lazy, .sendableLazy, .alias, .hole:
				break
			}
		}
		return found
	}

	/// The findings of a root's fills as the world judges them, before what the fills' trees receive of a seam's
	/// parameters completes them, or why the world declines.
	private enum Judgement {
		struct Judged {
			let findings: [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding]
			let seamTreeReceives: DependencyTreeGenerator.SeamTreeReceives
			/// The calls whose fills the findings are of, some more than once.
			let callsWithFindings: [DeclarationID]
			let work: Int
		}

		case judged(Judged)
		case declined(Decline)
	}

	/// A declaration with the keys of the fills of the calls enclosing it, and what the fills of public mock calls
	/// enclosing it hide from the fills of public mock calls nested in them, of each label no scope between declares
	/// (`inheritedCalledCopyDeclarations` in the tree's `fillFindings(inTreesRootedAt:…)`): a public mock call nested in
	/// a fill of an enclosing one hands its fills what they read of the caller's scope from that enclosing fill's.
	private struct JudgeVisit: Equatable {
		let declaration: DeclarationID
		let enclosingKeys: EnclosingFillKeys
		let inheritedCalledCopyDeclarations: [String: [SeamSignature.Hole.UncarriedDeclaration]]
	}

	/// What a judgement is asked for.
	private enum JudgementExtent {
		/// Every finding, merged as the tree's check merges a root's.
		case everyFinding
		/// Of every case the first label with a finding alone, merged alike.
		case firstFindingOfEachCase
		/// Whether there is a finding: the walk ends at the first.
		case firstFinding
		/// The calls whose fills have a finding (`Judgement.Judged.callsWithFindings`): each is left at its first, and no
		/// finding is kept.
		case callsWithFindings
	}

	private static func judged(in world: some FillJudgeWorld, from starts: [DeclarationID], callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, extent: JudgementExtent = .everyFinding, routes: inout Routes?, declaredByFills: inout DeclaredByFillsMemo) -> Judgement {
		var merge = DependencyTreeGenerator.FillFindingsMerge()
		var seamTreeReceives = DependencyTreeGenerator.SeamTreeReceives()
		var callsWithFindings = [DeclarationID]()
		var work = 0
		// The visits made, by declaration: a declaration is nearly always visited once, so a visit is compared with the few
		// of its own declaration rather than hashed, which hashes every key and label it carries.
		var visitsByDeclaration = [DeclarationID: [JudgeVisit]]()
		let fillsOnEveryWay = world.makesFillsAtEveryCall ? FillsEnclosingOnEveryWay(from: starts, in: world, work: &work) : nil
		// The keys that enclose `declaration`, which `keys` are where each way to it is judged apart.
		func keysEnclosing(_ declaration: DeclarationID, orOnThisWay keys: EnclosingFillKeys) -> EnclosingFillKeys {
			fillsOnEveryWay.map { EnclosingFillKeys(onEveryWay: ($0, declaration)) } ?? keys
		}
		var visits = starts.reversed().map { JudgeVisit(declaration: $0, enclosingKeys: keysEnclosing($0, orOnThisWay: EnclosingFillKeys()), inheritedCalledCopyDeclarations: [:]) }
		visitLoop: while let visit = visits.popLast() {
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
			var children = [JudgeVisit]()
			for child in world.edges(from: call).dropLast(fillEdges.count) where !world.isLeaf(child) {
				children.append(JudgeVisit(declaration: child, enclosingKeys: keysEnclosing(child, orOnThisWay: enclosingKeys), inheritedCalledCopyDeclarations: inherited))
			}
			let ownFillEdges = fillEdges.filter { !enclosingKeys.contains($0) }
			guard !ownFillEdges.isEmpty else {
				visits.append(contentsOf: children.reversed())
				continue
			}
			var madeRoutes = routes ?? Routes(world: world)
			routes = nil
			defer { routes = madeRoutes }
			let madeFills: JudgedFills.Made
			switch judgedFills(of: call, enclosingKeys: enclosingKeys, inheritedCalledCopyDeclarations: inherited, routes: &madeRoutes, declaredByFills: &declaredByFills, in: world, work: &work) {
			case let .judgements(made):
				madeFills = made
			case let .declined(decline):
				return .declined(decline)
			}
			let judgements = madeFills.judgements
			// A fill of a public mock call passes on to the calls in its tree what it is hidden, the labels already inherited
			// first, less the fields it binds of its place's.
			let keysInsideCall = enclosingKeys.inside(fillEdges)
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
				children.append(JudgeVisit(declaration: fillEdge.target, enclosingKeys: keysEnclosing(fillEdge.target, orOnThisWay: keysInsideCall), inheritedCalledCopyDeclarations: childInherited))
			}
			visits.append(contentsOf: children.reversed())
			let scope = world.scope(of: call)
			for entries in judgements {
				var labelsReceivedBySite = [SeamSignature.Hole.Site: Set<String>]()
				for entry in entries where labelsReceivedBySite[entry.hole.site] == nil {
					// The world's fills always make their trees' reads (`judgedFills(of:enclosingKeys:…)`), so a fill without them receives nothing.
					let receivedLabels = entry.fill.reads()?.receivedLabels ?? []
					// One fill fills every place of its case.
					for site in [entry.hole.site] + entry.hole.sitesOfOtherPlaces {
						labelsReceivedBySite[site] = receivedLabels
					}
				}
				let placeBuilt = { (fillKey: String) in
					fillEdges.first { $0.key == fillKey }.flatMap { firstPlaceBuilt(inFillAt: $0.target, enclosingKeys: keysInsideCall, in: world) }
				}
				for finding in findingsOfCasesNestedByType(filledBy: scope, passing: world.holeArguments(of: call), entries: entries, labelsReceivedBySite: labelsReceivedBySite, firstPlaceBuilt: placeBuilt, callerModule: callerModule) {
					callsWithFindings.append(call)
					switch extent {
					case .everyFinding, .firstFindingOfEachCase:
						merge.record(finding)
					case .firstFinding:
						return .judged(.init(findings: [finding], seamTreeReceives: seamTreeReceives, callsWithFindings: callsWithFindings, work: work))
					case .callsWithFindings:
						continue visitLoop
					}
				}
				let receivedLabels = labelsReceivedBySite
				let onlyFirstOfEachCase = switch extent {
				case .everyFinding: false
				case .firstFindingOfEachCase, .firstFinding, .callsWithFindings: true
				}
				let judgedCall = DependencyTreeGenerator.JudgedCall(calledBuilders: scope.calledBuilders, isPublicMockCall: isPublicMockCall, labelsReceivedByFillJudgingPlace: { receivedLabels[$0] })
				for finding in DependencyTreeGenerator.caseJudgement(of: entries, call: judgedCall, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks, onlyFirstOfEachCase: onlyFirstOfEachCase, seamTreeReceives: &seamTreeReceives) {
					// The judge finds no `placeInsideFillOfCaseOfBothRootEnums`, which only the findings of cases nested by type find.
					callsWithFindings.append(call)
					switch extent {
					case .everyFinding, .firstFindingOfEachCase:
						merge.record(finding)
					case .firstFinding:
						return .judged(.init(findings: [finding], seamTreeReceives: seamTreeReceives, callsWithFindings: callsWithFindings, work: work))
					case .callsWithFindings:
						continue visitLoop
					}
				}
			}
		}
		// Completed by no receives, which leaves each finding as it was recorded.
		return .judged(.init(findings: merge.findings(completedBy: DependencyTreeGenerator.SeamTreeReceives()), seamTreeReceives: seamTreeReceives, callsWithFindings: callsWithFindings, work: work))
	}

	/// What the judgement of a world's filled calls reads of its routes, made once per world.
	struct Routes {
		init(world: some FillJudgeWorld) {
			callers = world.makeCallerRoutes()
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

		/// What each call's caller binds (`FillJudgeWorld.makeCallerRoutes()`).
		var callers: FillJudgeCallerRoutes
		/// The keys of the fills more than one declaration of the world passes: the only fills a call other than the one that
		/// declares them can re-enter.
		let keysPassedBySeveralDeclarations: Set<String>
		/// Whether node records refuse the filled calls answered beneath each call, by that call
		/// (`FillFindingFacts.refuses(_:call:in:routes:)`): every call inside the fills of an outermost call is answered
		/// beneath that one call, whose answer covers the whole chain beneath it, so it is made once.
		var refusesBeneathCall = [DeclarationID: Bool]()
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
	private static func judgedFills(of call: DeclarationID, enclosingKeys: EnclosingFillKeys, inheritedCalledCopyDeclarations: [String: [SeamSignature.Hole.UncarriedDeclaration]], routes: inout Routes, declaredByFills: inout DeclaredByFillsMemo, in world: some FillJudgeWorld, work: inout Int) -> JudgedFills {
		let scope = world.scope(of: call)
		let holeArguments = world.holeArguments(of: call)
		guard let fillNodeByKey = fillNodesByKey(of: call, in: world) else { return .declined(.fillWithoutNode) }
		// The fills a call inside these fills passes by name, which re-enters them and builds none of their trees again.
		let fillEdges = world.reentryFillEdges(of: call)
		let reenteredKeys = enclosingKeys.inside(fillEdges)
		// What each fill's tree reads beneath its node, read once for every place whose path the tree closes no cycle on.
		var fillTrees = FillTrees()
		func readsOfFill(_ fill: ScopeGeneratorUnderConstruction.Fill, beneath node: DeclarationID) -> FillReads {
			fillTrees.reads(beneath: node, filling: fill.hole, reenteringKeys: reenteredKeys, declaredByFills: &declaredByFills, in: world, work: &work)
		}
		// What each fill's own tree receives from above it, or `nil` where the world does not make its reads.
		func receivedProperties(of fill: ScopeGeneratorUnderConstruction.Fill, beneath node: DeclarationID) -> Set<Property>? {
			guard case let .reads(fillTreeReads) = readsOfFill(fill, beneath: node) else { return nil }
			return fillTreeReads.receivedProperties
		}
		let madeDispatchers = world.callDispatchers(ofCall: call)
		func callFills(leavingOut labelsReadOnlyAsPlaceField: [String: Set<String>], readingSendableWrapper sendableWrapperReads: [String: [String: Property]]) -> ScopeGeneratorUnderConstruction.CallFills {
			ScopeGeneratorUnderConstruction.callFills(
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
		var judged = [(fill: ScopeGeneratorUnderConstruction.Fill, filled: Instantiable, reads: DependencyTreeGenerator.FillTreeReads)]()
		var receivedLabels = Set<String>()
		var treesRead = Set<Int>()
		for (fill, _, _) in madeFills.fills {
			guard let node = fillNodeByKey[fill.key] else { return .declined(.fillWithoutNode) }
			switch readsOfFill(fill, beneath: node) {
			case let .reads(readsOutsideReenteredFills):
				let reads = fillTrees.reads(readsOutsideReenteredFills, addingLeftOutReadsBeneath: node, filling: fill.hole, byCallTaking: scope.calledBuilders, declaredByFills: &declaredByFills, in: world, work: &work)
				if treesRead.insert(reads.number).inserted {
					receivedLabels.formUnion(reads.receivedLabels)
				}
				judged.append((fill, world.scope(of: node).instantiable, reads))
			case let .declined(decline):
				return .declined(decline)
			}
		}
		// The judge reads what the calls inside the fills hide of the labels the fills' trees receive alone
		// (`DependencyTreeGenerator.caseJudgement`), so the declarations on the paths to them are folded for those labels.
		let hidings: [String: DependencyTreeGenerator.FillReentryHidings]
		// A call no other declaration passes an own fill of, and off every cycle, is re-entered by no call inside its fills,
		// which then hide nothing: the fold, which walks every state beneath the fills, finds none.
		let ownKeys = Set(fillEdges.filter { !enclosingKeys.contains($0) }.map(\.key))
		let fold: TypeFactsGraph.ReentryHidingsFold = if world.isOnCycle(call) || !routes.keysPassedBySeveralDeclarations.isDisjoint(with: ownKeys) {
			world.reentryHidings(ofFillsOf: call, enclosingKeys: enclosingKeys.listed, pathLabels: receivedLabels, ownKeys: ownKeys, declarationsInsideFills: fillTrees.callsPassingFills, work: &work)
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
			/// The declarations of each fill's place that `binds` finds bound, by their indices.
			func dropped(where binds: (Property) -> Bool) -> [[Int]] {
				zip(judged, boundFromCallersArgument).map { judgedFill, indices in
					indices.filter { index in
						work += 1
						return binds(judgedFill.fill.hole.uncarriedDeclarations[index].property)
					}
				}
			}
			switch routes.callers {
			case let .ofEachVariant(callerSources, variantsByDeclaration):
				droppedSets = []
				for variant in variantsByDeclaration[call] ?? [] {
					let dropped = dropped { callerSources.binds($0, whereCallDeclaresFills: call, variant: variant) }
					if !droppedSets.contains(dropped) {
						droppedSets.append(dropped)
					}
				}
			case var .ofEveryRoot(bindings):
				// The bindings are written in place, so nothing else may hold them.
				routes.callers = .ofEveryRoot(ModuleCallerBindings())
				var bindingWork = 0
				droppedSets = [dropped { bindings.bind($0, whereCallDeclaresFills: call, in: world, work: &bindingWork) }]
				work += bindingWork
				routes.callers = .ofEveryRoot(bindings)
			}
		}
		// A deferred parameter's field a fill binds as a `LazilyInstantiated` memo, whose label its tree reads inside a
		// `@Sendable` function, it binds by value instead (`ScopeGenerator.fillDeferredLabelsReadInsideSendableFunction`, which
		// the tree finds on the pass before), so the routes that hand it a plain memo are judged as the tree judges them
		// (`sendableWrapperReadBesidePlainMemo`), and a read of the plain memo's own wrapper finds no memo, as the tree finds
		// none (`declarationHiddenByField`). Only a fill whose tree reads a `SendableLazilyInstantiated` of the caller's, or the
		// `LazilyInstantiated` of a plain memo it binds, can be judged otherwise for it, so no other fill is walked, or declined.
		// By the fill's index in `judged`: each way to a place can hand the fill other memos.
		var deferredLabelsBoundByValueByIndex = [Int: Set<String>]()
		var labelsReadInsideSendableFunctionByNode = [DeclarationID: [Set<String>: Set<String>]]()
		for (index, judgedFill) in judged.enumerated() where judgedFill.reads.receivedProperties.contains(where: \.isLazilyInstantiatedWrapper) {
			let (_, boundFields) = ScopeGeneratorUnderConstruction.boundFill(judgedFill.fill, readsDeferredFieldsFromStruct: judgedFill.fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
			let nonSendableMemoLabels = Set(boundFields.filter { $0.deferral == .deferred(isSendable: false) }.map(\.property.label))
			guard !nonSendableMemoLabels.isEmpty,
			      judgedFill.reads.receivesSendableLazilyInstantiatedOrLazilyInstantiated(labeledAmong: nonSendableMemoLabels)
			else { continue }
			guard let node = fillNodeByKey[judgedFill.fill.key] else { return .declined(.fillWithoutNode) }
			// Places that hand the fill a plain memo of the same labels share the walk.
			guard let labelsRead = labelsReadInsideSendableFunctionByNode[node]?[nonSendableMemoLabels] ?? labelsReadInsideSendableFunction(among: nonSendableMemoLabels, beneath: node, declaredByFills: &declaredByFills, in: world, work: &work) else { return .declined(.fillBindingPlainMemoHoldsCycleOrFill) }
			labelsReadInsideSendableFunctionByNode[node, default: [:]][nonSendableMemoLabels] = labelsRead
			deferredLabelsBoundByValueByIndex[index] = labelsRead
		}
		var placeFieldLabelsBoundByFillKey = [String: [String]]()
		let judgements = droppedSets.map { dropped in
			zip(judged, dropped).enumerated().map { judgedIndex, judgedFillAndDroppedIndices in
				let (judgedFill, droppedIndices) = judgedFillAndDroppedIndices
				var fill = judgedFill.fill
				for index in droppedIndices.reversed() {
					fill.hole.uncarriedDeclarations.remove(at: index)
				}
				let (boundFill, boundFields) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: deferredLabelsBoundByValueByIndex[judgedIndex] ?? [])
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
						filledType: judgedFill.filled.concreteInstantiable,
						declarationLocation: judgedFill.filled.declarationLocation,
						emitsCode: fill.emitsCode,
						fields: boundFill.fields,
						boundFields: boundFields,
						memoOriginsByLabel: boundFill.memoOriginsByLabel,
						plainMemoRoutesOfSendableWrapperReads: boundFill.plainMemoRoutesOfSendableWrapperReads,
						bindsMemoServingWrapperRead: { property in
							bindsMemo(servingWrapperRead: property, among: boundFields, readBy: reads)
						},
						reads: { reads },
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
				&& reads.receivedProperties.contains(field.property)
		}
	}

	/// The node of each fill `call` passes, by the key of the place it fills, as `FillFacts.of(call:in:levelsOfCallingTree:)`
	/// finds it, or `nil` where two declarations fill places of one key.
	private static func fillNodesByKey(of call: DeclarationID, in world: some FillJudgeWorld) -> [String: DeclarationID]? {
		let holeArguments = world.holeArguments(of: call)
		let edges = world.edges(from: call)
		var fillNodeByKey = [String: DeclarationID]()
		for index in world.fillIndices(ofEdgesIn: edges.indices) {
			let worldFill = world.filledEdge(index)
			// Neither subscript can trap: the world makes a fill of each `.fill` among this call's `holeArguments`, recording its
			// index there as `holeIndex` (`TypeFactsGraph`), and `fillIndices(ofEdgesIn:)` returns only fills whose edge is
			// among `edges`.
			// Both builders of a public mock can lead to one place, whose two fills have one key and are one declaration of the world.
			let node = edges[Int(worldFill.edge)]
			guard case let .fill(hole, _, _) = holeArguments[Int(worldFill.holeIndex)], [nil, node].contains(fillNodeByKey.updateValue(node, forKey: ScopeGenerator.fillKey(of: hole))) else { return nil }
		}
		return fillNodeByKey
	}

	/// The declarations `declaration` builds in the tree of a fill, without the fills it passes whose keys are among
	/// `reenteringKeys`: a call that passes such a fill re-enters it by name, which builds none of its tree again.
	private static func edgesBuilt(from declaration: DeclarationID, reenteringKeys: EnclosingFillKeys, in world: some FillJudgeWorld) -> [DeclarationID] {
		let edges = world.edges(from: declaration)
		// The fill edges are last (`TypeFactsGraph.reentryFillEdges(of:)`), one fill of the world each.
		let fillCount = world.fillIndices(ofEdgesIn: edges.indices).count
		guard fillCount > 0 else { return Array(edges) }
		return Array(edges.dropLast(fillCount)) + world.reentryFillEdges(of: declaration).filter { !reenteringKeys.contains($0) }.map(\.target)
	}

	/// Each call's fills as its generator makes them with no memo left out, and what they declare for their trees
	/// (`declaredByFills(of:callFills:in:)`), made once per call of one answer: every call's fill tree that holds a call
	/// reads what it declares, and the call's own judgement reads its fills, so a call nested k deep was made again at
	/// each of the k calls around it.
	private struct DeclaredByFillsMemo {
		init(readsFillsMadeAgain: Bool = true) {
			self.readsFillsMadeAgain = readsFillsMadeAgain
		}

		/// Whether a fill is judged for what the fills that calls inside it make again receive of the values its place leaves out.
		let readsFillsMadeAgain: Bool

		private var callFillsByCall = [DeclarationID: ScopeGeneratorUnderConstruction.CallFills]()
		private var declaredByCall = [DeclarationID: [DeclarationID: Set<Property>]]()

		/// The fills `call` passes, as its generator makes them with no memo left out.
		mutating func plainCallFills(of call: DeclarationID, in world: some FillJudgeWorld) -> ScopeGeneratorUnderConstruction.CallFills {
			if let callFills = callFillsByCall[call] {
				return callFills
			} else {
				let scope = world.scope(of: call)
				let callFills = ScopeGeneratorUnderConstruction.callFills(
					of: scope,
					holeArguments: world.holeArguments(of: call),
					callPath: [],
					enclosingFills: [:],
					enclosingFillNames: .init([]),
					enclosingCarriedInnerScopes: [:],
					seamHoles: SeamHoles(),
					childNearestDeclarations: NearestDeclarations(),
					fillLabelsReadOnlyAsPlaceField: [:],
					fillSendableWrapperReads: [:],
					madeDispatchers: world.callDispatchers(ofCall: call),
				)
				callFillsByCall[call] = callFills
				return callFills
			}
		}

		/// What each fill `call` passes declares for its tree, or `nil` where the world holds no one node for a fill,
		/// which ends the answer.
		mutating func of(_ call: DeclarationID, in world: some FillJudgeWorld) -> [DeclarationID: Set<Property>]? {
			if let declared = declaredByCall[call] {
				return declared
			} else {
				let declared = FillFindingsFromFacts.declaredByFills(of: call, callFills: plainCallFills(of: call, in: world), in: world)
				declaredByCall[call] = declared
				return declared
			}
		}

		/// The places of a call's library type that a caller reaches along its levels, by their cases' names.
		private struct PlacesReached {
			/// Those that some way reaches past a level that hands the value.
			var bound = Set<String>()
			/// Those that some way reaches without such a level.
			var unbound = Set<String>()
		}

		/// A level that some way reaches, and whether a level before it hands the value.
		private struct WayToLevel: Hashable {
			let level: SeamSignature.ScopeEnum.Key
			let isBound: Bool
		}

		private struct PlacesReachedKey: Hashable {
			let call: DeclarationID
			let holeType: SeamSignature.HoleType
			let property: Property
		}

		private var placesReachedByKey = [PlacesReachedKey: PlacesReached]()

		/// The places of `key.holeType` that the levels of `key.call`'s library type lead to, each level looked at once for the
		/// ways that hand `key.property` and once for those that don't.
		private mutating func placesReached(_ key: PlacesReachedKey, in world: some FillJudgeWorld) -> PlacesReached {
			if let reached = placesReachedByKey[key] {
				return reached
			} else {
				var reached = PlacesReached()
				if let calledBuilders = world.scope(of: key.call).calledBuilders {
					var pending = calledBuilders.builders.map(\.enumKey).filter { $0.holeType == key.holeType }.map { WayToLevel(level: $0, isBound: false) }
					var visited = Set<WayToLevel>()
					while let way = pending.popLast() {
						guard visited.insert(way).inserted, let level = calledBuilders.enumsByKey[way.level] else { continue }
						GenerationWork.record(1 + level.cases.count, by: .findingReadsOfValuesPlacesLeaveOut)
						for enumCase in level.cases {
							let isBound = way.isBound || enumCase.values?.fields.contains { holds([$0.property], key.property) } == true
							if let heldKey = SeamSignature.ScopeEnum.heldKey(of: enumCase) {
								pending.append(WayToLevel(level: heldKey, isBound: isBound))
							} else if isBound {
								reached.bound.insert(enumCase.name)
							} else {
								reached.unbound.insert(enumCase.name)
							}
						}
					}
				}
				placesReachedByKey[key] = reached
				return reached
			}
		}

		/// Whether the library type that `call` builds hands `property` to each place that `fill` fills, on every way to it: a
		/// value that a type on the way is forwarded, say, which is no field of the place.
		private mutating func isBoundOnTheWay(toFill fill: DeclarationID, ofCall call: DeclarationID, _ property: Property, in world: some FillJudgeWorld) -> Bool {
			guard let fillNodeByKey = fillNodesByKey(of: call, in: world) else { return false }
			var isBound = false
			for case let .fill(hole, _, _) in world.holeArguments(of: call) where fillNodeByKey[ScopeGenerator.fillKey(of: hole)] == fill {
				guard let place = hole.enumPlace else { return false }
				let reached = placesReached(PlacesReachedKey(call: call, holeType: hole.holeType, property: property), in: world)
				guard reached.bound.contains(place.caseName), !reached.unbound.contains(place.caseName) else { return false }
				isBound = true
			}
			return isBound
		}

		/// The declarations of the world that receive a property, by its label.
		private var receiversByLabel: [String: [Property: [DeclarationID]]]?
		private var declarationsReadingByProperty = [Property: Set<DeclarationID>]()

		private var providedByDeclaration = [DeclarationID: Set<Property>]()

		private mutating func providedProperties(of declaration: DeclarationID, in world: some FillJudgeWorld) -> Set<Property> {
			if let provided = providedByDeclaration[declaration] {
				return provided
			} else {
				let provided = FillFindingsFromFacts.providedProperties(for: declaration, in: world)
				providedByDeclaration[declaration] = provided
				return provided
			}
		}

		private mutating func receivers(labeled label: String, in world: some FillJudgeWorld) -> [Property: [DeclarationID]] {
			if let receiversByLabel {
				return receiversByLabel[label, default: [:]]
			} else {
				var receivers = [String: [Property: [DeclarationID]]]()
				for declaration in 0..<DeclarationID(world.declarationCount) where isScope(declaration, in: world) {
					let dependencies = world.scope(of: declaration).instantiable.dependencies
					GenerationWork.record(1 + dependencies.count, by: .findingReadsOfValuesPlacesLeaveOut)
					for dependency in dependencies {
						switch dependency.source {
						case .received:
							receivers[dependency.property.label, default: [:]][dependency.property, default: []].append(declaration)
						case let .aliased(fulfillingProperty, _, _):
							// An alias of a property that its own type provides reads that one.
							if !holds(providedProperties(of: declaration, in: world), fulfillingProperty) {
								receivers[fulfillingProperty.label, default: [:]][fulfillingProperty, default: []].append(declaration)
							}
						case .instantiated, .forwarded:
							continue
						}
					}
				}
				receiversByLabel = receivers
				return receivers[label, default: [:]]
			}
		}

		/// The properties labeled `label` that types of the world receive.
		mutating func propertiesReceived(labeled label: String, in world: some FillJudgeWorld) -> [Property] {
			Array(receivers(labeled: label, in: world).keys)
		}

		/// Whether a type beneath `fill` receives `property` from above it, on some way that crosses no declaration that
		/// provides it, through the fills of every call on the way. Found once per property for the whole world, back from the
		/// types that receive it, so the work grows with the world's edges times the properties places leave out.
		mutating func reads(_ property: Property, beneath fill: DeclarationID, in world: some FillJudgeWorld) -> Bool {
			if let reading = declarationsReadingByProperty[property] {
				return reading.contains(fill)
			} else {
				var pending = receivers(labeled: property.label, in: world)[property, default: []]
				var reading = Set(pending)
				while let declaration = pending.popLast() {
					let parents = world.parentDeclarations(of: declaration)
					GenerationWork.record(1 + parents.count, by: .findingReadsOfValuesPlacesLeaveOut)
					for parent in parents {
						guard !reading.contains(parent), !holds(providedProperties(of: parent, in: world), property) else { continue }
						if world.construction(of: declaration) == .fill, let declared = of(parent, in: world)?[declaration] {
							guard !holds(declared, property), !isBoundOnTheWay(toFill: declaration, ofCall: parent, property, in: world) else { continue }
						}
						reading.insert(parent)
						pending.append(parent)
					}
				}
				declarationsReadingByProperty[property] = reading
				return reading.contains(fill)
			}
		}

		/// The ways beneath a fill that errors name whole, the first `SeamPlaceWays.mostSearchedClosedWays` in source order. Of
		/// every other an error names the ends, and says that types between them are left out.
		var namedWays = Set<WayEnds>()
	}

	/// What each fill `call`, a call in the tree of another call's fill, passes declares for its own tree, by the fill's
	/// node: the forms of the fields it binds and the property it builds (`ScopeGenerator.fieldForms(of:boundLabels:)`,
	/// `propertiesBeingBuilt(byFillOf:)`), as the fill's generator declares them; `nil` where the world holds no one node
	/// for a fill. Where each call makes its own fills (`FillJudgeWorld.makesFillsAtEveryCall`), a label a fill of a public
	/// mock's call takes from the caller's scope (`callerReadLabels`) is a read of what is above the call, and no declaration.
	private static func declaredByFills(of call: DeclarationID, callFills: ScopeGeneratorUnderConstruction.CallFills, in world: some FillJudgeWorld) -> [DeclarationID: Set<Property>]? {
		let scope = world.scope(of: call)
		guard let fillNodeByKey = fillNodesByKey(of: call, in: world) else { return nil }
		var declaredByNode = [DeclarationID: Set<Property>]()
		for (fill, _, _) in callFills.fills {
			guard let node = fillNodeByKey[fill.key] else { return nil }
			// The fill that generates the case's code declares what every way hands it.
			guard declaredByNode[node] == nil else { continue }
			var fill = fill
			if world.makesFillsAtEveryCall, scope.publicMockCall != nil {
				fill.fields.removeAll { fill.callerReadLabels.contains($0.property.label) }
			}
			let (boundFill, _) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
			declaredByNode[node] = ScopeGenerator.fieldForms(of: boundFill.fields, boundLabels: boundFill.boundLabels).union(ScopeGenerator.propertiesBeingBuilt(byFillOf: boundFill.hole))
		}
		return declaredByNode
	}

	/// Whether `declaration` builds a scope: no alias and no hole, which its scope declares and which builds none.
	private static func isScope(_ declaration: DeclarationID, in world: some FillJudgeWorld) -> Bool {
		switch world.kind(of: declaration) {
		case .alias, .hole:
			false
		case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
			true
		}
	}

	/// What the judge reads of the tree of a fill, or why the world does not make it.
	private enum FillReads {
		case reads(DependencyTreeGenerator.FillTreeReads)
		case declined(Decline)
	}

	/// The trees of one call's fills, each read once for every place that reads it alike.
	///
	/// A place's own path changes its fill's tree only where a scope beneath the fill builds a declaration of the path: it
	/// closes a cycle there and builds nothing. So the tree is read once with nothing closing, for every place whose path
	/// holds nothing the tree builds, and once more for each set of declarations the tree closes on, each of which is a
	/// finding of its place (`closesCycleInSeamTree`), so only a build that fails reads more than one tree of a fill. What a place adds is a look at each declaration of its path.
	///
	/// The trees are held for the judgement of one call and let go with it: of each fill of the call, what its tree receives
	/// and builds. A call inside a fill reads its own fills' trees again, so the work grows with the declarations times the
	/// calls around each, and the memory with the declarations beneath the one call.
	private struct FillTrees {
		private struct ClosingTree: Hashable {
			let fill: DeclarationID
			let closedOnByIdentity: [ScopeGenerator.BuiltDeclaration: ScopeGenerator.BuiltDeclaration]
		}

		/// A tree, by its number, with the properties that fills taken again beneath it receive of what its place leaves out.
		private struct WidenedTree: Hashable {
			let number: Int
			let properties: Set<Property>
		}

		private struct Tree {
			let reads: FillReads
			/// What each scope beneath the fill builds, as cycle validation sees it.
			let builtIdentities: Set<ScopeGenerator.BuiltDeclaration>
			/// The calls beneath the fill that pass fills.
			let callsPassingFills: [DeclarationID]
		}

		/// The calls beneath the call's fills that pass fills, each once, in the order the trees were read.
		private(set) var callsPassingFills = [DeclarationID]()
		private var callsPassingFillsMet = Set<DeclarationID>()
		private var openTreeByFill = [DeclarationID: Tree]()
		private var readsByClosingTree = [ClosingTree: FillReads]()
		private var readsByWidenedTree = [WidenedTree: DependencyTreeGenerator.FillTreeReads]()
		/// What the levels of the call hand on their way to its places of each type.
		private var handedValuesByHoleType = [SeamSignature.HoleType: HandedValues]()

		/// What the judge reads of the tree of the fill whose node is `fill` at `hole`'s place, whose scopes that build a
		/// declaration of the path to the place close a cycle there and build nothing.
		mutating func reads(
			beneath fill: DeclarationID,
			filling hole: SeamSignature.Hole,
			reenteringKeys: EnclosingFillKeys,
			declaredByFills: inout DeclaredByFillsMemo,
			in world: some FillJudgeWorld,
			work: inout Int,
		) -> FillReads {
			let openTree: Tree
			if let made = openTreeByFill[fill] {
				openTree = made
			} else {
				openTree = tree(beneath: fill, closedOnByIdentity: [:], reenteringKeys: reenteringKeys, declaredByFills: &declaredByFills, in: world, work: &work)
				openTreeByFill[fill] = openTree
				for call in openTree.callsPassingFills where callsPassingFillsMet.insert(call).inserted {
					callsPassingFills.append(call)
				}
			}
			// The declarations of the path the tree builds again, as cycle validation sees them, each with the type it is built for.
			var closedOnByIdentity = [ScopeGenerator.BuiltDeclaration: ScopeGenerator.BuiltDeclaration]()
			for declaration in hole.declarationsAboveFill {
				let identity = ScopeGenerator.BuiltDeclaration(property: declaration.property.asValidatedForDependencyCycles, concreteType: declaration.concreteType)
				if openTree.builtIdentities.contains(identity), closedOnByIdentity[identity] == nil {
					closedOnByIdentity[identity] = declaration
				}
			}
			guard !closedOnByIdentity.isEmpty else { return openTree.reads }
			let closingTree = ClosingTree(fill: fill, closedOnByIdentity: closedOnByIdentity)
			if let made = readsByClosingTree[closingTree] {
				return made
			} else {
				let reads = tree(beneath: fill, closedOnByIdentity: closedOnByIdentity, reenteringKeys: reenteringKeys, declaredByFills: &declaredByFills, in: world, work: &work).reads
				readsByClosingTree[closingTree] = reads
				return reads
			}
		}

		/// `reads`, what the judge reads of the tree of the fill whose node is `fill`, with what the fills that calls inside the
		/// tree take again receive of the values that `hole`'s place leaves out. Where each call makes its own fills, a fill that a
		/// call in the tree makes again reads the nearest declaration above that call, as the tree's own types do. So it can't
		/// be handed what the place leaves out either, and would silently read a value of the same label from further out.
		///
		/// The trees are read whole only where one of those fills receives such a value (`DeclaredByFillsMemo.reads(_:beneath:in:)`),
		/// which is an error of the place, unless the place's own case hands the label, or a level on the way hands the value
		/// (`labelsHandedByLevels(ofCallTaking:onWayTo:among:)`).
		mutating func reads(
			_ reads: DependencyTreeGenerator.FillTreeReads,
			addingLeftOutReadsBeneath fill: DeclarationID,
			filling hole: SeamSignature.Hole,
			byCallTaking calledBuilders: CalledBuilders?,
			declaredByFills: inout DeclaredByFillsMemo,
			in world: some FillJudgeWorld,
			work: inout Int,
		) -> DependencyTreeGenerator.FillTreeReads {
			guard world.makesFillsAtEveryCall, declaredByFills.readsFillsMadeAgain else { return reads }
			// A field of an optional value gives nothing to a type that requires the value, whatever their label.
			let propertiesOfFields = Set(hole.fields.map(\.property))
			GenerationWork.record(hole.uncarriedDeclarations.count, by: .findingReadsOfValuesPlacesLeaveOut)
			var propertiesLeftOut = Set<Property>()
			for label in Set(hole.uncarriedDeclarations.map(\.property.label)) {
				for property in declaredByFills.propertiesReceived(labeled: label, in: world) where !FillFindingsFromFacts.holds(propertiesOfFields, property) && declaredByFills.reads(property, beneath: fill, in: world) {
					propertiesLeftOut.insert(property)
				}
			}
			propertiesLeftOut.subtract(reads.receivedProperties)
			guard !propertiesLeftOut.isEmpty else { return reads }
			let labelsHanded = Self.labelsHandedByLevels(ofCallTaking: calledBuilders, onWayTo: hole, among: Set(propertiesLeftOut.map(\.label)))
			propertiesLeftOut = propertiesLeftOut.filter { !labelsHanded.contains($0.label) }
			if let calledBuilders, !propertiesLeftOut.isEmpty {
				let handedValues = handedValuesByHoleType[hole.holeType] ?? HandedValues(ofCallTaking: calledBuilders, holeType: hole.holeType)
				handedValuesByHoleType[hole.holeType] = handedValues
				let declaringTypesByLabel = Dictionary(grouping: hole.uncarriedDeclarations, by: \.property.label).mapValues { $0.map(\.declaringType) }
				propertiesLeftOut = propertiesLeftOut.filter { property in
					!Self.levelsHand(property, beneath: declaringTypesByLabel[property.label, default: []], to: hole.holeType, ofCallTaking: calledBuilders, handedValues: handedValues)
				}
			}
			guard !propertiesLeftOut.isEmpty else { return reads }
			let widenedTree = WidenedTree(number: reads.number, properties: propertiesLeftOut)
			if let made = readsByWidenedTree[widenedTree] {
				return made
			} else {
				guard case let .reads(wholeTree) = treeReads(beneath: fill, closedOnByIdentity: [:], reenteringKeys: EnclosingFillKeys(), declaredByFills: &declaredByFills, in: world, work: &work) else { return reads }
				let added = wholeTree.reads.filter { read in
					guard case let .receive(receive) = read else { return false }
					return propertiesLeftOut.contains(receive.property)
				}
				let widened = DependencyTreeGenerator.FillTreeReads(reads: reads.reads + added, number: treeCount, findsFirstReader: { reads.firstReader(of: $0) })
				readsByWidenedTree[widenedTree] = widened
				return widened
			}
		}

		/// The labels, of `labels`, whose every value that `hole`'s place leaves out is handed to the app all the same. Where a
		/// library type builds a place beneath a value of its own and another library fills that place, the app's code makes the
		/// type's own level there, whose members take the value (`SeamSignature.ScopeEnum.Case.Kind.fill`). A `@Sendable` function
		/// inside such a fill leads on without that level.
		private static func labelsHandedByLevels(ofCallTaking calledBuilders: CalledBuilders?, onWayTo hole: SeamSignature.Hole, among labels: Set<String>) -> Set<String> {
			guard let calledBuilders else { return [] }
			// What each type hands on at every one of its levels that lead to a place of the hole's type.
			var handedByType = [TypeDescription: Set<Property>]()
			var visitedKeys = Set<SeamSignature.ScopeEnum.Key>()
			// A `@Sendable` builder can lead to a place whose own library builds it in plain code, so both of a type's count.
			var keysToVisit = calledBuilders.builders.map(\.enumKey).filter { $0.holeType == hole.holeType }
			var keysLeftOut = [SeamSignature.ScopeEnum.Key]()
			while let key = keysToVisit.popLast() {
				guard visitedKeys.insert(key).inserted, let level = calledBuilders.enumsByKey[key] else { continue }
				let type = key.describedType ?? key.seamType
				for enumCase in level.cases {
					let fields = enumCase.values?.fields ?? []
					GenerationWork.record(1 + fields.count, by: .findingReadsOfValuesPlacesLeaveOut)
					if let heldKey = SeamSignature.ScopeEnum.heldKey(of: enumCase) {
						keysToVisit.append(heldKey)
					}
					let carriedKey = SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase)
					if let carriedKey {
						keysToVisit.append(carriedKey)
					} else if case let .fill(innerKey, _, _, _, _) = enumCase.kind {
						keysLeftOut.append(innerKey)
					}
					// The level that the case carries of the type itself tells what the type hands on.
					guard carriedKey?.seamType != type else { continue }
					let handed = Set(fields.lazy.map(\.property).filter { labels.contains($0.label) })
					handedByType[type] = handedByType[type]?.intersection(handed) ?? handed
				}
			}
			var visitedKeysLeftOut = Set<SeamSignature.ScopeEnum.Key>()
			while let key = keysLeftOut.popLast() {
				guard visitedKeysLeftOut.insert(key).inserted, let level = calledBuilders.enumsByKey[key] else { continue }
				handedByType[key.describedType ?? key.seamType] = []
				GenerationWork.record(level.cases.count, by: .findingReadsOfValuesPlacesLeaveOut)
				for enumCase in level.cases {
					keysLeftOut += enumCase.levelsHeld
				}
			}
			let labelsNotHanded = hole.uncarriedDeclarations.lazy.filter { handedByType[$0.declaringType]?.contains($0.property) != true }.map(\.property.label)
			return labels.subtracting(labelsNotHanded)
		}

		/// The values that the cases of a call's levels hand on their way to the places of one hole type, by label. Each case's
		/// values are read once here, however many values its places leave out.
		private struct HandedValues {
			init(ofCallTaking calledBuilders: CalledBuilders, holeType: SeamSignature.HoleType) {
				var keysToVisit = calledBuilders.builders.map(\.enumKey).filter { $0.holeType == holeType }
				var caseCount = 0
				while let key = keysToVisit.popLast() {
					guard firstCaseIndexByKey[key] == nil, let level = calledBuilders.enumsByKey[key] else { continue }
					firstCaseIndexByKey[key] = caseCount
					for (caseIndex, enumCase) in level.cases.enumerated() {
						let fields = enumCase.values?.fields ?? []
						GenerationWork.record(1 + fields.count, by: .findingReadsOfValuesPlacesLeaveOut)
						for field in fields {
							valuesByLabel[field.property.label, default: [:]][caseCount + caseIndex, default: []].append((field.property, field.declaringType))
						}
						if case let .fill(innerKey, _, _, _, _) = enumCase.kind {
							keysToVisit.append(innerKey)
						}
						if let heldKey = SeamSignature.ScopeEnum.heldKey(of: enumCase) {
							keysToVisit.append(heldKey)
						}
					}
					caseCount += level.cases.count
				}
			}

			/// The place of each level's first case among the cases of all levels.
			private(set) var firstCaseIndexByKey = [SeamSignature.ScopeEnum.Key: Int]()
			/// By label, the values of that label that each case hands, by the case's place among all.
			private(set) var valuesByLabel = [String: [Int: [(property: Property, declaringType: TypeDescription?)]]]()
		}

		/// Whether every way from one of `declaringTypes`, which declare a value of `property`’s label that a place of the hole
		/// type `holeType` leaves out, down to the place passes a level that hands `property`. Such a level is of a type nearer to
		/// the place, as one that is forwarded a value of its own, and the fill's types read what the nearest one hands.
		private static func levelsHand(_ property: Property, beneath declaringTypes: [TypeDescription], to holeType: SeamSignature.HoleType, ofCallTaking calledBuilders: CalledBuilders, handedValues: HandedValues) -> Bool {
			typealias Key = SeamSignature.ScopeEnum.Key
			func type(of key: Key) -> TypeDescription {
				key.describedType ?? key.seamType
			}
			/// What a case leads to on its way to the place, the outer level first.
			struct Way {
				let handsProperty: Bool
				/// Whether what it hands is a value of the type whose level it holds, such as one the type is forwarded.
				let handsValueOfHeldType: Bool
				/// The level of the library type whose place a fill on the way is in.
				let filled: Key?
				/// Whether the app makes that level (`SeamSignature.ScopeEnum.carriedInnerKey(of:)`).
				let makesFilled: Bool
				/// The level that the case holds; `nil` for a place.
				let held: Key?
			}
			let rootKeys = calledBuilders.builders.map(\.enumKey).filter { $0.holeType == holeType }
			let valuesByCaseIndex = handedValues.valuesByLabel[property.label] ?? [:]
			var waysByKey = [Key: [Way]]()
			var holdersByKey = [Key: [Key]]()
			var keysToVisit = rootKeys
			while let key = keysToVisit.popLast() {
				guard waysByKey[key] == nil, let level = calledBuilders.enumsByKey[key], let firstCaseIndex = handedValues.firstCaseIndexByKey[key] else { continue }
				waysByKey[key] = level.cases.enumerated().map { caseIndex, enumCase in
					let values = valuesByCaseIndex[firstCaseIndex + caseIndex] ?? []
					GenerationWork.record(1 + values.count, by: .findingReadsOfValuesPlacesLeaveOut)
					let filled: Key? = if case let .fill(innerKey, _, _, _, _) = enumCase.kind {
						innerKey
					} else {
						nil
					}
					let held = SeamSignature.ScopeEnum.heldKey(of: enumCase)
					for next in [filled, held].compactMap(\.self) {
						holdersByKey[next, default: []].append(key)
						keysToVisit.append(next)
					}
					let handed = values.filter { holds([$0.property], property) }
					return Way(handsProperty: !handed.isEmpty, handsValueOfHeldType: handed.contains { $0.declaringType == held.map(type(of:)) }, filled: filled, makesFilled: SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase) != nil, held: held)
				}
			}
			// The levels with a way to the place on which nothing hands the property, found from the place up.
			var keysWithoutProperty = Set<Key>()
			func lacksProperty(_ way: Way) -> Bool {
				guard !way.handsProperty else { return false }
				return [way.makesFilled ? way.filled : nil, way.held].compactMap(\.self).allSatisfy(keysWithoutProperty.contains)
			}
			var keysToJudge = Array(waysByKey.keys)
			while let key = keysToJudge.popLast() {
				GenerationWork.record(1, by: .findingReadsOfValuesPlacesLeaveOut)
				guard !keysWithoutProperty.contains(key), waysByKey[key, default: []].contains(where: lacksProperty) else { continue }
				keysWithoutProperty.insert(key)
				keysToJudge += holdersByKey[key, default: []]
			}
			// The types with a level from which such a way leads on. What a fill's own levels hand is nearer than anything that
			// the library type whose place it is in declares.
			var typesWithoutProperty = Set<TypeDescription>()
			var visitedKeys = Set<Key>()
			var keysToRead = rootKeys
			var keysNeverMade = [Key]()
			while let key = keysToRead.popLast() {
				guard visitedKeys.insert(key).inserted else { continue }
				if keysWithoutProperty.contains(key) {
					typesWithoutProperty.insert(type(of: key))
				}
				for way in waysByKey[key, default: []] {
					guard let held = way.held else { continue }
					keysToRead.append(held)
					guard let filled = way.filled, !way.handsValueOfHeldType, keysWithoutProperty.contains(held) else { continue }
					if way.makesFilled {
						keysToRead.append(filled)
					} else {
						keysNeverMade.append(filled)
					}
				}
			}
			var visitedKeysNeverMade = Set<Key>()
			while let key = keysNeverMade.popLast() {
				guard visitedKeysNeverMade.insert(key).inserted else { continue }
				typesWithoutProperty.insert(type(of: key))
				for way in waysByKey[key, default: []] {
					keysNeverMade += [way.filled, way.held].compactMap(\.self)
				}
			}
			// The app doesn't see the levels of a filled library type that it never makes, so a type that it knows no level of
			// declares the value beneath one of those.
			let typesKnown = Set(waysByKey.keys.map(type(of:)))
			let filledKeysUnseen = waysByKey.values.joined().compactMap(\.filled).filter { waysByKey[$0] == nil }
			let everyUnseenLevelIsHandedMore = !filledKeysUnseen.isEmpty && !filledKeysUnseen.contains { typesWithoutProperty.contains(type(of: $0)) }
			return declaringTypes.allSatisfy { declaringType in
				if typesKnown.contains(declaringType) {
					!typesWithoutProperty.contains(declaringType)
				} else {
					everyUnseenLevelIsHandedMore
				}
			}
		}

		/// The trees read so far, which numbers the next.
		private var treeCount: Int {
			openTreeByFill.count + readsByClosingTree.count + readsByWidenedTree.count
		}

		/// The next tree of the call's fills, read of the world.
		private func tree(
			beneath fill: DeclarationID,
			closedOnByIdentity: [ScopeGenerator.BuiltDeclaration: ScopeGenerator.BuiltDeclaration],
			reenteringKeys: EnclosingFillKeys,
			declaredByFills: inout DeclaredByFillsMemo,
			in world: some FillJudgeWorld,
			work: inout Int,
		) -> Tree {
			switch treeReads(beneath: fill, closedOnByIdentity: closedOnByIdentity, reenteringKeys: reenteringKeys, declaredByFills: &declaredByFills, in: world, work: &work) {
			case let .reads(made):
				// Only a `SendableLazilyInstantiated` read beside a plain memo names the first reader of an instance
				// (`sendableWrapperReadBesidePlainMemo`), found only where that finding is reported.
				let reads = DependencyTreeGenerator.FillTreeReads(reads: made.reads, number: treeCount, findsFirstReader: { instance in
					firstReader(of: instance, beneath: fill, reenteringKeys: reenteringKeys, in: world)
				})
				return Tree(reads: .reads(reads), builtIdentities: made.builtIdentities, callsPassingFills: made.callsPassingFills)
			case let .declined(decline):
				return Tree(reads: .declined(decline), builtIdentities: [], callsPassingFills: [])
			}
		}
	}

	/// The receive of `instance`, or of a wrapper of it, that the declarations beneath `fill` declare first in source order,
	/// as `DependencyTreeGenerator.FillTreeReads` finds it in the fill's generator tree. Each declaration is visited once.
	private static func firstReader(of instance: Property, beneath fill: DeclarationID, reenteringKeys: EnclosingFillKeys, in world: some FillJudgeWorld) -> DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.InstanceReader? {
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
	/// function is not one of those functions. A call's fill beneath the fill is entered but where it declares the label. In
	/// a world whose calls take the fills of the calls enclosing them by name, `nil` where a declaration beneath the fill is
	/// on a cycle, whose closers the tree reads nothing of, or where a call beneath it has a fill. For each
	/// label, each declaration is visited at most twice, inside a `@Sendable` function and outside one, and no further than
	/// a declaration that declares the label, so the work grows with the labels times the declarations beneath the fill.
	private static func labelsReadInsideSendableFunction(among labels: Set<String>, beneath fill: DeclarationID, declaredByFills: inout DeclaredByFillsMemo, in world: some FillJudgeWorld, work: inout Int) -> Set<String>? {
		var labelsRead = Set<String>()
		for label in labels.sorted() {
			var pending = [(declaration: fill, insideSendableFunction: world.isBuiltInSendableFunctionOfItsOwn(fill))]
			var visitedInsideSendableFunction = Set<DeclarationID>()
			var visitedOutsideSendableFunction = Set<DeclarationID>()
			while let (declaration, insideSendableFunction) = pending.popLast() {
				guard insideSendableFunction ? visitedInsideSendableFunction.insert(declaration).inserted : visitedOutsideSendableFunction.insert(declaration).inserted else { continue }
				work += 1
				let passesFills = !world.fillIndices(ofEdgesIn: world.edges(from: declaration).indices).isEmpty
				guard world.makesFillsAtEveryCall || !world.isOnCycle(declaration) && !passesFills else { return nil }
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
				let declaredByFillNode = passesFills ? declaredByFills.of(declaration, in: world) ?? [:] : [:]
				for target in world.edges(from: declaration) where declaredByFillNode[target]?.contains(where: { $0.label == label }) != true {
					pending.append((target, insideSendableFunction || world.isBuiltInSendableFunctionOfItsOwn(target)))
				}
			}
		}
		return labelsRead
	}

	/// What the scope of `declaration` provides the declarations beneath it.
	private static func providedProperties(for declaration: DeclarationID, in world: some FillJudgeWorld) -> Set<Property> {
		let scope = world.scope(of: declaration)
		return scope.propertiesToDeclare.union(scope.instantiable.forwardedReceivableProperties)
	}

	/// Whether `provided` gives a type that receives `property` its value.
	private static func holds(_ provided: Set<Property>, _ property: Property) -> Bool {
		provided.contains(property) || (property.typeDescription.isOptional && provided.contains(property.asUnwrappedProperty))
	}

	/// The reads of one tree of a fill, what each scope beneath the fill builds, as cycle validation sees it, and the calls
	/// there that pass fills.
	private struct TreeReads {
		let reads: [DependencyTreeGenerator.FillTreeReads.Read]
		let builtIdentities: Set<ScopeGenerator.BuiltDeclaration>
		/// The calls beneath the fill that pass fills, in the order the walk first meets them.
		let callsPassingFills: [DeclarationID]
	}

	/// The reads of one tree of a fill, or why the world does not make them.
	private enum TreeReadsOrDecline {
		case reads(TreeReads)
		case declined(Decline)
	}

	/// The reads of the tree of the fill whose node is `fill`, as `FillTreeReads.init(walking:recordsOpenScopes:)` reads
	/// them of the fill's generator tree, each receive once however many paths of the tree reach its type: a receive of a
	/// property is read outside the fill where some path from the fill's node to its type crosses no declaration that
	/// provides the property. A scope that builds a key of `closedOnByIdentity` closes a cycle on the path to the fill's place: the tree
	/// reads it as a closer and builds nothing beneath it. The declarations beneath the fill are visited once to list the
	/// properties their types receive, and once more per such property, from the fill's node down to each declaration
	/// that provides it, so the work grows with the declarations beneath the fill times the properties they receive, never
	/// with the paths. The readers are in the order a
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
	/// as cycle validation closes it on the scope above that it repeats. Wherever the fill closes a cycle on its path, the
	/// world declines a call's fill, whose closers are its own fill's to judge. No scope beneath the fill is one a route of
	/// the call's places builds, where a cycle could close at an open scope: no signature stores its places' routes.
	/// What a scope beneath a fill receives, with what it provides the declarations beneath it (`treeReads(beneath:…)`).
	private struct TreeReceive {
		let scope: DeclarationID
		let property: Property
		let dependency: Dependency
		let onlyIfAvailable: Bool
		let isAlias: Bool
		let passingCall: DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.PassingCall?
	}

	private static func treeReads(
		beneath fill: DeclarationID,
		closedOnByIdentity: [ScopeGenerator.BuiltDeclaration: ScopeGenerator.BuiltDeclaration],
		reenteringKeys: EnclosingFillKeys,
		declaredByFills: inout DeclaredByFillsMemo,
		in world: some FillJudgeWorld,
		work: inout Int,
	) -> TreeReadsOrDecline {
		typealias FillAncestor = DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.FillAncestor
		func type(of declaration: DeclarationID) -> TypeDescription {
			world.scope(of: declaration).instantiable.concreteInstantiable
		}
		func identity(of declaration: DeclarationID, building property: Property) -> ScopeGenerator.BuiltDeclaration {
			ScopeGenerator.BuiltDeclaration(property: property.asValidatedForDependencyCycles, concreteType: type(of: declaration))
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
		// The declarations beneath the fill that build a scope, in the order a walk first meets them, with what each fill of a call among them declares, the scopes that close a cycle on the path,
		// each with the scope that first declares it, and the declaration of the scope that builds each, which every walk to
		// it meets first: each builds one type, since the world keys a declaration by the type that declares it.
		var scopes = [DeclarationID]()
		var declaredByFillOfCall = [DeclarationID: [DeclarationID: Set<Property>]]()
		var closers = [(property: Property, source: DeclarationID, closedOn: ScopeGenerator.BuiltDeclaration)]()
		var parentByScope = [DeclarationID: DeclarationID]()
		func closedOn(at target: DeclarationID) -> (property: Property, declaration: ScopeGenerator.BuiltDeclaration)? {
			guard isScope(target, in: world), let property = world.property(of: target), let closedOn = closedOnByIdentity[identity(of: target, building: property)] else { return nil }
			return (property, closedOn)
		}
		// The declarations the fill builds outside every fill of a call beneath it. A declaration met only inside such a
		// fill closes no cycle on this fill's path: that call builds its library's tree again, whose places its own fills are
		// judged at.
		var builtOutsideCallFills = Set<DeclarationID>()
		if !closedOnByIdentity.isEmpty {
			builtOutsideCallFills.insert(fill)
			var pending = [fill]
			while let declaration = pending.popLast() {
				work += 1
				guard isScope(declaration, in: world) else { continue }
				for target in built(from: declaration) where world.construction(of: target) != .fill && builtOutsideCallFills.insert(target).inserted && closedOn(at: target) == nil {
					pending.append(target)
				}
			}
		}
		var callsPassingFills = [DeclarationID]()
		var pending = [fill]
		var visited: Set = [fill]
		while let declaration = pending.popLast() {
			work += 1
			guard isScope(declaration, in: world) else { continue }
			scopes.append(declaration)
			let targets = built(from: declaration)
			if world.edges(from: declaration).contains(where: { world.construction(of: $0) == .fill }) {
				guard let declaredByNode = declaredByFills.of(declaration, in: world) else { return .declined(.fillWithoutNode) }
				callsPassingFills.append(declaration)
				work += declaredByNode.count
				// Kept per call: two calls can each fill a place with one node, and each enters it beneath what its own fill declares.
				declaredByFillOfCall[declaration] = declaredByNode
			}
			for target in targets.reversed() {
				if builtOutsideCallFills.contains(target), let (property, closedOn) = closedOn(at: target) {
					if builtOutsideCallFills.contains(declaration), visited.insert(target).inserted {
						closers.append((property, declaration, closedOn))
					}
					continue
				}
				if visited.insert(target).inserted {
					parentByScope[target] = declaration
					pending.append(target)
				}
			}
		}
		closers.reverse()
		// What each receives, with what its scope provides the declarations beneath it.
		var receives = [TreeReceive]()
		var providedByScope = [DeclarationID: Set<Property>]()
		for scope in scopes {
			let constructionScope = world.scope(of: scope)
			let instantiable = constructionScope.instantiable
			providedByScope[scope] = providedProperties(for: scope, in: world)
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
					receives.append(TreeReceive(scope: scope, property: dependency.property, dependency: dependency, onlyIfAvailable: onlyIfAvailable, isAlias: false, passingCall: passingCall))
				case let .aliased(fulfillingProperty, _, onlyIfAvailable):
					receives.append(TreeReceive(scope: scope, property: fulfillingProperty, dependency: dependency, onlyIfAvailable: onlyIfAvailable, isAlias: true, passingCall: nil))
				case .instantiated, .forwarded:
					continue
				}
			}
		}
		func provides(_ scope: DeclarationID, _ property: Property) -> Bool {
			holds(providedByScope[scope] ?? [], property)
		}
		// The fill's own scope is above every scope beneath it.
		let fillAncestors = world.property(of: fill).map { [FillAncestor(property: $0, builtType: type(of: fill), unnamedTypesAboveCount: 0)] } ?? []
		// A call's fill beneath this one is entered only beneath what it declares, which every walk below applies; a cycle
		// closed beside it is not modeled where that call takes an enclosing call's fills by name.
		guard world.makesFillsAtEveryCall || declaredByFillOfCall.isEmpty || closers.isEmpty else { return .declined(.fillOfRouteBuiltScopeHoldsCycle) }
		// The scopes each received property reaches from the fill's node with no declaration that provides it above them,
		// and those among them that provide it, whose own alias of it reads their own.
		var reachedByProperty = [Property: (above: Set<DeclarationID>, providing: Set<DeclarationID>)]()
		for receive in receives where reachedByProperty[receive.property] == nil {
			let property = receive.property
			var reached: Set = [fill]
			var providing = Set<DeclarationID>()
			var toVisit = [fill]
			while let declaration = toVisit.popLast() {
				work += 1
				guard !provides(declaration, property) else {
					providing.insert(declaration)
					continue
				}
				// A fill's node is entered only beneath what the fill the call passes declares.
				let declaredByFill = declaredByFillOfCall[declaration]
				for target in built(from: declaration) where providedByScope[target] != nil && !holds(declaredByFill?[target] ?? [], property) && reached.insert(target).inserted {
					toVisit.append(target)
				}
			}
			reachedByProperty[property] = (reached, providing)
		}
		var reads = [DependencyTreeGenerator.FillTreeReads.Read]()
		for receive in receives {
			guard let reached = reachedByProperty[receive.property], reached.above.contains(receive.scope), !(receive.isAlias && reached.providing.contains(receive.scope)) else { continue }
			reads.append(.receive(.init(
				property: receive.property,
				readerType: type(of: receive.scope),
				declarationLocation: receive.dependency.declarationLocation,
				onlyIfAvailable: receive.onlyIfAvailable,
				passingCall: receive.passingCall,
				fillAncestors: fillAncestors,
			)))
		}
		// The scopes on the shortest way from the fill's own to the one that declares a closer, the fill's own first. One walk,
		// the nearest scopes first, finds the way to each closer.
		var parentOnShortestWay = [DeclarationID: DeclarationID]()
		var lengthOfWay = [fill: 0]
		var toWalk = closers.isEmpty ? [] : [fill]
		var next = 0
		while next < toWalk.count {
			let declaration = toWalk[next]
			next += 1
			work += 1
			for target in built(from: declaration) where lengthOfWay[target] == nil && builtOutsideCallFills.contains(target) && isScope(target, in: world) && closedOn(at: target) == nil {
				parentOnShortestWay[target] = declaration
				lengthOfWay[target] = lengthOfWay[declaration, default: 0] + 1
				toWalk.append(target)
			}
		}
		func ancestorsAbove(declaredBy source: DeclarationID, closing property: Property) -> [FillAncestor] {
			let ends = WayEnds(fillType: type(of: fill), closingType: type(of: source), closingProperty: property)
			let isNamed = declaredByFills.namedWays.contains(ends)
			let way = isNamed ? sequence(first: source) { parentOnShortestWay[$0] }.reversed() : source == fill ? [fill] : [fill, source]
			let unnamedCount = lengthOfWay[source, default: 0] + 1 - way.count
			return way.compactMap { declaration in
				world.property(of: declaration).map { FillAncestor(property: $0, builtType: type(of: declaration), unnamedTypesAboveCount: declaration == source ? unnamedCount : 0) }
			}
		}
		for (property, source, closedOn) in closers {
			reads.append(.closer(.init(
				property: property,
				closingType: type(of: source),
				declarationLocation: declarationLocation(of: property, declaredBy: source),
				fillAncestors: ancestorsAbove(declaredBy: source, closing: property),
				closedOnDeclaration: closedOn,
			)))
		}
		// The fill's own scope is first: the walk has met it already wherever a scope beneath builds it again, closing or not.
		let builtIdentities = Set(scopes.dropFirst().compactMap { scope in world.property(of: scope).map { identity(of: scope, building: $0) } })
		return .reads(TreeReads(reads: reads, builtIdentities: builtIdentities, callsPassingFills: callsPassingFills))
	}
}

extension Property {
	/// Whether the property is a `LazilyInstantiated` or a `SendableLazilyInstantiated`.
	fileprivate var isLazilyInstantiatedWrapper: Bool {
		propertyType == .lazilyInstantiated || propertyType == .sendableLazilyInstantiated
	}
}

extension DependencyTreeGenerator.FillTreeReads {
	/// Whether the tree receives a `SendableLazilyInstantiated`, or the `LazilyInstantiated` of a label among `labels`.
	fileprivate func receivesSendableLazilyInstantiatedOrLazilyInstantiated(labeledAmong labels: Set<String>) -> Bool {
		receivedProperties.contains { $0.propertyType == .sendableLazilyInstantiated || ($0.propertyType == .lazilyInstantiated && labels.contains($0.label)) }
	}
}
