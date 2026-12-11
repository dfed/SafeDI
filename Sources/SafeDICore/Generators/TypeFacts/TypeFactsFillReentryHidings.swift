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

	/// The fill edges of `declaration`, in the order its scope passes them; none for a declaration that makes no call
	/// that passes fills.
	func reentryFillEdges(of declaration: DeclarationID) -> [ReentryFillEdge] {
		let edges = edges(from: declaration)
		let fillIndices = fillIndices(ofEdgesIn: edges.indices)
		guard !fillIndices.isEmpty else { return [] }
		// Read once: `ConstructionScope.holeArguments` makes each argument's scope every time it is read.
		let holeArguments = scope(of: declaration).holeArguments
		return fillIndices.compactMap { index in
			let fill = fill(index)
			// Neither subscript can trap: the world makes a fill of each `.fill` among the call's `holeArguments`, recording its
			// index there as `holeIndex`, and `fillIndices(ofEdgesIn:)` returns only fills whose edge is among `edges`.
			guard case let .fill(hole, _, _) = holeArguments[Int(fill.holeIndex)] else { return nil }
			return ReentryFillEdge(key: ScopeGenerator.fillKey(of: hole), hole: hole, target: edges[Int(fill.edge)])
		}
	}

	/// What each fill of `call` that `enclosingKeys` does not hold declares for the scopes beneath it, by the fill's key,
	/// as the tree's fill generator binds it (`declarationsBound(by:…)` in `SeamBuilderParameters`): the declarations its
	/// places' structs do not carry, each label once, then the fields it binds from its struct.
	func reentryFillDeclarations(ofFillsOf call: DeclarationID) -> [String: [SeamSignature.Hole.UncarriedDeclaration]] {
		let scope = scope(of: call)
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
			// Made once for the call's record (`callDispatchers(ofCall:)`).
			madeDispatchers: callDispatchers(ofCall: call),
		)
		var declarationsByKey = [String: [SeamSignature.Hole.UncarriedDeclaration]]()
		for (fill, _, _) in callFills.fills {
			let (boundFill, boundFields) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
			var declarations = [SeamSignature.Hole.UncarriedDeclaration]()
			var seenLabels = Set<String>()
			for place in boundFill.caseHoles {
				for declaration in place.uncarriedDeclarations where seenLabels.insert(declaration.property.label).inserted {
					declarations.append(SeamSignature.Hole.UncarriedDeclaration(property: declaration.property, declaringType: declaration.declaringType, declarationLocation: declaration.declarationLocation, parameterTakingType: declaration.parameterTakingType, builtAfter: nil, reason: .other))
				}
			}
			for field in boundFields {
				declarations.append(SeamSignature.Hole.UncarriedDeclaration(property: field.property, declaringType: field.declaringType, declarationLocation: field.declarationLocation, parameterTakingType: field.parameterTakingType, builtAfter: nil, reason: .other))
			}
			declarationsByKey[fill.key] = declarations
		}
		return declarationsByKey
	}

	/// What the scope of `declaration` declares for the scopes beneath it: its children and aliases, and its forwarded
	/// properties, as the tree's walk counts them (`declarationsBound(by:…)` in `SeamBuilderParameters`).
	func reentryScopeDeclarations(of declaration: DeclarationID) -> [SeamSignature.Hole.UncarriedDeclaration] {
		let instantiable = scope(of: declaration).instantiable
		return instantiable.dependencies.compactMap { dependency in
			switch dependency.source {
			case .instantiated, .aliased, .forwarded:
				SeamSignature.Hole.UncarriedDeclaration(property: dependency.property, declaringType: instantiable.concreteInstantiable, declarationLocation: dependency.declarationLocation, builtAfter: nil, reason: .other)
			case .received:
				nil
			}
		}
	}

	/// What folding one call's fills over the world comes to.
	enum ReentryHidingsFold {
		/// What the calls inside the call's fills hide from each of its own fills, by the fill's key.
		case hidings([String: DependencyTreeGenerator.FillReentryHidings])
		/// A declaration of the tree of some fill that can re-enter closes a cycle, which a declaration of the world, met on
		/// every path, cannot say all of: the tree's walk is the answer.
		case closesCycle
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
	/// holds no cycle without that state (`foldsAtOneEntry`): every cycle of it passes the entry, so a path from the entry
	/// meets no other state twice and the step that closes is again the one back to the entry. There the members of a
	/// group on a path follow the path through the set, so the fold keeps none, and a fill one of whose sets is entered
	/// at a function whose places take different parameters is `closesCycle`.
	/// A fill whose tree holds any other cycle and can re-enter is `closesCycle`, since there which step closes follows the
	/// path. Where a path enters such a cycle, the function of the state it enters at declares the parameters it takes
	/// (`CycleParameter`) at its level, as the tree binds them, read from the world's cycle facts. A function that takes
	/// other parameters at another of its places takes those of the place its members above name: the members of its
	/// cycle's group on the path inside the fill, which the fold knows where the fill's root is the only member that can
	/// be on it, after those above the call, which it knows only where none is; where the places those can name take
	/// different parameters it is `closesCycle`, since there the parameters follow the path. A depth-first walk that visits each state once meets the states,
	/// and the first declarations of a label with them, in the order the tree's walk first meets them, so each list keeps
	/// that order.
	func fillReentryHidings(ofFillsOf call: DeclarationID, enclosingKeys: Set<String>, pathLabels: Set<String>? = nil, work: inout Int) -> ReentryHidingsFold {
		typealias Declaration = SeamSignature.Hole.UncarriedDeclaration
		let callFills = reentryFillEdges(of: call)
		let ownFills = callFills.filter { !enclosingKeys.contains($0.key) }
		let ownKeys = Set(ownFills.map(\.key))
		/// A step from a state to the next: the state it leads to, whether it enters a fill, and the declarations the
		/// state's scope, and the fill it enters, add to the path, by their index in `declarations`.
		struct Step {
			let target: Int
			let entersFill: Bool
			let addedDeclarations: [Int]
		}
		/// A declaration with the keys of the fills of every call it is inside, the call's own included, and the key of the
		/// innermost of those fills, each by its number among the sets and keys the fold meets (`keySets`, `fillKeys`): a
		/// state is looked up at every step, and the sets grow with the calls a fill nests, so hashing them there made the
		/// fold's work grow with the nesting times the steps.
		struct StateKey: Hashable {
			let declaration: DeclarationID
			let keySet: Int
			let fillKey: Int
		}
		/// A set of keys of the fills enclosing a state, and the call whose fills a step into one of them adds to it.
		struct NestedKeySetKey: Hashable {
			let keySet: Int
			let call: DeclarationID
		}
		var keySets = [Set<String>]()
		var keySetByKeys = [Set<String>: Int]()
		func internedKeySet(of keys: Set<String>) -> Int {
			if let keySet = keySetByKeys[keys] {
				return keySet
			} else {
				keySets.append(keys)
				keySetByKeys[keys] = keySets.count - 1
				return keySets.count - 1
			}
		}
		var nestedKeySetByKey = [NestedKeySetKey: Int]()
		/// The set of keys inside the fills of `call`, a call inside the fills of `keySet`.
		func keySet(inside call: DeclarationID, fillEdges: [ReentryFillEdge], enclosedBy keySet: Int) -> Int {
			let key = NestedKeySetKey(keySet: keySet, call: call)
			if let nested = nestedKeySetByKey[key] {
				return nested
			} else {
				let nested = internedKeySet(of: keySets[keySet].union(fillEdges.map(\.key)))
				nestedKeySetByKey[key] = nested
				return nested
			}
		}
		var fillKeys = [String]()
		var fillKeyByText = [String: Int]()
		func fillKey(of text: String) -> Int {
			if let fillKey = fillKeyByText[text] {
				return fillKey
			} else {
				fillKeys.append(text)
				fillKeyByText[text] = fillKeys.count - 1
				return fillKeys.count - 1
			}
		}
		/// A property of the path of the seam whose place a fill fills, with the type built as it: the stack a fill's tree
		/// starts with (`SeamSignature.Hole.fillPropertyStack`), a declaration of which closes a cycle on that path.
		struct PathEntry: Hashable {
			let property: Property
			let concreteType: TypeDescription
		}
		var pathEntriesByFillKey = [String: Set<PathEntry>]()
		func recordPath(of fill: ReentryFillEdge) {
			guard pathEntriesByFillKey[fill.key] == nil else { return }
			pathEntriesByFillKey[fill.key] = Set(zip(fill.hole.fillPropertyStack, fill.hole.fillConcreteTypeStack).map { PathEntry(property: $0.asValidatedForDependencyCycles, concreteType: $1) })
		}
		func closesCycleOnFillPath(_ declaration: DeclarationID, insideFillWithKey fillKey: Int) -> Bool {
			guard let entries = pathEntriesByFillKey[fillKeys[fillKey]], !entries.isEmpty, let property = property(of: declaration) else { return false }
			return entries.contains(PathEntry(property: property.asValidatedForDependencyCycles, concreteType: scope(of: declaration).instantiable.concreteInstantiable))
		}
		var stateKeys = [StateKey]()
		var stateByKey = [StateKey: Int]()
		var stepsByState = [[Step]?]()
		var declarations = [Declaration]()
		var fillDeclarationsByCall = [DeclarationID: [String: [Int]]]()
		func stateIndex(_ key: StateKey) -> Int {
			if let state = stateByKey[key] {
				return state
			} else {
				stateKeys.append(key)
				stepsByState.append(nil)
				stateByKey[key] = stateKeys.count - 1
				return stateKeys.count - 1
			}
		}
		func indices(of added: [Declaration]) -> [Int] {
			declarations.append(contentsOf: added)
			return Array(declarations.count - added.count..<declarations.count)
		}
		func steps(of state: Int) -> [Step] {
			if let steps = stepsByState[state] {
				return steps
			} else {
				let key = stateKeys[state]
				let fillEdges = reentryFillEdges(of: key.declaration)
				let scopeDeclarations = indices(of: reentryScopeDeclarations(of: key.declaration))
				work += 1 + scopeDeclarations.count
				var steps = [Step]()
				// A declaration that closes a cycle on the path of the innermost fill's seam is not built (`closesCycleInSeamTree`).
				for child in edges(from: key.declaration).dropLast(fillEdges.count) where graph.nodes[Int(child)].key.leaf == .none && !closesCycleOnFillPath(child, insideFillWithKey: key.fillKey) {
					steps.append(Step(target: stateIndex(StateKey(declaration: child, keySet: key.keySet, fillKey: key.fillKey)), entersFill: false, addedDeclarations: scopeDeclarations))
				}
				let enclosingKeys = keySets[key.keySet]
				let nestedFills = fillEdges.filter { !enclosingKeys.contains($0.key) }
				if !nestedFills.isEmpty {
					let fillDeclarations: [String: [Int]]
					if let known = fillDeclarationsByCall[key.declaration] {
						fillDeclarations = known
					} else {
						fillDeclarations = reentryFillDeclarations(ofFillsOf: key.declaration).mapValues { indices(of: $0) }
						fillDeclarationsByCall[key.declaration] = fillDeclarations
					}
					let keysInsideNestedCall = keySet(inside: key.declaration, fillEdges: fillEdges, enclosedBy: key.keySet)
					for position in SeamSignature.Hole.inDeclarationOrder(nestedFills.map(\.hole)) {
						let nestedFill = nestedFills[position]
						recordPath(of: nestedFill)
						steps.append(Step(target: stateIndex(StateKey(declaration: nestedFill.target, keySet: keysInsideNestedCall, fillKey: fillKey(of: nestedFill.key))), entersFill: true, addedDeclarations: scopeDeclarations + (fillDeclarations[nestedFill.key] ?? [])))
					}
				}
				stepsByState[state] = steps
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
				for entry in entries.sorted() {
					guard case .same = entryParameters(of: entry) else { return nil }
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
		// The parameters each declaration's function takes at each of its places (`CycleParameter`), from the world's cycle
		// facts, solved once, where a fill holds a cycle: a world without them has no function that takes a parameter.
		var solvesCycleParameters = false
		var placesByDeclaration = [DeclarationID: [(place: TypeFactsCycleFunctionParameters.Place, parameters: [TypeFactsVariantCycleParameters.Parameter])]]()
		var cycleGroups = [Int32]()
		var closableCycles = [Set<CycleID>]()
		/// The parameters a function takes where a walk enters its cycle, by their index in `declarations`: the same at
		/// every place of the function, or differing between them.
		enum EntryParameters {
			case same([Int])
			case differing
		}
		var entryParametersByDeclaration = [DeclarationID: EntryParameters]()
		var entryIndicesByPlace = [TypeFactsCycleFunctionParameters.Place: [Int]]()
		/// The parameters the function of the declaration of `state` takes where a walk enters the state's cycle at it, as
		/// the tree declares them at the function's level of the path: each where the body first receives its label, taken by
		/// the function's type (`SeamSignature.Hole.UncarriedDeclaration.parameterTakingType`). Which place of the function a
		/// path builds follows the members of its group above it (`TypeFactsGraph.componentMembers(of:in:cycleGroups:closableCycles:)`),
		/// so where the places take different parameters the walk reads those of the place the members above the step that
		/// enters name, which each path of the walk keeps (`placeEntered(atDeclaration:after:)`).
		func entryParameters(of state: Int) -> EntryParameters {
			let declaration = stateKeys[state].declaration
			if let known = entryParametersByDeclaration[declaration] {
				return known
			} else {
				if !solvesCycleParameters {
					solvesCycleParameters = true
					if let cycleFacts {
						let solved = cycleFunctionParameters(in: cycleFacts)
						let variantParameters = variantCycleParameters(of: solved)
						cycleGroups = cycleFacts.cycleGroups
						closableCycles = solved.closableCycles
						for (place, _) in solved.places {
							work += 1
							placesByDeclaration[place.declaration, default: []].append((place, variantParameters.parameters(atPlace: place)))
						}
					}
				}
				let places = placesByDeclaration[declaration, default: []]
				let identities = (places.first?.parameters ?? []).map(\.identity)
				let entry: EntryParameters = if places.contains(where: { $0.parameters.map(\.identity) != identities }) {
					.differing
				} else {
					.same(entryIndices(of: places.first?.parameters ?? [], takenBy: declaration))
				}
				entryParametersByDeclaration[declaration] = entry
				return entry
			}
		}
		/// `parameters`, which the function of `declaration` takes, as declarations at its level, by their index in `declarations`.
		func entryIndices(of parameters: [TypeFactsVariantCycleParameters.Parameter], takenBy declaration: DeclarationID) -> [Int] {
			let takingType = scope(of: declaration).instantiable.concreteInstantiable
			return indices(of: parameters.map {
				Declaration(property: $0.parameter.property, declaringType: $0.receiver.type, declarationLocation: $0.receiver.declarationLocation, parameterTakingType: takingType, builtAfter: nil, reason: .other)
			})
		}
		var isMemberOfGroupAboveCallByGroup = [Int32: Bool]()
		/// Whether a member of the cycle group `group` is above `call` on some path of the world to it, or is the call.
		func isMemberOfGroupAboveCall(_ group: Int32) -> Bool {
			let isAbove = isMemberOfGroupAboveCallByGroup[group] ?? {
				var isReached = Set<DeclarationID>()
				var pending = (0..<Int32(declarationCount)).filter { cycleGroups[Int($0)] == group }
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
		let keysInsideCall = internedKeySet(of: enclosingKeys.union(callFills.map(\.key)))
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
				for step in steps(of: state) where isReached.insert(step.target).inserted {
					reached.append(step.target)
				}
			}
			// What each state that re-enters one of the call's own fills hides from it, at the first visit of the state.
			func reenteringEdges(of state: Int) -> [ReentryFillEdge] {
				let key = stateKeys[state]
				let keys = keySets[key.keySet]
				return reentryFillEdges(of: key.declaration).filter { keys.contains($0.key) && ownKeys.contains($0.key) }
			}
			// A fill whose tree, every step walked, re-enters none of the call's own fills hides nothing from it, whichever
			// steps close; one whose re-entering calls are beneath a cycle other than one simple cycle, or than a set entered
			// at one state that holds no cycle without it (`foldsAtOneEntry`), is the tree's to answer: there a step can close
			// on some paths to it only, which the world does not model. Which steps close inside a set no re-entering call is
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
			/// the members of its group above name one, or several taking the same parameters; `nil` where they do not. The
			/// members a place keeps are read innermost first (`componentMembers(of:in:cycleGroups:closableCycles:)`), so those on
			/// the path inside the fill come last whatever is above the call. Above the call, where no member of the group can be,
			/// there is nothing more; elsewhere any members can.
			func placeEntered(atDeclaration declaration: DeclarationID, after membersOnPath: [DeclarationID]) -> (place: TypeFactsCycleFunctionParameters.Place, parameters: [TypeFactsVariantCycleParameters.Parameter])? {
				let keptInsideFill = componentMembers(of: declaration, in: membersOnPath, cycleGroups: cycleGroups, closableCycles: closableCycles)
				let isMemberAboveCall = isMemberOfGroupAboveCall(cycleGroups[Int(declaration)])
				let candidates = placesByDeclaration[declaration, default: []].filter {
					isMemberAboveCall ? $0.place.componentMembersAbove.suffix(keptInsideFill.count).elementsEqual(keptInsideFill) : $0.place.componentMembersAbove == keptInsideFill
				}
				guard let first = candidates.first, !candidates.contains(where: { $0.parameters.map(\.identity) != first.parameters.map(\.identity) }) else { return nil }
				return first
			}
			// Beside a set that is not one simple cycle, the members of a group on a path follow the path through it, so the
			// walk keeps none, which only `placeEntered` reads, and `foldsAtOneEntry` holds no entry that would.
			let keepsMembersOnPath = allSimple
			var entriesByPathSet = [Int: Set<Int>]()
			if !allSimple {
				guard let found = pathSetEntries(reached: reached, componentByState: componentByState, membersByComponent: membersByComponent, components: setsAboveReentry) else { return .closesCycle }
				entriesByPathSet = found
			}
			/// The states of path set `component` with a property step to `reentering`, a re-entering state of the set, that a
			/// path entering the set at `entry` reaches before `reentering`: those `entry` reaches in the set without
			/// `reentering`, each state and step once. A walk that avoids `reentering` shortens to a path that visits no state
			/// twice, which the tree walks, so the parents are exactly the tree's.
			var parentsByEntryAndReentering = [[Int]: [Int]]()
			func pathSetParents(of reentering: Int, enteredAt entry: Int, in component: Int) -> [Int] {
				if let known = parentsByEntryAndReentering[[entry, reentering]] {
					return known
				} else {
					var isReached: Set<Int> = [entry]
					var pending = [entry]
					var parents = [Int]()
					while let state = pending.popLast() {
						work += 1
						for step in steps(of: state) where !step.entersFill && componentByState[step.target] == component {
							if step.target == reentering {
								parents.append(state)
							} else if isReached.insert(step.target).inserted {
								pending.append(step.target)
							}
						}
					}
					let sorted = Array(Set(parents)).sorted()
					parentsByEntryAndReentering[[entry, reentering]] = sorted
					return sorted
				}
			}
			/// Whether a path from `start` inside path set `component` that passes no `avoided` reaches `target`, each state and
			/// step once.
			func pathSetReaches(_ target: Int, from start: Int, avoiding avoided: Int, in component: Int) -> Bool {
				guard start != avoided else { return false }
				var isReached: Set<Int> = [start]
				var pending = [start]
				while let state = pending.popLast() {
					work += 1
					guard state != target else { return true }
					for step in steps(of: state) where !step.entersFill && componentByState[step.target] == component && step.target != avoided && isReached.insert(step.target).inserted {
						pending.append(step.target)
					}
				}
				return false
			}
			/// Whether a path from `start` inside path set `component` that passes none of `avoided` reaches `target`, each
			/// state and step once.
			func pathSetReaches(_ target: Int, from start: Int, avoidingAll avoided: Set<Int>, in component: Int) -> Bool {
				guard !avoided.contains(start) else { return false }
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
			/// The states of path set `component` whose scopes declare `label` before one of their steps into the set. A body builds its children in order, so a declaration built after
			/// every step's child is no declaration on the paths through the state (2.4.5's builder of the child is declared
			/// before it, and reads the label from above). One built before only some is counted too: any declarer on the paths
			/// to a call refuses (`firstDeclaration(reaching:)`), so counting it can only refuse.
			func pathSetDeclarers(of label: String, in component: Int) -> [Int: Int] {
				var declarers = [Int: Int]()
				for member in membersByComponent[component] {
					work += 1
					let stepsIntoSet = steps(of: member).filter { !$0.entersFill && componentByState[$0.target] == component }
					guard let index = stepsIntoSet.first?.addedDeclarations.first(where: { declarations[$0].property.label == label }) else { continue }
					let declaration = stateKeys[member].declaration
					let children = edges(from: declaration)
					let edgeFacts = edgeFacts(from: Int(declaration))
					func position(ofChild child: DeclarationID) -> Int32? {
						children.firstIndex(of: child).map { edgeFacts[edgeFacts.startIndex + ($0 - children.startIndex)].buildPosition }
					}
					// A forwarded property, which is no child, is declared before every child.
					let labelPosition = children.first { property(of: $0)?.label == label }.flatMap(position(ofChild:)) ?? -1
					if stepsIntoSet.contains(where: { (position(ofChild: stateKeys[$0.target].declaration) ?? -1) > labelPosition }) {
						declarers[member] = index
					}
				}
				return declarers
			}
			var visited = Set<Int>()
			var pending = [root]
			var reachesReenteringCall = false
			while let state = pending.popLast() {
				guard visited.insert(state).inserted else { continue }
				work += 1
				let declaration = stateKeys[state].declaration
				for fillEdge in reenteringEdges(of: state) {
					reachesReenteringCall = true
					var hidden = hiddenByFillKey.removeValue(forKey: fillEdge.key) ?? DependencyTreeGenerator.FillReentryHidings()
					for uncarried in fillEdge.hole.uncarriedDeclarations {
						hidden.calledCopyDeclarations[uncarried.property.label, default: []].append(uncarried)
					}
					if let property = property(of: declaration) {
						let calledType = scope(of: declaration).instantiable.concreteInstantiable
						for field in pathHole.fields where !field.isSeamParameter {
							hidden.fieldsOfReenteringPlaces[field.property.label, default: []].append(SeamSignature.Hole.FieldOfReenteringPlace(field: field, reenteringPlace: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(pathHole), callProperty: property, calledSeam: calledType))
						}
					}
					hiddenByFillKey[fillEdge.key] = hidden
				}
				for step in steps(of: state).reversed() where !visited.contains(step.target) {
					pending.append(step.target)
				}
			}
			// Each label's first declaration on the paths to each re-entering call, with the type that makes the call's
			// scope's parent, a state visited once per first declaration of each label it is reached with.
			// No path declaration hides anything from a fill no call inside it re-enters.
			guard reachesReenteringCall else { continue }
			var labels = [String]()
			var seenLabels = Set<String>()
			for state in visited.sorted() {
				for step in steps(of: state) {
					for index in step.addedDeclarations where seenLabels.insert(declarations[index].property.label).inserted {
						labels.append(declarations[index].property.label)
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
			for label in labels.sorted() where pathLabels?.contains(label) ?? true {
				// A state of a path set above the re-entering call that declares a label the fill receives before one of its
				// steps into the set: 2.4.5's call of a state of the set closes on the place entered before, so the fill
				// re-entered beneath reads the declaration of the path that place was entered by, which no function of the
				// layout passes. A declarer on no path from an entry to the call counts too: its call back into the set passes
				// its own declaration to the place it closes on. In one simple cycle the closed-on function's parameters pass
				// what 2.4.5 passes (`NodeRecords`' closed-on arguments).
				guard pathLabels == nil || !setsAboveReentry.contains(where: { !isSimpleByComponent[$0] && !pathSetDeclarers(of: label, in: $0).isEmpty }) else {
					return .closesCycle
				}
				var visitedWithFirst = Set<Visit>()
				// A fill's root is the declaration its fill edge leads to, which no property step reaches, so no walk enters a cycle
				// at it, and its function takes no cycle parameter there.
				let rootDeclaration = stateKeys[root].declaration
				var frames = [Frame(state: root, firstDeclaration: nil, parent: nil, cycleEntry: componentByState[root] == nil ? nil : root, membersOnPath: keepsMembersOnPath && isOnCycle(rootDeclaration) ? [rootDeclaration] : [])]
				while let frame = frames.popLast() {
					work += 1
					if let firstDeclaration = frame.firstDeclaration, let parent = frame.parent, let property = property(of: stateKeys[frame.state].declaration) {
						let reenteringEdges = reenteringEdges(of: frame.state)
						if !reenteringEdges.isEmpty {
							let callingType = scope(of: stateKeys[parent].declaration).instantiable.concreteInstantiable
							let calledType = scope(of: stateKeys[frame.state].declaration).instantiable.concreteInstantiable
							for fillEdge in reenteringEdges {
								var hidden = hiddenByFillKey.removeValue(forKey: fillEdge.key) ?? DependencyTreeGenerator.FillReentryHidings()
								hidden.pathDeclarations[label, default: []].append(DependencyTreeGenerator.DeclarationOnPathToReenteringCall(declaration: declarations[firstDeclaration], pathHole: pathHole, callingType: callingType, callProperty: property, calledSeam: calledType))
								hiddenByFillKey[fillEdge.key] = hidden
							}
						}
					}
					guard visitedWithFirst.insert(Visit(state: frame.state, firstDeclaration: frame.firstDeclaration, cycleEntry: frame.cycleEntry, membersOnPath: frame.membersOnPath)).inserted else { continue }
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
						var entryDeclarations = [Int]()
						if case let .same(parameters) = entryParameters(of: entry) {
							entryDeclarations = parameters
						}
						let firstAbove = frame.firstDeclaration ?? step.addedDeclarations.first { declarations[$0].property.label == label } ?? entryDeclarations.first { declarations[$0].property.label == label }
						guard visitedWithFirst.insert(Visit(state: entry, firstDeclaration: firstAbove, cycleEntry: entry, membersOnPath: [])).inserted, entries.contains(entry) else { continue }
						let declarers = pathSetDeclarers(of: label, in: component)
						/// The first declaration of the label on every path that enters the set at `entry` and reaches `target`, a
						/// state of the set other than the entry, before `target` adds its own: `.some(nil)` for none, and `nil` where
						/// that follows the path, which the fold does not decide: two states of the set on such paths declare it, or
						/// one that some of them pass and others do not.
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
								let onPaths = declarers.keys.sorted().filter { declarer in
									declarer != target && pathSetReaches(declarer, from: entry, avoiding: target, in: component) && pathSetReaches(target, from: declarer, avoiding: entry, in: component)
								}
								var candidates = [Int?]()
								if pathSetReaches(target, from: entry, avoidingAll: Set(onPaths), in: component) {
									candidates.append(nil)
								}
								for declarer in onPaths {
									if let declaration = declarers[declarer], !candidates.contains(declaration) {
										candidates.append(declaration)
									}
								}
								return candidates
							}
						}
						let members = membersByComponent[component].sorted()
						/// The first declaration of the label on the paths entered at `entry` to `target`, by each of the target's
						/// parents on them: one for every parent where `firstDeclaration(reaching:)` decides it, and otherwise each
						/// parent's own, where every parent declares it before its step into the set and none is declared on the
						/// paths to the parent. A call closing on the target from beneath passes what its place received
						/// (`NodeRecords`' closed-on arguments), so only the parents that build the target's place count; `nil`
						/// where the fold does not decide it.
						func firstDeclarations(reaching target: Int) -> [(parent: Int, first: Int?)] {
							let parents = pathSetParents(of: target, enteredAt: entry, in: component)
							if let whole = firstDeclaration(reaching: target) {
								return parents.map { ($0, whole) }
							} else {
								var firsts = [(parent: Int, first: Int?)]()
								for parent in parents {
									if parent != entry, let declaration = declarers[parent], case .some(nil) = firstDeclaration(reaching: parent) {
										firsts.append((parent, declaration))
									} else {
										// Paths through the parent differ in their first declaration: each candidate is first on some.
										for first in candidateFirstDeclarations(reaching: target) {
											firsts.append((parent, first))
										}
									}
								}
								return firsts
							}
						}
						for reentering in members where !reenteringEdges(of: reentering).isEmpty {
							// A path that enters the set at the re-entering state meets no state of the set before it.
							let firsts = reentering == entry ? [(frame.state, firstAbove)] : firstDeclarations(reaching: reentering)
							guard let property = property(of: stateKeys[reentering].declaration) else { continue }
							let calledType = scope(of: stateKeys[reentering].declaration).instantiable.concreteInstantiable
							for case let (parent, first?) in firsts {
								let callingType = scope(of: stateKeys[parent].declaration).instantiable.concreteInstantiable
								for fillEdge in reenteringEdges(of: reentering) {
									var hidden = hiddenByFillKey.removeValue(forKey: fillEdge.key) ?? DependencyTreeGenerator.FillReentryHidings()
									hidden.pathDeclarations[label, default: []].append(DependencyTreeGenerator.DeclarationOnPathToReenteringCall(declaration: declarations[first], pathHole: pathHole, callingType: callingType, callProperty: property, calledSeam: calledType))
									hiddenByFillKey[fillEdge.key] = hidden
								}
							}
						}
						for member in members {
							// A path leaves the set from any of its states, each of which the entry reaches.
							var firstsBeforeMember: [Int?]?
							for exit in steps(of: member).reversed() where reachesReentry.contains(exit.target) && (exit.entersFill || componentByState[exit.target] != component) {
								if firstsBeforeMember == nil {
									firstsBeforeMember = member == entry ? [firstAbove] : firstDeclaration(reaching: member).map { [$0] } ?? candidateFirstDeclarations(reaching: member)
								}
								// No declaration before the member leaves the first to the path beneath the exit.
								let firsts = firstsBeforeMember ?? []
								for first in firsts {
									takenSteps.append((Frame(state: member, firstDeclaration: first, parent: nil, cycleEntry: nil, membersOnPath: []), exit))
								}
							}
						}
					}
					for (frame, step) in takenSteps {
						let cycleEntry: Int?
						// The parameters of the function of the state where the step enters a cycle, declared at its level.
						var entryDeclarations = [Int]()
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
									let declaration = stateKeys[step.target].declaration
									guard let entered = placeEntered(atDeclaration: declaration, after: frame.membersOnPath) else { return .closesCycle }
									let parameters = entryIndicesByPlace[entered.place] ?? entryIndices(of: entered.parameters, takenBy: declaration)
									entryIndicesByPlace[entered.place] = parameters
									entryDeclarations = parameters
								}
							}
						} else {
							cycleEntry = nil
						}
						let firstDeclaration = frame.firstDeclaration ?? step.addedDeclarations.first { declarations[$0].property.label == label } ?? entryDeclarations.first { declarations[$0].property.label == label }
						let targetDeclaration = stateKeys[step.target].declaration
						frames.append(Frame(state: step.target, firstDeclaration: firstDeclaration, parent: frame.state, cycleEntry: cycleEntry, membersOnPath: (step.entersFill ? [] : frame.membersOnPath) + (keepsMembersOnPath && isOnCycle(targetDeclaration) ? [targetDeclaration] : [])))
					}
				}
			}
		}
		return .hidings(hiddenByFillKey)
	}
}
