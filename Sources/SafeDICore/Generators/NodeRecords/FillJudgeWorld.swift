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
	/// The edge of the fill at `index`, and the index of its argument among its call's `holeArguments`.
	func filledEdge(_ index: Int) -> (edge: Int32, holeIndex: Int32)
	/// The declarations that build `declaration`, each once for each edge to it.
	func parentDeclarations(of declaration: DeclarationID) -> [DeclarationID]
	/// The dispatchers of `call`, made once for the call's record; `nil` for a declaration that passes no fill.
	func callDispatchers(ofCall call: DeclarationID) -> [ScopeGenerator.FillDispatcher]?

	/// The facts of the routes to the world's calls, made once for every answer of the world, or `nil` where the world
	/// keeps no routes: then no route's caller binds a declaration a place leaves to its argument, which only a call of
	/// another module's public mock leaves, and no production root makes.
	func makeRouteFacts() -> FillJudgeRouteFacts?
	/// What the calls inside the fills of `call` hide from each of its own fills (`TypeFactsGraph.fillReentryHidings`), or
	/// `nil` where the world holds no cycle facts to fold them with.
	func reentryHidings(ofFillsOf call: DeclarationID, enclosingKeys: Set<String>, pathLabels: Set<String>, work: inout Int) -> TypeFactsGraph.ReentryHidingsFold?
}

extension FillJudgeWorld {
	/// The fill edges of `declaration`, in the order its scope passes them; none for a declaration that makes no call
	/// that passes fills.
	func reentryFillEdges(of declaration: DeclarationID) -> [TypeFactsGraph.ReentryFillEdge] {
		let edges = edges(from: declaration)
		let fillIndices = fillIndices(ofEdgesIn: edges.indices)
		guard !fillIndices.isEmpty else { return [] }
		// Read once: `ConstructionScope.holeArguments` makes each argument's scope every time it is read.
		let holeArguments = scope(of: declaration).holeArguments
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

	func reentryHidings(ofFillsOf call: DeclarationID, enclosingKeys: Set<String>, pathLabels: Set<String>, work: inout Int) -> ReentryHidingsFold? {
		fillReentryHidings(ofFillsOf: call, enclosingKeys: enclosingKeys, pathLabels: pathLabels, work: &work)
	}
}

/// The module's declarations as the fill judge reads them (`FillJudgeWorld`): built once from the module's walk of every
/// root (`TypeFactsModuleDeclarations`), and held until the roots' fills are judged. It holds the walk's graph, a kind and a
/// construction per declaration, a fill per fill edge, and each declaration's parents: linear in the module's
/// declarations and edges, whatever the roots and the paths through a library.
struct ModuleFillJudgeWorld {
	init(walk: TypeFactsWalk) {
		graph = walk.graph
		kinds = graph.nodes.map(TypeFactsGraph.kind(of:))
		constructions = graph.nodes.map { TypeFactsGraph.construction(of: $0, forMockGeneration: false) }
		fills = walk.fillHoles.map { (edge: $0.edge, holeIndex: walk.edgeEntries[Int($0.edge)]) }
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

	/// The fill edges of the walk, each with the place it fills, in edge order.
	let fillHoles: [(edge: Int32, hole: SeamSignature.Hole)]
	let graph: OrderedGraph<TypeFactsDeclaration>

	private let kinds: [TypeFactsKind]
	private let constructions: [TypeFactsConstruction]
	/// Each fill's edge and its argument's index among its call's `holeArguments`, in edge order.
	private let fills: [(edge: Int32, holeIndex: Int32)]
	private let callDispatchers: TypeFactsCallDispatchers
	/// Where each declaration's parents start in `parentSources`, and the parents, one for each edge to the declaration.
	private let parentOffsets: [Int32]
	private let parentSources: [DeclarationID]
}

extension ModuleFillJudgeWorld: FillJudgeWorld {
	var declarationCount: Int {
		graph.nodes.count
	}

	func scope(of declaration: DeclarationID) -> ConstructionScope {
		graph.nodes[Int(declaration)].scope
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
		graph.edges(from: Int(declaration))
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

	/// The module keeps no cycle facts, which only a root's world solves: a call whose fold reads them is judged by the
	/// root's world (`DependencyTreeGenerator.fillFindingsOfRootWrittenFromFacts`).
	func reentryHidings(ofFillsOf call: DeclarationID, enclosingKeys: Set<String>, pathLabels: Set<String>, work: inout Int) -> TypeFactsGraph.ReentryHidingsFold? {
		foldedReentryHidings(ofFillsOf: call, enclosingKeys: enclosingKeys, pathLabels: pathLabels, cycleParameters: nil, work: &work)
	}
}
