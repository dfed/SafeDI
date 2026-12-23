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

import Foundation

extension DependencyTreeGenerator {
	/// The labels `world`'s facts find no one parameter of a function a lazy cycle closes on can pass
	/// (`TypeFactsGraph.unpassableCycleLabelValues(of:)`), as the diagnostic reports each; none for a world without a
	/// cycle, and none, with no parameter computed, for a world the linear check finds no label in
	/// (`TypeFactsGraph.mayHoldUnpassableCycleLabel`), as a mock root asks it first, or none of whose labels is received in
	/// forms one parameter may not pass (`TypeFactsGraph.receivesSomeLabelInFormsOneParameterMayNotPass`), which a world
	/// with a twin can answer where the linear check cannot. Every root's error reads them, whatever
	/// its code is made from.
	static func unpassableCycleLabels(of world: TypeFactsGraph) -> [UnpassableCycleLabel] {
		solvedCycleFunctionParameters(of: world).map { world.unpassableCycleLabelValues(of: $0) } ?? []
	}

	/// The error of the first place of `world`, in declaration order, built as an erased instantiator whose first generic
	/// argument is not the `@Forwarded` properties of the type it builds, which node records refuse
	/// (`NodeRecordRefusal.erased`) and the tree reported where it built the place. Read only for a root its records do
	/// not lay out, so that the error is reported in place of their refusal. A fill's place, which the tree checked seeing
	/// through its hole's modules, is not read: its world is refused as a fill's.
	static func erasedInstantiatorForwardedPropertiesMismatch(in world: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames) -> ErasedInstantiatorForwardedPropertiesMismatchError? {
		for parent in 0..<DeclarationID(world.declarationCount) {
			let parentInstantiable = world.scope(of: parent).instantiable
			for child in world.edges(from: parent) {
				let node = world.graph.nodes[Int(child)]
				guard node.key.leaf == .none, !node.key.isFill, let property = node.property,
				      let error = ErasedInstantiatorForwardedPropertiesMismatchError(
				      	property: property,
				      	declarationLocation: parentInstantiable.dependencies.first(where: { $0.property == property })?.declarationLocation,
				      	parent: parentInstantiable.concreteInstantiable,
				      	builtInstantiable: node.scope.instantiable,
				      	declaringModuleNames: [],
				      	declaredTypeNames: declaredTypeNames,
				      )
				else { continue }
				return error
			}
		}
		return nil
	}

	/// The error of the first fill `walk` passes, in edge order, whose hole is an erased instantiator whose first generic
	/// argument is not the `@Forwarded` properties of the type that fills it, which the tree reported where it built the
	/// fill, seeing through the modules of the seam that holds the hole (`SeamSignature.Hole.declaringModuleNames`). Read
	/// before a seam world root's records are made, which do not check a production fill's place, and for a seam's own root
	/// its records do not lay out.
	static func erasedInstantiatorForwardedPropertiesMismatchAtHole(in walk: TypeFactsWalk, declaredTypeNames: DeclaredTypeNames) -> ErasedInstantiatorForwardedPropertiesMismatchError? {
		erasedInstantiatorForwardedPropertiesMismatchAtHole(of: walk.fillHoles, in: walk.graph, declaredTypeNames: declaredTypeNames)
	}

	/// The error of the first of `fillHoles`, fill edges of `graph` in edge order, whose hole is an erased instantiator
	/// that does not forward the properties of the type that fills it (`erasedInstantiatorForwardedPropertiesMismatchAtHole(in:declaredTypeNames:)`).
	static func erasedInstantiatorForwardedPropertiesMismatchAtHole(of fillHoles: [(edge: Int32, hole: SeamSignature.Hole)], in graph: OrderedGraph<TypeFactsDeclaration>, declaredTypeNames: DeclaredTypeNames) -> ErasedInstantiatorForwardedPropertiesMismatchError? {
		for (edge, hole) in fillHoles {
			let filler = graph.nodes[Int(graph.edgeTargets[Int(edge)])]
			guard let error = ErasedInstantiatorForwardedPropertiesMismatchError(
				property: hole.property,
				declarationLocation: hole.declarationLocation,
				parent: hole.ownerType,
				builtInstantiable: filler.scope.instantiable,
				declaringModuleNames: hole.declaringModuleNames,
				declaredTypeNames: declaredTypeNames,
			) else { continue }
			return error
		}
		return nil
	}

	/// The parameters of the functions `world`'s lazy cycles close on that `unpassableCycleLabels(of:)` reads its labels from
	/// (`TypeFactsGraph.cycleFunctionParameters(in:)`): `nil`, with none solved, for a world without a cycle or one the
	/// linear checks find no label in (`mayHoldUnpassableCycleLabel`, `receivesSomeLabelInFormsOneParameterMayNotPass`).
	/// The records of the same world read them (`NodeRecords.init(world:seamTree:seamHoles:outerDeclarations:declaredTypeNames:solvedCycleFunctionParameters:)`)
	/// rather than solve them again.
	static func solvedCycleFunctionParameters(of world: TypeFactsGraph) -> TypeFactsCycleFunctionParameters? {
		guard let cycleFacts = world.cycleFacts, world.mayHoldUnpassableCycleLabel, world.receivesSomeLabelInFormsOneParameterMayNotPass else { return nil }
		return world.cycleFunctionParameters(in: cycleFacts)
	}

	/// The walk of the world a seam's own root builds, rooted at `constructionScope`, its records' facts made in `recordFacts`:
	/// the one site that walks a seam's own root, which the seam's layout reads here and its signature pass reads from the
	/// world it holds for the layout (`HeldSeamRootWorld`), so a seam's root is walked once per pass, not once per reader.
	static func seamOwnRootWalk(rootedAt constructionScope: ConstructionScope, recordFacts: inout TypeFactsRecordFacts.ByRecord) -> TypeFactsWalk {
		TypeFactsWalk(root: constructionScope, recordFacts: &recordFacts)
	}

	/// The plan of `rootInfo`'s code: its node records' layout where nothing forces its tree, and its tree's places
	/// otherwise. No tree is built beside the records to compare with them: the values of the generated code against the
	/// last release, and the compile checks, stand in for that comparison. A forced root whose world node records accept is
	/// laid out from them where `NodeRecordsObservation.laysOutRoots` is on, whether or not a test observes them. A run no
	/// test observes lays out a seam's own root from its records where they accept its world.
	static func plannedRootCode(of rootInfo: RootScopeInfo) -> GeneratedCode {
		switch rootInfo.built {
		case let .nodeRecords(layout):
			reportPlacesDraft(of: rootInfo)
			let root = rootInfo.instantiable.concreteInstantiable.asSource
			NodeRecordsOracleObservation.report(.taken(root: root, path: .productionNodeRecords, exemption: .checkedByValuesAndCompiles))
			if let observer = NodeRecordsObservation.observer {
				observer(NodeRecordsReport(root: root, refusal: nil, everyRefusal: [], isLaidOutFromNodeRecords: true, differences: [], recordCount: layout.recordCount, treeForcers: []))
			}
			return layout.code
		}
	}

	/// Hands a test that observes node records the report of the drafts of the place graph of `rootInfo`, a seam's own
	/// root laid out from its records or its tree: the naming fold's work and the assembled cases. A run a test observes keeps every root's
	/// scope (`RootScopeInfo.kept(_:)`), so every seam's own root is reported.
	private static func reportPlacesDraft(of rootInfo: RootScopeInfo) {
		if let observer = NodeRecordsObservation.observer, let ownSeamRoot = rootInfo.ownSeamRoot, let rootScope = rootInfo.rootScope {
			observer(placesDraftReport(of: rootInfo.instantiable, rootScope: rootScope, parameters: ownSeamRoot.signature.parameters))
		}
	}

	/// The report, of its own, of the drafts of `seam`'s place graph, read off the facts world of its own root, `rootScope`.
	/// A seam's signature stores no places, so the drafts are compared with nothing.
	private static func placesDraftReport(of seam: Instantiable, rootScope: ConstructionScope, parameters: [SeamSignature.Parameter]) -> NodeRecordsReport {
		var report = NodeRecordsReport(root: seam.concreteInstantiable.asSource, refusal: nil, everyRefusal: [], isLaidOutFromNodeRecords: false, differences: [], recordCount: 0, treeForcers: [])
		// The work of reading the drafts is no run's, so the tests that count a run's work count none of it.
		report.placesDraftDifferences = GenerationWork.$observer.withValueInItsOwnFrame(nil) {
			let drafts = SeamPlacesDrafts(world: TypeFactsGraph(root: rootScope, forMockGeneration: false))
			let assembly = drafts.assembledLevels(parameters: parameters, solvesCycleFunctionParameters: NodeRecordsObservation.assemblesPlacesFromFacts)
			return [drafts.namingReport()] + assembly.caseReport(of: drafts)
		}
		return report
	}

	/// The extension that declares `instantiable`'s generated initializer, its body laid out from `body`, node records'
	/// root body; empty for a root with nothing to build, for which the tree generates nothing too; `nil` where the engine
	/// cannot lay out every statement of the body.
	static func laidOutRootCode(of instantiable: Instantiable, body: [GeneratedCode], cycleVariants: [CycleVariantRecord] = []) throws -> GeneratedCode? {
		guard let rootInitializer = try ScopeGenerator.rootInitializer(of: instantiable) else { return .empty }
		let hoisting = RootFunctionHoisting.hoisting(ofNodeRecordsBody: body)
		// A root whose cycle members are called by index is laid out from the per-type plan of its cycles.
		guard cycleVariants.isEmpty else {
			guard let statements = TypeKeyBody.statements(ofRootBody: body, variants: cycleVariants, hoisting: hoisting, readsInstancesThroughTakenWrappers: true) else { return nil }
			return rootInitializer.spelled(writing: BuilderFunctionGraph(body: statements.map(Statement.verbatim)))
		}
		// A statement the engine cannot lay out would be copied as its text, which a node records place does not hold, so
		// every loop of builders is laid out, as a mock's are, where the tree keeps the path key's body for one written once.
		guard body.allSatisfy(\.statementsAreLaidOutByTypeKey),
		      let statements = TypeKeyBody.statements(ofRootBody: body, laysOutEveryLoop: true, declaresLoopMembersAsThePathKeyDoes: true, nestsLoopMembersWhereReadsResolveOtherwise: true, hoisting: hoisting, readsInstancesThroughTakenWrappers: true)
		else { return nil }
		return rootInitializer.spelled(writing: BuilderFunctionGraph(body: statements.map(Statement.verbatim)))
	}
}
