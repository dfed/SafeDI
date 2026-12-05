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
/// answered from a world in place of the call's generator tree. Read today only where a test compares it with the tree's
/// (`FillFindingsObservation`); the fill findings of re-entering calls read it once their kinds are answered from the world.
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
			// Made once for the call's record (`callDispatchers(ofCall:)`).
			madeDispatchers: callDispatchers(ofCall: call),
			log: &log,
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
	/// A fill whose tree closes a cycle (`closesCycle(reaching:)`) and can re-enter is `closesCycle`, so no step the fold
	/// takes closes on any path. A depth-first walk that visits each state once meets the states,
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
		/// Whether some step between `reached`, the states reached from a fill's root every step taken, closes a cycle on
		/// some path. A property's step stays in its fill, and the world keys a declaration by the type that declares it, so a
		/// cycle of property steps is a type that builds itself again inside one fill, which the tree closes on every path
		/// that reaches it; and a step that closes leads to a state of its identity, which builds the type of a state on the
		/// path and so leads back to that state's steps. So a step closes exactly where the property steps hold a cycle.
		func closesCycle(reaching reached: [Int]) -> Bool {
			// Each state's place in a depth-first walk of the property steps: unvisited, on the walk's path, or finished.
			var isOnPath = [Int: Bool]()
			for start in reached where isOnPath[start] == nil {
				isOnPath[start] = true
				var path = [(state: start, steps: steps(of: start).filter { !$0.entersFill }, next: 0)]
				while let (state, propertySteps, next) = path.last {
					work += 1
					if next < propertySteps.count {
						path[path.count - 1].next += 1
						let target = propertySteps[next].target
						switch isOnPath[target] {
						case .some(true):
							return true
						case .some(false):
							continue
						case .none:
							isOnPath[target] = true
							path.append((target, steps(of: target).filter { !$0.entersFill }, 0))
						}
					} else {
						isOnPath[state] = false
						path.removeLast()
					}
				}
			}
			return false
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
			// steps close; one that can re-enter and closes a cycle is the tree's to answer: the builder function a cycle
			// closes on takes the labels declared between it and the step that closes as parameters on the paths beneath
			// it (`CycleParameter`), and a step can close on some paths to it only, neither of which the world models.
			if closesCycle(reaching: reached) {
				for state in reached {
					work += 1
					guard reenteringEdges(of: state).isEmpty else { return .closesCycle }
				}
				continue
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
			struct Frame {
				let state: Int
				let firstDeclaration: Int?
				let parent: Int?
			}
			struct Visit: Hashable {
				let state: Int
				let firstDeclaration: Int?
			}
			for label in labels.sorted() where pathLabels?.contains(label) ?? true {
				var visitedWithFirst = Set<Visit>()
				var frames = [Frame(state: root, firstDeclaration: nil, parent: nil)]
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
					guard visitedWithFirst.insert(Visit(state: frame.state, firstDeclaration: frame.firstDeclaration)).inserted else { continue }
					for step in steps(of: frame.state).reversed() {
						let firstDeclaration = frame.firstDeclaration ?? step.addedDeclarations.first { declarations[$0].property.label == label }
						frames.append(Frame(state: step.target, firstDeclaration: firstDeclaration, parent: frame.state))
					}
				}
			}
		}
		return .hidings(hiddenByFillKey)
	}

	/// Every call of the world that passes fills with the keys of the fills of the calls enclosing it, each pair once, in
	/// the order a walk from the root first meets it: the calls whose fills the tree's check judges.
	func reentryCalls() -> [(call: DeclarationID, enclosingKeys: Set<String>)] {
		struct Visit: Hashable {
			let declaration: DeclarationID
			let enclosingKeys: Set<String>
		}
		var calls = [(call: DeclarationID, enclosingKeys: Set<String>)]()
		var visited = Set<Visit>()
		var visits = [Visit(declaration: rootDeclaration, enclosingKeys: [])]
		while let visit = visits.popLast() {
			guard visit.declaration >= 0, visited.insert(visit).inserted else { continue }
			let fillEdges = reentryFillEdges(of: visit.declaration)
			if fillEdges.contains(where: { !visit.enclosingKeys.contains($0.key) }) {
				calls.append((visit.declaration, visit.enclosingKeys))
			}
			var children = [Visit]()
			for child in edges(from: visit.declaration).dropLast(fillEdges.count) where graph.nodes[Int(child)].key.leaf == .none {
				children.append(Visit(declaration: child, enclosingKeys: visit.enclosingKeys))
			}
			let keysInsideCall = visit.enclosingKeys.union(fillEdges.map(\.key))
			for fillEdge in fillEdges where !visit.enclosingKeys.contains(fillEdge.key) {
				children.append(Visit(declaration: fillEdge.target, enclosingKeys: keysInsideCall))
			}
			visits.append(contentsOf: children.reversed())
		}
		return calls
	}

	/// The printed projection of what every call of the world hides from its own fills, each call's once, sorted: what a
	/// test compares with the tree's (`DependencyTreeGenerator.projectedFillReentryHidings(inTreeRootedAt:)`).
	var projectedFillReentryHidings: [String] {
		var blocks = Set<String>()
		for (call, enclosingKeys) in reentryCalls() {
			let ownKeys = reentryFillEdges(of: call).map(\.key).filter { !enclosingKeys.contains($0) }
			let header = "call \(property(of: call)?.asSource ?? "root") of \(scope(of: call).instantiable.concreteInstantiable.asSource)"
			var work = 0
			switch fillReentryHidings(ofFillsOf: call, enclosingKeys: enclosingKeys, work: &work) {
			case let .hidings(hidings):
				if let block = DependencyTreeGenerator.projection(of: hidings, ownKeys: ownKeys, header: header) {
					blocks.insert(block)
				}
			case .closesCycle:
				blocks.insert("\(header)\n  closes a cycle")
			}
		}
		return blocks.sorted()
	}
}

extension DependencyTreeGenerator {
	/// The printed projection of what the calls in the tree rooted at `root` hide from their own fills, each call's once,
	/// sorted: every call of a seam or of another module's public mock, as `validateFills` reads them.
	static func projectedFillReentryHidings(inTreeRootedAt root: ScopeGenerator) -> [String] {
		var blocks = Set<String>()
		var generators = [root]
		while let generator = generators.popLast() {
			generators.append(contentsOf: generator.children)
			guard generator.seamCall != nil || generator.publicMockCall != nil else { continue }
			let ownKeys = generator.children.compactMap(\.fillKey) + generator.fillsStoodFor.map(\.key)
			let header = "call \(generator.property?.asSource ?? "root") of \(generator.builtInstantiable?.concreteInstantiable.asSource ?? "nothing")"
			if let block = projection(of: hiddenByReenteringCalls(ofFills: generator.children), ownKeys: ownKeys, header: header) {
				blocks.insert(block)
			}
		}
		return blocks.sorted()
	}

	/// One call's hidings of its own fills, `ownKeys`, as lines under `header`, or `nil` where they hide nothing.
	static func projection(of hidings: [String: FillReentryHidings], ownKeys: [String], header: String) -> String? {
		func describe(_ declaration: SeamSignature.Hole.UncarriedDeclaration) -> String {
			"\(declaration.property.asSource) of \(declaration.declaringType.asSource) at \(declaration.declarationLocation.map { "\($0)" } ?? "nowhere") taking \(declaration.parameterTakingType?.asSource ?? "nothing") reason \(declaration.reason) built after \(declaration.builtAfter?.asSource ?? "nothing")"
		}
		func describe(_ place: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace) -> String {
			"\(place.seamType.asSource).\(place.ownerType.asSource).\(place.property.asSource)"
		}
		var lines = [String]()
		for key in Set(ownKeys).sorted() {
			guard let hidden = hidings[key] else { continue }
			for label in hidden.pathDeclarations.keys.sorted() {
				for entry in hidden.pathDeclarations[label] ?? [] {
					lines.append("\(key) path \(label): \(describe(entry.declaration)) on \(ScopeGenerator.fillKey(of: entry.pathHole)) calling \(entry.callingType.asSource) by \(entry.callProperty.asSource) of \(entry.calledSeam.asSource)")
				}
			}
			for label in hidden.calledCopyDeclarations.keys.sorted() {
				for declaration in hidden.calledCopyDeclarations[label] ?? [] {
					lines.append("\(key) copy \(label): \(describe(declaration))")
				}
			}
			for label in hidden.fieldsOfReenteringPlaces.keys.sorted() {
				for field in hidden.fieldsOfReenteringPlaces[label] ?? [] {
					lines.append("\(key) field \(label): \(field.field.property.asSource) of \(field.field.declaringType.asSource) on \(describe(field.reenteringPlace)) by \(field.callProperty.asSource) of \(field.calledSeam.asSource)")
				}
			}
		}
		guard !lines.isEmpty else { return nil }
		// Each entry once, where it is first met: what the readers of the lists read of them.
		var seenLines = Set<String>()
		return ([header] + lines.filter { seenLines.insert($0).inserted }).joined(separator: "\n  ")
	}
}
