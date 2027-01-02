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

/// What the calls inside one seam call's fills hide from each of those fills (`DependencyTreeGenerator.FillReentryHidings`),
/// answered from a world in place of the call's generator tree, which the fill findings of re-entering calls and the
/// builder parameters of seams read.
extension TypeFactsGraph {
	/// A fill edge of a call: the key of the place it fills, the place, and the declaration it leads to, the fulfiller
	/// built as the place's property.
	struct ReentryFillEdge {
		let key: String
		let hole: SeamSignature.Hole
		let target: DeclarationID
	}

	/// What each fill of `call` that `enclosingKeys` does not hold declares for the scopes beneath it, by the fill's key,
	/// as the tree's fill generator binds it (`declarationsBound(by:…)` in `SeamBuilderParameters`): the declarations its
	/// places' structs do not carry, each label once, then the fields it binds from its struct. Each says whether the call
	/// can't hand it to the fill though one module would, so that no call beneath the fill can hand it on either
	/// (`SeamSignature.Hole.UncarriedDeclaration.Reason.losesValue`), and whether the called type only receives the value, which
	/// then comes from above the call.
	func reentryFillDeclarations(ofFillsOf call: DeclarationID) -> [String: [(declaration: SeamSignature.Hole.UncarriedDeclaration, isLost: Bool, isReceived: Bool)]] {
		let scope = scope(of: call)
		let callFills = ScopeGeneratorUnderConstruction.callFills(
			of: scope,
			holeArguments: scope.holeArguments,
			// Made once for the call's record (`callDispatchers(ofCall:)`).
			dispatchers: callDispatchers(ofCall: call) ?? [],
		)
		let labelsForwarded = Set(scope.instantiable.dependencies.lazy.filter(\.isForwarded).map(\.property.label))
		var declarationsByKey = [String: [(declaration: SeamSignature.Hole.UncarriedDeclaration, isLost: Bool, isReceived: Bool)]]()
		// A place's first fill stands for every way to it.
		for (fill, _, _) in callFills where declarationsByKey[fill.key] == nil {
			let (boundFill, boundFields) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
			var declarations = [(declaration: SeamSignature.Hole.UncarriedDeclaration, isLost: Bool, isReceived: Bool)]()
			var seenProperties = Set<Property>()
			for place in boundFill.caseHoles {
				for declaration in place.uncarriedDeclarations where seenProperties.insert(declaration.property).inserted {
					declarations.append((SeamSignature.Hole.UncarriedDeclaration(property: declaration.property, declaringType: declaration.declaringType, declarationLocation: declaration.declarationLocation, parameterTakingType: declaration.parameterTakingType, builtAfter: nil, reason: .other), declaration.reason.losesValue, false))
				}
			}
			for field in boundFields {
				declarations.append((SeamSignature.Hole.UncarriedDeclaration(property: field.property, declaringType: field.declaringType, declarationLocation: field.declarationLocation, parameterTakingType: field.parameterTakingType, builtAfter: nil, reason: .other), false, field.isSeamParameter && !labelsForwarded.contains(field.property.label)))
			}
			declarationsByKey[fill.key] = declarations
		}
		return declarationsByKey
	}

	/// The labels that each fill of `call` holds the value of its own round of, by the fill's key: those that every way from the
	/// called type to the fill's places binds. A value that the called type is handed, or that a way lacks or can't carry, can
	/// be one from further out, and a builder of the label is no value of it.
	private func labelsOfOwnRound(ofFillsOf call: DeclarationID, work: inout Int) -> [String: LabelsOfOwnRound] {
		let scope = scope(of: call)
		let callFills = ScopeGeneratorUnderConstruction.callFills(
			of: scope,
			holeArguments: scope.holeArguments,
			dispatchers: callDispatchers(ofCall: call) ?? [],
		)
		var labelsByKey = [String: LabelsOfOwnRound]()
		// A place's first fill stands for every way to it.
		for (fill, _, _) in callFills where labelsByKey[fill.key] == nil {
			var labels = Set(fill.fields.lazy.filter { !$0.isSeamParameter && !$0.property.propertyType.isAnyInstantiator }.map(\.property.label))
			var labelsHeldLazily = Set<String>()
			for place in fill.caseHoles where !labels.isEmpty {
				let fields = place.fieldsOfEveryWay
				work += 1 + labels.count + fields.count
				labels.formIntersection(place.labelsTold.onEveryWay)
				labels.subtract(fields.lazy.filter(\.property.propertyType.isAnyInstantiator).map(\.property.label))
				labelsHeldLazily.formUnion(fields.lazy.filter(\.property.propertyType.isPlainLazy).map(\.property.label))
				labels.subtract(place.uncarriedDeclarationsOfEveryWay.lazy.map(\.property.label))
				labels.subtract(place.labelsReboundByCyclesOfEveryWay)
			}
			labelsByKey[fill.key] = LabelsOfOwnRound(all: labels, heldLazily: labels.intersection(labelsHeldLazily))
		}
		return labelsByKey
	}

	/// What a fill holds of its own round (`labelsOfOwnRound(ofFillsOf:work:)`).
	fileprivate struct LabelsOfOwnRound {
		let all: Set<String>
		/// Those that some way holds as a plain `LazilyInstantiated`, which no `@Sendable` function can take along.
		let heldLazily: Set<String>
	}

	/// The parameters each declaration's function takes at each of its places (`CycleParameter`), from the world's cycle
	/// facts: solved where the fills of a first call hold a cycle, and read by every later call of the same world, whose
	/// calls all fold over the same functions. A world without cycle facts has no function that takes a parameter.
	struct ReentryCycleParameters {
		/// Solves the parameters of `world`, where no call did yet. Returns how many places it read.
		fileprivate mutating func solve(in world: TypeFactsGraph) -> Int {
			guard !isSolved else { return 0 }
			isSolved = true
			guard let cycleFacts = world.cycleFacts else { return 0 }
			let solved = world.cycleFunctionParameters(in: cycleFacts)
			let variantParameters = world.variantCycleParameters(of: solved)
			cycleGroups = cycleFacts.cycleGroups
			for (declaration, group) in cycleGroups.enumerated() {
				declarationsByCycleGroup[group, default: []].append(DeclarationID(declaration))
			}
			placeMembers = solved.placeMembers
			for (place, _) in solved.places {
				placesByDeclaration[place.declaration, default: []].append((place, variantParameters.parameters(atPlace: place)))
			}
			return solved.places.count
		}

		fileprivate private(set) var placesByDeclaration = [DeclarationID: [(place: TypeFactsCycleFunctionParameters.Place, parameters: [TypeFactsVariantCycleParameters.Parameter])]]()
		fileprivate private(set) var cycleGroups = [Int32]()
		/// The declarations of each of `cycleGroups`, in order.
		fileprivate private(set) var declarationsByCycleGroup = [Int32: [DeclarationID]]()
		fileprivate private(set) var placeMembers = TypeFactsCyclePlaceMembers()
		private var isSolved = false
	}

	/// What folding one call's fills over the world comes to.
	enum ReentryHidingsFold {
		/// What the calls inside the call's fills hide from each of its own fills, by the fill's key.
		case hidings([String: DependencyTreeGenerator.FillReentryHidings])
		/// A declaration of the tree of some fill that can re-enter closes a cycle, which a declaration of the world, met on
		/// every path, cannot say all of: the tree's walk is the answer.
		case closesCycle
	}

	/// The states that folds of one world meet (`fillReentryHidings(ofFillsOf:…)`), with their steps. A state and what it leads
	/// to depend on its declaration and the fills around it alone, never on the call that a fold starts from, so the folds of
	/// calls nested in each other's fills share them: a fold that made its own again walked the fills of every call beneath it
	/// anew.
	struct ReentryFoldStates {
		/// - Parameter fillKeySets: The sets of fills’ keys that the folds of these states are asked with.
		init(fillKeySets: FillKeySets) {
			self.fillKeySets = fillKeySets
		}

		/// A step from a state to the next: the state it leads to, whether it enters a fill, and the declarations the
		/// state's scope, and the fill it enters, add to the path, by their index in `declarations`.
		fileprivate struct Step {
			let target: Int
			let entersFill: Bool
			let addedDeclarations: [Int]
			/// The first of `addedDeclarations` of each label.
			let firstDeclarationByLabel: [String: Int]
		}

		/// A declaration with the keys of the fills of every call it is inside, the call's own included, and the key of the
		/// innermost of those fills, each by its number among the sets and keys the folds meet (`fillKeySets`, `fillKeys`): a
		/// state is looked up at every step, and the sets grow with the calls a fill nests, so hashing them there made the
		/// fold's work grow with the nesting times the steps.
		fileprivate struct StateKey: Hashable {
			let declaration: DeclarationID
			let keySet: KeySets.ID
			let fillKey: Int
		}

		/// A property of the path of the seam whose place a fill fills, with the type built as it: the stack a fill's tree
		/// starts with (`SeamSignature.Hole.declarationsAboveFill`), a declaration of which closes a cycle on that path.
		fileprivate struct PathEntry: Hashable {
			let property: Property
			let concreteType: TypeDescription
		}

		/// The parameters a function takes where a walk enters its cycle, the index in `declarations` of the first of each label: the
		/// same at every place of the function, or differing between them.
		fileprivate enum EntryParameters {
			case same([String: Int])
			case differing
		}

		/// What making the states cost (`GenerationWork.Step.makingStatesInsideFills`).
		var work: Int {
			workOfStates + fillKeySets.work
		}

		fileprivate var workOfStates = 0
		/// The keys of the fills around the states.
		var fillKeySets: FillKeySets
		fileprivate var fillKeys = [String]()
		fileprivate var fillKeyByText = [String: Int]()
		fileprivate var pathEntriesByFillKey = [String: Set<PathEntry>]()
		fileprivate var stateKeys = [StateKey]()
		fileprivate var stateByKey = TableByKey<StateKey, Int>()
		fileprivate var stepsByState = [[Step]?]()
		fileprivate var declarations = [SeamSignature.Hole.UncarriedDeclaration]()
		fileprivate var fillDeclarationsByCall = [DeclarationID: [String: [Int]]]()
		/// By call, what `labelsOfOwnRound(ofFillsOf:)` says, once a path asks.
		fileprivate var labelsOfOwnRoundByCall = [DeclarationID: [String: LabelsOfOwnRound]]()
		/// Each child of a declaration, by the child's label, with its place among what the declaration's body builds in order.
		fileprivate var childrenByDeclaration = [DeclarationID: [String: (child: DeclarationID, buildPosition: Int32)]]()
		/// The last of those places that a child waits for, by the child's label.
		fileprivate var lastPositionsAwaitedByDeclaration = [DeclarationID: [String: Int32]]()
		/// Each of `declarations` as the calls beneath it hold it, once one does.
		fileprivate var sharedDeclarations = [Int: DependencyTreeGenerator.DeclarationOnPathToReenteringCall.Declaration]()
		/// By a declaration, by its index in `declarations`, the same one where a call can't hand it on, and the indices of
		/// those: its type builds the value only after the call, or a `@Sendable` function stands between the two, whose level
		/// takes no value (`DeclarationOnPathToReenteringCall.isHandedOn`).
		fileprivate var counterpartNotHandedOn = [Int: Int]()
		fileprivate var indicesNotHandedOn = Set<Int>()
		/// The indices of those that a library type on the path only receives.
		fileprivate var indicesReceived = Set<Int>()
		/// The copies of declarations of `declarations` whose value a fill holds of its own round as a plain `LazilyInstantiated`: a
		/// call hands it on, but to no place that a `Sendable` builder fills.
		fileprivate var counterpartHeldLazily = [Int: Int]()
		fileprivate var indicesHeldLazily = Set<Int>()
		/// The parameters of the functions of the world’s cycles, solved once, where a fill holds a cycle.
		fileprivate var cycleParameters = ReentryCycleParameters()
		fileprivate var entryParametersByDeclaration = [DeclarationID: EntryParameters]()
		fileprivate var entryIndicesByPlace = [TypeFactsCycleFunctionParameters.Place: [String: Int]]()
		fileprivate var entryIndicesOfEveryPlaceByDeclaration = [DeclarationID: [String: Int]]()
		/// The declarations beneath a type that makes a value of the label, by label, once a call asks.
		fileprivate var declarationsBeneathMakersByLabel = [String: Set<DeclarationID>]()
	}

	/// What the calls inside the fills of `call` hide from each of its own fills, those whose keys `enclosingKeys`, the
	/// fills of the calls enclosing it, does not hold, by the fill's key: what `hiddenByReenteringCalls(ofFills:)` finds
	/// on the call's generator tree, each entry once, in the order that walk first meets it. The tree walks each own fill
	/// from its fulfiller, depth first in edge order, the fills of each call in the order their places are declared; a
	/// call there that passes one of the call's own fills on (a fill edge whose key the fills enclosing it hold) re-enters
	/// it, and a declaration that closes a cycle on one between it and the innermost fill above it is not walked.
	///
	/// The world folds that walk without following paths. Its states are a declaration with the fills enclosing it; a
	/// state is visited once per own fill, and once per declaration a label's first declaration on the paths to it can
	/// be, so the work grows with the steps between states times the declarations of each label, never with the paths.
	/// A step closes a cycle only inside a strongly connected set of states (`cycles(reaching:)`). Where every such set is
	/// one simple cycle, the path from where a walk enters it to each of its states is the one way round, so the step that
	/// closes is the one back to that entry: the fold keys each state of the set by its entry too and takes no such step.
	/// So it is where a set is entered at one state only, read from the steps into it, never from names or order, and
	/// holds no cycle without that state: every cycle of it passes the entry, so a path from the entry
	/// meets no other state twice and the step that closes is again the one back to the entry. There the members of a
	/// group on a path follow the path through the set, so the fold keeps none, and a fill one of whose sets is entered
	/// at a function whose places take different parameters is `closesCycle`.
	/// Any other set is a path set, where which step closes follows the path: a step into it leaves it from each of its
	/// states with every declaration that is first on some path through the set to that state
	/// (`candidateFirstDeclarations(reaching:)`), whose capture the layout keeps per entered place. Where a path enters such a cycle, the function of the state it enters at declares the parameters it takes
	/// (`CycleParameter`) at its level, as the tree binds them, read from the world's cycle facts. A function that takes
	/// other parameters at another of its places takes those of the place its members above name: the members of its
	/// cycle's group on the path inside the fill, which the fold knows where the fill's root is the only member that can
	/// be on it, after those above the call, which it knows only where none is; where the places those can name take
	/// different parameters it is `closesCycle`, since there the parameters follow the path, unless
	/// `countsParametersOfEveryPlace`: a walk then counts those of each place the function has, which only adds a declaration
	/// a finding names, and the answer is always `hidings`. A depth-first walk that visits each state once meets the states,
	/// and the first declarations of a label with them, in the order the tree's walk first meets them, so each list keeps
	/// that order.
	func fillReentryHidings(ofFillsOf call: DeclarationID, enclosingKeys: KeySets.ID, pathLabels: Set<String>? = nil, countsParametersOfEveryPlace: Bool = false, states: inout ReentryFoldStates, work: inout Int) -> ReentryHidingsFold {
		typealias Step = ReentryFoldStates.Step
		typealias StateKey = ReentryFoldStates.StateKey
		typealias EntryParameters = ReentryFoldStates.EntryParameters
		typealias Declaration = SeamSignature.Hole.UncarriedDeclaration
		let callFills = reentryFillEdges(of: call)
		let ownFills = callFills.filter { !states.fillKeySets.holds($0.key, in: enclosingKeys) }
		let ownKeys = Set(ownFills.map(\.key))
		/// The set of keys inside the fills of `call`, a call inside the fills of `keySet`.
		func keySet(inside call: DeclarationID, fillEdges: [ReentryFillEdge], enclosedBy keySet: KeySets.ID) -> KeySets.ID {
			let keysOfCall = states.fillKeySets.set(ofFills: fillEdges, of: call)
			return states.fillKeySets.union(keySet, keysOfCall)
		}
		func fillKey(of text: String) -> Int {
			if let fillKey = states.fillKeyByText[text] {
				return fillKey
			} else {
				states.fillKeys.append(text)
				states.fillKeyByText[text] = states.fillKeys.count - 1
				return states.fillKeys.count - 1
			}
		}
		func recordPath(of fill: ReentryFillEdge) {
			guard states.pathEntriesByFillKey[fill.key] == nil else { return }
			states.pathEntriesByFillKey[fill.key] = Set(fill.hole.declarationsAboveFill.map { ReentryFoldStates.PathEntry(property: $0.property.asValidatedForDependencyCycles, concreteType: $0.concreteType) })
		}
		func closesCycleOnFillPath(_ declaration: DeclarationID, insideFillWithKey fillKey: Int) -> Bool {
			guard let entries = states.pathEntriesByFillKey[states.fillKeys[fillKey]], !entries.isEmpty, let property = property(of: declaration) else { return false }
			return entries.contains(ReentryFoldStates.PathEntry(property: property.asValidatedForDependencyCycles, concreteType: scope(of: declaration).instantiable.concreteInstantiable))
		}
		func stateIndex(_ key: StateKey) -> Int {
			if let state = states.stateByKey[key] {
				return state
			} else {
				states.stateKeys.append(key)
				states.stepsByState.append(nil)
				states.stateByKey.setValue(states.stateKeys.count - 1, for: key)
				return states.stateKeys.count - 1
			}
		}
		func indices(of added: [Declaration]) -> [Int] {
			states.declarations.append(contentsOf: added)
			return Array(states.declarations.count - added.count..<states.declarations.count)
		}
		/// The children of `declaration` by label, each with its place among what the declaration's body builds in order.
		func childrenByLabel(of declaration: DeclarationID) -> [String: (child: DeclarationID, buildPosition: Int32)] {
			if let children = states.childrenByDeclaration[declaration] {
				return children
			} else {
				var children = [String: (child: DeclarationID, buildPosition: Int32)]()
				for (child, edgeFact) in zip(edges(from: declaration), edgeFacts(from: Int(declaration))) {
					work += 1
					states.workOfStates += 1
					if let property = property(of: child), children[property.label] == nil {
						children[property.label] = (child, edgeFact.buildPosition)
					}
				}
				states.childrenByDeclaration[declaration] = children
				return children
			}
		}
		/// The place of the child `property` of `declaration` among what its body builds in order, or -1 for a forwarded property
		/// or an alias, which is no child and is declared before every child.
		func buildPosition(ofPropertyLabeled label: String, in declaration: DeclarationID) -> Int32 {
			childrenByLabel(of: declaration)[label]?.buildPosition ?? -1
		}
		/// The first of the declarations at `indices` of each label.
		func firstByLabel(_ indices: [Int]) -> [String: Int] {
			Dictionary(indices.map { (states.declarations[$0].property.label, $0) }, uniquingKeysWith: { first, _ in first })
		}
		/// The last of the places among what the body of `declaration` builds that `child`, its child labeled `label`, waits for,
		/// or -1 where the child's tree receives nothing that the body builds.
		func lastPositionAwaited(by child: DeclarationID, labeled label: String, of declaration: DeclarationID) -> Int32 {
			if let position = states.lastPositionsAwaitedByDeclaration[declaration]?[label] {
				return position
			} else {
				let received = receives.receivedIncludingFills(inRow: Int(child))
				work += received.count
				states.workOfStates += received.count
				let position = received.map { buildPosition(ofPropertyLabeled: propertyTable[Int($0)].label, in: declaration) }.max() ?? -1
				states.lastPositionsAwaitedByDeclaration[declaration, default: [:]][label] = position
				return position
			}
		}
		/// Whether the type of `scopeDeclaration`, `type`, builds `declaration`, a child of its own, after `call`, another one, only
		/// because it declares it after: not where the child waits for what the type builds with `call` or later.
		func canBeDeclaredBefore(_ call: Property, _ declaration: SeamSignature.Hole.UncarriedDeclaration, by type: TypeDescription, in scopeDeclaration: DeclarationID) -> Bool {
			let label = declaration.property.label
			let positionOfCall = buildPosition(ofPropertyLabeled: call.label, in: scopeDeclaration)
			guard declaration.declaringType == type, let (child, position) = childrenByLabel(of: scopeDeclaration)[label], position > positionOfCall else { return false }
			return lastPositionAwaited(by: child, labeled: label, of: scopeDeclaration) < positionOfCall
		}
		func notHandedOn(_ index: Int) -> Int {
			if states.indicesNotHandedOn.contains(index) {
				return index
			} else if let known = states.counterpartNotHandedOn[index] {
				return known
			} else {
				states.declarations.append(states.declarations[index])
				if states.indicesReceived.contains(index) {
					states.indicesReceived.insert(states.declarations.count - 1)
				}
				states.counterpartNotHandedOn[index] = states.declarations.count - 1
				states.indicesNotHandedOn.insert(states.declarations.count - 1)
				return states.declarations.count - 1
			}
		}
		func heldLazily(_ index: Int) -> Int {
			if let known = states.counterpartHeldLazily[index] {
				return known
			} else {
				states.declarations.append(states.declarations[index])
				states.counterpartHeldLazily[index] = states.declarations.count - 1
				states.indicesHeldLazily.insert(states.declarations.count - 1)
				return states.declarations.count - 1
			}
		}
		/// The first declaration of `label` that `step`, one of the steps of `state`, adds to the path.
		/// The type of `state` can't hand on what it builds only after the step's child, nor that child's own value, which isn't
		/// built yet where it is called: a builder that leads to a type receiving the same builder.
		func addedDeclaration(of label: String, by step: Step, from state: Int) -> Int? {
			guard let index = step.firstDeclarationByLabel[label] else { return nil }
			let scope = states.stateKeys[state].declaration
			guard !step.entersFill, let child = property(of: states.stateKeys[step.target].declaration), buildPosition(ofPropertyLabeled: label, in: scope) >= buildPosition(ofPropertyLabeled: child.label, in: scope) else { return index }
			return notHandedOn(index)
		}
		/// What the fill that `step`, one of the steps of `state`, enters holds of its own round.
		func roundOfFill(enteredBy step: Step, from state: Int) -> LabelsOfOwnRound? {
			let call = states.stateKeys[state].declaration
			let labelsByKey: [String: LabelsOfOwnRound]
			if let known = states.labelsOfOwnRoundByCall[call] {
				labelsByKey = known
			} else {
				labelsByKey = labelsOfOwnRound(ofFillsOf: call, work: &states.workOfStates)
				states.labelsOfOwnRoundByCall[call] = labelsByKey
			}
			return labelsByKey[states.fillKeys[states.stateKeys[step.target].fillKey]]
		}
		/// The declaration of `label` that tells the path after `step`, one of the steps of `state`, whether a call can hand the
		/// label on, where `first` tells the path before: the first on the path, unless the type of `state` declares the label
		/// again with the other answer. What the path hands on is its nearest declaration's value, or an older one in its place.
		func declarationInHand(of label: String, after step: Step, from state: Int, following first: Int?) -> Int? {
			let added = addedDeclaration(of: label, by: step, from: state)
			guard let first, let added else { return first ?? added }
			// What a type further in makes hides the value that the first only receives.
			guard states.indicesReceived.contains(added) || !states.indicesReceived.contains(first) else { return added }
			if states.indicesHeldLazily.contains(first) {
				// Only a declaration that a `@Sendable` function can take along makes up for the one in hand.
				guard states.indicesNotHandedOn.contains(added) || !states.declarations[added].property.propertyType.isPlainLazy else { return first }
			} else {
				guard states.indicesNotHandedOn.contains(first) != states.indicesNotHandedOn.contains(added) else { return first }
			}
			guard step.entersFill, !states.indicesNotHandedOn.contains(added) else { return added }
			// A fill that is handed its own declaration keeps the first, whose value may be older, unless every way to the fill's
			// place binds the label: then no type above the call is the nearest to declare it.
			guard let labels = roundOfFill(enteredBy: step, from: state), labels.all.contains(label) else { return first }
			return labels.heldLazily.contains(label) ? heldLazily(added) : added
		}
		func steps(of state: Int) -> [Step] {
			if let steps = states.stepsByState[state] {
				return steps
			} else {
				let key = states.stateKeys[state]
				let fillEdges = reentryFillEdges(of: key.declaration)
				let scopeDeclarations = indices(of: reentryScopeDeclarations(of: key.declaration))
				let firstInScopeByLabel = firstByLabel(scopeDeclarations)
				work += 1 + scopeDeclarations.count
				states.workOfStates += 1 + scopeDeclarations.count
				var steps = [Step]()
				// A declaration that closes a cycle on the path of the innermost fill's seam is not built (`closesCycleInSeamTree`).
				for child in edges(from: key.declaration).dropLast(fillEdges.count) where graph.nodes[Int(child)].key.leaf == .none && !closesCycleOnFillPath(child, insideFillWithKey: key.fillKey) {
					steps.append(Step(target: stateIndex(StateKey(declaration: child, keySet: key.keySet, fillKey: key.fillKey)), entersFill: false, addedDeclarations: scopeDeclarations, firstDeclarationByLabel: firstInScopeByLabel))
				}
				let nestedFills = fillEdges.filter { !states.fillKeySets.holds($0.key, in: key.keySet) }
				if !nestedFills.isEmpty {
					let fillDeclarations: [String: [Int]]
					if let known = states.fillDeclarationsByCall[key.declaration] {
						fillDeclarations = known
					} else {
						fillDeclarations = reentryFillDeclarations(ofFillsOf: key.declaration).mapValues { declarations in
							let added = indices(of: declarations.map(\.declaration))
							states.indicesNotHandedOn.formUnion(zip(added, declarations).lazy.filter(\.1.isLost).map(\.0))
							states.indicesReceived.formUnion(zip(added, declarations).lazy.filter(\.1.isReceived).map(\.0))
							return added
						}
						states.fillDeclarationsByCall[key.declaration] = fillDeclarations
					}
					let keysInsideNestedCall = keySet(inside: key.declaration, fillEdges: fillEdges, enclosedBy: key.keySet)
					for position in SeamSignature.Hole.inDeclarationOrder(nestedFills.map(\.hole)) {
						let nestedFill = nestedFills[position]
						recordPath(of: nestedFill)
						let addedDeclarations = scopeDeclarations + (fillDeclarations[nestedFill.key] ?? [])
						steps.append(Step(target: stateIndex(StateKey(declaration: nestedFill.target, keySet: keysInsideNestedCall, fillKey: fillKey(of: nestedFill.key))), entersFill: true, addedDeclarations: addedDeclarations, firstDeclarationByLabel: firstByLabel(addedDeclarations)))
					}
				}
				states.stepsByState[state] = steps
				return steps
			}
		}
		/// The strongly connected sets of the property steps between `reached`, the states reached from a fill's root every
		/// step taken, that hold a cycle, each state of one by the set's index, the members of each set, and whether every set
		/// is one simple cycle: each of its states takes one property step into it. A property's step stays in its fill, and the world keys a declaration
		/// by the type that declares it, so a cycle of property steps is a type that builds itself again inside one fill,
		/// which the tree closes on every path that reaches it; and a step that closes leads to a state of its identity,
		/// which builds the type of a state on the path and so leads back to that state's steps. So a step closes exactly
		/// where the property steps hold a cycle. Tarjan's walk on an explicit stack, each state and step once.
		func cycles(reaching reached: [Int]) -> (componentByState: [Int: Int], membersByComponent: [[Int]], isSimpleByComponent: [Bool]) {
			var indexByState = [Int: Int]()
			var lowLinkByState = [Int: Int]()
			var componentStack = [Int]()
			var isOnComponentStack = Set<Int>()
			var componentByState = [Int: Int]()
			var membersByComponent = [[Int]]()
			var isSimpleByComponent = [Bool]()
			for start in reached where indexByState[start] == nil {
				indexByState[start] = indexByState.count
				lowLinkByState[start] = indexByState[start]
				componentStack.append(start)
				isOnComponentStack.insert(start)
				var path = [(state: start, targets: steps(of: start).filter { !$0.entersFill }.map(\.target), next: 0)]
				while let (state, targets, next) = path.last {
					work += 1
					if next < targets.count {
						path[path.count - 1].next += 1
						let target = targets[next]
						if let targetIndex = indexByState[target] {
							if isOnComponentStack.contains(target), let lowLink = lowLinkByState[state], targetIndex < lowLink {
								lowLinkByState[state] = targetIndex
							}
						} else {
							indexByState[target] = indexByState.count
							lowLinkByState[target] = indexByState[target]
							componentStack.append(target)
							isOnComponentStack.insert(target)
							path.append((target, steps(of: target).filter { !$0.entersFill }.map(\.target), 0))
						}
					} else {
						path.removeLast()
						if let parent = path.last, let lowLink = lowLinkByState[state], let parentLowLink = lowLinkByState[parent.state], lowLink < parentLowLink {
							lowLinkByState[parent.state] = lowLink
						}
						guard lowLinkByState[state] == indexByState[state] else { continue }
						var members = [Int]()
						while let member = componentStack.popLast() {
							isOnComponentStack.remove(member)
							members.append(member)
							guard member != state else { break }
						}
						let memberSet = Set(members)
						// A set of one state holds a cycle only where the state builds itself again.
						guard members.count > 1 || targets.contains(state) else { continue }
						var isSimple = true
						for member in members {
							work += 1
							componentByState[member] = membersByComponent.count
							if steps(of: member).count(where: { !$0.entersFill && memberSet.contains($0.target) }) != 1 {
								isSimple = false
							}
						}
						membersByComponent.append(members)
						isSimpleByComponent.append(isSimple)
					}
				}
			}
			return (componentByState, membersByComponent, isSimpleByComponent)
		}
		/// How the fold answers the sets of `cycles(reaching:)` that are not one simple cycle: a set entered at one state only,
		/// the one target of steps into it from states outside it, that holds no cycle without that state, is folded at its
		/// entry; any other is a path set, whose states' steps follow the path (`pathSetEntries`), by the set's index. Either
		/// way the function of each state a walk enters a set at must take the same parameters at each of its places, or the
		/// fold answers `nil`. The steps alone decide it, each step and state once.
		func pathSetEntries(reached: [Int], componentByState: [Int: Int], membersByComponent: [[Int]], components: [Int]) -> [Int: Set<Int>]? {
			// No step reaches the fill's root (below), so it is a member of no set, and every entry is a step's target.
			var entriesByComponent = [Set<Int>](repeating: [], count: membersByComponent.count)
			for state in reached {
				for step in steps(of: state) {
					work += 1
					guard let component = componentByState[step.target], step.entersFill || componentByState[state] != component else { continue }
					entriesByComponent[component].insert(step.target)
				}
			}
			var entriesByPathSet = [Int: Set<Int>]()
			for component in components {
				let members = membersByComponent[component]
				let entries = entriesByComponent[component]
				if !countsParametersOfEveryPlace {
					for entry in entries.sorted() {
						guard case .same = entryParameters(of: entry) else { return nil }
					}
				}
				guard entries.count == 1, let entry = entries.first else {
					entriesByPathSet[component] = entries
					continue
				}
				// Kahn's walk of the set without its entry: it holds no cycle exactly when it visits every other member.
				let rest = members.filter { $0 != entry }
				let restSet = Set(rest)
				var stepsInByMember = [Int: Int]()
				for member in rest {
					for step in steps(of: member) where !step.entersFill && restSet.contains(step.target) {
						work += 1
						stepsInByMember[step.target, default: 0] += 1
					}
				}
				var ready = rest.filter { stepsInByMember[$0] == nil }
				var visitedCount = 0
				while let member = ready.popLast() {
					visitedCount += 1
					for step in steps(of: member) where !step.entersFill && restSet.contains(step.target) {
						work += 1
						stepsInByMember[step.target, default: 0] -= 1
						if stepsInByMember[step.target] == 0 {
							ready.append(step.target)
						}
					}
				}
				// A set that holds a cycle without its entry is a path set.
				if visitedCount != rest.count {
					entriesByPathSet[component] = entries
				}
			}
			return entriesByPathSet
		}
		/// The parameters the function of the declaration of `state` takes where a walk enters the state's cycle at it, as
		/// the tree declares them at the function's level of the path: each where the body first receives its label, taken by
		/// the function's type (`SeamSignature.Hole.UncarriedDeclaration.parameterTakingType`). Which place of the function a
		/// path builds follows the members of its group above it (`TypeFactsCyclePlaceMembers`),
		/// so where the places take different parameters the walk reads those of the place the members above the step that
		/// enters name, which each path of the walk keeps (`placeEntered(atDeclaration:after:)`).
		func entryParameters(of state: Int) -> EntryParameters {
			let declaration = states.stateKeys[state].declaration
			if let known = states.entryParametersByDeclaration[declaration] {
				return known
			} else {
				work += states.cycleParameters.solve(in: self)
				let places = states.cycleParameters.placesByDeclaration[declaration, default: []]
				let identities = (places.first?.parameters ?? []).map(\.identity)
				let entry: EntryParameters = if places.contains(where: { $0.parameters.map(\.identity) != identities }) {
					.differing
				} else {
					.same(entryIndices(of: places.first?.parameters ?? [], takenBy: declaration))
				}
				states.entryParametersByDeclaration[declaration] = entry
				return entry
			}
		}
		/// `parameters`, which the function of `declaration` takes, as declarations at its level: the index in `declarations` of the
		/// first of each label.
		func entryIndices(of parameters: [TypeFactsVariantCycleParameters.Parameter], takenBy declaration: DeclarationID) -> [String: Int] {
			let takingType = scope(of: declaration).instantiable.concreteInstantiable
			return firstByLabel(indices(of: parameters.map {
				Declaration(property: $0.parameter.property, declaringType: $0.receiver.type, declarationLocation: $0.receiver.declarationLocation, parameterTakingType: takingType, builtAfter: nil, reason: .other)
			}))
		}
		/// The parameters the function of `declaration` takes at any of its places, as declarations at its level: the first of each
		/// label in the order of the places, the only one a walk reads. Many places take the same labels, and a label is made a
		/// declaration for the first of them alone.
		func entryIndicesOfEveryPlace(ofDeclaration declaration: DeclarationID) -> [String: Int] {
			if let known = states.entryIndicesOfEveryPlaceByDeclaration[declaration] {
				return known
			} else {
				var indices = [String: Int]()
				for (_, parameters) in states.cycleParameters.placesByDeclaration[declaration, default: []] {
					work += 1 + parameters.count
					let added = parameters.filter { indices[$0.parameter.property.label] == nil }
					states.workOfStates += added.count
					indices.merge(entryIndices(of: added, takenBy: declaration)) { first, _ in first }
				}
				states.entryIndicesOfEveryPlaceByDeclaration[declaration] = indices
				return indices
			}
		}
		var isMemberOfGroupAboveCallByGroup = [Int32: Bool]()
		/// Whether a member of the cycle group `group` is above `call` on some path of the world to it, or is the call.
		func isMemberOfGroupAboveCall(_ group: Int32) -> Bool {
			let isAbove = isMemberOfGroupAboveCallByGroup[group] ?? {
				var isReached = Set<DeclarationID>()
				var pending = states.cycleParameters.declarationsByCycleGroup[group, default: []]
				while let declaration = pending.popLast() {
					guard isReached.insert(declaration).inserted else { continue }
					work += 1
					for child in edges(from: declaration) where !isReached.contains(child) {
						pending.append(child)
					}
				}
				return isReached.contains(call)
			}()
			isMemberOfGroupAboveCallByGroup[group] = isAbove
			return isAbove
		}
		var hiddenByFillKey = [String: DependencyTreeGenerator.FillReentryHidings]()
		var labelsMadeByHole = [ObjectIdentifier: Set<String>]()
		/// What the library makes on every way to `hole`, read once for all calls that pass a fill for it.
		func labelsMade(onEveryWayTo hole: SeamSignature.Hole) -> Set<String> {
			if let known = labelsMadeByHole[hole.identity] {
				return known
			} else {
				let labels = hole.labelsMadeOnEveryWay
				labelsMadeByHole[hole.identity] = labels
				return labels
			}
		}
		/// By the type that fills them, the labels that each of the call’s own places holds a value of.
		lazy var labelsHeldByFillingType = {
			var labelsByType = [TypeDescription: Set<String>]()
			for ownFill in ownFills {
				let labels = Set(ownFill.hole.fieldsOfEveryWay.lazy.filter { !$0.isSeamParameter }.map(\.property.label))
				states.workOfStates += 1 + labels.count
				labelsByType[scope(of: ownFill.target).instantiable.concreteInstantiable, default: labels].formIntersection(labels)
			}
			return labelsByType
		}()
		/// Whether a type above `call` in the world makes a value of `label`. The declarations beneath such types are found once.
		func isMadeAboveCall(_ label: String) -> Bool {
			if let known = states.declarationsBeneathMakersByLabel[label] {
				return known.contains(call)
			} else {
				var beneath = Set<DeclarationID>()
				var pending = (0..<Int32(declarationCount)).filter { declaration in
					scope(of: declaration).instantiable.dependencies.contains { !$0.source.isReceived && $0.property.label == label }
				}
				states.workOfStates += declarationCount
				while let declaration = pending.popLast() {
					for child in edges(from: declaration) where beneath.insert(child).inserted {
						states.workOfStates += 1
						pending.append(child)
					}
				}
				states.declarationsBeneathMakersByLabel[label] = beneath
				return beneath.contains(call)
			}
		}
		/// The labels of which a call of `calledScope`’s library type, behind a `@Sendable` function, hands the fill of `hole` the
		/// value of its own round, though the fill’s place, filled by `fillingType`, holds one that stays outside that function: the
		/// library makes each on every way to its place. Where another place of the same filling type holds none, the function may
		/// need the one from further out, which it can’t read if a type above the call makes it. A library type that leads to its
		/// place both by plain and by `Sendable` builders is handed a level that holds none.
		func labelsHandedAnew(onEveryWayTo hole: SeamSignature.Hole, by calledScope: ConstructionScope, filledBy fillingType: TypeDescription) -> Set<String> {
			let labels = labelsMade(onEveryWayTo: hole)
			guard !labels.isEmpty else { return [] }
			let key = SeamSignature.ScopeEnum.rootKey(of: hole)
			let hasLevelsOfBothKinds = calledScope.calledBuilders?.enumsByKey[.init(seamType: key.seamType, holeType: key.holeType, isSendable: !key.isSendable)] != nil
			let labelsHeld = labelsHeldByFillingType[fillingType, default: []]
			return labels.filter { labelsHeld.contains($0) || !hasLevelsOfBothKinds && !isMadeAboveCall($0) }
		}
		// When this fold first met each state. Other folds number the states too, so only this orders what the fold records.
		var orderByState = [Int: Int]()
		let keysInsideCall = keySet(inside: call, fillEdges: callFills, enclosedBy: enclosingKeys)
		for position in SeamSignature.Hole.inDeclarationOrder(ownFills.map(\.hole)) {
			let pathHole = ownFills[position].hole
			recordPath(of: ownFills[position])
			let root = stateIndex(StateKey(declaration: ownFills[position].target, keySet: keysInsideCall, fillKey: fillKey(of: ownFills[position].key)))
			// Every state the fill's tree can reach, every step taken.
			var reached = [root]
			var isReached: Set<Int> = [root]
			var cursor = 0
			while cursor < reached.count {
				let state = reached[cursor]
				cursor += 1
				work += 1
				if orderByState[state] == nil {
					orderByState[state] = orderByState.count
				}
				for step in steps(of: state) where isReached.insert(step.target).inserted {
					reached.append(step.target)
				}
			}
			// What each state that re-enters one of the call's own fills hides from it, at the first visit of the state.
			func reenteringEdges(of state: Int) -> [ReentryFillEdge] {
				let key = states.stateKeys[state]
				return reentryFillEdges(of: key.declaration).filter { ownKeys.contains($0.key) && states.fillKeySets.holds($0.key, in: key.keySet) }
			}
			// A fill whose tree, every step walked, re-enters none of the call's own fills hides nothing from it, whichever
			// steps close; where its re-entering calls are beneath a path set, a step can close on some paths to them only, and
			// the fold records every candidate first declaration (`pathSetEntries`). Which steps close inside a set no re-entering call is
			// beneath changes nothing a path to such a call meets, so the fold leaves those sets out, and the walk below
			// takes no step to a state from which no re-entering call is reached.
			let (componentByState, membersByComponent, isSimpleByComponent) = cycles(reaching: reached)
			// The states from which a step reaches a re-entering call, the call's own state among them: back from each such
			// state over the steps into it, each step once.
			var stepsInto = [Int: [Int]]()
			var reachesReentry = Set<Int>()
			var pendingBack = [Int]()
			for state in reached {
				work += 1
				for step in steps(of: state) {
					stepsInto[step.target, default: []].append(state)
				}
				if !reenteringEdges(of: state).isEmpty, reachesReentry.insert(state).inserted {
					pendingBack.append(state)
				}
			}
			while let state = pendingBack.popLast() {
				for source in stepsInto[state, default: []] where reachesReentry.insert(source).inserted {
					work += 1
					pendingBack.append(source)
				}
			}
			// A set's states reach each other, so one member tells whether a re-entering call is beneath the set.
			let setsAboveReentry = membersByComponent.indices.filter { reachesReentry.contains(membersByComponent[$0][0]) }
			let allSimple = setsAboveReentry.allSatisfy { isSimpleByComponent[$0] }
			/// The place of the function of `declaration`, whose places take different parameters, that a step into its cycle
			/// builds after `membersOnPath`, the declarations on a cycle on the path to it inside the innermost fill, outermost first, where
			/// the members of its group above name one, or several taking the same parameters; `nil` where they do not. Above the
			/// call, where no member of the group can be, a place keeps what `membersOnPath` gives it alone. Elsewhere any members
			/// can stand, and a member inside the fill can hide one above the call from the place. So a place fits where some of
			/// the members it keeps, standing above the call, and `membersOnPath` beneath them give it those members again.
			func placeEntered(atDeclaration declaration: DeclarationID, after membersOnPath: [DeclarationID]) -> (place: TypeFactsCycleFunctionParameters.Place, parameters: [TypeFactsVariantCycleParameters.Parameter])? {
				var placeMembers = states.cycleParameters.placeMembers
				func membersKept(beneath membersAboveCall: some Sequence<DeclarationID>) -> [DeclarationID] {
					placeMembers.members(above: declaration, on: membersAboveCall + membersOnPath, in: self)
				}
				let isMemberAboveCall = isMemberOfGroupAboveCall(states.cycleParameters.cycleGroups[Int(declaration)])
				let keptInsideFill = membersKept(beneath: [])
				let candidates = states.cycleParameters.placesByDeclaration[declaration, default: []].filter {
					let members = $0.place.componentMembersAbove
					return if isMemberAboveCall {
						(0...members.count).contains { membersKept(beneath: members.prefix($0)) == members }
					} else {
						members == keptInsideFill
					}
				}
				guard let first = candidates.first, !candidates.contains(where: { $0.parameters.map(\.identity) != first.parameters.map(\.identity) }) else { return nil }
				return first
			}
			// Beside a set that is not one simple cycle, the members of a group on a path follow the path through it, so the
			// walk keeps none (only `placeEntered` and the visit key read them), and a set entered at one state has no entry that would.
			let keepsMembersOnPath = allSimple
			/// The cycle groups whose members on a path to each state can still name the place a step into a cycle builds beneath
			/// it (`placeEntered(atDeclaration:after:)`, which reads only the members of the entered declaration’s group): the
			/// groups of the states whose places take different parameters that the state reaches over steps entering no fill,
			/// which leave the members above behind, and one last step. The members of any other group name no place beneath the
			/// state, so the walk visits a state once per members it keeps of these groups, not once per path through the cycles
			/// above it. Each such group is walked back once over the steps into the states, so the cost is the deciding groups
			/// times the steps above their states.
			var decidingGroupsByState: [Int: Set<Int32>]?
			func decidingGroups(of state: Int) -> Set<Int32> {
				if let decidingGroupsByState {
					return decidingGroupsByState[state, default: []]
				} else {
					var targetsByGroup = [Int32: [Int]]()
					for target in reached where componentByState[target] != nil {
						work += 1
						if case .differing = entryParameters(of: target) {
							targetsByGroup[states.cycleParameters.cycleGroups[Int(states.stateKeys[target].declaration)], default: []].append(target)
						}
					}
					var byState = [Int: Set<Int32>]()
					for (group, targets) in targetsByGroup {
						var isMarked = Set<Int>()
						var pending = targets.flatMap { stepsInto[$0, default: []] }
						while let marked = pending.popLast() {
							guard isMarked.insert(marked).inserted else { continue }
							work += 1
							byState[marked, default: []].insert(group)
							for source in stepsInto[marked, default: []] where !isMarked.contains(source) {
								work += steps(of: source).count
								if steps(of: source).contains(where: { $0.target == marked && !$0.entersFill }) {
									pending.append(source)
								}
							}
						}
					}
					decidingGroupsByState = byState
					return byState[state, default: []]
				}
			}
			var entriesByPathSet = [Int: Set<Int>]()
			if !allSimple {
				guard let found = pathSetEntries(reached: reached, componentByState: componentByState, membersByComponent: membersByComponent, components: setsAboveReentry) else { return .closesCycle }
				entriesByPathSet = found
			}
			/// The states of path set `component` a path from `start` that passes no `avoided` reaches, each state and step once,
			/// walked once for each start and avoided state of a set: the fold asks it per label, declarer and target.
			var reachedAvoiding = [[Int]: Set<Int>]()
			/// Whether a path from `start` inside path set `component` that passes no `avoided` reaches `target`.
			func pathSetReaches(_ target: Int, from start: Int, avoiding avoided: Int, in component: Int) -> Bool {
				if let reached = reachedAvoiding[[start, avoided, component]] {
					return reached.contains(target)
				} else {
					var isReached: Set<Int> = [start]
					var pending = Array(isReached)
					while let state = pending.popLast() {
						work += 1
						for step in steps(of: state) where !step.entersFill && componentByState[step.target] == component && step.target != avoided && isReached.insert(step.target).inserted {
							pending.append(step.target)
						}
					}
					reachedAvoiding[[start, avoided, component]] = isReached
					return isReached.contains(target)
				}
			}
			/// Whether a path from `start` inside path set `component` that passes none of `avoided` reaches `target`, each
			/// state and step once.
			func pathSetReaches(_ target: Int, from start: Int, avoidingAll avoided: Set<Int>, in component: Int) -> Bool {
				var isReached: Set<Int> = [start]
				var pending = [start]
				while let state = pending.popLast() {
					work += 1
					guard state != target else { return true }
					for step in steps(of: state) where !step.entersFill && componentByState[step.target] == component && !avoided.contains(step.target) && isReached.insert(step.target).inserted {
						pending.append(step.target)
					}
				}
				return false
			}
			/// The states of path set `component` whose scopes declare `label` before one of their steps into the set, or by such a step's
			/// child, which is then a value that no call can hand on (`addedDeclaration(of:by:from:)`). A body builds its children in
			/// order, so a declaration built after every step's child is no declaration on the paths through the state (2.4.5's
			/// builder of the child is declared before it, and reads the label from above). One built before only some is counted too: it is then one more candidate
			/// first declaration (`candidateFirstDeclarations(reaching:)`), which only adds a declaration a finding names.
			func pathSetDeclarers(of label: String, in component: Int) -> [Int: Int] {
				var declarers = [Int: Int]()
				for member in membersByComponent[component] {
					work += 1
					let stepsIntoSet = steps(of: member).filter { !$0.entersFill && componentByState[$0.target] == component }
					guard let index = stepsIntoSet.first?.firstDeclarationByLabel[label] else { continue }
					let scope = states.stateKeys[member].declaration
					// A forwarded property or an alias, which is no child, is declared before every child.
					let labelPosition = buildPosition(ofPropertyLabeled: label, in: scope)
					let children = stepsIntoSet.compactMap { property(of: states.stateKeys[$0.target].declaration) }
					if children.contains(where: { buildPosition(ofPropertyLabeled: $0.label, in: scope) >= labelPosition }) {
						declarers[member] = children.allSatisfy { buildPosition(ofPropertyLabeled: $0.label, in: scope) > labelPosition } ? index : notHandedOn(index)
					}
				}
				return declarers
			}
			/// The states that a path from `root` reaches through a `@Sendable` function, each state and step at most twice. Without
			/// `passingRootAgain` no path goes on from `root` a second time, where its place holds the values of a new round.
			func statesBehindSendableFunctions(from root: Int, passingRootAgain: Bool) -> Set<Int> {
				var reached: Set<Int> = [root]
				var behind = Set<Int>()
				var pending = [root]
				while let state = pending.popLast() {
					work += 1
					let isBehind = behind.contains(state)
					for step in steps(of: state) where passingRootAgain || step.target != root {
						if isBehind || isBuiltInSendableFunctionOfItsOwn(states.stateKeys[step.target].declaration) {
							if behind.insert(step.target).inserted {
								pending.append(step.target)
							}
						} else if reached.insert(step.target).inserted {
							pending.append(step.target)
						}
					}
				}
				return behind
			}
			// Only a place that holds a field of its own asks, once a call builds its library type again.
			lazy var statesBehind = statesBehindSendableFunctions(from: root, passingRootAgain: true)
			lazy var statesBehindInOneRound = statesBehindSendableFunctions(from: root, passingRootAgain: false)
			var visited = Set<Int>()
			var pending = [root]
			var reachesReenteringCall = false
			/// The fills that already hide what `pathHole` leaves outside its function: many calls beneath it can make one fill.
			var keysToldOfPlace = Set<String>()
			while let state = pending.popLast() {
				guard visited.insert(state).inserted else { continue }
				work += 1
				let declaration = states.stateKeys[state].declaration
				for fillEdge in reenteringEdges(of: state) {
					reachesReenteringCall = true
					var hidden = hiddenByFillKey.removeValue(forKey: fillEdge.key) ?? DependencyTreeGenerator.FillReentryHidings()
					for uncarried in fillEdge.hole.uncarriedDeclarationsOfEveryWay {
						hidden.calledCopyDeclarations[uncarried.property.label, default: []].append(uncarried)
					}
					if keysToldOfPlace.insert(fillEdge.key).inserted {
						let declarations = pathHole.uncarriedDeclarationsOfEveryWay
						work += declarations.count
						hidden.add(declarationsOutsideReenteringPlace: declarations)
					}
					if let property = property(of: declaration) {
						let calledType = scope(of: declaration).instantiable.concreteInstantiable
						let place = SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(pathHole)
						let isBehindSendableFunction = statesBehind.contains(state)
						// A value of the place stays outside the `@Sendable` function, but where the library type opened there makes one on
						// every way to its place, the call hands the fill the one of its own round.
						let labelsMadeAnew = isBehindSendableFunction ? labelsHandedAnew(onEveryWayTo: fillEdge.hole, by: scope(of: declaration), filledBy: scope(of: ownFills[position].target).instantiable.concreteInstantiable) : []
						for field in pathHole.fieldsOfEveryWay where !field.isSeamParameter && !labelsMadeAnew.contains(field.property.label) {
							hidden.fieldsOfReenteringPlaces[field.property.label, default: []].append(SeamSignature.Hole.FieldOfReenteringPlace(field: field, reenteringPlace: place, callProperty: property, calledSeam: calledType, isBehindSendableFunction: statesBehindInOneRound.contains(state)))
							if isBehindSendableFunction {
								hidden.labelsOfFieldsBehindSendableFunctions.insert(field.property.label)
							}
						}
					}
					hiddenByFillKey[fillEdge.key] = hidden
				}
				for step in steps(of: state).reversed() where !visited.contains(step.target) {
					pending.append(step.target)
				}
			}
			// The calls that some path from the root reaches through a `@Sendable` function, whose level takes no value.
			var visitedBehindSendableFunction = Set<Int>()
			pending = visited.filter { $0 != root && isBuiltInSendableFunctionOfItsOwn(states.stateKeys[$0].declaration) }
			while let state = pending.popLast() {
				guard visitedBehindSendableFunction.insert(state).inserted else { continue }
				work += 1
				for fillEdge in reenteringEdges(of: state) {
					hiddenByFillKey[fillEdge.key]?.labelsOfReenteringPlacesNotHandedOn.formUnion(pathHole.fieldsOfEveryWay.lazy.filter { !$0.isSeamParameter }.map(\.property.label))
				}
				pending += steps(of: state).map(\.target)
			}
			// Each label's first declaration on the paths to each re-entering call, with the type that makes the call's
			// scope's parent, a state visited once per first declaration of each label it is reached with.
			// No path declaration hides anything from a fill no call inside it re-enters.
			guard reachesReenteringCall else { continue }
			var labels = [String]()
			var seenLabels = Set<String>()
			for state in visited.sorted() {
				for step in steps(of: state) {
					for index in step.addedDeclarations where seenLabels.insert(states.declarations[index].property.label).inserted {
						labels.append(states.declarations[index].property.label)
					}
				}
			}
			/// A state with the first declaration of the label on the path to it, the state before it, and, for a state of a
			/// cycle, the state the path entered the cycle at, back to which the step closes.
			struct Frame {
				let state: Int
				let firstDeclaration: Int?
				let parent: Int?
				let cycleEntry: Int?
				/// The declarations on a cycle on the path to the state inside the innermost fill the path entered, that fill's
				/// root first, which decide the place a step into a cycle builds (`placeEntered(atDeclaration:after:)`): a fill's
				/// function is a scope of its own, so members outside it name no place inside it.
				let membersOnPath: [DeclarationID]
			}
			struct Visit: Hashable {
				let state: Int
				let firstDeclaration: Int?
				let cycleEntry: Int?
				let membersOnPath: [DeclarationID]
			}
			/// The call that each state makes from the state before it.
			var callsByState = [Int: [Int: DependencyTreeGenerator.DeclarationOnPathToReenteringCall.Call]]()
			for label in labels.sorted() where pathLabels?.contains(label) ?? true {
				var visitedWithFirst = Set<Visit>()
				// A fill's root is the declaration its fill edge leads to, which no property step reaches, so no walk enters a cycle
				// at it, and its function takes no cycle parameter there.
				let rootDeclaration = states.stateKeys[root].declaration
				var frames = [Frame(state: root, firstDeclaration: nil, parent: nil, cycleEntry: componentByState[root] == nil ? nil : root, membersOnPath: keepsMembersOnPath && isOnCycle(rootDeclaration) ? [rootDeclaration] : [])]
				while let frame = frames.popLast() {
					work += 1
					if let firstDeclaration = frame.firstDeclaration, let parent = frame.parent, let property = property(of: states.stateKeys[frame.state].declaration) {
						let reenteringEdges = reenteringEdges(of: frame.state)
						if !reenteringEdges.isEmpty {
							let callingType = scope(of: states.stateKeys[parent].declaration).instantiable.concreteInstantiable
							let call: DependencyTreeGenerator.DeclarationOnPathToReenteringCall.Call
							if let known = callsByState[frame.state]?[parent] {
								call = known
							} else {
								let calledType = scope(of: states.stateKeys[frame.state].declaration).instantiable.concreteInstantiable
								call = DependencyTreeGenerator.DeclarationOnPathToReenteringCall.Call(pathHole: pathHole, callingType: callingType, callProperty: property, calledSeam: calledType, isMadeByFill: steps(of: parent).last?.entersFill == true)
								callsByState[frame.state, default: [:]][parent] = call
							}
							let canBeDeclaredBeforeCall = !isBuiltInSendableFunctionOfItsOwn(states.stateKeys[frame.state].declaration) && canBeDeclaredBefore(property, states.declarations[firstDeclaration], by: callingType, in: states.stateKeys[parent].declaration)
							let declaration = states.sharedDeclarations[firstDeclaration] ?? .init(states.declarations[firstDeclaration])
							states.sharedDeclarations[firstDeclaration] = declaration
							for fillEdge in reenteringEdges {
								// The function that a `Sendable` builder’s fill opens takes no plain `LazilyInstantiated` along.
								let isHandedOn = !states.indicesNotHandedOn.contains(firstDeclaration) && !(fillEdge.hole.isSendable && states.indicesHeldLazily.contains(firstDeclaration))
								let declarationOnPath = DependencyTreeGenerator.DeclarationOnPathToReenteringCall(declaration: declaration, isHandedOn: isHandedOn, isReceived: states.indicesReceived.contains(firstDeclaration), call: call, canBeDeclaredBeforeCall: canBeDeclaredBeforeCall)
								var hidden = hiddenByFillKey.removeValue(forKey: fillEdge.key) ?? DependencyTreeGenerator.FillReentryHidings()
								hidden.pathDeclarations[label, default: []].append(declarationOnPath)
								hiddenByFillKey[fillEdge.key] = hidden
							}
						}
					}
					// The members of a group no step beneath the state enters change nothing the walk records beneath it.
					// A deciding group comes of a place taking other parameters, so of solved cycle facts, which `cycleGroups` holds.
					var decidingMembers = [DeclarationID]()
					if !frame.membersOnPath.isEmpty, case let groups = decidingGroups(of: frame.state), !groups.isEmpty {
						decidingMembers = frame.membersOnPath.filter { groups.contains(states.cycleParameters.cycleGroups[Int($0)]) }
					}
					guard visitedWithFirst.insert(Visit(state: frame.state, firstDeclaration: frame.firstDeclaration, cycleEntry: frame.cycleEntry, membersOnPath: decidingMembers)).inserted else { continue }
					/// The steps the walk takes from `frame`, with the frame they are taken from: its own, and, for a step into a path
					/// set, the steps out of the set from each of its states, each from a frame of that state carrying the label's
					/// first declaration on every path through the set, or `nil` where that follows the path.
					var takenSteps = [(frame: Frame, step: Step)]()
					for step in steps(of: frame.state).reversed() where reachesReentry.contains(step.target) {
						guard let component = componentByState[step.target], let entries = entriesByPathSet[component], step.entersFill || componentByState[frame.state] != component else {
							takenSteps.append((frame, step))
							continue
						}
						let entry = step.target
						let entryDeclarations = switch entryParameters(of: entry) {
						case let .same(parameters):
							parameters
						case .differing:
							// Found here only where the parameters of every place count (`pathSetEntries`).
							entryIndicesOfEveryPlace(ofDeclaration: states.stateKeys[entry].declaration)
						}
						let firstAbove = declarationInHand(of: label, after: step, from: frame.state, following: frame.firstDeclaration) ?? entryDeclarations[label]
						guard visitedWithFirst.insert(Visit(state: entry, firstDeclaration: firstAbove, cycleEntry: entry, membersOnPath: [])).inserted, entries.contains(entry) else { continue }
						let declarers = pathSetDeclarers(of: label, in: component)
						/// The first declaration of the label on every path that enters the set at `entry` and reaches `target`, a
						/// state of the set other than the entry, before `target` adds its own: `.some(nil)` for none, and `nil` where
						/// that follows the path – two states of the set on such paths declare it, or one that some of them pass and
						/// others do not – where the fold records every candidate (`candidateFirstDeclarations(reaching:)`).
						func firstDeclaration(reaching target: Int) -> Int?? {
							if let firstAbove {
								return .some(firstAbove)
							} else {
								// A declarer is on a path to the target only where the entry reaches it without the target, and it
								// reaches the target without the entry, back to which the step closes.
								let onPaths = declarers.filter { declarer, _ in
									declarer != target && (declarer == entry || pathSetReaches(declarer, from: entry, avoiding: target, in: component) && pathSetReaches(target, from: declarer, avoiding: entry, in: component))
								}
								guard let (declarer, declaration) = onPaths.first, onPaths.count == 1 else { return onPaths.isEmpty ? .some(nil) : nil }
								// The entry, or a declarer every path to the target passes, comes first on each; one that only some pass
								// is first on those and absent on the rest. A call closing on the target from a state of the set beneath
								// that declares the label again passes the target's own (`NodeRecords`' closed-on arguments).
								return declarer == entry || !pathSetReaches(target, from: entry, avoiding: declarer, in: component) ? .some(declaration) : nil
							}
						}
						/// Every declaration that is first on some path entered at `entry` to `target`, a state of the set other than
						/// the entry, before `target` adds its own, and `nil` where some path declares none, in state order: where
						/// `firstDeclaration(reaching:)` does not decide one for every path, the place a call builds says which
						/// (`NodeRecords`' entered places), so the fold records each candidate. A declarer on the paths that another
						/// always precedes is recorded too, which only adds a declaration a finding names.
						func candidateFirstDeclarations(reaching target: Int) -> [Int?] {
							if let declaration = declarers[entry] {
								return [declaration]
							} else {
								let onPaths = declarers.sorted { orderByState[$0.key, default: 0] < orderByState[$1.key, default: 0] }.filter { declarer, _ in
									declarer != target && pathSetReaches(declarer, from: entry, avoiding: target, in: component) && pathSetReaches(target, from: declarer, avoiding: entry, in: component)
								}
								var candidates = [Int?]()
								if pathSetReaches(target, from: entry, avoidingAll: Set(onPaths.map(\.key)), in: component) {
									candidates.append(nil)
								}
								for (_, declaration) in onPaths where !candidates.contains(declaration) {
									candidates.append(declaration)
								}
								return candidates
							}
						}
						// No member of a set re-enters the call's fills: a declaration with re-entering fill edges is a call leaf, which
						// takes no property step. A seam call's leaf scope holds its hole arguments and builds no property
						// (`createSeamScopeMapping`), and a public mock call's leaf builds no child of the dependencies its signature
						// declares (`publicMockLeafInstantiable`). So only the steps out of the set lead to a re-entering call.
						let members = membersByComponent[component].sorted { orderByState[$0, default: 0] < orderByState[$1, default: 0] }
						let passesSendableFunction = members.contains { isBuiltInSendableFunctionOfItsOwn(states.stateKeys[$0].declaration) }
						for member in members {
							// A path leaves the set from any of its states, each of which the entry reaches.
							var firstsBeforeMember: [Int?]?
							for exit in steps(of: member).reversed() where reachesReentry.contains(exit.target) && (exit.entersFill || componentByState[exit.target] != component) {
								// No declaration before the member leaves the first to the path beneath the exit.
								let firsts = firstsBeforeMember ?? (member == entry ? [firstAbove] : firstDeclaration(reaching: member).map { [$0] } ?? candidateFirstDeclarations(reaching: member))
								firstsBeforeMember = firsts
								for declared in firsts {
									let first = passesSendableFunction ? declared.map(notHandedOn) : declared
									takenSteps.append((Frame(state: member, firstDeclaration: first, parent: nil, cycleEntry: nil, membersOnPath: []), exit))
								}
							}
						}
					}
					for (frame, step) in takenSteps {
						let cycleEntry: Int?
						// The parameters of the function of the state where the step enters a cycle, declared at its level.
						var entryDeclarations = [String: Int]()
						if let component = componentByState[step.target] {
							if !step.entersFill, componentByState[frame.state] == component, let entry = frame.cycleEntry {
								// The step back to where the path entered the cycle closes it: the tree walks nothing beneath it.
								guard step.target != entry else { continue }
								cycleEntry = entry
							} else {
								cycleEntry = step.target
								switch entryParameters(of: step.target) {
								case let .same(parameters):
									entryDeclarations = parameters
								case .differing:
									let declaration = states.stateKeys[step.target].declaration
									// Where the walk keeps no members on its path, they name no place.
									if keepsMembersOnPath, let entered = placeEntered(atDeclaration: declaration, after: frame.membersOnPath) {
										let parameters = states.entryIndicesByPlace[entered.place] ?? entryIndices(of: entered.parameters, takenBy: declaration)
										states.entryIndicesByPlace[entered.place] = parameters
										entryDeclarations = parameters
									} else if countsParametersOfEveryPlace {
										entryDeclarations = entryIndicesOfEveryPlace(ofDeclaration: declaration)
									} else {
										return .closesCycle
									}
								}
							}
						} else {
							cycleEntry = nil
						}
						let targetDeclaration = states.stateKeys[step.target].declaration
						let declared = declarationInHand(of: label, after: step, from: frame.state, following: frame.firstDeclaration) ?? entryDeclarations[label]
						let firstDeclaration = isBuiltInSendableFunctionOfItsOwn(targetDeclaration) ? declared.map(notHandedOn) : declared
						frames.append(Frame(state: step.target, firstDeclaration: firstDeclaration, parent: frame.state, cycleEntry: cycleEntry, membersOnPath: (step.entersFill ? [] : frame.membersOnPath) + (keepsMembersOnPath && isOnCycle(targetDeclaration) ? [targetDeclaration] : [])))
					}
				}
			}
		}
		return .hidings(hiddenByFillKey)
	}

	/// What `fillReentryHidings(ofFillsOf:enclosingKeys:pathLabels:work:)` answers where the calls make fills of their own, as
	/// in a mock written from its types' bodies: a call inside the fills that passes one of them on hides only what its own
	/// copy of the place leaves uncarried, whatever lies on the way to it, so no path matters and a loop beneath the fills
	/// asks nothing. Where the called type forwards a value that a place doesn’t hold, the call’s own copy of the place gets the
	/// value of that call.
	///
	/// Visits each declaration beneath the call's own fills once, so it grows with the types beneath them, never with the
	/// paths.
	func hidingsWhereEachCallMakesItsFills(ofFillsOf call: DeclarationID, enclosingKeys: KeySets.ID, in fillKeySets: FillKeySets) -> [String: DependencyTreeGenerator.FillReentryHidings] {
		var work = 0
		defer { GenerationWork.record(work, by: .findingDeclarationsHiddenByReenteringCalls) }
		let ownFills = reentryFillEdges(of: call).filter { !fillKeySets.holds($0.key, in: enclosingKeys) }
		let ownKeys = Set(ownFills.map(\.key))
		var hidings = [String: DependencyTreeGenerator.FillReentryHidings]()
		var seen = Set(ownFills.map(\.target))
		var pending = ownFills.map(\.target)
		while let declaration = pending.popLast() {
			work += 1
			for fillEdge in reentryFillEdges(of: declaration) where ownKeys.contains(fillEdge.key) {
				for uncarried in fillEdge.hole.uncarriedDeclarationsOfEveryWay {
					work += 1
					hidings[fillEdge.key, default: .init()].calledCopyDeclarations[uncarried.property.label, default: []].append(uncarried)
				}
			}
			for child in edges(from: declaration) where graph.nodes[Int(child)].key.leaf == .none && seen.insert(child).inserted {
				work += 1
				pending.append(child)
			}
		}
		return hidings
	}
}

extension Property.PropertyType {
	/// Whether a property of this kind is a `LazilyInstantiated`, which isn’t `Sendable` whatever it holds.
	fileprivate var isPlainLazy: Bool {
		isLazilyInstantiated && !isSendable
	}
}
