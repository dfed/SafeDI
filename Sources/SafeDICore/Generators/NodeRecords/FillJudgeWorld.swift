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

/// What the fill judge (`FillFindingsFromFacts`) reads of the declarations beneath its roots: their scopes and edges, and
/// the fills each call passes, never the values a read finds. A root's world (`TypeFactsGraph`) answers it for one root;
/// the module's declarations (`TypeFactsModuleDeclarations.fillJudgeWorld`) answer it once for every root of a module whose
/// roots are written from its facts, so that what the judge reads grows with neither the roots nor the paths through a
/// library.
protocol FillJudgeWorld {
	var declarationCount: Int { get }
	func scope(of declaration: DeclarationID) -> ConstructionScope
	/// What the call `declaration` makes passes for each place the called library publishes, in the library's order, one
	/// argument for each path to the place: a place's own path decides what its fill cannot read.
	func holeArguments(of declaration: DeclarationID) -> [ConstructionScope.HoleArgument]
	/// The property the declaration is built as, `nil` for a root.
	func property(of declaration: DeclarationID) -> Property?
	func kind(of declaration: DeclarationID) -> TypeFactsKind
	func construction(of declaration: DeclarationID) -> TypeFactsConstruction
	func isOnCycle(_ declaration: DeclarationID) -> Bool
	/// The declarations `declaration` builds, its fill edges last, one for each fill it passes.
	func edges(from declaration: DeclarationID) -> ArraySlice<Int32>
	/// Whether `declaration` is a leaf: an alias or a hole, which builds no type.
	func isLeaf(_ declaration: DeclarationID) -> Bool
	/// The indices of the fills whose edges are among `edges`, one declaration's.
	func fillIndices(ofEdgesIn edges: Range<Int>) -> Range<Int>
	/// The edge of the fill at `index`, and the index of its argument among its call's `holeArguments(of:)`.
	func filledEdge(_ index: Int) -> (edge: Int32, holeIndex: Int32)
	/// The declarations that build `declaration`, each once for each edge to it.
	func parentDeclarations(of declaration: DeclarationID) -> [DeclarationID]
	/// The dispatchers of `call`, made once for the call's record; `nil` for a declaration that passes no fill.
	func callDispatchers(ofCall call: DeclarationID) -> [ScopeGenerator.FillDispatcher]?

	/// The facts of the routes to the world's calls, made once for every answer of the world, or `nil` where the world
	/// keeps no routes: then no route's caller binds a declaration a place leaves to its argument, which only a call of
	/// another module's public mock leaves, and no production root makes.
	func makeRouteFacts() -> FillJudgeRouteFacts?
	/// Whether each call of a library makes the functions of its own fills, where the call is, whatever call encloses it: a
	/// fill a call inside itself takes again then reads the nearest declaration above that call, so the calls inside a fill
	/// hide nothing from it. Otherwise such a call takes the enclosing call's functions by name.
	var makesFillsAtEveryCall: Bool { get }
	/// What the calls inside the fills of `call` hide from each of its own fills (`TypeFactsGraph.fillReentryHidings`), of the
	/// labels `pathLabels`, those that the fills' trees receive, which `receivedLabelsByKey` gives of each fill by its key.
	/// `declarationsInsideFills` are those of the calls that pass fills themselves, as the trees of the call's own fills meet
	/// them.
	func reentryHidings(ofFillsOf call: DeclarationID, enclosingKeys: Set<String>, pathLabels: Set<String>, receivedLabelsByKey: [String: Set<String>], ownKeys: Set<String>, declarationsInsideFills: [DeclarationID], work: inout Int) -> TypeFactsGraph.ReentryHidingsFold
}

extension FillJudgeWorld {
	/// The fill edges of `declaration`, in the order its scope passes them; none for a declaration that makes no call
	/// that passes fills.
	func reentryFillEdges(of declaration: DeclarationID) -> [TypeFactsGraph.ReentryFillEdge] {
		let edges = edges(from: declaration)
		let fillIndices = fillIndices(ofEdgesIn: edges.indices)
		guard !fillIndices.isEmpty else { return [] }
		// Read once: `ConstructionScope.holeArguments` makes each argument's scope every time it is read.
		let holeArguments = holeArguments(of: declaration)
		return fillIndices.compactMap { index in
			let fill = filledEdge(index)
			// Neither subscript can trap: the world makes a fill of each `.fill` among the call's `holeArguments`, recording its
			// index there as `holeIndex`, and `fillIndices(ofEdgesIn:)` returns only fills whose edge is among `edges`.
			guard case let .fill(hole, _, _) = holeArguments[Int(fill.holeIndex)] else { return nil }
			return TypeFactsGraph.ReentryFillEdge(key: ScopeGenerator.fillKey(of: hole), hole: hole, target: edges[Int(fill.edge)])
		}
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

	/// What each fill of `call` declares for the scopes beneath it, by the fill's key,
	/// as the tree's fill generator binds it (`declarationsBound(by:…)` in `SeamBuilderParameters`): the declarations its
	/// places' structs do not carry, each label once, then the fields it binds from its struct.
	func reentryFillDeclarations(ofFillsOf call: DeclarationID) -> [String: [SeamSignature.Hole.UncarriedDeclaration]] {
		let scope = scope(of: call)
		let callFills = ScopeGeneratorUnderConstruction.callFills(
			of: scope,
			holeArguments: holeArguments(of: call),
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

	/// Whether `declaration` is built in a `@Sendable` function of its own (`NodeRecords.buildsInSendableFunction(_:in:)`).
	func isBuiltInSendableFunctionOfItsOwn(_ declaration: DeclarationID) -> Bool {
		switch kind(of: declaration) {
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
			true
		case .constant, .instantiator, .erasedInstantiator, .lazy, .alias, .hole:
			false
		}
	}
}

/// What a root's world tells the fill judge of the routes to its calls: what each call's caller binds, and the variants
/// of each declaration, the routes to it.
struct FillJudgeRouteFacts {
	let callerSources: FillCallerSources
	let variantsByDeclaration: [DeclarationID: [VariantID]]
}

extension TypeFactsGraph: FillJudgeWorld {
	func holeArguments(of declaration: DeclarationID) -> [ConstructionScope.HoleArgument] {
		scope(of: declaration).holeArguments
	}

	func isLeaf(_ declaration: DeclarationID) -> Bool {
		graph.nodes[Int(declaration)].key.leaf != .none
	}

	func filledEdge(_ index: Int) -> (edge: Int32, holeIndex: Int32) {
		let fill = fill(index)
		return (fill.edge, fill.holeIndex)
	}

	func parentDeclarations(of declaration: DeclarationID) -> [DeclarationID] {
		parents(of: declaration).map(\.parent)
	}

	func makeRouteFacts() -> FillJudgeRouteFacts? {
		var variantsByDeclaration = [DeclarationID: [VariantID]]()
		for variant in 0..<VariantID(variantCount) {
			variantsByDeclaration[declaration(of: variant), default: []].append(variant)
		}
		return FillJudgeRouteFacts(callerSources: FillCallerSources(world: self, makesFactsAhead: false), variantsByDeclaration: variantsByDeclaration)
	}

	/// The layout written from a root's own world passes an enclosing call's fill functions on by name.
	var makesFillsAtEveryCall: Bool {
		false
	}

	func reentryHidings(ofFillsOf call: DeclarationID, enclosingKeys: Set<String>, pathLabels: Set<String>, receivedLabelsByKey _: [String: Set<String>], ownKeys _: Set<String>, declarationsInsideFills _: [DeclarationID], work: inout Int) -> ReentryHidingsFold {
		fillReentryHidings(ofFillsOf: call, enclosingKeys: enclosingKeys, pathLabels: pathLabels, work: &work)
	}
}

/// The module's declarations as the fill judge reads them (`FillJudgeWorld`): built once from the module's walk of every
/// root (`TypeFactsModuleDeclarations`), and held until the roots' fills are judged. It holds the walk's graph, a kind and a
/// construction per declaration, a fill per place a call's library publishes, and each declaration's parents: linear in the
/// module's declarations, edges and the places the libraries its calls name publish, whatever the roots.
///
/// The walk holds one place for each case of a library's enums (`SeamSignature.placesHandedToCallers(onePlacePerCase:)`),
/// which every place of the case shares its fill with. What a fill cannot read, and the form it is handed a value in, are
/// each place's own, so this world gives every published place an argument and an edge, to its case's fill.
struct ModuleFillJudgeWorld {
	init(walk: TypeFactsWalk) {
		graph = walk.graph
		kinds = graph.nodes.map(TypeFactsGraph.kind(of:))
		constructions = graph.nodes.map { TypeFactsGraph.construction(of: $0, forMockGeneration: false) }
		var edgeOffsets = [0]
		var edgeTargets = [DeclarationID]()
		var fills = [(edge: Int32, holeIndex: Int32)]()
		var everyPlaceArguments = [DeclarationID: [ConstructionScope.HoleArgument]]()
		var nextFill = walk.fillHoles.startIndex
		for declaration in graph.nodes.indices {
			let edges = graph.edgeIndices(from: declaration)
			let firstFill = nextFill
			while nextFill < walk.fillHoles.endIndex, Int(walk.fillHoles[nextFill].edge) < edges.upperBound {
				nextFill += 1
			}
			let walkFills = walk.fillHoles[firstFill..<nextFill]
			// The fill edges are a declaration's last.
			edgeTargets += graph.edgeTargets[edges.dropLast(walkFills.count)]
			let scope = graph.nodes[declaration].scope
			if !walkFills.isEmpty, let everyPlace = scope.calledBuilders?.everyPlace {
				var walkFillByCaseKey = [String: Int32]()
				for fill in walkFills where walkFillByCaseKey[fill.hole.fillCaseKey] == nil {
					walkFillByCaseKey[fill.hole.fillCaseKey] = fill.edge
				}
				let handedArguments = scope.holeArguments
				var arguments = [ConstructionScope.HoleArgument]()
				for publishedPlace in everyPlace.holes {
					// The call passes each builder under the label of the tier it calls, as the places it was handed have it.
					let hole = scope.seamCall.map { publishedPlace.atTier($0.tier) } ?? publishedPlace
					if let walkEdge = walkFillByCaseKey[hole.fillCaseKey],
					   case let .fill(_, fulfillingScope, fillContext) = handedArguments[Int(walk.edgeEntries[Int(walkEdge)])]
					{
						fills.append((edge: Int32(edgeTargets.count), holeIndex: Int32(arguments.count)))
						edgeTargets.append(graph.edgeTargets[Int(walkEdge)])
						arguments.append(.fill(hole, fulfillingScope, fillContext))
					} else {
						arguments.append(.passUp(hole))
					}
				}
				everyPlaceArguments[DeclarationID(declaration)] = arguments
			} else {
				for fill in walkFills {
					fills.append((edge: Int32(edgeTargets.count), holeIndex: walk.edgeEntries[Int(fill.edge)]))
					edgeTargets.append(graph.edgeTargets[Int(fill.edge)])
				}
			}
			edgeOffsets.append(edgeTargets.count)
		}
		self.edgeOffsets = edgeOffsets
		self.edgeTargets = edgeTargets
		self.fills = fills
		self.everyPlaceArguments = everyPlaceArguments
		fillHoles = walk.fillHoles
		callDispatchers = TypeFactsCallDispatchers(nodes: walk.fillsOfCallNodes, dispatchers: walk.fillsOfCalls.map(\.dispatchers))
		var parentCounts = [Int32](repeating: 0, count: graph.nodes.count + 1)
		for target in graph.edgeTargets {
			parentCounts[Int(target) + 1] += 1
		}
		for index in parentCounts.indices.dropFirst() {
			parentCounts[index] += parentCounts[index - 1]
		}
		var next = parentCounts
		var parentSources = [DeclarationID](repeating: 0, count: graph.edgeTargets.count)
		for source in graph.nodes.indices {
			for target in graph.edges(from: source) {
				parentSources[Int(next[Int(target)])] = DeclarationID(source)
				next[Int(target)] += 1
			}
		}
		parentOffsets = parentCounts
		self.parentSources = parentSources
	}

	/// The walk's fill edges, numbered as `graph` numbers them, each with the place it fills, in edge order.
	let fillHoles: [(edge: Int32, hole: SeamSignature.Hole)]
	let graph: OrderedGraph<TypeFactsDeclaration>

	private let kinds: [TypeFactsKind]
	private let constructions: [TypeFactsConstruction]
	/// Each fill's edge and its argument's index among its call's `holeArguments(of:)`, in edge order.
	private let fills: [(edge: Int32, holeIndex: Int32)]
	/// The arguments of each call whose library publishes more than one place for some case, one for each place.
	private let everyPlaceArguments: [DeclarationID: [ConstructionScope.HoleArgument]]
	/// Where each declaration's edges start in `edgeTargets`, and the edges, one for each fill of `fills`.
	private let edgeOffsets: [Int]
	private let edgeTargets: [DeclarationID]
	private let callDispatchers: TypeFactsCallDispatchers
	/// Where each declaration's parents start in `parentSources`, and the parents, one for each edge to the declaration.
	private let parentOffsets: [Int32]
	private let parentSources: [DeclarationID]
	/// The types the module's code can construct, its libraries' included, where a library's own types on the way to a place
	/// are found.
	private var instantiables = [TypeDescription: Instantiable]()
	/// The labels each type of `instantiables` that forwards any forwards: made once for the module, in steps that grow with the
	/// dependencies of those types.
	private var forwardedLabelsByType = [TypeDescription: Set<String>]()

	/// The world, with `instantiables` as the types its libraries' files name.
	func readingLibraryTypes(from instantiables: [TypeDescription: Instantiable]) -> Self {
		var world = self
		world.instantiables = instantiables
		world.forwardedLabelsByType = instantiables.compactMapValues { instantiable in
			let labels = instantiable.dependencies.compactMap { dependency -> String? in
				switch dependency.source {
				case .forwarded:
					dependency.property.label
				case .instantiated, .aliased, .received:
					nil
				}
			}
			return labels.isEmpty ? nil : Set(labels)
		}
		return world
	}
}

extension [TypeDescription: Instantiable] {
	/// The declaration of `type`, which a library's file names, or `nil` where the module that declares it isn't listed. A type
	/// the library keeps to itself may have the name of one the module sees, and is then known by its module's name and its own.
	func declaration(of type: SeamSignature.Hole.PathType) -> Instantiable? {
		key(of: type).flatMap { self[$0] }
	}

	/// The key of `declaration(of:)`.
	func key(of type: SeamSignature.Hole.PathType) -> TypeDescription? {
		if let moduleName = type.moduleName, self[type.type]?.moduleName != moduleName {
			type.type.qualified(byModuleNamed: moduleName)
		} else {
			type.type
		}
	}
}

extension ModuleFillJudgeWorld: FillJudgeWorld {
	var declarationCount: Int {
		graph.nodes.count
	}

	func scope(of declaration: DeclarationID) -> ConstructionScope {
		graph.nodes[Int(declaration)].scope
	}

	func holeArguments(of declaration: DeclarationID) -> [ConstructionScope.HoleArgument] {
		everyPlaceArguments[declaration] ?? scope(of: declaration).holeArguments
	}

	func property(of declaration: DeclarationID) -> Property? {
		graph.nodes[Int(declaration)].property
	}

	func kind(of declaration: DeclarationID) -> TypeFactsKind {
		kinds[Int(declaration)]
	}

	func construction(of declaration: DeclarationID) -> TypeFactsConstruction {
		constructions[Int(declaration)]
	}

	func isOnCycle(_ declaration: DeclarationID) -> Bool {
		graph.isOnCycle(Int(declaration))
	}

	func edges(from declaration: DeclarationID) -> ArraySlice<Int32> {
		edgeTargets[edgeOffsets[Int(declaration)]..<edgeOffsets[Int(declaration) + 1]]
	}

	func isLeaf(_ declaration: DeclarationID) -> Bool {
		graph.nodes[Int(declaration)].key.leaf != .none
	}

	/// The fills are in edge order, as the walk meets each declaration's fill arguments, so they are found by halving.
	func fillIndices(ofEdgesIn edges: Range<Int>) -> Range<Int> {
		func firstFill(atOrAfter edge: Int) -> Int {
			var low = 0
			var high = fills.count
			while low < high {
				let middle = (low + high) / 2
				if Int(fills[middle].edge) < edge {
					low = middle + 1
				} else {
					high = middle
				}
			}
			return low
		}
		return firstFill(atOrAfter: edges.lowerBound)..<firstFill(atOrAfter: edges.upperBound)
	}

	func filledEdge(_ index: Int) -> (edge: Int32, holeIndex: Int32) {
		fills[index]
	}

	func parentDeclarations(of declaration: DeclarationID) -> [DeclarationID] {
		Array(parentSources[Int(parentOffsets[Int(declaration)])..<Int(parentOffsets[Int(declaration) + 1])])
	}

	func callDispatchers(ofCall call: DeclarationID) -> [ScopeGenerator.FillDispatcher]? {
		callDispatchers.dispatchers(ofCall: call)
	}

	/// The module keeps no routes: a production root makes no call of another module's public mock, the one call whose
	/// places leave a declaration to the caller's argument.
	func makeRouteFacts() -> FillJudgeRouteFacts? {
		nil
	}

	/// The bodies of the module's types write each library call with fills of its own (`RootCode`).
	var makesFillsAtEveryCall: Bool {
		true
	}

	/// The bodies answer a read of a fill at each call that makes it, so what lies on the way to a call that passes the fill
	/// on hides nothing where this module makes every call on that way: only what that call's library leaves uncarried does,
	/// and what the library itself forwards anew (`ValuesForwardedAnew`). A call inside the fills is looked at also where it
	/// is judged for the fill itself, since its own judgement reads none of the fills it passes on a second time: what one of
	/// those receives is read here alone, by a call that doesn't pass it.
	func reentryHidings(ofFillsOf call: DeclarationID, enclosingKeys: Set<String>, pathLabels: Set<String>, receivedLabelsByKey: [String: Set<String>], ownKeys: Set<String>, declarationsInsideFills: [DeclarationID], work: inout Int) -> TypeFactsGraph.ReentryHidingsFold {
		var copyDeclarationsByKey = [String: [String: [SeamSignature.Hole.UncarriedDeclaration]]]()
		var callsByKey = [String: [DeclarationID]]()
		var forwardedAnew = LabelsForwardedAnew(among: pathLabels)
		for declaration in declarationsInsideFills {
			for fillEdge in reentryFillEdges(of: declaration) {
				work += 1
				forwardedAnew.add(onTheWayTo: fillEdge.hole, in: self, work: &work)
				guard ownKeys.contains(fillEdge.key) else { continue }
				for uncarried in fillEdge.hole.uncarriedDeclarations {
					work += 1
					if pathLabels.contains(uncarried.property.label) {
						copyDeclarationsByKey[fillEdge.key, default: [:]][uncarried.property.label, default: []].append(uncarried)
					}
				}
				callsByKey[fillEdge.key, default: []].append(declaration)
			}
		}
		let ownFills = reentryFillEdges(of: call).filter { ownKeys.contains($0.key) }
		for fillEdge in ownFills {
			forwardedAnew.add(onTheWayTo: fillEdge.hole, in: self, work: &work)
		}
		var hidings = copyDeclarationsByKey.mapValues { DependencyTreeGenerator.FillReentryHidings(calledCopyDeclarations: $0) }
		guard !forwardedAnew.labels.isEmpty else { return .hidings(hidings) }
		// A place that is handed the label, as the value itself or as a wrapper of it, answers every read of its fill, and no
		// error follows there, so only the other places miss one.
		var labelsMissedByKey = [String: Set<String>]()
		for fillEdge in ownFills {
			work += fillEdge.hole.fields.count
			let labelsHanded = Set(fillEdge.hole.fields.map(\.property.label))
			labelsMissedByKey[fillEdge.key, default: []].formUnion(forwardedAnew.labels.intersection(receivedLabelsByKey[fillEdge.key] ?? []).subtracting(labelsHanded))
		}
		var callsByLabel = [String: Set<DeclarationID>]()
		for (key, calls) in callsByKey {
			for label in labelsMissedByKey[key] ?? [] {
				work += calls.count
				callsByLabel[label, default: []].formUnion(calls)
			}
		}
		guard !callsByLabel.isEmpty else { return .hidings(hidings) }
		var values = ValuesForwardedAnew(
			world: self,
			fills: ownFills,
			keysPassedOn: enclosingKeys.union(ownKeys),
			callsByLabel: callsByLabel,
			work: &work,
		)
		for (key, calls) in callsByKey {
			for label in labelsMissedByKey[key] ?? [] {
				if let found = values.declarations(of: label, before: calls, forFillOf: key, work: &work) {
					hidings[key, default: .init()].pathDeclarations[label] = found.declarations
					hidings[key, default: .init()].pathDeclarationsNumbers[label] = found.number
				}
			}
		}
		return .hidings(hidings)
	}

	/// The labels that a library makes a new value of on the way to some place, in code of its own, and doesn't hand the place:
	/// those a type on the way forwards beneath the one this module calls.
	///
	/// A place costs a look at each type on its way, which the library's file lists for it, and at each value it is handed. What
	/// those types forward is looked up once for all places of one way: a label is then dropped with the first of them that
	/// isn't handed it.
	private struct LabelsForwardedAnew {
		/// - Parameter readLabels: The labels to look for.
		init(among readLabels: Set<String>) {
			self.readLabels = readLabels
		}

		private(set) var labels = Set<String>()

		mutating func add(onTheWayTo hole: SeamSignature.Hole, in world: ModuleFillJudgeWorld, work: inout Int) {
			guard hole.innerSeamType != nil else { return }
			work += hole.typesToOwner.count
			let labelsHandedSoFar = labelsHandedByWay[hole.typesToOwner] ?? hole.typesToOwner.reduce(into: Set<String>()) { forwarded, type in
				let labels = world.instantiables.key(of: type).flatMap { world.forwardedLabelsByType[$0] } ?? []
				work += labels.count
				forwarded.formUnion(labels.intersection(readLabels))
			}
			guard !labelsHandedSoFar.isEmpty else {
				labelsHandedByWay[hole.typesToOwner] = labelsHandedSoFar
				return
			}
			work += hole.fields.count
			let labelsHanded = labelsHandedSoFar.intersection(hole.fields.map(\.property.label))
			labels.formUnion(labelsHandedSoFar.subtracting(labelsHanded))
			labelsHandedByWay[hole.typesToOwner] = labelsHanded
		}

		private let readLabels: Set<String>
		/// The labels forwarded on each way that every place of the way so far is handed, held while one call is judged.
		private var labelsHandedByWay = [[SeamSignature.Hole.PathType]: Set<String>]()
	}
}
