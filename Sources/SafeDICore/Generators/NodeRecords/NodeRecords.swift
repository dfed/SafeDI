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

/// What one variant's record may read: its declaration's own facts, and the key every call into the variant shares
/// (`keys(of:)`) with the facts folded from it. Never what one call hands the variant (`TypeFactsWorld.sources(ofCall:of:)`)
/// nor which variants it calls (`TypeFactsWorld.calls(of:)`): a record is shared by every call of its variant, so an answer
/// it needs that its key does not carry fails to compile here rather than being read from whichever call came first. Such an
/// answer is a key part the facts owe, or a refusal.
protocol NodeRecordVariantFacts {
	func kind(of declaration: DeclarationID) -> TypeFactsKind
	func construction(of declaration: DeclarationID) -> TypeFactsConstruction
	func edges(from declaration: DeclarationID) -> ArraySlice<Int32>
	/// The root's declaration, the declaration of `rootVariant`.
	var rootDeclaration: DeclarationID { get }
	/// Whether every body that builds `declaration` is the root's, which declares what a mock root binds for it. Never so
	/// in a graph with no root: a declaration the mock worlds share is built beneath a root's child at the nearest
	/// (`MockWorldsTable`), also one the worlds call first, which has no parent in that graph.
	func isBuiltByRootAlone(_ declaration: DeclarationID) -> Bool
	func scope(of declaration: DeclarationID) -> ConstructionScope
	/// The property the declaration is built as, `nil` for the root.
	func property(of declaration: DeclarationID) -> Property?
	/// The text of a label a read asks about (`Read.label`).
	func text(ofLabel label: WorldLabelID) -> String
	/// Whether the world is a mock root's, each of whose nodes reads its override.
	var isMockWorld: Bool { get }
	/// What a mock root's lowering names: what a record reads of them, by question (`MockRootNamesReading`).
	associatedtype Names: MockRootNamesReading
	/// What a mock root's lowering names that the records of its world read; empty for a production root's world.
	var mockRootNames: Names { get }
	/// What a mock root's lowering names that only the records of the root's level read: the root's own children, and
	/// the passes over a whole world (`MockRootNames`). Asked unlogged: a row of the mock worlds' shared graph is at no
	/// root's level, since its world has no root (`TypeFactsGraph.noRoot`, from which no edge leaves), so a row's are
	/// empty, and a row that asked would differ from the world built whole (`MockWorldsRows`' check of each row).
	var rootLevelNames: MockRootNames { get }
}

/// The facts of a declaration's edges: their build positions, what each opens and passes. A row of the mock worlds'
/// shared graph answers none of it, since nothing its record makes reads them.
protocol NodeRecordEdgeFacts {
	func edgeFacts(from declaration: DeclarationID) -> TypeFactsNodeEdges
}

/// How many declarations a world holds, for a walk that visits every one of them. A row of the mock worlds' shared graph
/// is asked only of the variants it reaches, so how many variants a world holds only a whole world answers
/// (`NodeRecordVariantCount`).
protocol NodeRecordWorldCounts {
}

/// How many variants a whole world holds, for a walk that visits every one of them (`NodeRecordWorldCounts`).
protocol NodeRecordVariantCount {
	var variantCount: Int { get }
}

/// What each call of a variant hands its callee, and which variant it calls: what the walk that orders the records and the
/// checks that compare a variant's calls read, never a record (`NodeRecordVariantFacts`).
protocol NodeRecordCallSources {
}

/// The declarations whose bodies build a declaration: what the mock kinds, the loops and a seam's hole read of where a
/// node is built.
///
/// Three questions a record's making asks of a declaration's parents are requirements, since a world whose parents of a
/// declaration are not its graph's answers them otherwise: a row of the mock worlds' shared graph, where the
/// declaration a world calls first has no parent and a shared declaration's parents differ by world, answers them for
/// the world it is made for and logs each answer (`MockWorldsRowWorld`, `MockWorldParents`). A mock world's top graph
/// answers them, and whether the root alone builds a declaration, from every parent the world reaches a declaration
/// through where one of them is the shared graph's (`TypeFactsGraph.parentsAcrossSharedGraph`), since its own
/// `parents(of:)` lacks those. Every other world answers them from `parents(of:)`. One question of a declaration's
/// children is a requirement too, whether it builds a child with an override of its own, since a mock world's top graph
/// holds each frontier as a leaf: it answers as the mock worlds' shared graph does, a fact of the module passed to every
/// top graph once (`TypeFactsGraph.FrontierRows`).
protocol NodeRecordParentFacts {
	func parents(of declaration: DeclarationID) -> ArraySlice<TypeFactsParent>
	/// Whether some parent of `declaration` is an actor the mock builds with its initializer
	/// (`NodeRecords.isActorBuiltWithInitializer(_:in:)`), which is sent the node.
	func isSentToActor(_ declaration: DeclarationID) -> Bool
	/// Whether some body that builds each declaration is built in a `@Sendable` function or beneath one
	/// (`NodeRecords.reachedInsideAnswers(in:)`), folded once for every declaration of a whole world ahead of
	/// its walk (`NodeRecordWholeWorldFacts.answerOverridesLocalParentChains()`), or of the shared graph a row's world reads
	/// (`MockWorldsRowWorld`); empty for any other world, whose nodes nothing fulfills keep the walk.
	var reachedInsideSendableFunctionAnswers: [Bool] { get }
}

extension NodeRecordParentFacts {
	func isReachedInsideSendableFunction(_ declaration: DeclarationID) -> Bool {
		reachedInsideSendableFunctionAnswers[Int(declaration)]
	}
}

/// What the members of a mock's loops of builders are found by (`NodeRecords.isMockLoopMember(_:in:)`): only a whole world
/// answers it, since a row of the mock worlds' shared graph holds no part of a loop of builders (`MockWorldsRows`).
protocol NodeRecordMockLoopFacts: NodeRecordVariantFacts, NodeRecordWorldCounts, NodeRecordParentFacts, NodeRecordLoopFacts {
}

/// The members a declaration of a loop of builders makes again, and the calls each makes: what the loop kinds read.
protocol NodeRecordLoopFacts {
}

/// The cycle identity of a declaration, which the cycle kinds read.
protocol NodeRecordCycleFacts {
}

/// What the parameters of a production world's cycle functions read beyond the frozen interface: only a world node records
/// are made of whole (`NodeRecords.init(world:seamHoles:outerDeclarations:declaredTypeNames:)`) holds a cycle, so
/// only `TypeFactsGraph` answers it, and a mock world's rows, whose shared graph holds none, need not.
protocol NodeRecordCycleParameterSources {
	/// The parameters each variant's function takes at the first place a walk from the root builds it, as today's tree
	/// solves them, a call that closes a cycle on any declaration being built above it included
	/// (`TypeFactsGraph.variantCycleParameters(of:)`).
	func placeCycleParameters(in cycleFacts: TypeFactsCycleFacts) -> TypeFactsVariantCycleParameters
}

/// The route the root's body first reaches a declaration by.
protocol NodeRecordRouteFacts {
	func firstRoute(to declaration: DeclarationID) -> [DeclarationID]
}

/// The fills a world's seam calls pass, and the fields each binds: what a seam call's fill levels read.
protocol NodeRecordFillFacts {
}

/// What a world's records read of a node beside the frozen interface (`TypeFactsWorld`): the scope it builds and the
/// property it builds as, from which a node's construction facts come until the facts' columns hold them. Only the walk
/// that orders the records and the checks that refuse a world read the calls; each record reads `NodeRecordVariantFacts`.
/// A kind's files take the world as only the protocols above whose asks they make, so a kind that would read more of it
/// fails to compile rather than reaching past its facts. It holds what a row of the mock worlds' shared graph answers
/// (`MockWorldsRowWorld`), whose record is made by the same maker: the claims and the maker serve every kind, and reach
/// what only a whole world answers (`NodeRecordWholeWorldFacts`) through `wholeWorld`. What takes the whole world (making the records, the cycle parameters the facts
/// compute) takes `NodeRecordWholeWorld`.
protocol NodeRecordSources: TypeFactsRecordReads, NodeRecordVariantFacts, NodeRecordWorldCounts, NodeRecordParentFacts, NodeRecordLoopFacts {
}

/// What only a world whose records are made whole answers: the calls of each variant, the cycles, the routes to holes, the
/// fills and the records of filled calls, which the walk, the claims of production's kinds and of public mock calls, and
/// their records read. A row of the mock worlds' shared graph is asked none of them (`NodeRecordSources.wholeWorld`).
protocol NodeRecordWholeWorldFacts: NodeRecordRootBody, NodeRecordCallSources, NodeRecordCycleFacts, NodeRecordRouteFacts, NodeRecordFillFacts, NodeRecordMockLoopFacts {
}

/// The root's body, which only a whole world has: a row of the mock worlds' shared graph holds declarations built beneath
/// the worlds' roots, never a root's body.
protocol NodeRecordRootBody: NodeRecordEdgeFacts {
	/// The variant the root's body is: `TypeFactsWorld.rootVariant(_:)` of the world's one root. The records read the root
	/// here, never as a literal (`SourceRule.nodeRecordsRootLiteral`).
	var rootVariant: VariantID { get }
}

/// A world whose records are made whole, every world but a row of the mock worlds' shared graph: the facts every track
/// reads (`TypeFactsWorld`) beside what a record reads (`NodeRecordSources`).
typealias NodeRecordWholeWorld = NodeRecordCycleParameterSources & NodeRecordSources & NodeRecordWholeWorldFacts & TypeFactsWorld

extension NodeRecordSources {
	func buildsMockChildWithOverride(_ declaration: DeclarationID) -> Bool {
		NodeRecords.buildsMockChildWithOverride(amongEdgesOf: declaration, in: self)
	}
}

extension TypeFactsGraph: NodeRecordSources, NodeRecordEdgeFacts, NodeRecordWholeWorldFacts, NodeRecordCycleParameterSources {
	func formProperty(_ form: Int32) -> Property? {
		form < 0 ? nil : propertyTable[Int(form)]
	}

	var rootLevelNames: MockRootNames {
		mockRootNames
	}

	func placeCycleParameters(in cycleFacts: TypeFactsCycleFacts) -> TypeFactsVariantCycleParameters {
		variantCycleParameters(of: cycleFunctionParameters(in: cycleFacts))
	}

	func scope(of declaration: DeclarationID) -> ConstructionScope {
		graph.nodes[Int(declaration)].scope
	}

	func property(of declaration: DeclarationID) -> Property? {
		graph.nodes[Int(declaration)].property
	}

	func text(ofLabel label: WorldLabelID) -> String {
		labelTexts[Int(label)]
	}

	/// A graph with no root (the mock worlds' shared graph, whose variants start from the calls the worlds make into it,
	/// `MockWorldsSharedGraph`) answers a variant that is none of its own: it equals no variant, and nothing reads its
	/// edges, since no body of such a graph is the root's.
	var rootVariant: VariantID {
		hasRoot ? rootVariant(0) : TypeFactsGraph.noRoot
	}

	/// The root's declaration; a declaration that is none of its own for a graph with no root, as `rootVariant` is.
	var rootDeclaration: DeclarationID {
		hasRoot ? declaration(of: rootVariant(0)) : TypeFactsGraph.noRoot
	}

	/// A declaration of a mock world's top graph that the world also reaches through a parent of the shared graph answers
	/// from all of the world's parents (`parentsAcrossSharedGraph`), as the world built whole does; any other from
	/// `parents(of:)`.
	func isBuiltByRootAlone(_ declaration: DeclarationID) -> Bool {
		hasRoot && parents(of: declaration).allSatisfy { $0.parent == rootDeclaration }
	}

	func isSentToActor(_ declaration: DeclarationID) -> Bool {
		parents(of: declaration).contains { NodeRecords.isActorBuiltWithInitializer($0.parent, in: self) }
	}

	/// What a graph with no root answers for its root: no declaration and no variant has it.
	static var noRoot: Int32 {
		-1
	}
}

/// The records of one world's places, made from its per-type facts (`TypeFactsWorld`) with no `ScopeGenerator`: one
/// `BuiltPlaceRecord` per variant, and the root's body as the places it builds, in order. A variant's place is made once
/// and shared by every call of it, so the engine reads it once per view (`TypeKeyLayout.read(_:)`).
///
/// Records are made only for a world each of whose nodes is built by its type's initializer, off every cycle, a record per
/// variant, as a constant or in any of SafeDI's wrappers, erased or not (`NodeRecordKind`); any other world is refused
/// with the first kind it holds. A `@Sendable` function that captures a wrapper that is not `Sendable` is reported from
/// the world's fold (`WorldCaptureFold`), whatever the root is laid out from.
///
/// A record reads only what every call into its variant gives alike: the variant's key and its declaration's own facts
/// (`NodeRecordVariantFacts`), never one call's sources. Each `PlaceRead.source` is the label `createInitializerArguments`
/// names, which the engine resolves per view, or the instance of a lazily instantiated property declared above the node,
/// which a receive by value reads where the variant's key says a lazy wrapper answers it
/// (`lazilyInstantiatedInstanceProperties(of:variant:in:)`). That holds only while both key projections are inert: no receive only if available,
/// and no cycle, so nothing is still being built where it is read. A node that receives a property only if available
/// (`receivesOnlyIfAvailable`) reads what each call of its variant finds (`OnlyIfAvailableAnswers`, from the calls and
/// `TypeFactsEdge.buildPosition`, since the world's answers do not model sibling order), never a variant's keys, and a
/// world whose calls of one variant find different answers is refused. Records still carry today's `functionName`, which
/// the engine's allocator names apart.
enum NodeRecords {
}

