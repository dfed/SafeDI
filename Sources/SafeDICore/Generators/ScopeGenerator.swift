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
import SwiftParser
import SwiftSyntax

/// A model capable of generating code for a scope’s dependency tree.
actor ScopeGenerator: CustomStringConvertible, Sendable {
	// MARK: Initialization helpers

	// Each part of what the initializer works out from a scope's children is a function of its own, kept out of the
	// initializer: as one function, the initializer took most of the time an optimized build of this module takes.

	/// The fields the build sites in this scope's subtree carry of labels declared above this scope (see
	/// `fieldsCarriedBySites`).
	@inline(never)
	nonisolated private static func fieldsCarriedBySites(
		containsBuildSite: Bool,
		fill: (boundLabels: Set<String>, caseHoles: [SeamSignature.Hole])?,
		instantiable: Instantiable,
		children propertiesToGenerate: [ScopeGenerator],
	) -> Set<Property> {
		guard containsBuildSite else { return [] }
		// A site's field of a label declared here reads this scope's declaration, or the site carries no field of it.
		let labelsDeclaredHere = if let fill {
			fill.boundLabels.union(fill.caseHoles.flatMap(\.uncarriedDeclarations).map(\.property.label))
		} else {
			Set(propertiesToGenerate.compactMap(\.property?.label) + instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property.label))
		}
		return Set(propertiesToGenerate.flatMap(\.fieldsCarriedBySites).filter { !labelsDeclaredHere.contains($0.label) })
	}

	/// The level functions of a call of another module's public mock, from the fills its children generate, or `nil` for any
	/// other scope (see `PublicMockLevelFunctions`).
	@inline(never)
	nonisolated private static func publicMockLevelFunctions(
		publicMockCall: PublicMockCall?,
		fillDispatchers: [FillDispatcher],
		builderCallArguments: [BuilderCallArgument],
		namesTakenByCall: Set<String>,
		enclosingLevelCalls: [String: PublicMockLevelFunctions.EnclosingLevelCall],
		children propertiesToGenerate: [ScopeGenerator],
	) -> PublicMockLevelFunctions? {
		guard publicMockCall != nil, !fillDispatchers.isEmpty else { return nil }
		var fillParametersByKey = [String: [SeamSignature.Hole.Field]]()
		var fillNames = Set<String>()
		// What the root level functions read of the caller's scope, as a seam's root dispatcher reads it: each label in the
		// form `FillDispatcher.dispatcherParameters(of:fillReads:)` types a dispatcher's parameter by, the form no fill
		// reads optionally first, then in `Property` order, so neither the order of the fills nor of their cases decides it,
		// handed as a fill that takes that form reads it: the caller's declaration in one form is the same for every fill of
		// the call, which each read of the one scope enclosing the call (`Scope.Fill.callerNearestDeclarations`).
		var callerReadFormsByLabel = [String: [Property: (field: SeamSignature.Hole.Field, argument: String)]]()
		for child in propertiesToGenerate {
			if let key = child.fillKey, child.fillEmitsCode {
				fillParametersByKey[key] = child.fillParameterFields
				for (label, argument) in child.fillCallerReads.argumentByLabel {
					guard let field = child.fillCallerReads.parameterByLabel[label] else { continue }
					callerReadFormsByLabel[label, default: [:]].merge([field.property: (field, argument.spelled)]) { form, _ in form }
				}
			}
			if case let .fill(_, functionName) = child.scopeData {
				fillNames.insert(functionName)
			}
		}
		var callerReads = [String: (field: SeamSignature.Hole.Field, argument: String)]()
		for (label, forms) in callerReadFormsByLabel {
			let properties = forms.keys.sorted()
			guard let property = properties.first(where: { !$0.typeDescription.isOptional }) ?? properties.first,
			      let form = forms[property]
			else { continue }
			callerReads[label] = form
		}
		return PublicMockLevelFunctions(
			dispatchers: fillDispatchers,
			fillParametersByKey: fillParametersByKey,
			roots: builderCallArguments.compactMap { builderCallArgument in
				builderCallArgument.builderStruct.flatMap { builderStruct in
					builderStruct.rootDispatcherKey.map { PublicMockLevelFunctions.Root(label: builderCallArgument.label, dispatcherKey: $0, carriedStructs: builderStruct.carriedStructs) }
				}
			},
			reservedNames: namesTakenByCall.union(fillNames),
			callerReads: callerReads,
			enclosingLevelCalls: enclosingLevelCalls,
		)
	}

	/// The loops among `children` whose levels one box holds, each with its box type's name, and the box types declared
	/// anywhere in this scope's tree (see `boxedLoops`).
	@inline(never)
	nonisolated private static func loopBoxes(
		holdsLoopPayloadsInBoxes: Bool,
		receivedBuilderLoops: ReceivedBuilderLoops,
		children propertiesToGenerate: [ScopeGenerator],
	) -> (boxedLoops: [Int: String], loopLevelsTypesInTree: [String: String]) {
		var boxedLoops = [Int: String]()
		var loopLevelsTypesInTree = [String: String]()
		if holdsLoopPayloadsInBoxes, !receivedBuilderLoops.loopByChildIndex.isEmpty {
			// Each loop's bindings in index order, the order the body generates its members in (`orderedPropertiesToGenerate`).
			var bindingsByLoop = [Int: [SeamHoles.ValuesBinding]]()
			for (index, loop) in receivedBuilderLoops.loopByChildIndex.sorted(by: { $0.key < $1.key }) where !propertiesToGenerate[index].isAlias {
				// A run struct is bound before the box and read only by the bindings the box holds, so the box holds none.
				bindingsByLoop[loop, default: []] += propertiesToGenerate[index].valuesBindings.filter { $0.formsRunAfter == nil }
			}
			let loopsWithSendableFunction = Set(receivedBuilderLoops.loopByChildIndex.filter { propertiesToGenerate[$0.key].buildsInSendableFunction }.values)
			for (loop, bindings) in bindingsByLoop where bindings.count > 1 && !loopsWithSendableFunction.contains(loop) {
				let loopLevelsType = LoopLevelsType(holding: bindings)
				boxedLoops[loop] = loopLevelsType.name
				loopLevelsTypesInTree[loopLevelsType.name] = loopLevelsType.declaration
			}
		}
		for child in propertiesToGenerate where !child.loopLevelsTypesInTree.isEmpty {
			loopLevelsTypesInTree.merge(child.loopLevelsTypesInTree) { declaration, _ in declaration }
		}
		return (boxedLoops, loopLevelsTypesInTree)
	}

	/// The names this scope's subtree declares `@escaping` (see `typesDeclaredEscaping`).
	@inline(never)
	nonisolated private static func typesDeclaredEscaping(
		instantiable: Instantiable,
		publicMockCall: PublicMockCall?,
		seamCall: SeamCall?,
		children: [ScopeGenerator],
	) -> Set<TypeDescription> {
		var typesDeclaredEscaping = typesDeclaredEscaping(ownedBy: instantiable, publicMockCall: publicMockCall, seamCall: seamCall)
		for child in children where !child.typesDeclaredEscaping.isEmpty {
			typesDeclaredEscaping.formUnion(child.typesDeclaredEscaping)
		}
		return typesDeclaredEscaping
	}

	/// The names a scope of `instantiable` declares `@escaping` itself, without its children's: those its initializers'
	/// parameters declare so, those its aliases name in place of one, and those of the seam or public mock it calls. A call
	/// place of the per-type plan declares the union of these over every scope its tree reaches (`CallPlaceShadow`).
	nonisolated static func typesDeclaredEscaping(
		ownedBy instantiable: Instantiable,
		publicMockCall: PublicMockCall?,
		seamCall: SeamCall?,
	) -> Set<TypeDescription> {
		var typesDeclaredEscaping = instantiable.typesDeclaredEscapingByItsDeclaration
		typesDeclaredEscaping.formUnion(publicMockCall?.typesDeclaredEscaping ?? [])
		typesDeclaredEscaping.formUnion(seamCall?.typesDeclaredEscaping ?? [])
		return typesDeclaredEscaping
	}

	/// What a scope's place in the cycles closed beneath it makes of it.
	private struct CycleClosings {
		let childrenTakePartInCycle: Bool
		let cycleClosedOnDeclarations: Set<BuiltDeclaration>
		let isReferencedByCycleClosingScope: Bool
		let buildsInSendableFunction: Bool
		let cycleClosedOnDeclarationsReferencedFromSendableFunction: Set<BuiltDeclaration>
	}

	@inline(never)
	nonisolated private static func cycleClosings(
		children: [ScopeGenerator],
		property: Property?,
		declaration: BuiltDeclaration?,
		closedOnDeclaration: BuiltDeclaration?,
		isPropertyCycle: Bool,
	) -> CycleClosings {
		// This runs at every scope of every tree, and nearly every child is outside every cycle.
		var childCycleClosedOnDeclarations = Set<BuiltDeclaration>()
		var childrenTakePartInCycle = false
		for child in children where child.isReferencedByCycleClosingScope || !child.cycleClosedOnDeclarations.isEmpty {
			childCycleClosedOnDeclarations.formUnion(child.cycleClosedOnDeclarations)
			childrenTakePartInCycle = true
		}
		let cycleClosedOnDeclarations: Set<BuiltDeclaration>
		let isReferencedByCycleClosingScope: Bool
		if let closedOnDeclaration {
			cycleClosedOnDeclarations = [closedOnDeclaration]
			isReferencedByCycleClosingScope = false
		} else if let declaration, childCycleClosedOnDeclarations.contains(declaration) {
			cycleClosedOnDeclarations = childCycleClosedOnDeclarations.subtracting([declaration])
			isReferencedByCycleClosingScope = true
		} else {
			cycleClosedOnDeclarations = childCycleClosedOnDeclarations
			isReferencedByCycleClosingScope = false
		}
		// A cycle-closing scope refers to the builder function of the enclosing scope it closes on. When a
		// `@Sendable` builder function lies between the two, it captures that function, which must then be
		// `@Sendable` too. So must it when the cycle-closing scope hands it to a `Sendable` wrapper of its own, which
		// takes a `@Sendable` function, whatever kind of declaration it repeats.
		var cycleClosedOnDeclarationsReferencedFromSendableFunction = Set<BuiltDeclaration>()
		for child in children {
			cycleClosedOnDeclarationsReferencedFromSendableFunction.formUnion(child.cycleClosedOnDeclarationsReferencedFromSendableFunction)
		}
		if let closedOnDeclaration, let property, property.propertyType.isSendable {
			cycleClosedOnDeclarationsReferencedFromSendableFunction.insert(closedOnDeclaration)
		}
		let buildsInSendableFunction = if let property, let declaration, !isPropertyCycle {
			property.propertyType.isSendable || cycleClosedOnDeclarationsReferencedFromSendableFunction.contains(declaration)
		} else {
			false
		}
		// A `@Sendable` builder function holds every reference its subtree makes to the builder functions
		// enclosing it, including those that made it `@Sendable`.
		if buildsInSendableFunction {
			cycleClosedOnDeclarationsReferencedFromSendableFunction.formUnion(childCycleClosedOnDeclarations)
		}
		if let declaration, !isPropertyCycle {
			cycleClosedOnDeclarationsReferencedFromSendableFunction.remove(declaration)
		}
		return CycleClosings(
			childrenTakePartInCycle: childrenTakePartInCycle,
			cycleClosedOnDeclarations: cycleClosedOnDeclarations,
			isReferencedByCycleClosingScope: isReferencedByCycleClosingScope,
			buildsInSendableFunction: buildsInSendableFunction,
			cycleClosedOnDeclarationsReferencedFromSendableFunction: cycleClosedOnDeclarationsReferencedFromSendableFunction,
		)
	}

	/// How the fills and dispatchers of a scope's calls are referred to, and which are `@Sendable` or inlined.
	private struct FillReferences {
		let sendableFillKeys: Set<String>
		let namedFillKeys: Set<String>
		let inlinableFillKeys: Set<String>
		let referencedFillNamesByKey: [String: String]
		let fillKeysReferencedFromSendableFunction: Set<String>
		let publicMockLevelReentries: [String: PublicMockLevelFunctions.Reentry]
	}

	@inline(never)
	nonisolated private static func fillReferences(
		holeCallArguments: [HoleCallArgument],
		builderCallArguments: [BuilderCallArgument],
		fillDispatchers: [FillDispatcher],
		publicMockLevelFunctions: PublicMockLevelFunctions?,
		children: [ScopeGenerator],
		buildsInSendableFunction: Bool,
	) -> FillReferences {
		// A call inside a fill of its seam's call refers to every fill of the enclosing call by name. Nearly no scope holds
		// such a call. Which of a call's own fills that makes `@Sendable` is decided here, where every function that can
		// refer to them has been built (see `sendableFills(of:referencedFromSendableFunctions:)`).
		var referencedFillNamesByKey = [String: String]()
		var fillKeysReferencedFromSendableFunction = Set<String>()
		for holeCallArgument in holeCallArguments {
			if let enclosingFillKey = holeCallArgument.enclosingFillKey {
				referencedFillNamesByKey[enclosingFillKey] = holeCallArgument.value
				if holeCallArgument.hole.isSendable {
					fillKeysReferencedFromSendableFunction.insert(enclosingFillKey)
				}
			}
		}
		// A dispatcher passed by name is referred to as a fill is, and is `@Sendable` where its argument is.
		for builderCallArgument in builderCallArguments {
			if let enclosingFill = builderCallArgument.enclosingFill {
				referencedFillNamesByKey[enclosingFill.key] = enclosingFill.name
				if builderCallArgument.isSendable {
					fillKeysReferencedFromSendableFunction.insert(enclosingFill.key)
				}
			}
		}
		for child in children where !child.referencedFillNamesByKey.isEmpty {
			referencedFillNamesByKey.merge(child.referencedFillNamesByKey) { name, _ in name }
			fillKeysReferencedFromSendableFunction.formUnion(child.fillKeysReferencedFromSendableFunction)
		}
		// A call inside a fill of this call that re-enters a level function hands it what it takes of the caller's scope, which
		// the pass before found (`Scope.enclosingLevelReentriesOfThisCall`). Nearly no call holds such a call.
		let publicMockLevelReentries = publicMockLevelFunctions?.levelReentries(amongKeys: Set(referencedFillNamesByKey.keys)) ?? [:]
		let ownFills = children.compactMap { child -> SendableFillNode? in
			child.fillKey.map { SendableFillNode(key: $0, references: Set(child.referencedFillNamesByKey.keys), startsSendable: child.fillHole?.isSendable == true) }
		} + fillDispatchers.map { dispatcher in
			SendableFillNode(key: dispatcher.key, references: Set(dispatcher.cases.compactMap(\.target?.key)), startsSendable: dispatcher.isSendableFamily)
		}
		// A call's own fills and dispatchers are declared in the function that makes it, which encloses every reference to them.
		let ownFillKeys = Set(ownFills.map(\.key))
		// A case of one of the call's dispatchers that leads to a dispatcher an enclosing call declares, which this call reuses
		// (`FillDispatcher.Case.Target.reusedCarriedInnerScopes`), refers to it by name, as a dispatcher passed by name is: a
		// `@Sendable` function between this call and the enclosing one makes it `@Sendable`.
		for target in fillDispatchers.flatMap({ $0.cases.compactMap(\.target) }) where !ownFillKeys.contains(target.key) {
			referencedFillNamesByKey[target.key] = target.name
		}
		if buildsInSendableFunction {
			fillKeysReferencedFromSendableFunction.formUnion(referencedFillNamesByKey.keys.filter { !ownFillKeys.contains($0) })
		}
		let sendableFills = Self.sendableFills(of: ownFills, referencedFromSendableFunctions: fillKeysReferencedFromSendableFunction)
		fillKeysReferencedFromSendableFunction.formUnion(sendableFills.referencedFillKeys)
		let namedFills = Self.namedFills(
			builderCallArguments: builderCallArguments,
			fillDispatchers: fillDispatchers,
			children: children,
			sendableFillKeys: sendableFills.keys,
		)
		return FillReferences(
			sendableFillKeys: sendableFills.keys,
			namedFillKeys: namedFills.namedFillKeys.subtracting(ownFillKeys),
			inlinableFillKeys: namedFills.inlinableFillKeys,
			referencedFillNamesByKey: referencedFillNamesByKey.filter { !ownFillKeys.contains($0.key) },
			fillKeysReferencedFromSendableFunction: fillKeysReferencedFromSendableFunction.subtracting(ownFillKeys),
			publicMockLevelReentries: publicMockLevelReentries,
		)
	}

	@inline(never)
	nonisolated private static func namedFills(
		builderCallArguments: [BuilderCallArgument],
		fillDispatchers: [FillDispatcher],
		children: [ScopeGenerator],
		sendableFillKeys: Set<String>,
	) -> (namedFillKeys: Set<String>, inlinableFillKeys: Set<String>) {
		// A fill that one case of one of the call's dispatchers calls, and nothing else refers to by name, is generated in
		// that case: one function fewer for each place, which is most of what a caller compiles. What refers to a fill by
		// name is a call's argument (an enclosing fill or dispatcher a call inside it passes) and a
		// dispatcher's case, the call's own or a call's inside one of its fills.
		var childNamedFillKeys = Set<String>()
		for child in children where !child.namedFillKeys.isEmpty {
			childNamedFillKeys.formUnion(child.namedFillKeys)
		}
		var namedFillKeys = childNamedFillKeys
		for enclosingFillKey in builderCallArguments.compactMap(\.enclosingFill?.key) {
			namedFillKeys.insert(enclosingFillKey)
		}
		var dispatcherCaseCountByTargetKey = [String: Int]()
		var dispatcherByTargetKey = [String: FillDispatcher]()
		for dispatcher in fillDispatchers {
			for target in dispatcher.cases.compactMap(\.target) {
				namedFillKeys.insert(target.key)
				dispatcherCaseCountByTargetKey[target.key, default: 0] += 1
				dispatcherByTargetKey[target.key] = dispatcher
			}
		}
		let inlinableFillKeys = Set(children.compactMap { child -> String? in
			guard let key = child.fillKey,
			      dispatcherCaseCountByTargetKey[key] == 1,
			      !childNamedFillKeys.contains(key),
			      let dispatcher = dispatcherByTargetKey[key],
			      // A dispatcher that takes `passUp` keeps calling its fills: its parameter would hide a `passUp` the fill reads
			      // from the caller's scope.
			      !dispatcher.takesPassUp,
			      // A fill handed the struct of its own level by a level function on a carried route takes it as a parameter.
			      dispatcher.carriedInnerScopes.isEmpty || child.fillCallerReads.innerScopeParameters.isEmpty,
			      // A `@Sendable` dispatcher holds only a `@Sendable` fill's body, and a fill other than `@Sendable` only in a
			      // dispatcher that is not.
			      sendableFillKeys.contains(key) == sendableFillKeys.contains(dispatcher.key)
			else { return nil }
			return key
		})
		return (namedFillKeys, inlinableFillKeys)
	}

	@inline(never)
	nonisolated private static func deferredFillLabels(
		children: [ScopeGenerator],
		previousPassFillSendableWrapperReads: [String: [String: Property]],
		previousPassFillLabelsReadOnlyAsPlaceField: [String: Set<String>],
	) -> (hiddenByReenteringCalls: [String: Set<String>], readInsideSendableFunction: [String: Set<String>], sendableWrapperReads: [String: [String: Property]], readOnlyAsPlaceField: [String: Set<String>], fillStructBoundLabelsChangedInTree: Bool) {
		// A call's fills whose hole has a field bound from a deferred parameter read it from the caller's scope, unless a
		// call inside one of them passes it on beneath another declaration of the label. Nearly no scope calls such a seam.
		// A field every route hands as a carried level's memo is bound from what the fill is handed, never read from the caller.
		let fillsWithDeferredFields = children.compactMap { fill -> (fill: ScopeGenerator, key: String)? in
			// A fill of a case nested by type binds a level's field where a route holds one, whatever another route's deferred one.
			guard let key = fill.fillKey, !fill.fillBindsDeferredFieldsFromStruct, fill.fillFields.contains(where: { $0.isDeferredParameter && !fill.fillLabelsHandedAsMemo.contains($0.property.label) }) else { return nil }
			return (fill, key)
		}
		var fillDeferredLabelsHiddenByReenteringCalls = [String: Set<String>]()
		var fillStructBoundLabelsChangedInTree = children.contains(where: \.fillStructBoundLabelsChangedInTree)
		if !fillsWithDeferredFields.isEmpty {
			let hiddenByFillKey = DependencyTreeGenerator.hiddenByReenteringCalls(ofFills: children)
			for (fill, key) in fillsWithDeferredFields {
				let deferredLabels = Set(fill.fillFields.filter(\.isDeferredParameter).map(\.property.label)).subtracting(fill.fillLabelsHandedAsMemo)
				let hiddenLabels = deferredLabels.intersection(hiddenByFillKey[key].map { Set($0.pathDeclarations.keys) } ?? [])
				if !hiddenLabels.isEmpty {
					fillDeferredLabelsHiddenByReenteringCalls[key] = hiddenLabels
				}
				if fill.fillStructBoundLabels.intersection(deferredLabels) != hiddenLabels {
					fillStructBoundLabelsChangedInTree = true
				}
			}
		}
		// A fill binds a deferred parameter's field it reads from the struct as the seam's memo, so the value is created when
		// its tree reads it, as inline – except a label its tree reads inside a `@Sendable` function where the memo is a
		// `LazilyInstantiated`, which no `@Sendable` function can capture: a deliberate gap, the fill binds the struct's by-value
		// member, which creates the value where the fill, or a level function on its route, is handed the struct (see
		// `Scope.fillUnderConstruction`). Nearly no scope calls such a seam.
		let fillsBindingNonSendableMemos = children.compactMap { fill -> (fill: ScopeGenerator, key: String, labels: Set<String>)? in
			guard let key = fill.fillKey else { return nil }
			let labels = Set(fill.fillFields.filter { $0.deferral == .deferred(isSendable: false) && fill.fillStructBoundLabels.contains($0.property.label) }.map(\.property.label))
			return labels.isEmpty ? nil : (fill, key, labels)
		}
		var fillDeferredLabelsReadInsideSendableFunction = [String: Set<String>]()
		for (fill, key, nonSendableMemoLabels) in fillsBindingNonSendableMemos {
			let labelsReadInsideSendableFunction = fill.labelsReadInsideSendableFunction(among: nonSendableMemoLabels)
			if !labelsReadInsideSendableFunction.isEmpty {
				fillDeferredLabelsReadInsideSendableFunction[key] = labelsReadInsideSendableFunction
			}
			if fill.fillFields.contains(where: { $0.bindsMemo && labelsReadInsideSendableFunction.contains($0.property.label) }) {
				fillStructBoundLabelsChangedInTree = true
			}
		}
		// A fill some route hands the memo of a label its tree reads only as the place's own field of it, the wrapper a type
		// further out declares, never as the memo's value nor at a site of its tree, takes that field on the next pass, as
		// inline reads that declaration (`fillLabelsReadOnlyAsPlaceField`). A label once found stays found: no memo is handed
		// on a later pass to show it. Nearly no scope calls such a seam.
		var fillLabelsReadOnlyAsPlaceField = previousPassFillLabelsReadOnlyAsPlaceField
		for fill in children where !fill.fillLabelsHandedAsMemo.isEmpty {
			guard let key = fill.fillKey, let built = fill.children.first else { continue }
			let placeFields = fill.fillCaseHoles.flatMap(\.fields)
			for field in fill.fillFields where fill.fillLabelsHandedAsMemo.contains(field.property.label) && FillDispatcher.readsOnlyAsPlaceField(field, placeFields: placeFields, reads: built.reads, carriedBySites: built.fieldsCarriedBySites) {
				fillLabelsReadOnlyAsPlaceField[key, default: []].insert(field.property.label)
			}
		}
		if fillLabelsReadOnlyAsPlaceField != previousPassFillLabelsReadOnlyAsPlaceField {
			fillStructBoundLabelsChangedInTree = true
		}
		// A fill some route hands the memo of a label its tree also reads as a `SendableLazilyInstantiated` takes that wrapper
		// as the memo where every route can hand it (`FillDispatcher.memosHanded(toFillOf:labels:readingSendableWrapper:among:)`):
		// the pass before finds those reads. Nearly no scope calls such a seam. A read of the optional wrapper only if available
		// is left out: no one parameter takes it together with the memo's instance, so `DependencyTreeGenerator.validateFills`
		// reports the deferring seam's tree receiving the label in two forms (`parameterReceivedInAnotherForm`), as one module
		// reports that seam. So is a label the fill takes as the place's field.
		var fillSendableWrapperReads = [String: [String: Property]]()
		for fill in children where !fill.fillLabelsHandedAsMemo.isEmpty {
			guard let key = fill.fillKey, let built = fill.children.first else { continue }
			let instancePropertyByLabel = FillDispatcher.sendableWrapperReads(ofLabelsHandedAsMemo: fill.fillLabelsHandedAsMemo, labelsReadOnlyAsPlaceField: fillLabelsReadOnlyAsPlaceField[key] ?? [], among: built.receivedProperties)
			if !instancePropertyByLabel.isEmpty {
				fillSendableWrapperReads[key] = instancePropertyByLabel
			}
		}
		// The fills were built with the reads the pass before found.
		if fillSendableWrapperReads != previousPassFillSendableWrapperReads {
			fillStructBoundLabelsChangedInTree = true
		}
		return (fillDeferredLabelsHiddenByReenteringCalls, fillDeferredLabelsReadInsideSendableFunction, fillSendableWrapperReads, fillLabelsReadOnlyAsPlaceField, fillStructBoundLabelsChangedInTree)
	}

	@inline(never)
	nonisolated private static func onlyIfAvailableDependencies(
		of dependencies: [Dependency],
		cycleParameters: [CycleParameter],
	) -> [OnlyIfAvailableDependency] {
		dependencies.compactMap { dependency in
			switch dependency.source {
			case let .received(onlyIfAvailable):
				onlyIfAvailable
					? OnlyIfAvailableDependency(
						unwrappedFulfillingProperty: dependency.property.asUnwrappedProperty,
						unavailableProperties: [dependency.property],
					)
					: nil
			case let .aliased(fulfillingProperty, _, onlyIfAvailable):
				// The alias is declared either way – bound to `nil` where its fulfilling property is unavailable – and the
				// type declaring it is passed the alias.
				onlyIfAvailable
					? OnlyIfAvailableDependency(unwrappedFulfillingProperty: fulfillingProperty.asUnwrappedProperty, unavailableProperties: [fulfillingProperty])
					: nil
			case .instantiated, .forwarded:
				nil
			}
		} + cycleParameters.compactMap { parameter in
			// A parameter of the builder function a lazy cycle closes on that no receiver requires is passed `nil` where
			// the scope that would pass it generates its nearest declaration after this scope.
			parameter.isRequired
				? nil
				: OnlyIfAvailableDependency(unwrappedFulfillingProperty: parameter.property.asUnwrappedProperty, unavailableProperties: [parameter.property])
		}
	}

	/// Whether a property a child requires be passed in must be received by a scope too: the scope does not provide it.
	nonisolated private static func isReceivedFromAncestors(
		_ property: Property,
		propertiesToDeclare: Set<Property>,
		forwardedProperties: Set<Property>,
	) -> Bool {
		!provides(property, declaredProperties: propertiesToDeclare, forwardedProperties: forwardedProperties)
	}

	/// Whether a scope declares or forwards a form of `property` that a receive of it only if available reads (see
	/// `Property.formsReadByOnlyIfAvailableReceive`): the receive reads that nearest declaration, and receives nothing
	/// from the scope's ancestors.
	nonisolated private static func providesAFormReadByOnlyIfAvailableReceive(
		of property: Property,
		propertiesToDeclare: Set<Property>,
		forwardedProperties: Set<Property>,
	) -> Bool {
		property.formsReadByOnlyIfAvailableReceive.contains { propertiesToDeclare.contains($0) || forwardedProperties.contains($0) }
	}

	/// What a scope receives from its ancestors.
	struct Receives {
		let receivedProperties: Set<Property>
		let requiredReceivedProperties: Set<Property>
		/// The properties the scope's own dependencies receive.
		let ownReceivedProperties: Set<Property>
	}

	/// - Parameter cycleParameters: For a scope that closes a lazy cycle, the parameters of the function it refers to;
	///   empty otherwise.
	@inline(never)
	nonisolated static func receives(
		children: [some CycleParameterSearchNode],
		ownDependencies: [Dependency],
		receivesPassedNil: Set<Property>,
		propertiesToDeclare: Set<Property>,
		forwardedProperties: Set<Property>,
		aliasBindingDeclaredProperties: Set<Property>,
		cycleParameters: [CycleParameter],
	) -> Receives {
		// All the properties our children require be passed in, unioned with the properties we
		// require to fulfill our own dependencies, and those of them some receiver requires. A
		// child's required properties are among its received ones, so each child's received
		// properties are read once, with no intermediate sets: this runs at every scope of every tree.
		var receivedProperties = Set<Property>()
		var requiredReceivedProperties = Set<Property>()
		for child in children {
			let childRequiredReceivedProperties = child.searchRequiredReceivedProperties
			for property in child.searchReceivedProperties where isReceivedFromAncestors(property, propertiesToDeclare: propertiesToDeclare, forwardedProperties: forwardedProperties) {
				let isRequired = childRequiredReceivedProperties.contains(property)
				guard isRequired || !providesAFormReadByOnlyIfAvailableReceive(of: property, propertiesToDeclare: propertiesToDeclare, forwardedProperties: forwardedProperties) else { continue }
				receivedProperties.insertKeepingMostExplicitSpelling(property)
				if isRequired {
					requiredReceivedProperties.insert(property)
				}
			}
		}
		// The properties this scope's own dependencies receive.
		var ownReceivedProperties = Set<Property>()
		for dependency in ownDependencies {
			let receivedProperty: Property
			let onlyIfAvailable: Bool
			switch dependency.source {
			case .instantiated, .forwarded:
				continue
			case let .received(isOnlyIfAvailable):
				// A receive a mock passes `nil` reads nothing from above.
				guard !receivesPassedNil.contains(dependency.property) else { continue }
				receivedProperty = dependency.property
				onlyIfAvailable = isOnlyIfAvailable
			case let .aliased(fulfillingProperty, _, isOnlyIfAvailable):
				// If the alias's fulfilling property is locally declared
				// (e.g., as an @Instantiated sibling) or forwarded, the alias
				// binds against that local — it doesn't need to be received.
				// An `onlyIfAvailable` alias binds a local of any form it reads.
				// Nor does one a mock binds to `nil`.
				guard !Self.declaresFulfillingProperty(
					of: fulfillingProperty,
					onlyIfAvailable: isOnlyIfAvailable,
					declaredProperties: aliasBindingDeclaredProperties,
					forwardedProperties: forwardedProperties,
				), !receivesPassedNil.contains(fulfillingProperty) else { continue }
				receivedProperty = ValueSpellings.fulfillingProperty(fulfillingProperty, spelledAsAlias: dependency.property)
				onlyIfAvailable = isOnlyIfAvailable
			}
			receivedProperties.insertKeepingMostExplicitSpelling(receivedProperty)
			ownReceivedProperties.insert(receivedProperty)
			if !onlyIfAvailable {
				requiredReceivedProperties.insert(receivedProperty)
			}
		}
		// A scope that closes a lazy cycle passes the function it refers to what that function's body receives under each
		// parameter's label, so it receives those forms as the body does.
		for parameter in cycleParameters {
			receivedProperties.formUnionKeepingMostExplicitSpelling(parameter.receivedForms)
			requiredReceivedProperties.formUnion(parameter.requiredForms)
		}
		return Receives(
			receivedProperties: receivedProperties,
			requiredReceivedProperties: requiredReceivedProperties,
			ownReceivedProperties: ownReceivedProperties,
		)
	}

	@inline(never)
	nonisolated private static func publicMockCallReceives(
		children: [ScopeGenerator],
		ownDependencies: [Dependency],
		publicMockCall: PublicMockCall?,
		ownReceivedProperties: Set<Property>,
		propertiesToDeclare: Set<Property>,
		forwardedProperties: Set<Property>,
	) -> (receivedOnlyByPublicMockCalls: Set<Property>, passedByPublicMockCalls: Set<Property>) {
		// The properties only the leaves that call another module's public mock receive: each receives them only if
		// available, and passes them where the tree provides them. Nearly every subtree calls no public mock.
		var receivedOnlyByPublicMockCalls = Set<Property>()
		if publicMockCall != nil {
			for dependency in ownDependencies where dependency.source == .received(onlyIfAvailable: true) {
				receivedOnlyByPublicMockCalls.insert(dependency.property)
			}
		}
		for child in children {
			for property in child.receivedOnlyByPublicMockCalls where isReceivedFromAncestors(property, propertiesToDeclare: propertiesToDeclare, forwardedProperties: forwardedProperties) {
				receivedOnlyByPublicMockCalls.insert(property)
			}
		}
		if !receivedOnlyByPublicMockCalls.isEmpty {
			// A property another receiver receives is not only the leaves'.
			for child in children {
				receivedOnlyByPublicMockCalls.subtract(child.receivedProperties.subtracting(child.receivedOnlyByPublicMockCalls))
			}
			if publicMockCall == nil {
				receivedOnlyByPublicMockCalls.subtract(ownReceivedProperties)
			}
		}
		// Of those, the ones some call passes: the tier it reaches takes them. Others are omitted by every call.
		var passedByPublicMockCalls = Set<Property>()
		if !receivedOnlyByPublicMockCalls.isEmpty {
			if let publicMockCall {
				for parameter in publicMockCall.passedParameters where parameter.dependency.source == .received(onlyIfAvailable: true) {
					passedByPublicMockCalls.insert(parameter.dependency.property)
				}
			}
			for child in children {
				passedByPublicMockCalls.formUnion(child.passedByPublicMockCalls)
			}
			passedByPublicMockCalls.formIntersection(receivedOnlyByPublicMockCalls)
		}
		return (receivedOnlyByPublicMockCalls, passedByPublicMockCalls)
	}

	/// - Parameter cycleParameters: For a scope that closes a lazy cycle, the parameters of the function it refers to;
	///   empty otherwise.
	@inline(never)
	nonisolated static func aliasRequirements(
		children: [some CycleParameterSearchNode],
		propertiesToDeclare: Set<Property>,
		forwardedProperties: Set<Property>,
		cycleParameters: [CycleParameter],
		seamCallRequiredThroughAliasProperties: Set<Property>,
	) -> (requiredOnlyIfAvailableAliasProperties: Set<Property>, requiredAliasFulfillingProperties: Set<Property>) {
		// A child's tree requires an `onlyIfAvailable` alias this scope declares when a receiver in it requires the alias's
		// property, or an alias in it that is required is fulfilled by that property. The alias is bound from the nearest
		// declaration of its fulfilling property's label, so that declaration is built first: a sibling here (see
		// `orderedPropertiesToGenerate`), or, where this scope declares none, one an enclosing scope declares, which this
		// scope's `requiredAliasFulfillingProperties` carries up until a scope declares the label. No alias of a scope
		// renames another (SafeDITool rejects that before it validates a tree that builds the scope), so a child's
		// requirement is the only way.
		func isRequiredByChild(_ property: Property) -> Bool {
			children.contains { child in
				child.searchRequiredReceivedProperties.contains(property)
					|| child.searchRequiredAliasFulfillingProperties.contains { $0.label == property.label && provides(property, aFormReadBy: $0) }
			}
		}
		var requiredOnlyIfAvailableAliasProperties = Set<Property>()
		var requiredOnlyIfAvailableAliasFulfillingProperties = Set<Property>()
		for case let (aliasProperty?, fulfillingProperty?) in children.lazy.map({ ($0.searchProperty, $0.searchOnlyIfAvailableAliasFulfillingProperty) })
			where isRequiredByChild(aliasProperty)
		{
			requiredOnlyIfAvailableAliasProperties.insert(aliasProperty)
			requiredOnlyIfAvailableAliasFulfillingProperties.insert(fulfillingProperty)
		}
		// A requirement stops at the nearest declaration of its label, whatever form that declaration has: the alias reads
		// it, or is `nil` where it provides no form the alias reads.
		var declaredLabels = Set(forwardedProperties.map(\.label))
		for declaredProperty in propertiesToDeclare {
			declaredLabels.insert(declaredProperty.label)
		}
		// A call of a seam whose tree requires one of its pass-throughs through an `onlyIfAvailable` alias requires it too
		// (`SeamSignature.Parameter.requiredThroughAlias`): the seam's alias is bound from that parameter. Validation reads
		// the same requirement from the seam's tree, which it walks inline, so `collectReceivedProperties` meets no seam call.
		let requiredAliasFulfillingProperties = Set(children.flatMap(\.searchRequiredAliasFulfillingProperties))
			.union(requiredOnlyIfAvailableAliasFulfillingProperties)
			.union(cycleParameters.flatMap(\.requiredAliasFulfillingForms))
			.union(seamCallRequiredThroughAliasProperties)
			.filter { !declaredLabels.contains($0.label) }
		return (requiredOnlyIfAvailableAliasProperties, requiredAliasFulfillingProperties)
	}

	/// - Parameter cycleParameters: For a scope that closes a lazy cycle, the parameters of the function it refers to;
	///   empty otherwise.
	@inline(never)
	nonisolated static func onlyIfAvailableUnwrappedReceivedProperties(
		children: [some CycleParameterSearchNode],
		ownDependencies: [Dependency],
		receivesPassedNil: Set<Property>,
		propertiesToDeclare: Set<Property>,
		forwardedProperties: Set<Property>,
		aliasBindingDeclaredProperties: Set<Property>,
		cycleParameters: [CycleParameter],
		requiredReceivedProperties: Set<Property>,
	) -> Set<Property> {
		var onlyIfAvailableUnwrappedReceivedPropertiesIncludingRequired = Set<Property>()
		for propertyToGenerate in children {
			for property in propertyToGenerate.searchOnlyIfAvailableUnwrappedReceivedProperties
				where !providesAFormReadByOnlyIfAvailableReceive(of: property, propertiesToDeclare: propertiesToDeclare, forwardedProperties: forwardedProperties)
			{
				onlyIfAvailableUnwrappedReceivedPropertiesIncludingRequired.insert(property)
			}
		}
		for dependency in ownDependencies {
			switch dependency.source {
			case .instantiated, .forwarded:
				continue
			case let .received(onlyIfAvailable):
				guard onlyIfAvailable, !receivesPassedNil.contains(dependency.property) else { continue }
				onlyIfAvailableUnwrappedReceivedPropertiesIncludingRequired.insert(dependency.property.asUnwrappedProperty)
			case let .aliased(fulfillingProperty, _, onlyIfAvailable):
				// Skip locally-declared and forwarded fulfilling properties —
				// the alias binds to the local, not to an ancestor – and those a mock binds the alias `nil` for.
				guard onlyIfAvailable, !Self.declaresFulfillingProperty(
					of: fulfillingProperty,
					onlyIfAvailable: true,
					declaredProperties: aliasBindingDeclaredProperties,
					forwardedProperties: forwardedProperties,
				), !receivesPassedNil.contains(fulfillingProperty) else { continue }
				onlyIfAvailableUnwrappedReceivedPropertiesIncludingRequired.insert(fulfillingProperty.asUnwrappedProperty)
			}
		}
		for parameter in cycleParameters {
			onlyIfAvailableUnwrappedReceivedPropertiesIncludingRequired.formUnion(parameter.onlyIfAvailableUnwrappedForms)
		}
		// A property some receiver requires is required, even where others receive
		// it only if available. Few subtrees receive anything only if available, so the
		// required properties are unwrapped only for those that do.
		return onlyIfAvailableUnwrappedReceivedPropertiesIncludingRequired.isEmpty
			? onlyIfAvailableUnwrappedReceivedPropertiesIncludingRequired
			: onlyIfAvailableUnwrappedReceivedPropertiesIncludingRequired.subtracting(requiredReceivedProperties.map(\.asUnwrappedProperty))
	}

	/// The parameters of the builder function a lazy cycle closes on that a scope finds, and what it carries up for them.
	struct CycleParameterSearch {
		let cycleClosingRedeclaredLabels: CycleClosingRedeclaredLabels
		let foundCycleParameters: [CycleParameter]
		let unpassableCycleLabelsInTree: [UnpassableCycleLabel]
	}

	@inline(never)
	nonisolated static func cycleParameterSearch(
		instantiable: Instantiable,
		property: Property?,
		declaration: BuiltDeclaration?,
		closedOnDeclaration: BuiltDeclaration?,
		isPropertyCycle: Bool,
		childrenTakePartInCycle: Bool,
		childrenCycleClosingRedeclaredLabels: CycleClosingRedeclaredLabels,
		children: [some CycleParameterSearchNode],
		propertiesToDeclare: Set<Property>,
		forwardedProperties: Set<Property>,
		cycleParameters: [CycleParameter],
		receivedProperties: Set<Property>,
		requiredReceivedProperties: Set<Property>,
		requiredAliasFulfillingProperties: Set<Property>,
		onlyIfAvailableUnwrappedReceivedProperties: Set<Property>,
	) -> CycleParameterSearch {
		// The labels the scopes between each cycle-closing scope in this subtree and the scope it closes on declare, by the
		// declaration the cycle closes on. A scope a cycle closes on takes those of them its tree receives from the scopes
		// enclosing it as parameters of its builder function. Nearly every scope takes part in no cycle.
		// The children's maps arrive merged, so no child keeps a copy once this scope exists (see
		// `CycleClosingRedeclaredLabels`).
		var cycleClosingRedeclaredLabels = CycleClosingRedeclaredLabels()
		if let closedOnDeclaration {
			cycleClosingRedeclaredLabels.open(closedOn: closedOnDeclaration)
		} else if childrenTakePartInCycle {
			cycleClosingRedeclaredLabels = childrenCycleClosingRedeclaredLabels
		}
		var foundCycleParameters = [CycleParameter]()
		var unpassableCycleLabelsInTree = [UnpassableCycleLabel]()
		// The labels declared between this scope and the scopes that close a cycle on it, where one does. They are declared
		// between every other cycle-closing scope in this subtree and the scope it closes on, too (see below).
		var redeclarationsOfOwnCycle = [String: CycleParameter.Redeclaration]()
		if let property, let declaration, !isPropertyCycle, let redeclarations = cycleClosingRedeclaredLabels.removeRedeclarations(closedOn: declaration) {
			redeclarationsOfOwnCycle = redeclarations
			// The property's own label is no parameter: the function's body is passed `nil` for it wherever it is called,
			// since every call is made inside the tree that builds a declaration of the label – the property itself where
			// the function is declared, and the cycle-closing scope's own property where it closes the cycle. Nor is a label
			// this scope declares or forwards itself: inside the function its own declaration is the nearest of the label,
			// so a parameter of the label would be a second declaration of a forwarded property, or hidden by the body's
			// own. A receive of a form that declaration does not provide is judged as outside a cycle, by
			// `DependencyTreeGenerator`'s `validateTreeBuiltAgainByCycle`.
			var ownDeclaredLabels: Set<String> = [property.label]
			for declaredProperty in propertiesToDeclare {
				ownDeclaredLabels.insert(declaredProperty.label)
			}
			for forwardedProperty in forwardedProperties {
				ownDeclaredLabels.insert(forwardedProperty.label)
			}
			var receivedRedeclarations = [String: CycleParameter.Redeclaration]()
			for receivedProperty in receivedProperties where !ownDeclaredLabels.contains(receivedProperty.label) {
				receivedRedeclarations[receivedProperty.label] = redeclarations[receivedProperty.label]
			}
			if !receivedRedeclarations.isEmpty {
				(foundCycleParameters, unpassableCycleLabelsInTree) = CycleParameter.parameters(
					firstReceives: inOrderTheBodyFirstReceives(
						ofLabels: receivedRedeclarations,
						builtProperty: property,
						builtDeclaration: declaration,
						builtType: instantiable.concreteInstantiable,
						ownDependencies: instantiable.dependencies,
						children: children,
					).map { (label: $0.label, receiver: $0.receiver, redeclaration: $0.value) },
					receivedProperties: receivedProperties,
					requiredReceivedProperties: requiredReceivedProperties,
					requiredAliasFulfillingProperties: requiredAliasFulfillingProperties,
					onlyIfAvailableUnwrappedReceivedProperties: onlyIfAvailableUnwrappedReceivedProperties,
					builtType: instantiable.concreteInstantiable,
				)
			}
		}
		for child in children {
			let childUnpassableCycleLabels = child.searchUnpassableCycleLabelsInTree
			guard !childUnpassableCycleLabels.isEmpty else { continue }
			unpassableCycleLabelsInTree.append(contentsOf: childUnpassableCycleLabels)
		}
		if !isPropertyCycle, !cycleClosingRedeclaredLabels.isEmpty {
			// This scope's declarations, forwarded properties and own parameters are between each of those cycle-closing
			// scopes and the scope it closes on. A declaration is noted at the dependency that declares its label, and a
			// parameter at the declaration that made it one.
			var redeclarations = [String: CycleParameter.Redeclaration]()
			for declaredProperty in propertiesToDeclare.union(forwardedProperties) {
				let dependency = instantiable.dependencies.first { !$0.source.isReceived && $0.property.label == declaredProperty.label }
				let redeclaration = CycleParameter.Redeclaration(
					property: dependency?.property ?? declaredProperty,
					declaringType: instantiable.concreteInstantiable,
					declarationLocation: dependency?.declarationLocation,
				)
				redeclarations[declaredProperty.label] = redeclarations[declaredProperty.label].map { $0.preceding(redeclaration) } ?? redeclaration
			}
			for parameter in cycleParameters {
				redeclarations[parameter.property.label] = redeclarations[parameter.property.label].map { $0.preceding(parameter.redeclaration) } ?? parameter.redeclaration
			}
			// A scope in this subtree that closes a cycle on a scope above this one is built inside this scope's builder
			// function, which the scopes closing a cycle on this scope call again: beneath every declaration between this
			// scope and them. So the type that scope builds again is built beneath those declarations too, whether or not
			// this scope's own tree receives their labels: `W` builds `U`, which builds `W` again and `P`, which declares
			// `l` and builds `U` again, so the `W` that the `U` beneath `P` builds is beneath `P`'s `l`, though no scope on
			// `W` -> `U` -> `W` declares it. Without them `W`'s function took no `l`, `U`'s tree therefore received none, and
			// a receiver in `W`'s tree read the `l` above the first `W` wherever it was built.
			for (label, redeclaration) in redeclarationsOfOwnCycle {
				redeclarations[label] = redeclarations[label].map { $0.preceding(redeclaration) } ?? redeclaration
			}
			cycleClosingRedeclaredLabels.add(redeclarations)
		}
		return CycleParameterSearch(
			cycleClosingRedeclaredLabels: cycleClosingRedeclaredLabels,
			foundCycleParameters: foundCycleParameters,
			unpassableCycleLabelsInTree: unpassableCycleLabelsInTree,
		)
	}

	/// The properties the builder function of a member of a loop of builders rebinds (see `reboundProperties`).
	@inline(never)
	nonisolated private static func reboundProperties(
		_ reboundProperties: Set<Property>,
		builtProperty property: Property,
		builtDeclaration declaration: BuiltDeclaration,
		instantiable: Instantiable,
		children: [ScopeGenerator],
		forwardedProperties: Set<Property>,
		cycleParameters: [CycleParameter],
	) -> [Property] {
		// The function rebinds what its tree receives inside its loop, in the order its body first receives each, except a
		// label its own parameters name: the body reads the parameter.
		var parameterLabels = Set(forwardedProperties.map(\.label))
		for parameter in cycleParameters {
			parameterLabels.insert(parameter.property.label)
		}
		// The forms of each label, in property order.
		var reboundFormsByLabel = [String: [Property]]()
		for reboundProperty in reboundProperties.sorted() where !parameterLabels.contains(reboundProperty.label) {
			reboundFormsByLabel[reboundProperty.label, default: []].append(reboundProperty)
		}
		let firstReceives = inOrderTheBodyFirstReceives(
			ofLabels: reboundFormsByLabel,
			builtProperty: property,
			builtDeclaration: declaration,
			builtType: instantiable.concreteInstantiable,
			ownDependencies: instantiable.dependencies,
			children: children,
		)
		// Every label rebound is received in the body, so the walk meets each.
		return firstReceives.flatMap(\.value)
	}

	/// How `init(reseating:children:sitePath:seamRoot:seamHoles:namesBoundBySeam:)` sets a stored property.
	enum ReseatedField: Sendable {
		/// Taken from the first pass's generator: its construction read nothing of `SeamHoles` into it, and nothing of a
		/// child that is made again.
		case copied
		/// Found again from the final `SeamHoles`, the final seam root, or the children made again.
		case recomputed
		/// A cache code generation fills, empty in every new generator.
		case startsEmpty

		/// Every stored property of a generator, as reflection names it, with how reseating sets it. A stored property
		/// added to `ScopeGenerator` must be added here, which a test checks, and set as this says.
		static let byStoredProperty: [String: ReseatedField] = [
			"description": .copied,
			"receivedProperties": .copied,
			"receivedOnlyByPublicMockCalls": .copied,
			"passedByPublicMockCalls": .copied,
			"ownerPropertyStack": .copied,
			"ownerConcreteTypeStack": .copied,
			"closesCycleOnFillPath": .copied,
			"scopeData": .recomputed,
			"seamAndFillFieldsStorage": .recomputed,
			"requiredReceivedProperties": .copied,
			"unwrappedOptionalRequiredReceivedProperties": .copied,
			"onlyIfAvailableUnwrappedReceivedProperties": .copied,
			"onlyIfAvailableAliasFulfillingProperty": .copied,
			"requiredOnlyIfAvailableAliasProperties": .copied,
			"requiredAliasFulfillingProperties": .copied,
			"cycleClosedOnDeclarations": .copied,
			"isReferencedByCycleClosingScope": .copied,
			"closedOnDeclaration": .copied,
			"declaration": .copied,
			"cycleParameters": .copied,
			"cycleParameterUnavailableProperties": .copied,
			"callSiteLazilyInstantiatedInstanceProperties": .copied,
			"foundCycleParameters": .copied,
			"unpassableCycleLabelsInTree": .copied,
			"cycleParametersChangedInTree": .copied,
			"receivedBuilderLoops": .copied,
			"receivedBuilderLoopsChangedInTree": .copied,
			"publicMockLevelReentriesChangedInTree": .copied,
			"reboundProperties": .copied,
			"cycleClosedOnDeclarationsReferencedFromSendableFunction": .copied,
			"buildsInSendableFunction": .copied,
			"declaresBuilderFunction": .copied,
			"childrenTakePartInCycle": .copied,
			"holdsCycleClosingScope": .copied,
			"cycleParameterSearchInputs": .copied,
			"typesDeclaredEscaping": .copied,
			"unavailableOptionalProperties": .copied,
			"onlyIfAvailableDependencies": .copied,
			"propertiesToGenerateSlot": .recomputed,
			"propertiesToDeclare": .copied,
			"instantiatedDependenciesNotGenerated": .copied,
			"passesUpBuilder": .copied,
			"holdsCallReenteringEnclosingFill": .copied,
			"formsReadWhereAvailable": .copied,
			"fillStructBoundLabelsChangedInTree": .copied,
			"fillBindsDeferredFieldsFromStruct": .copied,
			"fillEmitsCode": .copied,
			"isBuiltByFill": .copied,
			"fillReturnsWrapperBuilder": .copied,
			"treeHoldsCallOrFill": .copied,
			"treeHoldsSendableFunction": .copied,
			"containsBuildSite": .copied,
			"placeHoldingProperties": .copied,
			"fieldsCarriedBySites": .recomputed,
			"lazilyInstantiatedInstanceProperties": .copied,
			"fulfillingPropertyIsLazilyInstantiatedInstance": .copied,
			"declaredLazilyInstantiatedInstanceProperty": .copied,
			"fulfillingBindingIsOptional": .copied,
			"fulfillingExpression": .copied,
			"property": .copied,
			"constructsWithHandWrittenMock": .copied,
			"unavailablePropertiesToGenerateCodeTask": .startsEmpty,
			"unavailablePropertiesToGeneratedCode": .startsEmpty,
			"orderedPropertyToGenerateIndices": .copied,
			"$__lazy_storage_$_orderedIndexByUnwrappedProperty": .startsEmpty,
			"$__lazy_storage_$_firstOrderedIndexByProperty": .startsEmpty,
		]

		/// Every field of `SeamAndFillFields`, as reflection names it, with how reseating sets it: those a seam's tree finds
		/// in `SeamHoles` or from its children are found again, and the rest, which only a call, a fill or a mock sets,
		/// are copied. A field added to `SeamAndFillFields` must be added here, which a test checks.
		static let bySeamAndFillField: [String: ReseatedField] = [
			"publicMockCall": .copied,
			"mockBuilders": .copied,
			"fillCallerReads": .copied,
			"publicMockLevelFunctions": .copied,
			"fillKey": .copied,
			"fillFields": .copied,
			"fillCaseHoles": .copied,
			"holeCallArguments": .copied,
			"builderCallArguments": .copied,
			"fillDispatchers": .copied,
			"passedUpHoles": .copied,
			"referencedFillNamesByKey": .copied,
			"publicMockLevelReentries": .copied,
			"fillStructBoundLabels": .copied,
			"fillBoundFields": .copied,
			"fillDeferredLabelsHiddenByReenteringCalls": .copied,
			"fillDeferredLabelsReadInsideSendableFunction": .copied,
			"fillSendableWrapperReads": .copied,
			"fillLabelsReadOnlyAsPlaceField": .copied,
			"fillLabelsHandedAsMemo": .copied,
			"fillPlainMemoRoutesOfSendableWrapperReads": .copied,
			"fillMemoOriginsByLabel": .copied,
			"fillKeysReferencedFromSendableFunction": .copied,
			"sendableFillKeys": .copied,
			"inlinableFillKeys": .copied,
			"namedFillKeys": .copied,
			"valuesBindings": .recomputed,
			"memberCallsInsideFunction": .recomputed,
			"innerScopesCalledWithForwardedValue": .copied,
			"namesBoundBySeam": .recomputed,
			"namesBoundForBuilders": .recomputed,
			"boxedLoops": .recomputed,
			"loopLevelsTypesInTree": .recomputed,
			"builtInlineSeamComment": .copied,
			"isUnavailableDependency": .copied,
			"publicMockOverrideBuilders": .copied,
			"fillFieldSelection": .copied,
			"siteCarrierUse": .recomputed,
			"siteRouteMembers": .recomputed,
			"fillCarrierUse": .copied,
			"fillJudgementTree": .copied,
			"fillsStoodFor": .copied,
			"buildsFillOfEveryPlace": .copied,
		]
	}

	/// What a fill of a case nested by type reads of the caller's scope through the root dispatcher (see
	/// `ScopeGeneratorUnderConstruction.callerReads(of:child:)`).
	struct FillCallerReads: Sendable {
		/// Each form the fill's tree reads of such a label, as a dependency the fill receives: required where the tree
		/// requires it, else only if available.
		var dependencies = [Dependency]()
		/// Those of `dependencies` received only if available that no declaration enclosing the call binds.
		var unavailableProperties = Set<Property>()
		/// The parameter the fill takes for each such label.
		var parameterByLabel = [String: SeamSignature.Hole.Field]()
		/// What the root dispatcher passes the parameter of each such label, where the caller does not build it later.
		var argumentByLabel = [String: ArgumentSource]()
		/// What the root dispatcher hands of each label the fill takes as a `SendableLazilyInstantiated` memo some route hands
		/// it (`Scope.Fill.labelsHandedAsMemo`), by the memo the fill takes (`SeamSignature.Hole.Field.memoProperty`): the
		/// caller's declaration of that wrapper, or one made of the caller's value, so the fill's tree reads the caller's own
		/// wrapper where it reads the wrapper, as inline.
		var memoArgumentByMemo = [Property: ArgumentSource]()
		/// The scope value the inner seam handed the fill, which a place inside its tree, or a call there that passes one up,
		/// carries (`SeamHoles.innerScope(at:innerKey:)`): the fill takes it as a parameter, and each dispatcher that leads to
		/// it passes it on from the root dispatcher's own parameter.
		var innerScopeParameters = [SeamSignature.Hole.Field]()
		/// The property the caller's mock root binds for each caller's own value the fill reads from that binding, by label
		/// (`Scope.Fill.mockRootBindingByLabel`): the fill binds the label to the name the mock spells for the property
		/// (`FillPlaceBindings.rootBindingNames`).
		var mockRootBindingByLabel = [String: Property]()
	}

	/// What one fill binds for every place of a case nested by type: `fields`, one per label some place's struct carries, in
	/// the order the places first carry them, and `callerReadLabels`.
	struct CaseFields: Sendable {
		var fields = [SeamSignature.Hole.Field]()
		/// The labels a level holds on some route to the case and none holds on another, where inline reads the caller's
		/// declaration: the root dispatcher hands the fill the caller's.
		var callerReadLabels = Set<String>()
	}

	/// What one fill binds for every place of `places`, the places of one case nested by type in builder order. A label the
	/// case's payload carries is its payload's field. Any other label is read from the nearest level that holds it on each
	/// route, which a field bound from a deferred parameter is not, since inline reads the caller's declaration there: the
	/// field is that level's, made optional where one route holds it only optionally, so every route can hand it. A
	/// label no level holds on any route keeps its deferred parameter's field, which the fill reads from the caller's
	/// scope directly. Forms of one label that differ in more than optionality are left to `validateFills`
	/// (`FillFinding.Kind.fieldFormsDifferBetweenPlaces`), which `irreconcilableFields(of:)` finds.
	static func caseFields(of places: [SeamSignature.Hole]) -> CaseFields {
		var caseFields = CaseFields()
		guard let firstPlace = places.first else { return caseFields }
		let payloadLabels = Set((firstPlace.enumPlace?.values ?? []).map(\.property.label))
		let fieldsByLabelByPlace = places.map { place in
			Dictionary(place.fields.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first })
		}
		var labels = [String]()
		var seenLabels = Set<String>()
		for place in places {
			for field in place.fields where seenLabels.insert(field.property.label).inserted {
				labels.append(field.property.label)
			}
		}
		for label in labels {
			let held = fieldsByLabelByPlace.compactMap { $0[label] }
			guard !payloadLabels.contains(label) else {
				caseFields.fields += held.prefix(1)
				continue
			}
			let heldByLevels = held.filter { !$0.isDeferredParameter }
			guard let firstHeld = heldByLevels.first else {
				caseFields.fields += held.prefix(1)
				continue
			}
			caseFields.fields.append(heldByLevels.first { $0.property.typeDescription.isOptional && $0.property.asUnwrappedProperty == firstHeld.property.asUnwrappedProperty } ?? firstHeld)
			if heldByLevels.count < places.count {
				caseFields.callerReadLabels.insert(label)
			}
		}
		return caseFields
	}

	/// What one fill binds for every place of `cases`, the cases of one case nested by type (a case of a graph per owner
	/// level and family, each answered by its own graph's query: a case of the called seam's own places in the called seam's
	/// graph, and a place the call passes up in the graph of the seam whose tree holds it, `Query.holdingCase(of:)`), whose
	/// emitting place is `hole`, by the rule `caseFields(of:)` states, read over every route to those cases instead of over
	/// their places: a label's fields are the distinct field answers of its routes (`SeamSignature.Places.Query.answers(ofLabel:at:)`),
	/// each case's representative route's first, and a label some route answers with no level's field is read from the
	/// caller's scope there. A seam that passes a place up binds nothing the place's fill can read (what it binds on its
	/// paths to the call is `boundByPassingUpSeam`, which `validateFills` reports), so the holding seam's answers are all a
	/// passed-up place's fill reads. The labels are in the order `hole` carries them, then in the order the graphs first
	/// reach the others, as `caseFields(of:)` takes the first place's first.
	static func caseFields(ofResolvedCases cases: [SeamSignature.Places.Query.ResolvedCase], hole: SeamSignature.Hole) -> CaseFields {
		var caseFields = CaseFields()
		let payloadLabels = Set((hole.enumPlace?.values ?? []).map(\.property.label))
		var labels = hole.fields.map(\.property.label)
		var seenLabels = Set(labels)
		for resolved in cases {
			for label in resolved.query.labels(reaching: resolved.caseIndex) where seenLabels.insert(label).inserted {
				labels.append(label)
			}
		}
		// An answer's indices are its own graph's, so two graphs' answers are told apart by the graph that answers them; the
		// graph's identity orders nothing.
		struct GraphAnswer: Hashable {
			let graph: ObjectIdentifier
			let answer: SeamSignature.Places.Answer
		}
		for label in labels {
			var held = [SeamSignature.Hole.Field]()
			var answerCount = 0
			var seenAnswers = Set<GraphAnswer>()
			for resolved in cases {
				for answer in resolved.query.answers(ofLabel: label, at: resolved.caseIndex) where seenAnswers.insert(GraphAnswer(graph: ObjectIdentifier(resolved.query), answer: answer)).inserted {
					answerCount += 1
					guard case let .field(level, declaration) = answer else { continue }
					held.append(resolved.query.places.declaration(level: level, declaration: declaration).field)
				}
			}
			guard let firstField = held.first else { continue }
			guard !payloadLabels.contains(label) else {
				caseFields.fields.append(firstField)
				continue
			}
			let heldByLevels = held.filter { !$0.isDeferredParameter }
			guard let firstHeld = heldByLevels.first else {
				caseFields.fields.append(firstField)
				continue
			}
			caseFields.fields.append(heldByLevels.first { $0.property.typeDescription.isOptional && $0.property.asUnwrappedProperty == firstHeld.property.asUnwrappedProperty } ?? firstHeld)
			if heldByLevels.count < answerCount || cases.contains(where: { innerRoutesLack(label, atCasesAt: [$0.caseIndex], in: $0.query) }) {
				caseFields.callerReadLabels.insert(label)
			}
		}
		return caseFields
	}

	/// Whether a route to one of the cases at `caseIndices` reads `label` past a fill on it, in the called seam's tree, where
	/// some route of the filled case holds it and another does not: on that other route inline reads the declaration
	/// enclosing the call. A route reads past the fill where its nearest declaration is the fill's own level, which holds
	/// what the called seam hands the fill, or where no level of its own holds the label.
	private static func innerRoutesLack(_ label: String, atCasesAt caseIndices: [Int], in query: SeamSignature.Places.Query) -> Bool {
		caseIndices.contains { caseIndex in
			let ownAnswers = query.answers(ofLabel: label, at: caseIndex)
			let readsPastEveryFill = ownAnswers.contains { !isHeldByLevel($0, in: query) }
			return query.filledCases(onRoutesTo: caseIndex).contains { fillLevel, filledCase in
				guard readsPastEveryFill || ownAnswers.contains(where: { answer in
					guard case let .field(level, _) = answer else { return false }
					return level == fillLevel
				}) else { return false }
				let innerAnswers = filledCase.query.answers(ofLabel: label, at: filledCase.caseIndex)
				return innerAnswers.contains { isHeldByLevel($0, in: filledCase.query) } && innerAnswers.contains { !isHeldByLevel($0, in: filledCase.query) }
			}
		}
	}

	/// Whether `answer` is a field of a level of `query`'s graph not bound from a deferred parameter.
	private static func isHeldByLevel(_ answer: SeamSignature.Places.Answer, in query: SeamSignature.Places.Query) -> Bool {
		guard case let .field(level, declaration) = answer else { return false }
		return !query.places.declaration(level: level, declaration: declaration).field.isDeferredParameter
	}

	/// The fields of `places`, the places of one case nested by type, whose label some of them carry in forms that differ in
	/// more than optionality, from levels: one fill cannot take them as one parameter. Each label's forms in the order of
	/// their declarations' locations, so the one a diagnostic is reported at never depends on a type's name.
	static func irreconcilableFields(of places: [SeamSignature.Hole]) -> [String: [SeamSignature.Hole.Field]] {
		guard let firstPlace = places.first else { return [:] }
		return irreconcilableFields(among: places.flatMap(\.fields), payloadOf: firstPlace)
	}

	/// `irreconcilableFields(of:)` read over every route to `cases`, the cases of one case nested by type whose emitting place
	/// is `hole`, each in the graph of the seam whose tree holds it (`CalledBuilders.holdingCase(ofSite:in:)`): the field
	/// answers of each label's routes (`SeamSignature.Places.Query.answers(ofLabel:at:)`) in place of the fields of its places.
	static func irreconcilableFields(ofResolvedCases cases: [SeamSignature.Places.Query.ResolvedCase], hole: SeamSignature.Hole) -> [String: [SeamSignature.Hole.Field]] {
		var fields = [SeamSignature.Hole.Field]()
		for resolved in cases {
			for label in resolved.query.labels(reaching: resolved.caseIndex) {
				for answer in resolved.query.answers(ofLabel: label, at: resolved.caseIndex) {
					guard case let .field(level, declaration) = answer else { continue }
					fields.append(resolved.query.places.declaration(level: level, declaration: declaration).field)
				}
			}
		}
		return irreconcilableFields(among: fields, payloadOf: hole)
	}

	/// The fields among `fields` whose label they carry in forms that differ in more than optionality, from levels, beside the
	/// payload of `place`'s enum case (`irreconcilableFields(of:)`).
	private static func irreconcilableFields(among fields: [SeamSignature.Hole.Field], payloadOf place: SeamSignature.Hole) -> [String: [SeamSignature.Hole.Field]] {
		let payloadLabels = Set((place.enumPlace?.values ?? []).map(\.property.label))
		var fieldsByLabel = [String: [Property: SeamSignature.Hole.Field]]()
		for field in fields where !field.isDeferredParameter && !payloadLabels.contains(field.property.label) {
			fieldsByLabel[field.property.label, default: [:]][field.property] = fieldsByLabel[field.property.label]?[field.property] ?? field
		}
		return fieldsByLabel.compactMapValues { fieldsByProperty in
			guard Set(fieldsByProperty.keys.map(\.asUnwrappedProperty)).count > 1 else { return nil }
			// Each field a place carries is a declaration's, at its own location (`SeamBuilderParameters.fields(of:)`), so the
			// locations order the forms. The forms are put in property order first, which the stable sort keeps among any
			// two at one location, so the order never depends on the dictionary's.
			return fieldsByProperty
				.sorted { $0.key < $1.key }
				.map(\.value)
				.sorted { Dependency.DeclarationLocation.precedesInSourceOrder($0.declarationLocation, $1.declarationLocation) }
		}
	}

	/// The property a fill of `hole` builds, with its instance, where it is no instantiator: the type that owns the place
	/// declares it, so a receive of it in the fill's tree is not received from the scopes enclosing the call. The fill's
	/// tree finds it still being built and passes a receive only if available `nil`, as the same types built inline do,
	/// and a required one is the cycle validation reports; a tree that received it from the caller's scope would hand a
	/// seam a parameter, and a mock an override, that nothing reads. An instantiator is left out: a receive of one is
	/// `receivesInstantiatorBuildingSite`.
	static func propertiesBeingBuilt(byFillOf hole: SeamSignature.Hole) -> Set<Property> {
		guard !isBuilder(hole.property) else { return [] }
		var properties: Set<Property> = [hole.property]
		if let instanceProperty = hole.property.asLazilyInstantiatedInstanceProperty {
			properties.insert(instanceProperty)
		}
		return properties
	}

	/// What a fill of `hole` that a call passes binds from the site's scope struct, and of that what hides the fill's
	/// reads from the caller's scope, as the walk of what the call receives reads it.
	struct FillStructBindings: Sendable {
		/// The forms of the fields the fill binds from the struct, and the property it builds.
		let bound: Set<Property>
		/// `bound` but for the fields of a label a level of an inner seam's enum holds on some route to the place and not
		/// on another, which the fill reads of the caller's scope on that other route
		/// (`InnerScopeReaders.labelsSomeInnerRouteLacks(of:)`), and of a label a level of the calling seam holds on some
		/// route to the place's case and none holds on another (`CaseFields.callerReadLabels`, as
		/// `fillLabelsReadOfCallerOnSomeRoute` drops them from the tree's fill).
		let hiddenFromCaller: Set<Property>
	}

	/// What a fill of `hole` binds from the site's scope struct (`FillStructBindings`). A public mock takes no deferred
	/// parameter, so its fill binds every field. A seam's fill reads a field bound from a deferred parameter of the
	/// caller's scope, but for a place a seam passes up from a seam it calls, whose deferred fields hold the memo of what
	/// that call passed, which the fill binds from the struct (`fillUnderConstruction`). So does a fill some route hands
	/// such a memo through the levels on a carried route, by each label of `handedMemoByLabel`
	/// (`FillDispatcher.memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`):
	/// its field is then that memo's, whose forms it binds in place of the place's field of the label, so a read of the
	/// place's field that the memo does not provide is the caller's, as the tree's fill reads it. `callerReadLabels` are
	/// the labels the one fill of the place's case reads of the caller's scope on some route (`CaseFields.callerReadLabels`),
	/// which hide nothing from the caller, and so are `labelsSomeInnerRouteLacks`, those of the place's fields it reads of
	/// the caller's scope on some route of an inner seam's enum (`InnerScopeReaders.labelsSomeInnerRouteLacks(of:)`).
	static func structBindings(
		ofFillOf hole: SeamSignature.Hole,
		passedByPublicMockCall: Bool,
		labelsSomeInnerRouteLacks: Set<String>,
		handedMemoByLabel: [String: FillDispatcher.HandedMemo] = [:],
		callerReadLabels: Set<String> = [],
	) -> FillStructBindings {
		let readsDeferredFieldsFromStruct = passedByPublicMockCall || hole.innerSeamType != nil
		let fields = hole.fields.map { field in
			handedMemoByLabel[field.property.label].map { field.handedAsMemo($0) } ?? field
		}
		let boundLabels = Set(fields.filter { readsDeferredFieldsFromStruct || !$0.isDeferredParameter || handedMemoByLabel[$0.property.label] != nil }.map(\.property.label))
		let beingBuilt = propertiesBeingBuilt(byFillOf: hole)
		return FillStructBindings(
			bound: fieldForms(of: fields, boundLabels: boundLabels).union(beingBuilt),
			hiddenFromCaller: fieldForms(of: fields, boundLabels: boundLabels.subtracting(labelsSomeInnerRouteLacks).subtracting(callerReadLabels)).union(beingBuilt),
		)
	}

	/// The properties a fill declares that binds those of `fields` labeled in `boundLabels`: the property of each field of
	/// the site's scope struct it binds and, for a lazily instantiated field, the instance a receive reads by value.
	static func fieldForms(of fields: [SeamSignature.Hole.Field], boundLabels: Set<String>) -> Set<Property> {
		var fieldForms = Set<Property>()
		for field in fields where boundLabels.contains(field.property.label) {
			fieldForms.insert(field.property)
			if let instanceProperty = field.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding {
				fieldForms.insert(instanceProperty)
			}
		}
		return fieldForms
	}

	/// The name of the function a caller generates to fill `hole`'s builder, unless a name of the scope it is declared in
	/// has that name (see `ScopeGeneratorUnderConstruction`).
	static func fillFunctionName(of hole: SeamSignature.Hole) -> String {
		// A fill's hole is a place of a seam whose builders are shaped, so it has its case nested by type (`enumPlace`),
		// whose enum `scopeTypeName` names. Joined unspelled, then spelled once: a seam's stem can be a raw identifier's
		// text. A case nested in the root is named after its enum too.
		let enumName = hole.enumPlace?.rootEnumTypeName == nil ? "" : "\(hole.scopeTypeName)_"
		let caseName = hole.enumPlace?.caseName ?? ""
		return functionName(toBuildPropertyNamed: "\(hole.builderLabel.spelledWithoutBackticks)_\(DependencyTreeGenerator.seamStem(of: hole.scopeSeamType))_\(enumName)\(caseName.spelledWithoutBackticks)".spelledAsIdentifier)
	}

	/// What a seam call passes one builder: the label it takes it under and the expression passed.
	struct BuilderCallArgument: Sendable {
		init(label: String, value: String, enclosingFill: EnclosingFill? = nil, isSendable: Bool = false, builderStruct: PublicMockBuilderStruct? = nil, overrideHanding: OverrideHanding = .none, passesPlacesUp: Bool = false, passedUpStruct: PassedUpStruct? = nil, builtCall: BuiltCall? = nil, levelFunctionNames: [String] = []) {
			self.label = label
			self.value = value
			self.levelFunctionNames = levelFunctionNames
			self.passesPlacesUp = passesPlacesUp
			self.passedUpStruct = passedUpStruct
			self.builtCall = builtCall
			self.enclosingFill = enclosingFill
			self.isSendable = isSendable
			self.builderStruct = builderStruct
			self.overrideHanding = overrideHanding
		}

		/// What a call of another module's public mock can hand an override closure that builds the called mock for one of
		/// its builders, which the closure passes on to the called `mock()`: a builder a person writes.
		enum OverrideHanding: Sendable {
			/// Nothing a person writes: the call is made in a public mock's body, which holds only the builder struct its
			/// caller built, and passes the builder up whole.
			case none
			/// The builder the calling internal mock takes, `value`, which it passes up whole.
			case callersBuilder
			/// A function over the call's fill, where the root level function's every member fills the one place the builder
			/// reaches: a call that passes a place up, or fills some places and passes others up, offers none
			/// (`publicMockOverrideBuilders`).
			case fills
		}

		/// What a call passes a public mock's builder: the call of the root level function of the dispatcher of
		/// `rootDispatcherKey` (`PublicMockLevelFunctions`), or, where the call fills no place of the builder, `upValue` itself.
		struct PublicMockBuilderStruct: Sendable {
			/// The key of the dispatcher whose level function the call passes, or `nil` where the call fills no place of the
			/// builder.
			let rootDispatcherKey: String?
			/// The struct the caller passes up, of the called mock's root level: the member of the caller's own struct, or the
			/// struct of the builder the caller takes.
			let upValue: String
			/// On a route to a place inside a fill of the call, the name the caller's tree binds the struct its own member for the
			/// call's case returns under, by the name a fill takes the struct of its level under.
			let carriedStructs: [String: String]
		}

		/// The enclosing fill or dispatcher a call passes by name, whatever expression passes it: its key and its name.
		struct EnclosingFill: Sendable {
			let key: String
			let name: String
		}

		let label: String
		let value: String
		/// The enclosing fill or dispatcher passed by name, or `nil` when the call declares it or passes a builder up.
		let enclosingFill: EnclosingFill?
		/// Whether the seam takes the builder `@Sendable`.
		let isSendable: Bool
		/// For a builder of a public mock that takes a builder struct, what the call passes in place of `value`.
		let builderStruct: PublicMockBuilderStruct?
		/// For a builder of another module's public mock, what an override closure of the call can be handed for it.
		let overrideHanding: OverrideHanding
		/// Whether the call hands on what its own member of the struct of the seam or public mock whose tree makes the call
		/// returns, passing the builder's places up.
		let passesPlacesUp: Bool
		/// Where a seam's call passes the builder's places up, the struct `value` calls a member of, which the type key records
		/// as the call's read, where a binding of the caller's tree types it; `nil` for every other argument.
		let passedUpStruct: PassedUpStruct?
		/// The functions `value` declares inside the closure it calls, in the order it declares them: the levels of a builder
		/// built from one that returns `nil`, for places only if available that nothing fulfills (`LevelsWithoutScope`).
		let levelFunctionNames: [String]

		/// Whether `value` is the levels of a builder built from one that returns `nil` (`levelFunctionNames`), which a record
		/// spells as the tree does (`LevelsWithoutScope.passingNil`).
		var passesNilLevels: Bool {
			!levelFunctionNames.isEmpty
		}

		/// The builder or level struct a seam's call passing places up calls its member on, by the name the caller's tree binds
		/// it under and its type there, and the member read: of the call's own case.
		struct PassedUpStruct: Sendable {
			let name: String
			let type: TypeDescription
			let caseName: String
			let member: PassedOnMember
		}

		/// Where a seam's call fills the builder's places and declares the dispatchers that fill them, the call of the root
		/// level's dispatcher `value` writes; `nil` for every other argument, and for a call that re-enters an enclosing call's.
		let builtCall: BuiltCall?

		/// The call of the dispatcher of a builder's root level a seam's call passes the builder, handed the struct the case of
		/// the caller's own enum for the call returns, for each struct of a level its fills take.
		struct BuiltCall: Sendable {
			let dispatcherKey: String
			let dispatcherName: String
			let carriedStructs: [CarriedStruct]

			/// A struct the dispatcher is handed: under the label its fills take it by, of its type, bound as `name`.
			struct CarriedStruct: Sendable {
				let upName: String
				let type: TypeDescription
				let name: String
			}

			/// The call, as the argument's value.
			var spelled: String {
				"\(dispatcherName)(\(carriedStructs.map { "\($0.upName.spelledAsArgumentLabel): \($0.name)" }.joined(separator: ", ")))"
			}
		}
	}

	/// A level of a seam's or a public mock's tree a caller generates a function for, which returns the level's builder
	/// struct: each member hands its case to the fill of its place or the function of the level it leads to. A cycle of
	/// levels is ordinary mutual recursion. A public mock's caller declares its level functions through
	/// `PublicMockLevelFunctions`, which fills some places of a level and passes the others up.
	///
	/// Over an enum nested by type, a case carries what its type binds before the case's property, and the fill or
	/// dispatcher it hands its value to may read a value a type further out binds: that one takes it as a parameter, which
	/// each case that leads to it passes from its own payload, or, where its payload does not hold it, from the dispatcher's
	/// own parameter, so the value read is the one the nearest type on the actual route binds, as inline. The root
	/// dispatcher, which the builder is, takes none: a value no type on the route binds is the caller's own declaration of
	/// it, in scope where the dispatchers are declared. The parameters are found when the code is generated, from what the
	/// fills read (`dispatcherParameters(of:fillReads:)`), a fixed point over the enums, which can recurse.
	///
	/// A public mock's caller decides per route (`decidesPerRoute`) when its code is generated: each route hands a fill the
	/// value nearest the place, or the caller's where no level on the route binds one (`PublicMockLevelFunctions`), so
	/// every route of a filled place fills it.
	struct FillDispatcher: Sendable {
		struct Case: Sendable {
			let name: String
			/// Whether a place's case carries a payload struct, which every case does but one of a `@Sendable` enum nested by
			/// type, whose place is held in a `Sendable` wrapper.
			var carriesPayload = true
			let hasForwardedValue: Bool
			/// For a place's case of a level on a carried route, whether the place is held in an instantiator, so the case's member
			/// returns the builder the wrapper keeps over the struct of the fill's level, which takes the forwarded value.
			var returnsWrapperBuilder = false
			/// The fill or dispatcher the case is handed to, or `nil` when every place it reaches is passed up: in a seam's call,
			/// whose dispatcher then hands the case to `passUp`. A call of another module's public mock passes no place up by
			/// route: it declares level functions only for the builders it fills, every place of each (`PublicMockLevelFunctions`).
			var target: Target?
			/// What the case carries before the value it hands on, in an enum nested by type: the fields of its payload.
			var values: [SeamSignature.Hole.Field]?
			/// For a call's case for a builder it fills (`SeamSignature.ScopeEnum.Case.Kind.fill`), whether the case carries the
			/// scope value the inner seam handed the fill, before the value it hands on, and the key of that value's enum, which a
			/// reader reads a value its target takes from (`InnerScopeReaders`).
			var isFillCase = false
			var carriedInnerKey: SeamSignature.ScopeEnum.Key?
			/// The labels the case's type binds from the case's property on, in an enum nested by type, which hide every value
			/// of the label a type further out binds (`SeamSignature.ScopeEnum.Values.labelsBoundLater`).
			let labelsBoundLater: Set<String>
			/// Whether the case's level is a carrier's `let` child (`SeamSignature.ScopeEnum.Case.isLetChildOfCarrier`), which the
			/// caller's carrier is formed with, not a closure that forms it.
			var isLetChild = false
			/// How a member of a seam's carrier takes the case's values (`SeamCarrierValues`): the struct of the run they end,
			/// then each value after it; `nil` where the case's values travel positionally or as a payload struct.
			var carrierUse: SeamCarrierValues.Use?

			/// Whether the case's enum is of a seam the called seam calls, which binds the case's deferred parameters from a
			/// call of its own: their memo holds what that call passed, which no declaration of the caller's is.
			var carriesDeferredFields = false

			/// The labels the case hands on from its payload: every field but one bound from a deferred parameter of the
			/// called seam, whose memo inline never reads where the caller's own declaration is in scope.
			var carriedLabels: Set<String> {
				Set((values ?? []).filter { carriesDeferredFields || !$0.isDeferredParameter }.map(\.property.label))
			}

			/// Whether the case hands on, from its payload, `field`, a form a target takes of a label of `carriedLabels`: every
			/// form but, for a deferred parameter's field, which holds the value and its memo, a wrapper a type further out
			/// declares of the label, which a target that reads only that wrapper takes as the place's field
			/// (`ScopeGenerator.fillLabelsReadOnlyAsPlaceField`), handed on from further out, as inline reads that declaration.
			func handsOn(_ field: SeamSignature.Hole.Field) -> Bool {
				guard let carried = values?.first(where: { $0.property.label == field.property.label }), carried.isDeferredParameter else { return true }
				return field.bindsMemo || field.property.asUnwrappedProperty == carried.property.asUnwrappedProperty
			}

			struct Target: Sendable {
				var name: String
				let key: String
				/// Whether the target is a dispatcher that takes `passUp`.
				let takesPassUp: Bool
				/// For a level function an enclosing call declares, which a call inside its fill reuses by name, the structs it
				/// takes (`FillDispatcher.carriedInnerScopes`): this call's level function hands it its own struct of each type
				/// under the reused function's name for it. Empty for every other target.
				var reusedCarriedInnerScopes = [CarriedInnerScope]()
			}
		}

		let key: String
		var functionName: String
		/// What the call's allocator was asked to claim for `functionName`, which names the dispatcher apart from the call's
		/// fills and the dispatchers claimed before it (`FillNames`).
		let functionNameStem: String
		let enumType: TypeDescription
		let returnType: TypeDescription
		let isSendableFamily: Bool
		/// Whether a place the enum reaches is passed up, which the dispatcher hands to `passUp`.
		let takesPassUp: Bool
		var cases: [Case]
		/// Whether the enum is nested in a root enum, so the dispatcher can take what the types further out bind.
		var takesValuesOfOuterTypes = false
		/// The seam whose extension declares the enum.
		var seamType: TypeDescription?
		/// For the dispatcher of a seam's root enum, the name of the scope value it is handed where a fill it leads to takes
		/// that value (`SeamHoles.innerScope(at:innerKey:)`): the dispatcher's parameter is named so, and every dispatcher and
		/// fill it leads to takes the value under it.
		var innerScopeName: String?
		/// Whether the call is of a public mock, whose caller declares a level function per level and per set of values its
		/// routes bind (`PublicMockLevelFunctions`).
		var decidesPerRoute = false
		/// Whether the enum declares a builder struct the dispatcher returns, as one function per level of the seam's tree
		/// (`structDeclaration`), rather than switching over the enum: where the called seam takes the builder struct and no
		/// case of the calling seam carries the scope value the call hands its fills (`SeamHoles.innerScope(at:innerKey:)`),
		/// which its dispatchers, in their enum form, pass on.
		var returnsBuilderStruct = false
		/// For a level function of a seam's builder struct on the route to a place inside a fill of the call, one per hole type
		/// and family of the calling seam whose places the fill holds, in the order of their names
		/// (`SeamHoles.innerScopes(at:innerKey:)`): the name and type of the parameter each fill there takes the struct of its
		/// own level under, and the name the function takes the struct of its level that the caller's member for the call's case
		/// returns under, claimed by the call's allocator apart from every name in scope there. The function hands each level
		/// beneath it, and each fill, what that struct's member returns.
		var carriedInnerScopes = [CarriedInnerScope]()

		struct CarriedInnerScope: Sendable {
			let name: String
			let type: TypeDescription
			let upName: String
		}

		/// The parameters each dispatcher of `dispatchers` takes, by key, labeled and typed as the fields they pass on, in the
		/// order of their labels, given the fields each fill reads that its case's payload may not carry, by the fill's key.
		/// Found as a fixed point: a dispatcher takes each value a case's target reads that the case's payload does not
		/// carry, and a root dispatcher takes none.
		///
		/// A dispatcher takes a label once per form its targets take of it, transitively, so each target is handed the label in
		/// its own form, as the root dispatcher hands it (`ScopeGenerator.FillCallerReads`): two places of one hole type, one
		/// beneath a type that binds the label lazily and one beneath a type that binds it by value, each take their own form
		/// of a level that binds none above them. An optional form whose unwrapped form a target takes too is taken as that
		/// form, since every route that reaches such a target hands it a value that is no optional. Nothing is chosen among
		/// forms, so none depends on the order the enums are met in. A form some target takes as a deferred parameter's memo
		/// (`Field.bindsMemo`) is taken as the memo (`handsForm(_:inPlaceOf:)`), which the dispatcher hands a target that takes
		/// the value as its instance (`structDeclaration`). Two forms of one label are named apart (`parameterNames(of:)`).
		static func dispatcherParameters(of dispatchers: [FillDispatcher], fillReads: [String: [SeamSignature.Hole.Field]]) -> [String: [SeamSignature.Hole.Field]] {
			var formsByLabelByKey = [String: [String: [Property: SeamSignature.Hole.Field]]]()
			for (key, fields) in fillReads {
				for field in fields {
					formsByLabelByKey[key, default: [:]][field.property.label, default: [:]][field.property] = field
				}
			}
			var changed = true
			while changed {
				changed = false
				for dispatcher in dispatchers where dispatcher.takesValuesOfOuterTypes {
					for dispatcherCase in dispatcher.cases {
						guard let target = dispatcherCase.target else { continue }
						let carried = dispatcherCase.carriedLabels
						for (label, forms) in formsByLabelByKey[target.key, default: [:]] {
							for (property, field) in forms where !carried.contains(label) || !dispatcherCase.handsOn(field) {
								guard Self.handsForm(field, inPlaceOf: formsByLabelByKey[dispatcher.key]?[label]?[property]) else { continue }
								formsByLabelByKey[dispatcher.key, default: [:]][label, default: [:]][property] = field
								changed = true
							}
						}
					}
				}
			}
			var parametersByKey = [String: [SeamSignature.Hole.Field]]()
			for dispatcher in dispatchers where dispatcher.takesValuesOfOuterTypes {
				guard let formsByLabel = formsByLabelByKey[dispatcher.key] else { continue }
				parametersByKey[dispatcher.key] = formsByLabel.keys.sorted().flatMap { label in
					let forms = formsByLabel[label, default: [:]]
					return forms.keys.sorted().compactMap { property in
						Self.unwrappedForm(of: property, among: forms) == nil ? forms[property] : nil
					}
				}
			}
			return parametersByKey
		}

		/// The form of `property`'s label among `forms` that a dispatcher takes in its place: the unwrapped form of an optional
		/// `property`, where `forms` holds it, else `nil`.
		private static func unwrappedForm(of property: Property, among forms: [Property: some Any]) -> Property? {
			guard property.typeDescription.isOptional else { return nil }
			let unwrapped = Property(label: property.label, typeDescription: property.typeDescription.unwrapped)
			return forms[unwrapped] == nil ? nil : unwrapped
		}

		/// The parameter of `parameters`, a dispatcher's, that hands `parameter`, a target's: the one of its form, or of its
		/// unwrapped form, which the dispatcher takes in place of an optional one (`dispatcherParameters(of:fillReads:)`).
		static func parameter(handing parameter: SeamSignature.Hole.Field, among parameters: [SeamSignature.Hole.Field]) -> SeamSignature.Hole.Field? {
			let formsOfLabel = Dictionary(parameters.filter { $0.property.label == parameter.property.label }.map { ($0.property, $0) }) { first, _ in first }
			return formsOfLabel[Self.unwrappedForm(of: parameter.property, among: formsOfLabel) ?? parameter.property]
		}

		/// The name each of `parameters`, a function's, is declared and passed under, by its property: its label, where no
		/// other parameter has that label, else the label and its type (`token_LazilyInstantiated__Token`), with `_` appended
		/// while another parameter has that name.
		static func parameterNames(of parameters: [SeamSignature.Hole.Field]) -> [Property: String] {
			let labelCounts = Dictionary(parameters.map { ($0.property.label, 1) }, uniquingKeysWith: +)
			var names = [Property: String]()
			var usedNames = Set(parameters.map(\.property.label).filter { labelCounts[$0] == 1 })
			for parameter in parameters {
				if labelCounts[parameter.property.label] == 1 {
					names[parameter.property] = parameter.property.label
				} else {
					var name = "\(parameter.property.label)_\(parameter.property.typeDescription.asIdentifier)"
					while usedNames.contains(name) {
						name += "_"
					}
					usedNames.insert(name)
					names[parameter.property] = name
				}
			}
			return names
		}

		/// Whether a dispatcher takes `field`, a form a target takes, in place of `existing`, the field of the same property it
		/// takes so far: a memo in place of the value, and a `SendableLazilyInstantiated` in place of a `LazilyInstantiated`. A
		/// target takes a `SendableLazilyInstantiated` only where every route that hands a memo hands it one, and another route
		/// a value only where its tree reads that wrapper too (`memosHanded(toFillOf:labels:readingSendableWrapper:among:)`), so
		/// a dispatcher on its routes is handed one too, or a value it makes one of, which it hands a target that takes the other
		/// as a memo of its own (`structDeclaration`). The order makes the form independent of the order the targets are met in.
		private static func handsForm(_ field: SeamSignature.Hole.Field, inPlaceOf existing: SeamSignature.Hole.Field?) -> Bool {
			guard let existing else { return true }
			return field.bindsMemo && (!existing.bindsMemo || (field.deferral == .deferred(isSendable: true) && existing.deferral != .deferred(isSendable: true)))
		}

		/// The memo a fill takes of a label some route hands it as the memo of a deferred parameter a level on a carried route
		/// holds (see `memosHanded(toFillOf:labels:readingSendableWrapper:among:)`): the form of that parameter, and its deferral.
		struct HandedMemo: Hashable {
			let property: Property
			let deferral: SeamSignature.Parameter.Deferral
		}

		/// A route that hands a fill the `LazilyInstantiated` memo of a seam's deferred parameter: the seam whose enum's case
		/// carries it, and the type in that seam's tree that receives the parameter, which reads it outside a `@Sendable`
		/// function, with its property and where it receives it.
		struct PlainMemoRoute: Hashable, Sendable {
			let seamType: TypeDescription
			let receivingType: TypeDescription
			let receivedProperty: Property
			let receivedAt: Dependency.DeclarationLocation?
		}

		/// What `memosHanded(toFillOf:labels:readingSendableWrapper:among:)` finds: the memo the fill takes of each label, and,
		/// for each label it takes a `LazilyInstantiated` of while its tree reads the label as a `SendableLazilyInstantiated`
		/// of the memo's form too, the routes that hand a seam's `LazilyInstantiated`, in the order of their seams' names, then
		/// where each receives the value.
		struct HandedMemos {
			var memoByLabel = [String: HandedMemo]()
			var plainMemoRoutesOfSendableWrapperReads = [String: [PlainMemoRoute]]()
			/// By each label of `memoByLabel`, the deferred parameters whose memos the routes hand, in the order the routes are
			/// met: which seam's error validation reports first is decided by where the seam is declared.
			var memoOriginsByLabel = [String: [SeamSignature.Hole.Field.SeamParameterOrigin]]()
		}

		/// What the routes to a fill or dispatcher hand of one label: the memos of deferred parameters levels on carried routes
		/// hold, the routes among them that hand a `LazilyInstantiated`, and whether a route hands the value instead.
		private struct HandedForms: Equatable {
			var memos = Set<HandedMemo>()
			var plainMemoRoutes = Set<PlainMemoRoute>()
			/// The seams whose deferred parameters the memos are, in the order the routes are first met, which only grows.
			var memoSeamTypes = [TypeDescription]()
			var handsValue = false

			mutating func formUnion(_ other: HandedForms) {
				memos.formUnion(other.memos)
				plainMemoRoutes.formUnion(other.plainMemoRoutes)
				memoSeamTypes += other.memoSeamTypes.filter { !memoSeamTypes.contains($0) }
				handsValue = handsValue || other.handsValue
			}
		}

		/// The memo the fill of `fillKey` takes, by each label among `labels` some route of `dispatchers` hands it as a memo: on
		/// a route, the nearest case that carries the label hands the memo where it is a case of a level on a carried route
		/// (`Case.carriesDeferredFields`) whose field of it is a deferred parameter's, and the value where it carries the label
		/// by value; a route on which no case carries it hands the value too, the caller's declaration, which the root
		/// dispatcher reads. Where every route hands one memo, the fill takes it; where routes hand memos that differ in
		/// deferral or optionality, or a route hands the value, the fill takes a `LazilyInstantiated`, of the optional form
		/// where the memos' forms differ in optionality, which each route makes of what it hands where that is another form
		/// (`structDeclaration`), so the value is created where the fill's tree reads it on every route, as inline. A label no
		/// route hands as a memo is left out, and so is one whose memos differ in more than optionality, which no one memo
		/// type holds: the fill takes the value. Found as a fixed point over the dispatchers, which can recurse: a route that comes back to a dispatcher already
		/// on it hands what that dispatcher's other routes hand.
		///
		/// Where the fill's tree also reads the label as a `SendableLazilyInstantiated` of the memo's form
		/// (`readingSendableWrapper`, by that wrapper's instance property) and every route that hands a memo hands that one, the
		/// fill takes it although another route hands the value, which that route makes the memo of: the caller's declaration of
		/// the wrapper itself at the root dispatcher (`FillCallerReads.memoArgumentByMemo`). So the tree reads the wrapper where
		/// it reads the wrapper and its instance where it reads the value, as inline reads one declaration both ways; a
		/// `LazilyInstantiated` it would take instead is no `SendableLazilyInstantiated`. Where a route hands a seam's
		/// `LazilyInstantiated` instead, which no `@Sendable` function can capture, the fill takes a `LazilyInstantiated`, and those
		/// routes are found too (`HandedMemos.plainMemoRoutesOfSendableWrapperReads`), which validation reports.
		static func memosHanded(toFillOf fillKey: String, labels: Set<String>, readingSendableWrapper: [String: Property], among dispatchers: [FillDispatcher]) -> HandedMemos {
			var casesByTargetKey = [String: [(dispatcher: FillDispatcher, dispatcherCase: Case)]]()
			for dispatcher in dispatchers {
				for dispatcherCase in dispatcher.cases {
					if let target = dispatcherCase.target {
						casesByTargetKey[target.key, default: []].append((dispatcher, dispatcherCase))
					}
				}
			}
			let keys = [fillKey] + dispatchers.map(\.key)
			var handedMemos = HandedMemos()
			// A seam has one parameter of a label, so its seam names each memo's parameter.
			var memoOriginBySeamType = [TypeDescription: SeamSignature.Hole.Field.SeamParameterOrigin]()
			for label in labels {
				// What the routes to each node hand so far, which only grows.
				var handedByKey = [String: HandedForms]()
				var changed = true
				while changed {
					changed = false
					for key in keys {
						// A node no case leads to is handed nothing this call's dispatchers carry.
						var handed = HandedForms(handsValue: casesByTargetKey[key] == nil)
						for (dispatcher, dispatcherCase) in casesByTargetKey[key] ?? [] {
							if dispatcherCase.carriedLabels.contains(label) {
								if dispatcherCase.carriesDeferredFields, let field = dispatcherCase.values?.first(where: { $0.property.label == label && $0.isDeferredParameter }) {
									handed.memos.insert(HandedMemo(property: field.property, deferral: field.deferral))
									if let origin = field.seamParameterOrigin, !handed.memoSeamTypes.contains(origin.seamType) {
										handed.memoSeamTypes.append(origin.seamType)
										memoOriginBySeamType[origin.seamType] = origin
									}
									if field.deferral == .deferred(isSendable: false), let seamType = dispatcher.seamType {
										handed.plainMemoRoutes.insert(PlainMemoRoute(seamType: seamType, receivingType: field.declaringType, receivedProperty: field.property, receivedAt: field.declarationLocation))
									}
								} else {
									handed.handsValue = true
								}
							} else if dispatcher.takesValuesOfOuterTypes {
								handed.formUnion(handedByKey[dispatcher.key] ?? HandedForms())
							} else {
								// The root dispatcher hands the caller's declaration.
								handed.handsValue = true
							}
						}
						if handedByKey[key] != handed {
							handedByKey[key] = handed
							changed = true
						}
					}
				}
				// Memos whose forms differ only in optionality are taken in the optional form, which each of them provides.
				guard let handed = handedByKey[fillKey],
				      let memo = handed.memos.first,
				      handed.memos.allSatisfy({ $0.property.asUnwrappedProperty == memo.property.asUnwrappedProperty }),
				      let property = handed.memos.allSatisfy({ $0.property == memo.property }) ? memo.property : handed.memos.first(where: { $0.property.typeDescription.isOptional })?.property
				else { continue }
				let takesSendableWrapperReadToo = readingSendableWrapper[label] == memo.property && memo.deferral == .deferred(isSendable: true)
				let takenMemo = handed.memos.count == 1 && (!handed.handsValue || takesSendableWrapperReadToo) ? memo : HandedMemo(property: property, deferral: .deferred(isSendable: false))
				handedMemos.memoByLabel[label] = takenMemo
				handedMemos.memoOriginsByLabel[label] = handed.memoSeamTypes.compactMap { memoOriginBySeamType[$0] }
				if takenMemo.deferral == .deferred(isSendable: false), readingSendableWrapper[label] == takenMemo.property.asUnwrappedProperty, !handed.plainMemoRoutes.isEmpty {
					handedMemos.plainMemoRoutesOfSendableWrapperReads[label] = handed.plainMemoRoutes.sorted { lhs, rhs in
						lhs.seamType.asSource < rhs.seamType.asSource || (lhs.seamType.asSource == rhs.seamType.asSource && [lhs.receivedAt].lexicographicallyPrecedes([rhs.receivedAt], by: Dependency.DeclarationLocation.precedesInSourceOrder))
					}
				}
			}
			return handedMemos
		}

		/// A fill of a seam call whose code is emitted, as `memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`
		/// reads it: its key, the place it fills, and the fields it takes (`ScopeGenerator.caseFields(of:)` for a case nested
		/// by type, else the place's own).
		struct EmittedFill {
			let key: String
			let hole: SeamSignature.Hole
			let fields: [SeamSignature.Hole.Field]
		}

		/// The memo each fill of `fills` takes of each label some route of `dispatchers` hands it as a memo
		/// (`memosHanded(toFillOf:labels:readingSendableWrapper:among:)`), by the fill's key: only of a seam's call whose
		/// dispatchers hold a level on a carried route that carries a deferred parameter's field, a field of the fill's that
		/// is not a deferred parameter's itself, its case's payload does not carry, and its tree does not read only as the
		/// place's own field (`labelsReadOnlyAsPlaceField`, which the pass before finds: `readsOnlyAsPlaceField(_:placeFields:reads:carriedBySites:)`).
		/// A public mock's caller hands values. Empty for nearly every call.
		///
		/// One rule for the tree, which builds each fill with the memos it takes (`Scope`), and for the per-type facts, which
		/// hide along a fill edge what the fill binds (`TypeFactsGraph`). Which labels are handed and in which form reads the
		/// dispatchers' keys and cases alone, never their names. `readingSendableWrapper` decides only a memo's deferral, never
		/// which labels are handed nor the memo's property.
		static func memosHanded(
			toFills fills: [EmittedFill],
			ofPublicMockCall isPublicMockCall: Bool,
			labelsReadOnlyAsPlaceField: [String: Set<String>],
			readingSendableWrapper: [String: [String: Property]],
			among dispatchers: [FillDispatcher],
		) -> [String: HandedMemos] {
			guard !isPublicMockCall, dispatchers.contains(where: { dispatcher in
				dispatcher.cases.contains { $0.carriesDeferredFields && $0.values?.contains(where: \.isDeferredParameter) == true }
			}) else { return [:] }
			var handedMemosByKey = [String: HandedMemos]()
			for fill in fills {
				let payloadLabels = Set(fill.hole.enumPlace?.values.map(\.property.label) ?? [])
				let readOnlyAsPlaceField = labelsReadOnlyAsPlaceField[fill.key] ?? []
				handedMemosByKey[fill.key] = memosHanded(
					toFillOf: fill.key,
					labels: Set(fill.fields.filter { !$0.isDeferredParameter && !payloadLabels.contains($0.property.label) && !readOnlyAsPlaceField.contains($0.property.label) }.map(\.property.label)),
					readingSendableWrapper: readingSendableWrapper[fill.key] ?? [:],
					among: dispatchers,
				)
			}
			return handedMemosByKey
		}

		/// The `SendableLazilyInstantiated` a fill's tree, which receives `receivedProperties`, reads of each label among
		/// `labelsHandedAsMemo` (the labels some route hands it a memo of) but those it reads only as the place's own field
		/// (`labelsReadOnlyAsPlaceField`), by that wrapper's instance property: the `readingSendableWrapper` of
		/// `memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`. The optional
		/// wrapper only if available is left out (`ScopeGenerator.fillSendableWrapperReads` says why); of two wrappers of one
		/// label, the one that sorts first. One rule for the tree, which finds these reads on the pass before, and the
		/// per-type facts, which find them in the fill target's received fold.
		static func sendableWrapperReads(ofLabelsHandedAsMemo labelsHandedAsMemo: Set<String>, labelsReadOnlyAsPlaceField: Set<String>, among receivedProperties: Set<Property>) -> [String: Property] {
			var instancePropertyByLabel = [String: Property]()
			for property in receivedProperties.sorted() where labelsHandedAsMemo.contains(property.label) && !labelsReadOnlyAsPlaceField.contains(property.label) && property.propertyType == .sendableLazilyInstantiated && !property.typeDescription.isOptional && instancePropertyByLabel[property.label] == nil {
				instancePropertyByLabel[property.label] = property.asLazilyInstantiatedInstanceProperty
			}
			return instancePropertyByLabel
		}

		/// Whether a fill that takes `field`, a memo some route hands it, reads its label only as the place's own field of it,
		/// the wrapper a type further out declares: its tree, which reads what `reads` says, reads neither the memo's value
		/// nor its memo, no site inside it carries the field (`carriedBySites`), and it reads the field of the label the
		/// first of `placeFields` that has one is. Such a fill takes that field on the next pass
		/// (`ScopeGenerator.fillLabelsReadOnlyAsPlaceField`). One rule for the tree and the per-type facts.
		static func readsOnlyAsPlaceField(_ field: SeamSignature.Hole.Field, placeFields: [SeamSignature.Hole.Field], reads: (Property) -> Bool, carriedBySites: Set<Property>) -> Bool {
			guard !reads(field.property), !carriedBySites.contains(field.property), let placeField = placeFields.first(where: { $0.property.label == field.property.label }) else { return false }
			return reads(placeField.property)
		}

		/// What identifies a dispatcher among the fills and dispatchers enclosing a call.
		/// - Parameter returnsBuilderStruct: Whether the dispatcher is one that returns the enum's builder struct
		///   (`returnsBuilderStruct`), which a call passes by calling it, and which is never one a call that hands the enum's
		///   cases on shares: each is declared apart.
		static func key(of enumKey: SeamSignature.ScopeEnum.Key, returnsBuilderStruct: Bool = false) -> String {
			"dispatcher \(enumKey.spelling)\(returnsBuilderStruct ? " returning its builder struct" : "")"
		}

		/// A dispatcher of an enum, for the routes of one family's root enum, or `nil` for one that serves every route that
		/// reaches the enum (see `dispatchers(of:filledSites:enclosingDispatchers:builderKeysDispatchedOverTheEnum:fillNames:names:innerScopeNameByKey:carriedInnerScopesByKey:decidesPerRoute:)`).
		struct Instance: Hashable {
			let enumKey: SeamSignature.ScopeEnum.Key
			/// Whether the routes are the `@Sendable` root enum's, where the instance serves one family.
			let family: Bool?
			/// Whether the dispatcher returns the enum's builder struct (`FillDispatcher.returnsBuilderStruct`).
			let returnsBuilderStruct: Bool

			/// The key that identifies the dispatcher: the enum's.
			var dispatcherKey: String {
				FillDispatcher.key(of: enumKey, returnsBuilderStruct: returnsBuilderStruct)
			}
		}

		/// The dispatchers a call that passes `calledBuilders` and fills the places of `filledSites` declares, in the order
		/// its arguments first reach them with an explicit stack: one for each enum that reaches a filled place, which no
		/// enclosing call declares.
		///
		/// A public mock's caller passes up a place it does not fill, so a dispatcher that reaches one takes `passUp`. The plain
		/// and the `@Sendable` root enum of a hole type hold the same enums nested by type, but each one's routes reach only its
		/// own places (`CalledBuilders.routesReachOnly(_:by:)`). A caller fills every place of a hole type of a call or
		/// none (`DependencyTreeGenerator.holesFilled(byCallsOf:in:)`), so an enum both roots reach is filled on both roots'
		/// routes alike, and one dispatcher serves both.
		/// - Parameters:
		///   - enclosingCarriedInnerScopes: The structs each level function of `enclosingDispatchers` takes, by its key.
		///   - decidesPerRoute: Whether the call is of a public mock (see `FillDispatcher.decidesPerRoute`).
		static func dispatchers(
			of calledBuilders: CalledBuilders,
			filledSites: Set<SeamSignature.Hole.Site>,
			enclosingDispatchers: [String: String],
			fillNames: [String: String],
			names: inout GeneratedNameAllocator,
			innerScopeNameByKey: [SeamSignature.ScopeEnum.Key: String] = [:],
			carriedInnerScopesByKey: [SeamSignature.ScopeEnum.Key: [(name: String, type: TypeDescription)]] = [:],
			enclosingCarriedInnerScopes: [String: [CarriedInnerScope]] = [:],
			decidesPerRoute: Bool = false,
		) -> [FillDispatcher] {
			let enumsByKey = calledBuilders.enumsByKey
			let holesBySite = calledBuilders.holeBySite
			let builtTypeByHoleType = calledBuilders.holes.builtTypeByHoleType
			let calledSeamTypes = Set(calledBuilders.builders.map(\.enumKey.seamType))
			let filledSiteNumbers = calledBuilders.siteNumbers(of: filledSites)
			/// The root enum whose routes from the enum of `key` a dispatcher for `family` serves: none, so every site the enum
			/// reaches counts, where the call is not of a public mock or the dispatcher serves both families.
			func routeRootKey(of key: SeamSignature.ScopeEnum.Key, family: Bool?) -> SeamSignature.ScopeEnum.Key? {
				guard decidesPerRoute, let family else { return nil }
				return rootKey(ofFamily: family, holeType: key.holeType)
			}
			/// Whether the routes of `family`'s root enum reach a filled site from the enum of `key`.
			func reachesFilledSite(from key: SeamSignature.ScopeEnum.Key, onRoutesOf family: Bool?) -> Bool {
				calledBuilders.reaches(anyOf: filledSiteNumbers, from: key, onRoutesOf: routeRootKey(of: key, family: family))
			}
			// The called seam's root enum of each hole type, of each family: the first builder's, in the order of the builders.
			// Looked up for each enum and place case of a public mock's call, the only call that decides per route, where a
			// scan of the builders made the call's dispatchers grow with the square of its builders.
			var rootKeysByFamilyAndHoleType = [Bool: [SeamSignature.HoleType: SeamSignature.ScopeEnum.Key]]()
			for builder in GenerationWork.taking(decidesPerRoute ? calledBuilders.builders : [], by: .findingRootEnumOfAFamily) where rootKeysByFamilyAndHoleType[builder.enumKey.isSendable]?[builder.enumKey.holeType] == nil {
				rootKeysByFamilyAndHoleType[builder.enumKey.isSendable, default: [:]][builder.enumKey.holeType] = builder.enumKey
			}
			/// The key of the called seam's root enum of `holeType` of `family`.
			func rootKey(ofFamily family: Bool, holeType: SeamSignature.HoleType) -> SeamSignature.ScopeEnum.Key? {
				GenerationWork.record(1, by: .findingRootEnumOfAFamily)
				return rootKeysByFamilyAndHoleType[family]?[holeType]
			}
			// The enums a builder the call passes a builder struct for reaches: an enum the call reaches only as the value a case
			// of another seam's enum carries keeps its dispatcher over the enum, which that case's dispatcher hands it.
			var builderStructKeys = Set<SeamSignature.ScopeEnum.Key>()
			var builderStructKeysToVisit = calledBuilders.builders.filter(\.takesBuilderStruct).map(\.enumKey)
			while let key = builderStructKeysToVisit.popLast() {
				guard builderStructKeys.insert(key).inserted else { continue }
				builderStructKeysToVisit += enumsByKey[key]?.cases.compactMap(SeamSignature.ScopeEnum.heldKey(of:)) ?? []
			}
			/// Whether the dispatcher of the enum of `key` returns its builder struct (`FillDispatcher.returnsBuilderStruct`).
			/// An enclosing call that declares its dispatchers over the enum, which this call reuses, keeps it from declaring
			/// any of its own of the hole type. A public mock's caller's dispatchers are the struct's levels by other means
			/// (`PublicMockLevelFunctions`).
			func returnsBuilderStruct(_ key: SeamSignature.ScopeEnum.Key) -> Bool {
				!decidesPerRoute
					&& builderStructKeys.contains(key)
					&& !innerScopeNameByKey.keys.contains { $0.seamType == key.seamType && $0.holeType == key.holeType && carriedInnerScopesByKey[$0] == nil }
					&& !calledBuilders.builders.contains { builder in
						builder.enumKey.holeType == key.holeType && enclosingDispatchers[Self.key(of: builder.enumKey)] != nil
					}
			}
			// The enums each family's routes reach that lead to a filled place, in the order the builders first reach them.
			var reachedKeys = [SeamSignature.ScopeEnum.Key]()
			var familiesByKey = [SeamSignature.ScopeEnum.Key: [Bool]]()
			for builder in calledBuilders.builders {
				let family = builder.enumKey.isSendable
				var visited = Set<SeamSignature.ScopeEnum.Key>()
				var keysToVisit = [builder.enumKey]
				while let key = keysToVisit.popLast() {
					guard reachesFilledSite(from: key, onRoutesOf: family),
					      visited.insert(key).inserted,
					      enclosingDispatchers[Self.key(of: key, returnsBuilderStruct: returnsBuilderStruct(key))] == nil,
					      let scopeEnum = enumsByKey[key]
					else { continue }
					if familiesByKey[key] == nil {
						reachedKeys.append(key)
					}
					if familiesByKey[key]?.contains(family) != true {
						familiesByKey[key, default: []].append(family)
					}
					keysToVisit.append(contentsOf: scopeEnum.cases.reversed().compactMap(SeamSignature.ScopeEnum.heldKey(of:)))
				}
			}
			/// Whether a dispatcher of the enum of `key` for `family`'s routes takes `passUp`.
			func takesPassUp(_ key: SeamSignature.ScopeEnum.Key, onRoutesOf family: Bool?) -> Bool {
				!calledBuilders.reachesOnly(filledSiteNumbers, from: key, onRoutesOf: routeRootKey(of: key, family: family))
			}
			/// The instance that dispatches the enum of `key`: one serves every family that reaches the enum, which a caller
			/// fills on every family's routes alike.
			func dispatcherInstance(of key: SeamSignature.ScopeEnum.Key) -> Instance {
				Instance(enumKey: key, family: familiesByKey[key]?.count == 1 ? familiesByKey[key]?.first : nil, returnsBuilderStruct: returnsBuilderStruct(key))
			}
			let instancesToDeclare = reachedKeys.map(dispatcherInstance(of:))
			var dispatcherNames = enclosingDispatchers
			var dispatcherNameStems = [String: String]()
			for instance in instancesToDeclare {
				guard let scopeEnum = enumsByKey[instance.enumKey] else { continue }
				// An enum nested by type is named after its own enum too.
				let enumName = scopeEnum.rootTypeName == nil ? "" : "_\(scopeEnum.typeName)"
				let stem = ScopeGenerator.functionName(toBuildPropertyNamed: "\(scopeEnum.builderLabel.spelledWithoutBackticks)_\(DependencyTreeGenerator.seamStem(of: instance.enumKey.seamType))\(enumName)".spelledAsIdentifier)
				dispatcherNameStems[instance.dispatcherKey] = stem
				dispatcherNames[instance.dispatcherKey] = names.claim(stem)
			}
			// The places a case nested by type stands for are filled by the fill of the first that the builders reach.
			let holeIndexBySite = Dictionary(calledBuilders.holes.enumerated().map { ($0.element.site, $0.offset) }, uniquingKeysWith: { first, _ in first })
			var dispatcherKeys = [String: SeamSignature.ScopeEnum.Key]()
			for instance in instancesToDeclare {
				dispatcherKeys[instance.dispatcherKey] = instance.enumKey
			}
			var dispatchers = instancesToDeclare.compactMap { instance -> FillDispatcher? in
				let key = instance.enumKey
				let family = instance.family
				guard let scopeEnum = enumsByKey[key] else { return nil }
				let cases = scopeEnum.cases.compactMap { enumCase -> Case? in
					switch enumCase.kind {
					case let .place(sites):
						let rootKey = decidesPerRoute ? family.flatMap { rootKey(ofFamily: $0, holeType: key.holeType) } : nil
						let sitesOnRoutes = rootKey.map { CalledBuilders.sites(Set(sites), onRoutesOf: $0, holeBySite: holesBySite) } ?? Set(sites)
						// A dispatcher is declared for an enum only where its routes reach a filled place, and a caller fills every
						// place of a hole type of a call or none, so some site of every place case is filled on the routes it serves.
						guard let site = sites.filter({ filledSites.contains($0) && sitesOnRoutes.contains($0) }).min(by: { holeIndexBySite[$0, default: .max] < holeIndexBySite[$1, default: .max] }), let hole = holesBySite[site] else { return nil }
						let targetKey = ScopeGenerator.fillKey(of: hole)
						return Case(name: enumCase.name, carriesPayload: enumCase.values != nil, hasForwardedValue: hole.forwardedType != nil, target: Case.Target(name: fillNames[targetKey] ?? "", key: targetKey, takesPassUp: false), values: enumCase.values?.fields, labelsBoundLater: enumCase.values?.labelsBoundLater ?? [])
					case let .nested(innerKey, _, _),
					     let .inner(innerKey, _, _),
					     let .fill(_, _, innerKey, _, _):
						// The routes this dispatcher serves reach the places of the enum the case holds that are on them.
						let target = dispatcherInstance(of: innerKey)
						var dispatcherCase = Case(name: enumCase.name, hasForwardedValue: false, target: nil, values: enumCase.values?.fields, labelsBoundLater: enumCase.values?.labelsBoundLater ?? [])
						dispatcherCase.isLetChild = enumCase.isLetChildOfCarrier(inSendableEnum: scopeEnum.key.isSendable) && ReservedName.seamCarrier(ofEnum: scopeEnum.type) != nil
						if case .fill = enumCase.kind {
							dispatcherCase.isFillCase = true
							dispatcherCase.carriedInnerKey = SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase)
						}
						guard reachesFilledSite(from: innerKey, onRoutesOf: family) else { return dispatcherCase }
						let targetKey = target.dispatcherKey
						return Case(
							name: dispatcherCase.name,
							hasForwardedValue: false,
							target: Case.Target(name: dispatcherNames[targetKey] ?? "", key: targetKey, takesPassUp: takesPassUp(innerKey, onRoutesOf: target.family), reusedCarriedInnerScopes: enclosingCarriedInnerScopes[targetKey] ?? []),
							values: dispatcherCase.values,
							isFillCase: dispatcherCase.isFillCase,
							carriedInnerKey: dispatcherCase.carriedInnerKey,
							labelsBoundLater: dispatcherCase.labelsBoundLater,
							isLetChild: dispatcherCase.isLetChild,
						)
					}
				}
				let dispatcherKey = instance.dispatcherKey
				// A seam's enum of a seam the called seam calls carries the deferred parameters that call passed.
				let carriesDeferredFields = !decidesPerRoute && !calledSeamTypes.contains(key.seamType)
				var dispatcher = FillDispatcher(
					key: dispatcherKey,
					functionName: dispatcherNames[dispatcherKey] ?? "",
					functionNameStem: dispatcherNameStems[dispatcherKey] ?? "",
					enumType: scopeEnum.type,
					// The most explicit of the places' spellings, as the called seam's builder spells it (`builtTypeByHoleType`).
					returnType: builtTypeByHoleType[key.holeType] ?? key.holeType.builtType,
					isSendableFamily: key.isSendable,
					takesPassUp: takesPassUp(key, onRoutesOf: family),
					cases: cases.map { dispatcherCase in
						var dispatcherCase = dispatcherCase
						dispatcherCase.carriesDeferredFields = carriesDeferredFields
						dispatcherCase.carrierUse = calledBuilders.carrierUse(ofEnum: scopeEnum, count: dispatcherCase.values?.count ?? 0)
						return dispatcherCase
					},
				)
				dispatcher.takesValuesOfOuterTypes = key.describedType != nil
				dispatcher.seamType = key.seamType
				dispatcher.innerScopeName = key.describedType == nil ? innerScopeNameByKey[key] : nil
				dispatcher.decidesPerRoute = decidesPerRoute
				dispatcher.returnsBuilderStruct = instance.returnsBuilderStruct
				return dispatcher
			}
			// A seam's case for a builder the call's caller fills with a type whose tree leads to a place returns the called seam's
			// struct over the struct of the fill's own level: a level function for each level of the called seam, and of each seam it
			// passes a place up from, carrying that struct, whose places return the fill's own level's struct.
			// The fill's level each level function of a seam the called seam calls on the way to a fill leads to, by the function's
			// key: where this call's own caller carries a struct to that level, the function carries it too.
			var fillLevelKeyByCarriedDispatcherKey = [String: SeamSignature.ScopeEnum.Key]()
			// A public mock's caller's dispatchers are each a level function that returns the level's struct, as one that returns
			// its builder struct is (`PublicMockLevelFunctions`).
			func returnsLevelStruct(_ dispatcher: FillDispatcher) -> Bool {
				dispatcher.returnsBuilderStruct || decidesPerRoute
			}
			do {
				/// A level of a seam on a carried route, and the fills' levels its places lead to, nearest first: the last is a level
				/// of the called seam's own enums, which the call's dispatchers return; each before it is a level of a seam whose
				/// fill of a deeper seam's place the route passes through, itself carried by the levels after it.
				struct CarriedLevel: Hashable {
					let key: SeamSignature.ScopeEnum.Key
					let fillLevelKeys: [SeamSignature.ScopeEnum.Key]
				}
				func carriedDispatcherKey(of level: CarriedLevel) -> String {
					"\(Self.key(of: level.key, returnsBuilderStruct: true)) carrying \(level.fillLevelKeys.map(\.spelling).joined(separator: " carrying "))"
				}
				var carriedDispatchers = [FillDispatcher]()
				var declaredLevels = Set<CarriedLevel>()
				/// What a level's struct whose places lead to `fillLevelKeys` is generic over: the struct of the nearest fill's level,
				/// over what the levels after it make of the built type.
				func carriedReturnType(of fillLevelKeys: ArraySlice<SeamSignature.ScopeEnum.Key>, builtType: TypeDescription) -> TypeDescription? {
					guard let nearestFillLevelKey = fillLevelKeys.first, let fillLevelEnum = enumsByKey[nearestFillLevelKey] else { return nil }
					let generic = fillLevelKeys.count == 1 ? builtType : carriedReturnType(of: fillLevelKeys.dropFirst(), builtType: builtType)
					return generic.map { ReservedName.levelType(ofEnum: fillLevelEnum.type, built: $0) }
				}
				/// What declaring `level`'s function needs, or `nil` where it declares none.
				func parts(of level: CarriedLevel) -> (nearestFillLevelKey: SeamSignature.ScopeEnum.Key, ownFillLevelKey: SeamSignature.ScopeEnum.Key, fillLevelDispatcher: FillDispatcher, fillLevelEnum: SeamSignature.ScopeEnum, scopeEnum: SeamSignature.ScopeEnum, returnType: TypeDescription)? {
					guard let nearestFillLevelKey = level.fillLevelKeys.first,
					      let ownFillLevelKey = level.fillLevelKeys.last,
					      let fillLevelDispatcher = dispatchers.first(where: { dispatcherKeys[$0.key] == ownFillLevelKey && returnsLevelStruct($0) }),
					      let fillLevelEnum = enumsByKey[nearestFillLevelKey],
					      let scopeEnum = enumsByKey[level.key],
					      let returnType = carriedReturnType(of: level.fillLevelKeys[...], builtType: fillLevelDispatcher.returnType)
					else { return nil }
					return (nearestFillLevelKey, ownFillLevelKey, fillLevelDispatcher, fillLevelEnum, scopeEnum, returnType)
				}
				/// The level a case of `level` leads on to: `nil` for a place's case where the places are the fill's own level's,
				/// and for a fill's case that leads no further.
				func nextLevel(after enumCase: SeamSignature.ScopeEnum.Case, of level: CarriedLevel) -> CarriedLevel? {
					switch enumCase.kind {
					case .place:
						// A place of a seam further out on the route leads to that seam's level, itself carried.
						level.fillLevelKeys.count == 1 ? nil : level.fillLevelKeys.first.map { CarriedLevel(key: $0, fillLevelKeys: Array(level.fillLevelKeys.dropFirst())) }
					case let .nested(heldKey, _, _),
					     let .inner(heldKey, _, _):
						CarriedLevel(key: heldKey, fillLevelKeys: level.fillLevelKeys)
					case let .fill(innerKey, innerEnumType, fillLevelKey, _, _):
						// A fill of a deeper seam's place that leads on: its levels lead to the fill's level, then on as this level does.
						innerEnumType == nil ? nil : CarriedLevel(key: innerKey, fillLevelKeys: [fillLevelKey] + level.fillLevelKeys)
					}
				}
				/// The name of `level`'s function before it is claimed: the builder label of the nearest fill's level, the stems of
				/// that level's seam and `level`'s, and, for a nested enum or where `qualifiesEnum`, the enum's name.
				func unclaimedFunctionName(of level: CarriedLevel, nearestFillLevelKey: SeamSignature.ScopeEnum.Key, fillLevelEnum: SeamSignature.ScopeEnum, scopeEnum: SeamSignature.ScopeEnum, qualifiesEnum: Bool) -> String {
					let enumName = if qualifiesEnum {
						"_" + [scopeEnum.rootTypeName, scopeEnum.typeName].compactMap(\.self).joined(separator: "_")
					} else {
						scopeEnum.rootTypeName == nil ? "" : "_\(scopeEnum.typeName)"
					}
					return "\(fillLevelEnum.builderLabel.spelledWithoutBackticks)_\(DependencyTreeGenerator.seamStem(of: nearestFillLevelKey.seamType))_\(DependencyTreeGenerator.seamStem(of: level.key.seamType))\(enumName)"
				}
				// The levels the cases below lead to, each with the case it carries.
				var carriedFillCases = [(index: Int, caseIndex: Int, level: CarriedLevel)]()
				for index in dispatchers.indices where returnsLevelStruct(dispatchers[index]) {
					guard let enumKey = dispatcherKeys[dispatchers[index].key], let scopeEnum = enumsByKey[enumKey] else { continue }
					for (caseIndex, enumCase) in scopeEnum.cases.enumerated() {
						guard case let .fill(innerKey, _?, fillLevelKey, _, _) = enumCase.kind,
						      caseIndex < dispatchers[index].cases.count,
						      dispatchers[index].cases[caseIndex].target != nil
						else { continue }
						carriedFillCases.append((index, caseIndex, CarriedLevel(key: innerKey, fillLevelKeys: [fillLevelKey])))
					}
				}
				// The enums of the levels that declare a function, by the name each would take: two levels of one builder label and
				// seam pair whose enums are roots, as a seam's plain and `@Sendable` root enums or two root enums under one fill's
				// builder are, would take one name, which the allocator would name apart in the order it meets them, the builder
				// labels' order. Each such level takes its enum's name instead, and none keeps the bare one.
				var enumKeysByUnclaimedFunctionName = [String: Set<SeamSignature.ScopeEnum.Key>]()
				var levelsToReach = carriedFillCases.map(\.level)
				var reachedLevels = Set<CarriedLevel>()
				while let level = levelsToReach.popLast() {
					guard reachedLevels.insert(level).inserted, let levelParts = parts(of: level) else { continue }
					enumKeysByUnclaimedFunctionName[unclaimedFunctionName(of: level, nearestFillLevelKey: levelParts.nearestFillLevelKey, fillLevelEnum: levelParts.fillLevelEnum, scopeEnum: levelParts.scopeEnum, qualifiesEnum: false), default: []].insert(level.key)
					levelsToReach += levelParts.scopeEnum.cases.compactMap { nextLevel(after: $0, of: level) }
				}
				/// The target of a case that leads to `level`, declaring its function and those of the levels beneath it first.
				func carriedTarget(_ level: CarriedLevel) -> Case.Target? {
					guard case let (nearestFillLevelKey, ownFillLevelKey, fillLevelDispatcher, fillLevelEnum, scopeEnum, returnType)? = parts(of: level) else { return nil }
					let key = carriedDispatcherKey(of: level)
					if declaredLevels.insert(level).inserted {
						let unclaimedName = unclaimedFunctionName(of: level, nearestFillLevelKey: nearestFillLevelKey, fillLevelEnum: fillLevelEnum, scopeEnum: scopeEnum, qualifiesEnum: false)
						let qualifiesEnum = enumKeysByUnclaimedFunctionName[unclaimedName, default: []].count > 1
						let functionNameStem = ScopeGenerator.functionName(toBuildPropertyNamed: unclaimedFunctionName(of: level, nearestFillLevelKey: nearestFillLevelKey, fillLevelEnum: fillLevelEnum, scopeEnum: scopeEnum, qualifiesEnum: qualifiesEnum).spelledAsIdentifier)
						let functionName = names.claim(functionNameStem)
						let index = carriedDispatchers.count
						carriedDispatchers.append(FillDispatcher(
							key: key,
							functionName: functionName,
							functionNameStem: functionNameStem,
							enumType: scopeEnum.type,
							returnType: returnType,
							isSendableFamily: level.key.isSendable,
							takesPassUp: false,
							cases: [],
						))
						carriedDispatchers[index].seamType = level.key.seamType
						let cases = scopeEnum.cases.map { enumCase -> Case in
							// Every place of the called seam's builder is filled with the one fulfilling type, whose own level the fill's
							// struct is: the call's, or a seam's further out on the route, itself carried.
							let target: Case.Target? = if case .place = enumCase.kind, level.fillLevelKeys.count == 1 {
								Case.Target(name: fillLevelDispatcher.functionName, key: fillLevelDispatcher.key, takesPassUp: false)
							} else {
								nextLevel(after: enumCase, of: level).flatMap(carriedTarget)
							}
							var dispatcherCase = Case(name: enumCase.name, carriesPayload: enumCase.values != nil, hasForwardedValue: false, target: target, values: enumCase.values?.fields, labelsBoundLater: enumCase.values?.labelsBoundLater ?? [])
							// The called seam's levels are bound by calls the caller's seam makes.
							dispatcherCase.carriesDeferredFields = true
							dispatcherCase.isLetChild = enumCase.isLetChildOfCarrier(inSendableEnum: scopeEnum.key.isSendable) && ReservedName.seamCarrier(ofEnum: scopeEnum.type) != nil
							dispatcherCase.carrierUse = calledBuilders.carrierUse(ofEnum: scopeEnum, count: enumCase.values?.fields.count ?? 0)
							// A place's site path ends at its property.
							if case let .place(sites) = enumCase.kind {
								dispatcherCase.returnsWrapperBuilder = sites.first?.path.last?.propertyType.isAnyInstantiator ?? false
							}
							return dispatcherCase
						}
						carriedDispatchers[index].cases = cases
						carriedDispatchers[index].takesValuesOfOuterTypes = true
						carriedDispatchers[index].returnsBuilderStruct = true
						fillLevelKeyByCarriedDispatcherKey[key] = ownFillLevelKey
					}
					return Case.Target(name: carriedDispatchers.first { $0.key == key }?.functionName ?? "", key: key, takesPassUp: false)
				}
				for (index, caseIndex, level) in carriedFillCases {
					guard let target = carriedTarget(level) else { continue }
					var carriedCase = Case(
						name: dispatchers[index].cases[caseIndex].name,
						hasForwardedValue: false,
						target: target,
						values: dispatchers[index].cases[caseIndex].values,
						labelsBoundLater: dispatchers[index].cases[caseIndex].labelsBoundLater,
					)
					// The case hands on the memo of a deferred parameter its payload carries, as the case it replaces does: the seam the
					// called seam calls bound it from what its call passed, which no declaration of the caller's is.
					carriedCase.carriesDeferredFields = dispatchers[index].cases[caseIndex].carriesDeferredFields
					dispatchers[index].cases[caseIndex] = carriedCase
				}
				dispatchers += carriedDispatchers
			}
			// The level functions on the route from the called seam's root to a place inside a fill take the struct of their level.
			// A fill that holds places of several hole types or families of the calling seam is handed a struct for each, so its
			// level functions take each under a name of its own, after the fill's parameter it leads to, which names the builder
			// whose route leads there: never a position, which would move to another type when the types are renamed.
			// A level reached from two roots takes the list of the root whose key spells first. Every root here is the called
			// seam's root of a hole type and family, and a level a root reaches has its hole type, so two roots that share a level
			// differ only in family, and the `@Sendable` root's list comes first, whatever the names. That is the list the level
			// needs: the `@Sendable` root reaches it from inside a `@Sendable` function, so each place beneath it is built in one on
			// that route, and a case whose places are built in one on one route and not on another, with a fill that holds a place,
			// is rejected (`placeInsideFillOfCaseOfBothRootEnums`); each fill beneath the level that the list reaches is a fill of a
			// `@Sendable` place, which takes the `@Sendable` family's structs.
			var carriedInnerScopesByLevel = [SeamSignature.ScopeEnum.Key: [(name: String, type: TypeDescription)]]()
			for (rootKey, carried) in carriedInnerScopesByKey.sorted(by: { $0.key.spelling < $1.key.spelling }) {
				var keysToVisit = [rootKey]
				while let key = keysToVisit.popLast() {
					guard carriedInnerScopesByLevel[key] == nil else { continue }
					carriedInnerScopesByLevel[key] = carried
					keysToVisit += enumsByKey[key]?.cases.compactMap(SeamSignature.ScopeEnum.heldKey(of:)) ?? []
				}
			}
			if !carriedInnerScopesByLevel.isEmpty {
				// A level function takes the values its cases' targets read under their labels beside the struct of its level, so
				// that struct's name is claimed apart from every label a carried level's cases hold too, which stay unclaimed: no
				// other name moves for them.
				var labelsOfCarriedLevels = Set<String>()
				for key in carriedInnerScopesByLevel.keys {
					for enumCase in enumsByKey[key]?.cases ?? [] {
						labelsOfCarriedLevels.formUnion((enumCase.values?.fields ?? []).map(\.property.label))
					}
				}
				func claimUpName(_ base: String) -> String {
					var name = base
					while labelsOfCarriedLevels.contains(name) || names.taken.contains(name) {
						name = "\(name)_".spelledAsJoinedIdentifier
					}
					return names.claim(name)
				}
				var upNameByCarriedName = [String: String]()
				var singleUpName: String?
				for (_, carried) in carriedInnerScopesByKey.sorted(by: { $0.key.spelling < $1.key.spelling }) {
					if carried.count == 1 {
						singleUpName = singleUpName ?? claimUpName("up")
					} else {
						for carriedInnerScope in carried where upNameByCarriedName[carriedInnerScope.name] == nil {
							upNameByCarriedName[carriedInnerScope.name] = claimUpName("up_\(carriedInnerScope.name.dropFirst(ReservedName.builderFunctionNamePrefix.count))")
						}
					}
				}
				dispatchers = dispatchers.map { dispatcher in
					var dispatcher = dispatcher
					guard returnsLevelStruct(dispatcher), let key = dispatcherKeys[dispatcher.key] ?? fillLevelKeyByCarriedDispatcherKey[dispatcher.key], let carried = carriedInnerScopesByLevel[key] else { return dispatcher }
					dispatcher.carriedInnerScopes = carried.map { CarriedInnerScope(name: $0.name, type: $0.type, upName: (carried.count == 1 ? singleUpName : upNameByCarriedName[$0.name]) ?? "") }
					// A deeper seam's root on the route takes the struct of its level as a level nested by type does; the called seam's
					// root is handed it by the call.
					if carriedInnerScopesByKey[key] == nil {
						dispatcher.takesValuesOfOuterTypes = true
					}
					return dispatcher
				}
			}
			return dispatchers
		}

		/// The type a level's struct is generic over on a carried route, given `returnType`, what the level's function returns
		/// its struct over: `carriedType`, the caller's struct of the fill's own level, in place of the built type, inside the
		/// structs of the fills' levels a deeper seam's level returns its struct over.
		static func carried(_ carriedType: TypeDescription, through returnType: TypeDescription) -> TypeDescription {
			switch returnType {
			case let .nested(name, parentType, generics) where ReservedName.namesLevelType(name) && generics.count == 1:
				.nested(name: name, parentType: parentType, generics: [carried(carriedType, through: generics[0])])
			// A level a route carries is always spelled qualified: a carrier by its seam, which another module fills, and a
			// builder struct by its enum.
			case .void, .simple, .nested, .composition, .optional, .implicitlyUnwrappedOptional, .some, .any, .metatype, .attributed, .array, .dictionary, .tuple, .closure, .variadic, .unknown:
				carriedType
			}
		}
	}

	/// A builder a seam call passes: the label the seam's generated initializer takes it under, and the function or
	/// builder parameter passed.
	struct HoleCallArgument: Sendable {
		init(label: String, value: String, hole: SeamSignature.Hole, enclosingFillKey: String? = nil) {
			self.label = label
			self.value = value
			self.hole = hole
			self.enclosingFillKey = enclosingFillKey
		}

		let label: String
		let value: String
		/// The called seam's hole the builder is passed for: a site of its own tree, or a site it passes up.
		let hole: SeamSignature.Hole
		/// The key of the enclosing fill passed, when the call is inside a fill of the same site.
		let enclosingFillKey: String?
	}

	/// The fields a site reads where it is built: its scope struct's. A site inside a fill whose case is nested by type
	/// reads its own payload's and those of the cases on its route inside the innermost fill; the cases further out carry
	/// what the seam's tree bound before the call, and the scope value the inner seam handed the fill, which the fill takes
	/// as a parameter, never a field of its struct.
	private static func fieldsCarried(by site: SeamSignature.Hole) -> [SeamSignature.Hole.Field] {
		guard let enumPlace = site.enumPlace, let lastFillStep = enumPlace.route.lastIndex(where: \.leadsIntoFill) else { return site.fields }
		return enumPlace.route[(lastFillStep + 1)...].flatMap { $0.values?.fields ?? [] } + enumPlace.values
	}

	/// What identifies a fill: the site it fills, by the seam whose tree holds the site and the name of the site's scope
	/// struct, never by the seam whose call the fill is declared for, so a call inside the fill of the seam that holds
	/// the site, or of a seam that passes the site's builder up, passes the fill.
	static func fillKey(of hole: SeamSignature.Hole) -> String {
		// A fill's hole is a place of a seam whose builders are shaped, so it has its case nested by type (`enumPlace`),
		// which every place of its type's property shares: the site's path tells the places apart.
		"\(fillCaseKey(of: hole)) \(hole.sitePath.map(\.asSource).joined(separator: " "))"
	}

	/// What identifies the case a fill fills: one fill of a call generates the code of every place of a case nested by type.
	static func fillCaseKey(of hole: SeamSignature.Hole) -> String {
		"\(hole.scopeSeamType.asSource) \(hole.enumPlace.map { $0.enumType(qualifiedBy: nil).asSource } ?? hole.scopeTypeName) \(hole.enumPlace?.caseName ?? "")"
	}

	/// Whether a scope that declares `declaredProperties` and forwards `forwardedProperties` provides
	/// `property` to the scopes beneath it, which then do not receive it from the scope's ancestors:
	/// the scope declares or forwards the property itself or, for an optional property, its unwrapped
	/// form (a declared form handles a non-optional version promoted to satisfy both required and
	/// onlyIfAvailable receivers; a forwarded `x: X` fulfills an `x: X?` beneath it). A scope declares a
	/// lazily instantiated property together with the property that receives its instance by value,
	/// and forwards it together with that property too. A mock's promotion asks it of the mocked type's
	/// own aliases, which the mock binds at its root, beside the dependencies it promotes.
	nonisolated static func provides(
		_ property: Property,
		declaredProperties: Set<Property>,
		forwardedProperties: Set<Property>,
	) -> Bool {
		// Every scope of every tree asks this of each property its children receive, and most scopes forward nothing.
		(!declaredProperties.isEmpty && declaredProperties.contains(property))
			|| (!forwardedProperties.isEmpty && forwardedProperties.contains(property))
			|| (property.typeDescription.isOptional
				&& ((!declaredProperties.isEmpty && declaredProperties.contains(property.asUnwrappedProperty))
					|| (!forwardedProperties.isEmpty && forwardedProperties.contains(property.asUnwrappedProperty))))
	}

	/// Whether a scope that declares `declaredProperties` and forwards `forwardedProperties` declares the
	/// property an alias of `fulfillingProperty` it declares binds against, which then is not received from
	/// the scope's ancestors: the exact property for a required alias, and any form an `onlyIfAvailable`
	/// alias reads (see `Property.formsReadByOnlyIfAvailableReceive`).
	private static func declaresFulfillingProperty(
		of fulfillingProperty: Property,
		onlyIfAvailable: Bool,
		declaredProperties: Set<Property>,
		forwardedProperties: Set<Property>,
	) -> Bool {
		(onlyIfAvailable ? fulfillingProperty.formsReadByOnlyIfAvailableReceive : [fulfillingProperty]).contains {
			declaredProperties.contains($0) || forwardedProperties.contains($0)
		}
	}

	/// The receives a type's own `dependencies` make from above its builder function, in declaration order, each with the
	/// dependency that makes it: a received property, and the property an alias binds against where the type does not
	/// declare it. An alias of a property its own type declares reads that declaration, also where a cycle-closing scope
	/// calls the type's builder function, which binds its own: it receives nothing.
	nonisolated static func receivesFromAbove(ofOwnDependencies dependencies: [Dependency]) -> [(property: Property, dependency: Dependency)] {
		var receives = [(property: Property, dependency: Dependency)]()
		// Read only for a type with an alias, which few are.
		var ownDeclaredProperties: Set<Property>?
		for dependency in dependencies {
			switch dependency.source {
			case .received:
				receives.append((dependency.property, dependency))
			case let .aliased(fulfillingProperty, _, onlyIfAvailable):
				let declaredProperties = ownDeclaredProperties ?? propertiesDeclared(byOwnDependencies: dependencies)
				ownDeclaredProperties = declaredProperties
				guard !declaresFulfillingProperty(
					of: fulfillingProperty,
					onlyIfAvailable: onlyIfAvailable,
					declaredProperties: declaredProperties,
					forwardedProperties: [],
				) else { continue }
				receives.append((fulfillingProperty, dependency))
			case .instantiated, .forwarded:
				continue
			}
		}
		return receives
	}

	/// The properties `dependencies`, a type's own, declare for the scopes the type builds: those it instantiates and
	/// those it forwards, each lazily instantiated one followed by the property that receives its instance by value. An
	/// alias of one of them is bound inside the type's builder function, and receives nothing from above it.
	private static func propertiesDeclared(byOwnDependencies dependencies: [Dependency]) -> Set<Property> {
		var declaredProperties = Set<Property>()
		for dependency in dependencies {
			switch dependency.source {
			case .instantiated, .forwarded:
				declaredProperties.formUnion(dependency.receivableProperties)
			case .received, .aliased:
				continue
			}
		}
		return declaredProperties
	}

	/// The extension a root of the dependency tree declares around `statements`, the body the type key laid out; nothing
	/// for a root without dependencies.
	@inline(never)
	static func rootCode(of instantiable: Instantiable, writing statements: [GeneratedCode]) throws -> GeneratedCode {
		try rootInitializer(of: instantiable)?.spelled(writing: BuilderFunctionGraph(body: statements.map(Statement.verbatim))) ?? .empty
	}

	/// The DOT lines of the tree `root` roots, one line per edge of each place, in the order of a depth-first walk of
	/// what each place draws: `generateDOT()`'s text. Walked on an explicit stack, since a tree is as deep as the module
	/// has types.
	nonisolated static func drawnTree(of root: ScopeGenerator) -> String {
		var lines = [String]()
		var generators = [root]
		while let generator = generators.popLast() {
			let drawing = generator.dotDrawing
			lines.append(contentsOf: drawing.lines)
			generators.append(contentsOf: drawing.drawn.reversed().compactMap(\.generator))
		}
		return lines.joined(separator: "\n")
	}

	/// What one place draws of its own in the DOT graph: an edge to each node it draws, in order, then to each property
	/// it forwards, sorted, and the generator that draws each drawn node's own edges, if any.
	struct DOTDrawing {
		/// The place's own node.
		let node: String
		let drawn: [(node: String, generator: ScopeGenerator?)]
		/// The nodes of the properties the place forwards, sorted.
		let forwarded: [String]

		var lines: [String] {
			var lines = [String]()
			for drawnNode in drawn {
				lines.append("    \(node) -- \(drawnNode.node)")
			}
			for forwardedNode in forwarded {
				lines.append("    \(node) -- \(forwardedNode)")
			}
			return lines
		}
	}

	/// A place of this scope's seam call with no fill of its own among the call's children, as the drawing of the tree
	/// lists it (`generateDOT()`).
	private struct PlaceDrawnWithAnotherFill {
		/// The place's property, which its edge names.
		let property: Property
		/// The key of the fill among the call's children whose tree is drawn for it.
		let fillKey: String
		/// How many fills the call built before the place, in the order of the call's arguments.
		let builtFillCountBefore: Int
	}

	/// A dependency that a type receives inside a `@Sendable` builder function from an `Instantiator`,
	/// `ErasedInstantiator`, or `LazilyInstantiated` declared outside that function. The generated function
	/// would capture the wrapper, which is not `Sendable`.
	struct NonSendableWrapperCapture: Hashable, Sendable {
		/// The property received: the fulfilling property for an aliased dependency, the declared property otherwise.
		let receivedProperty: Property
		/// Where the receiving dependency is declared.
		let declarationLocation: Dependency.DeclarationLocation?
		/// The types from the root of the tree to the receiver, outermost first.
		let chain: [TypeDescription]
		/// The outermost `@Sendable` builder function that encloses the receiver but not the wrapper.
		let sendableBuilder: Property
		/// The type that declares `sendableBuilder`.
		let sendableBuilderDeclaringType: TypeDescription
		/// The seam whose generated initializer takes the received property as a `@Sendable` deferred parameter, when that
		/// parameter is what captures the wrapper, or `nil` when a builder function does.
		let capturingSeamType: TypeDescription?
		/// The seam whose builder for `sendableBuilder` a `@Sendable` fill fills, when that fill is what
		/// captures the wrapper, or `nil` when a builder function does.
		let capturingFillSeamType: TypeDescription?
		/// Whether that fill is `@Sendable` only for where it is passed on: inside a `@Sendable` function that does
		/// not enclose it, or to a seam that takes it `@Sendable`. No `@Sendable` function of `capturingFillSeamType`'s tree
		/// holds the site then.
		let capturingFillIsPassedOn: Bool
		/// The wrapper property the builder function would capture.
		let wrapperProperty: Property
		/// The type that declares `wrapperProperty`, or `nil` when a mock root's tree receives it
		/// from outside the tree, or when it is a parameter of a builder function a lazy cycle closes on that
		/// the scope declaring the function passes `nil`.
		let wrapperDeclaringType: TypeDescription?
		/// Where `wrapperProperty` is declared, when a type in the tree declares it.
		let wrapperDeclarationLocation: Dependency.DeclarationLocation?

		/// This capture of the same wrapper declared by `declaringType` at `declarationLocation`.
		func readingWrapper(declaredBy declaringType: TypeDescription, at declarationLocation: Dependency.DeclarationLocation?) -> NonSendableWrapperCapture {
			NonSendableWrapperCapture(
				receivedProperty: receivedProperty,
				declarationLocation: self.declarationLocation,
				chain: chain,
				sendableBuilder: sendableBuilder,
				sendableBuilderDeclaringType: sendableBuilderDeclaringType,
				capturingSeamType: capturingSeamType,
				capturingFillSeamType: capturingFillSeamType,
				capturingFillIsPassedOn: capturingFillIsPassedOn,
				wrapperProperty: wrapperProperty,
				wrapperDeclaringType: declaringType,
				wrapperDeclarationLocation: declarationLocation,
			)
		}
	}

	/// A value the tree holds for a parameter of a seam's generated initializer that the tier it calls omits, which
	/// the call passes `nil` for although the receivers inside the seam, built inline, would be handed the value.
	struct SeamTierOmission: Sendable {
		/// The seam's leaf: the call.
		let seam: Instantiable
		let seamCall: SeamCall
		/// The parameter the tier omits, or that no tier takes.
		let parameter: SeamSignature.Parameter
		/// Whether no tier of the seam takes the parameter.
		let isNoTierParameter: Bool
		/// The declaration whose binding the call would read built inline: the property it declares, the type that
		/// declares it – `nil` for a parameter of the seam whose tree this is – and where.
		let providerProperty: Property
		let providerDeclaringType: TypeDescription?
		let providerDeclarationLocation: Dependency.DeclarationLocation?
		/// Where the module refers to what leads to the call, as `DependencyTreeGenerator`'s construction check finds it:
		/// the closest dependency on the path to it that a type in one of the module's own files declares, or the
		/// declaration of the tree's root. The error is reported there when the provider's file cannot be read.
		let referenceLocation: Dependency.DeclarationLocation?
		/// When the provider is a pass-through parameter of the seam whose tree this is, the receives in that tree that
		/// make it one, which the error notes beside the omitted parameter's receivers; empty otherwise.
		var providerReceivers = [SeamSignature.Receiver]()
	}

	/// The generators of the tree `root` roots whose subtree holds a call of a seam tier that omits a parameter, or one no
	/// tier takes, or a scope that closes a lazy cycle: the scopes `seamTierOmissions` enters. Empty where the tree holds no
	/// such call, since a scope that closes a lazy cycle only records calls, which judge the reads of an omitting call
	/// alone: a tree without one reports nothing, and a lazy cycle in it would have the walk enter every path to it again.
	/// Each generator is visited once, from the leaves up; the set dies with the walk.
	private static func generatorsLeadingToSeamTierOmissions(inTreeRootedAt root: ScopeGenerator) -> Set<ObjectIdentifier> {
		var leadingToOmissions = Set<ObjectIdentifier>()
		var holdsCallOmittingParameter = false
		var visitedGenerators = Set<ObjectIdentifier>()
		var generatorsToVisit = [(generator: root, childrenAreVisited: false)]
		while let (visited, childrenAreVisited) = generatorsToVisit.popLast() {
			guard childrenAreVisited else {
				guard visitedGenerators.insert(ObjectIdentifier(visited)).inserted else { continue }
				generatorsToVisit.append((visited, true))
				for child in visited.children where !visitedGenerators.contains(ObjectIdentifier(child)) {
					generatorsToVisit.append((child, false))
				}
				continue
			}
			let (closesCycle, callOmitsParameter) = if case let .property(_, _, _, _, isPropertyCycle, seamCall) = visited.scopeData {
				(isPropertyCycle, seamCall.map { !($0.omittedParameters.isEmpty && $0.noTierParameters.isEmpty) } ?? false)
			} else {
				(false, false)
			}
			holdsCallOmittingParameter = holdsCallOmittingParameter || callOmitsParameter
			if closesCycle || callOmitsParameter || visited.children.contains(where: { leadingToOmissions.contains(ObjectIdentifier($0)) }) {
				leadingToOmissions.insert(ObjectIdentifier(visited))
			}
		}
		guard holdsCallOmittingParameter else { return [] }
		return leadingToOmissions
	}

	/// The received dependencies and aliases a tree was built around although nothing provides them.
	struct UnfulfilledReceives: Sendable {
		/// Where each is declared.
		let locations: Set<Dependency.DeclarationLocation>
		/// The label each receives: a received dependency's own, an alias's fulfilling property's.
		let labels: Set<String>

		func contains(_ dependency: Dependency) -> Bool {
			dependency.declarationLocation.map(locations.contains) == true
		}
	}

	/// What a receive is handed in one place, as `receivedValueSupplies` records it.
	private enum SupplyOutcome {
		/// A declaration's value, an absent one's included.
		case handedValue
		/// `nil`, which generation passes it.
		case passedNil
		/// Nothing: `generate` reports that nothing provides it.
		case unfulfilled
	}

	/// A value a mock tree holds for a parameter that the tier of a public mock it calls omits, which the call passes
	/// `nil` for although the receivers inside the public mock's tree, built inline, would be handed the value.
	struct PublicMockTierOmission: Sendable {
		/// The leaf that calls the public mock.
		let publicMockCall: PublicMockCall
		/// The parameter the tier omits.
		let parameter: StoredPublicMockPlan.Parameter
		/// The property the leaf receives for the parameter.
		let receivedProperty: Property
		/// The declaration whose binding the receivers would read built inline: the property it declares, and the type
		/// that declares it, and where.
		let providerProperty: Property
		let providerDeclaringType: TypeDescription
		let providerDeclarationLocation: Dependency.DeclarationLocation?
		/// Whether the provider is a field of the struct the mock of `providerDeclaringType` hands a fill: a value its tree
		/// builds or one its own `mock()` is handed, which the diagnostic names as handed, not as provided by the type.
		let providerIsHandedToFill: Bool
	}

	/// The scope a walk of `publicMockTierOmissions` visits: one that builds a type, or a fill of a builder that a call of
	/// another module's public mock is passed, which builds its place's property and binds the fields of its struct.
	private enum PublicMockTierOmissionScope {
		case type(Instantiable)
		/// A fill passed to the call of `calledType`'s public mock.
		case fill(calledType: TypeDescription)
	}

	/// The calls of other modules' public mocks that the trees of the fills `generator`'s call passes make, each before the
	/// calls of the fills it passes, depth first in the order the fills and their trees are declared.
	static func publicMockCallsInFills(of generator: ScopeGenerator) -> [PublicMockCall] {
		var publicMockCalls = [PublicMockCall]()
		// A stack of its own, since a fill's tree can be as deep as the module has types.
		var generatorsToVisit = Array(generator.propertiesToGenerate.reversed())
		while let generator = generatorsToVisit.popLast() {
			if let publicMockCall = generator.publicMockCall {
				publicMockCalls.append(publicMockCall)
			}
			generatorsToVisit.append(contentsOf: generator.propertiesToGenerate.reversed())
		}
		return publicMockCalls
	}

	/// The same for the mock of `instantiable`, whose parameters with the defaults it is handed `parameters` classifies.
	static func fulfillersOfMockOutsideTree(
		of instantiable: Instantiable,
		mockDefaults: [TypeDescription: FlatParameterMockDefault],
		parameters classifiedParameters: ([TypeDescription: FlatParameterMockDefault]) -> MockRootParameters,
	) -> Set<FulfillerImports.Fulfiller> {
		var fulfillers = Set<FulfillerImports.Fulfiller>()
		if let fulfiller = FulfillerImports.Fulfiller(instantiable: instantiable) {
			fulfillers.insert(fulfiller)
		}
		// The parameters are worked out again here only for a default that can need an import, which few mocks have.
		let mockDefaults = mockDefaults.filter { !$0.value.fulfillers.isEmpty }
		guard !mockDefaults.isEmpty else { return fulfillers }
		let parameters = classifiedParameters(mockDefaults)
		for forwardedParameterDefault in parameters.forwardedParameterDefaults.values {
			if case let .handWrittenMock(mockDefault) = forwardedParameterDefault {
				fulfillers.formUnion(mockDefault.fulfillers)
			}
		}
		for mockDefault in parameters.flatReceivedParameterMockDefaults.values {
			fulfillers.formUnion(mockDefault.fulfillers)
		}
		return fulfillers
	}

	// MARK: Private

	/// A property that generated code declares, as `nonSendableWrapperCaptures` sees it.
	private struct VisibleDeclaration {
		let property: Property
		/// The by-value property with which receivers read the instance of `property`, when it is lazily instantiated.
		let instanceProperty: Property?
		/// The type that declares the property, or `nil` for a property a mock root is handed or promotes because
		/// its tree receives it from outside the tree, and for a parameter of a seam's generated initializer, which
		/// the seam's tree receives from outside it too. For a parameter of a builder function a lazy cycle closes on,
		/// the declaration the scope that declares the function passes, if any.
		let declaringType: TypeDescription?
		let declarationLocation: Dependency.DeclarationLocation?
		/// How many `@Sendable` builder functions enclose the declaration.
		let sendableBuilderDepth: Int
		/// For a parameter of a builder function a lazy cycle closes on, as a walk of omissions enters it in the function's
		/// body (see `OmissionFindings`): the function. `nil` for every other declaration.
		var cycleFunction: Int?
		/// Whether the declaration is a field of the struct a public mock hands a fill of its place, which the fill binds:
		/// `declaringType`'s mock hands it the value, which its tree built or its own `mock()` was handed.
		var isHandedToFill = false
		/// Whether the declaration is absent: it stands, in a walk of the value each receive is handed, for the declaration
		/// that will provide a receive of `declaringType` nothing provides yet (see `receivedValueSupplies`).
		var isAbsent = false
		/// Whether the declaration stands, in the capture walk of a body of a root's per-type plan, for what answers a label
		/// the body reads from above (see `planCaptureSummary(asBodyOf:answeredBy:callPaths:parameterLabelsOfSendableCalls:)`): a read of it is the fold's
		/// to judge, with the declaration a call hands the body.
		var answersLabelFromAbove = false

		/// This declaration as the fold over a plan's calls sees it.
		var asFoldedDeclaration: PlanCaptureFold.Declaration {
			PlanCaptureFold.Declaration(property: property, instanceProperty: instanceProperty, declaringType: declaringType, declarationLocation: declarationLocation)
		}

		/// Whether a receive of `unwrappedProperty`, or of its optional form, resolves to this declaration.
		func provides(_ unwrappedProperty: Property) -> Bool {
			property.asUnwrappedProperty == unwrappedProperty || instanceProperty?.asUnwrappedProperty == unwrappedProperty
		}

		/// Whether this declaration makes exactly `property` receivable, as validation judges a required receive of it.
		func declares(_ property: Property) -> Bool {
			self.property == property || instanceProperty == property
		}
	}

	/// What a walk finds of the values a tree passes the calls it makes of seams' tiers (`seamTierOmissions`) or of other
	/// modules' public mocks (`publicMockTierOmissions`), or of the value each receive is handed (`receivedValueSupplies`).
	/// A builder function a lazy cycle closes on reads its parameters
	/// (see `CycleParameter`), which the scope that declares it passes as each scope that closes the cycle on it does, so
	/// a call in its body that omits one is judged at the calls of the function, by the declarations they pass, never by
	/// the declarations above the function, as `nonSendableWrapperCaptures` judges a capture of one.
	private struct OmissionFindings<Omission: Sendable>: Sendable {
		/// A call, in the body of a builder function a lazy cycle closes on, that omits a value of one of the function's
		/// parameters: an omission at each declaration a call of the function passes that provides `unwrappedProperty`.
		struct ParameterRead: Sendable {
			let function: Int
			let label: String
			/// The property the call's leaf receives, unwrapped.
			let unwrappedProperty: Property
			/// The omission, given the declaration that provides the value.
			let omission: @Sendable (VisibleDeclaration) -> Omission
		}

		/// A call of a builder function a lazy cycle closes on that passes its parameter of `label` a value: the
		/// declarations of the label where the call is made.
		struct Call: Sendable {
			let function: Int
			let label: String
			let declarations: [VisibleDeclaration]
		}

		/// The number the walk gives the next scope it visits, which tells apart the builder functions the walk enters.
		private(set) var nextVisitNumber: Int
		private(set) var omissions = [Omission]()
		private(set) var parameterReads = [ParameterRead]()
		private(set) var calls = [Call]()

		/// The findings of a visit, whose first visit beneath it is numbered `nextVisitNumber`.
		init(nextVisitNumber: Int) {
			self.nextVisitNumber = nextVisitNumber
		}

		/// Records the omission of a value of `unwrappedProperty` that `provider`, the declaration the omitting call's leaf
		/// would read, provides.
		mutating func append(reading unwrappedProperty: Property, from provider: VisibleDeclaration, omission: @escaping @Sendable (VisibleDeclaration) -> Omission) {
			if let function = provider.cycleFunction {
				parameterReads.append(ParameterRead(function: function, label: provider.property.label, unwrappedProperty: unwrappedProperty, omission: omission))
			} else {
				omissions.append(omission(provider))
			}
		}

		/// Records the call `child` makes of `function`, which it declares or closes a cycle on, with the declarations of
		/// each parameter's label among `declarationsByLabel`, where the call is made, but for those it passes `nil`.
		/// `function` is `nil` for a function that takes no parameters.
		mutating func recordCalls(by child: OrderedChild, of function: Int?, among declarationsByLabel: [String: [VisibleDeclaration]]) {
			guard let function else { return }
			for parameter in child.generator.cycleParameters where !child.unavailableProperties.contains(parameter.property) {
				calls.append(Call(function: function, label: parameter.property.label, declarations: declarationsByLabel[parameter.property.label, default: []]))
			}
		}

		/// Adds the findings of a visit this visit made, which numbered the visits beneath it from this visit's
		/// `nextVisitNumber`.
		mutating func append(contentsOf findings: Self) {
			nextVisitNumber = findings.nextVisitNumber
			omissions.append(contentsOf: findings.omissions)
			parameterReads.append(contentsOf: findings.parameterReads)
			calls.append(contentsOf: findings.calls)
		}

		/// The omissions, with each parameter read judged at every call of its function: an omission at each declaration a
		/// call passes that provides what the read receives, or, where a call passes a parameter of an enclosing function,
		/// at the calls of that function in turn.
		func judged() -> [Omission] {
			guard !parameterReads.isEmpty else { return omissions }
			var callsByFunction = [Int: [Call]]()
			for call in calls {
				callsByFunction[call.function, default: []].append(call)
			}
			var omissions = omissions
			for read in parameterReads {
				var judgedFunctions: Set = [read.function]
				var functionsToJudge = [read.function]
				while let function = functionsToJudge.popLast() {
					for call in callsByFunction[function, default: []] where call.label == read.label {
						guard let provider = call.declarations.first(where: { $0.provides(read.unwrappedProperty) }) else { continue }
						if let enclosingFunction = provider.cycleFunction {
							// A call that passes a function's parameter passes what that function's calls pass.
							if judgedFunctions.insert(enclosingFunction).inserted {
								functionsToJudge.append(enclosingFunction)
							}
						} else {
							omissions.append(read.omission(provider))
						}
					}
				}
			}
			return omissions
		}
	}

	/// What `receivedValueSupplies` finds: `OmissionFindings` for the value each receive is handed, which also records
	/// what a call that passes a parameter `nil` finds, and the loop members a `__safeDI_<label>_received` function passes.
	/// A type of its own rather than more of `OmissionFindings`: Apple Swift 6.4.2 (Xcode 27.2) crashed with "Found
	/// ownership error" in CopyPropagation compiling `seamTierOmissions` in a release build once `OmissionFindings`
	/// carried an optional of its generic `Omission` and these members, so the tier walks keep the collector they
	/// compiled with before.
	private struct ReceivedValueSupplyFindings: Sendable {
		typealias Omission = ReceivedValueSupply

		/// A call, in the body of a builder function a lazy cycle closes on, that omits a value of one of the function's
		/// parameters: an omission at each declaration a call of the function passes that provides `unwrappedProperty`.
		struct ParameterRead: Sendable {
			let function: Int
			let label: String
			/// The property the call's leaf receives, unwrapped.
			let unwrappedProperty: Property
			/// The omission, given the declaration that provides the value.
			let omission: @Sendable (VisibleDeclaration) -> Omission
			/// What a call that passes the parameter `nil`, or a value of no form the read reads, finds: nothing for an
			/// omission, which needs a value to omit.
			let passedNothing: Omission?
		}

		/// A call of a builder function a lazy cycle closes on that passes its parameter of `label` the declarations of
		/// the label where the call is made, or none where it passes `nil`.
		struct Call: Sendable {
			let function: Int
			let label: String
			let declarations: [VisibleDeclaration]
			/// Whether the call passes `nil` whatever `declarations` provide: generation finds the parameter unavailable
			/// where it is called.
			let passesNil: Bool
		}

		/// The number the walk gives the next scope it visits, which tells apart the builder functions the walk enters.
		private(set) var nextVisitNumber: Int
		private(set) var omissions = [Omission]()
		private(set) var parameterReads = [ParameterRead]()
		private(set) var calls = [Call]()
		/// The concrete type of each scope the walk constructs, in the order it meets them.
		private(set) var constructedTypes: [TypeDescription]
		/// Whether the walk judged every receive it met. It judges none of a tree in which a receive nothing provides, or
		/// the absent declaration beneath one, meets a parameter of a builder function a lazy cycle closes on: the receive
		/// or a receive beneath it reads the parameter, or a call of the function is made beneath it.
		private(set) var isJudged = true

		/// The findings of a visit of a scope that constructs `constructedType`, whose first visit beneath it is numbered
		/// `nextVisitNumber`.
		init(nextVisitNumber: Int, constructedType: TypeDescription) {
			self.nextVisitNumber = nextVisitNumber
			constructedTypes = [constructedType]
		}

		/// Records the omission of a value of `unwrappedProperty` that `provider`, the declaration the omitting call's leaf
		/// would read, provides.
		/// - Parameter passedNothing: What a call of the function `provider` is a parameter of finds where it passes the
		///   parameter `nil`, or `nil` to find nothing there.
		mutating func append(
			reading unwrappedProperty: Property,
			from provider: VisibleDeclaration,
			passedNothing: Omission? = nil,
			omission: @escaping @Sendable (VisibleDeclaration) -> Omission,
		) {
			if let function = provider.cycleFunction {
				parameterReads.append(ParameterRead(function: function, label: provider.property.label, unwrappedProperty: unwrappedProperty, omission: omission, passedNothing: passedNothing))
			} else {
				omissions.append(omission(provider))
			}
		}

		/// Records a finding no declaration provides.
		mutating func append(_ omission: Omission) {
			omissions.append(omission)
		}

		/// Records that the walk met a receive it does not judge.
		mutating func leaveUnjudged() {
			isJudged = false
		}

		/// Records the call `child` makes of `function`, which it declares or closes a cycle on, with the declarations of
		/// each parameter's label among `declarationsByLabel`, where the call is made, and none for those it passes `nil`.
		/// `function` is `nil` for a function that takes no parameters.
		/// - Parameter loopMembers: The members of the loop of builders `child` is a member of, where the scope hands its
		///   wrappers a `__safeDI_<label>_received` function: that function passes a parameter that one of them provides the
		///   member's wrapper made again, whatever `child`'s `unavailableProperties` say (see `ReceivedBuilderLoops`).
		mutating func recordCalls(by child: OrderedChild, of function: Int?, among declarationsByLabel: [String: [VisibleDeclaration]], loopMembers: Set<Property> = []) {
			guard let function else { return }
			for parameter in child.generator.cycleParameters {
				let unwrappedProperty = parameter.property.asUnwrappedProperty
				let isPassedLoopMember = loopMembers.contains(unwrappedProperty) || loopMembers.contains(unwrappedProperty.asOptionalProperty)
				let declarations = declarationsByLabel[parameter.property.label, default: []]
				// A call made beneath a receive nothing provides would pass what its absent declaration stands for, which
				// no call generation makes knows of.
				isJudged = isJudged && !declarations.contains(where: \.isAbsent)
				calls.append(Call(
					function: function,
					label: parameter.property.label,
					declarations: declarations,
					passesNil: !isPassedLoopMember && child.unavailableProperties.contains(parameter.property),
				))
			}
		}

		/// Adds the findings of a visit this visit made, which numbered the visits beneath it from this visit's
		/// `nextVisitNumber`.
		mutating func append(contentsOf findings: Self) {
			nextVisitNumber = findings.nextVisitNumber
			omissions.append(contentsOf: findings.omissions)
			parameterReads.append(contentsOf: findings.parameterReads)
			calls.append(contentsOf: findings.calls)
			constructedTypes.append(contentsOf: findings.constructedTypes)
			isJudged = isJudged && findings.isJudged
		}

		/// The omissions, with each parameter read judged at every call of its function: an omission at each declaration a
		/// call passes that provides what the read receives, or, where a call passes a parameter of an enclosing function,
		/// at the calls of that function in turn.
		func judged() -> [Omission] {
			guard !parameterReads.isEmpty else { return omissions }
			var callsByFunction = [Int: [Call]]()
			for call in calls {
				callsByFunction[call.function, default: []].append(call)
			}
			var omissions = omissions
			for read in parameterReads {
				var judgedFunctions: Set = [read.function]
				var functionsToJudge = [read.function]
				while let function = functionsToJudge.popLast() {
					for call in callsByFunction[function, default: []] where call.label == read.label {
						let provider = call.declarations.first(where: { $0.provides(read.unwrappedProperty) })
						guard !call.passesNil, let provider else {
							// A call passes `nil` where no declaration provides the value, or where one does that is not built yet.
							if let passedNothing = read.passedNothing {
								omissions.append(provider == nil ? passedNothing : passedNothing.passingNil(because: .providerNotYetBuilt))
							}
							continue
						}
						if let enclosingFunction = provider.cycleFunction {
							// A call that passes a function's parameter passes what that function's calls pass.
							if judgedFunctions.insert(enclosingFunction).inserted {
								functionsToJudge.append(enclosingFunction)
							}
						} else {
							omissions.append(read.omission(provider))
						}
					}
				}
			}
			return omissions
		}
	}

	/// A `@Sendable` builder function: the property it builds, and the type that declares that property. For a
	/// seam's `@Sendable` deferred parameter, which a call of the seam's generated initializer hands what it passes,
	/// the property the call builds and the seam (`seamType`).
	private struct SendableBuilder {
		let property: Property
		let declaringType: TypeDescription
		var seamType: TypeDescription?
		/// For a `@Sendable` fill, the seam whose builder for `property` it fills.
		var fillSeamType: TypeDescription?
		/// For such a fill, whether it is `@Sendable` only for where it is passed on.
		var fillIsPassedOn = false

		/// This function as the fold over a plan's calls sees it. No body of a plan holds a fill.
		var asFoldedBuilder: PlanCaptureFold.Builder {
			PlanCaptureFold.Builder(property: property, declaringType: declaringType, seamType: seamType)
		}
	}

	/// What the `@Sendable` capture walk finds in a tree: its captures, and, in a body of a root's per-type plan, what the
	/// fold over the plan's calls reads (`PlanCaptureFold.BodySummary`).
	private struct CaptureWalk {
		/// The path of the scope whose walk this is, among `propertiesToGenerate` from the body's root down, in a body's
		/// walk; `[]` in every other walk.
		let path: [Int]
		var summary = PlanCaptureFold.BodySummary()

		var captures: [NonSendableWrapperCapture] {
			summary.captures.map(\.capture)
		}

		mutating func append(_ capture: NonSendableWrapperCapture) {
			summary.captures.append((capture, path))
		}

		mutating func append(contentsOf captures: [NonSendableWrapperCapture]) {
			for capture in captures {
				append(capture)
			}
		}

		mutating func append(contentsOf walk: CaptureWalk) {
			summary.captures.append(contentsOf: walk.summary.captures)
			summary.readsFromAbove.append(contentsOf: walk.summary.readsFromAbove)
			summary.calls.append(contentsOf: walk.summary.calls)
		}
	}

	enum ScopeData {
		/// - Parameter seamRoot: What the root emits when it is a seam's, or `nil` for a root of the dependency tree
		///   or a mock root.
		case root(instantiable: Instantiable, seamRoot: SeamRoot?)
		/// - Parameter seamCall: How the scope calls the seam it stands for, or `nil` for a scope that builds its type.
		case property(
			instantiable: Instantiable,
			property: Property,
			forwardedProperties: Set<Property>,
			erasedToConcreteExistential: Bool,
			isPropertyCycle: Bool,
			seamCall: SeamCall?,
		)
		case alias(
			property: Property,
			fulfillingProperty: Property,
			erasedToConcreteExistential: Bool,
			onlyIfAvailable: Bool,
			declarationReference: String,
		)
		/// A site in a seam's tree of a property the builder the seam's generated initializer takes builds. `site` is
		/// `nil` in a tree built only to compute the seam's signature.
		case hole(property: Property, erasedToConcreteExistential: Bool, site: SeamSignature.Hole?)
		/// The function, named `functionName`, a caller of a seam generates to fill the builder for `hole`.
		case fill(hole: SeamSignature.Hole, functionName: String)

		var forwardedProperties: Set<Property> {
			switch self {
			case let .property(_, _, forwardedProperties, _, _, _):
				forwardedProperties
			case .root, .alias, .hole, .fill:
				[]
			}
		}

		var asDOTNode: String {
			switch self {
			case let .root(instantiable, _):
				instantiable.concreteInstantiable.asSource
			case let .property(_, property, _, _, _, _), let .hole(property, _, _):
				"\"\(property.asSource)\""
			case let .alias(property, fulfillingProperty, _, _, _):
				"\"\(property.asSource) <- \(fulfillingProperty.asSource)\""
			case let .fill(hole, _):
				"\"\(hole.property.asSource)\""
			}
		}
	}

	/// What the generator at the root of a seam's tree emits: the seam's generated initializers, one per tier of
	/// `signature`, the narrowest of which builds the tree and calls the seam's own initializer.
	struct SeamRoot: Sendable {
		/// The signature of the generated initializer.
		let signature: SeamSignature
		/// How the seam's tree hands each inner seam's enum up from a call whose case is in an enum nested by type. Only
		/// the generation of the seam's own tree reads them, so no signature holds them and no module info file stores
		/// them: a root read from a file, and a root a seam is called through before its signature is computed, have none.
		let callRoutes: [SeamSignature.CallRoute]
		/// The member call each step of the route to each of the seam's own sites makes, in the route's order
		/// (`SeamSignature.Hole.RouteStep.Member`). As `callRoutes`, only the generation of the seam's own tree reads them, so
		/// no signature holds them and no module info file stores them.
		let routeMembersBySite: [SeamSignature.Hole.Site: [SeamSignature.Hole.RouteStep.Member?]]
		/// The comment the generated `public` declarations' file carries, naming the types they name that SafeDI reads
		/// no declaration of, or `nil` when the run writes none.
		var unreadTypeComment: UnreadTypeComment?
		/// Whether each tier has a plain initializer for people beside the one generated code calls: set only for a seam
		/// this run generates, from its module's configuration (`SeamResolution.generatesPlainDependencyTreeInitializers`).
		/// No signature, call or guard reads it, so no caller depends on another module's setting.
		var generatesPlainInitializers = false
		/// The path of each of the seam's own sites, in the order the seam's tree reaches them, a site's key (`SeamSiteID`)
		/// being its position (`SeamBuilderParameters.HolesAndPlaces.sitePathsInWalkOrder`). As `callRoutes`, only the
		/// generation of the seam's own tree reads it, so no signature holds it and no module info file stores it.
		var sitePathsInWalkOrder = [[Property]]()

		/// The call of each deferred parameter's autoclosure that an alias the seam declares, keeping the parameter's
		/// label, is bound from, by label. Such an alias is the parameter's only reader – every declaration beneath it
		/// reads the alias – and is bound where inline binds it, in the generated initializer's body, so the parameter is
		/// read there and held in no `LazilyInstantiated`, which the alias's binding would redeclare.
		func autoclosureCallByLabel(of seam: Instantiable) -> [String: String] {
			var callByLabel = [String: String]()
			for dependency in seam.dependencies {
				guard case let .aliased(fulfillingProperty, _, _) = dependency.source,
				      fulfillingProperty.label == dependency.property.label,
				      let parameter = signature.parameters.first(where: { $0.isDeferred && $0.property.label == fulfillingProperty.label })
				else { continue }
				callByLabel[parameter.property.label] = "\(parameter.internalName)()"
			}
			return callByLabel
		}
	}

	/// The code generation mode.
	enum CodeGeneration {
		case dependencyTree
	}

	/// Context for mock code generation, consumed by the mock root when emitting the
	/// `mock()` method and its conditional-compilation wrapper.
	struct MockContext {
		/// The conditional compilation flag for wrapping mock output (e.g. "DEBUG").
		let mockConditionalCompilation: String?
		/// The hand-written mock a flat parameter of `mock()` of each type defaults to (see `FlatParameterMockDefault`).
		let flatParameterMockDefaults: [TypeDescription: FlatParameterMockDefault]
		/// Globally-computed feedback arc set (see
		/// `DependencyTreeGenerator.computeCycleEdges`). Alphabetical-DFS
		/// selection makes every root walking the same graph agree on which
		/// back-edges are pruned — required because shared
		/// `SafeDIMockConfiguration` structs are emitted once per type and
		/// must have a consistent shape regardless of which root is being
		/// generated. Consumed by both struct generation and override-path
		/// navigation inside `mock()` bodies.
		///
		/// Contrast with a scope's `isPropertyCycle`, which is a
		/// per-root syntactic flag and differs between roots for the same
		/// underlying cycle.
		let cycleEdges: Set<CycleEdge>
		/// For each concrete type with a hand-written mock, the mock's default-valued parameters. A type's
		/// `SafeDIMockConfiguration` takes its defaults from them (`generateConfigurationStruct`), and a property
		/// built with `init` beneath a pruned edge passes the struct's default for each of them
		/// (`MockLowering.argumentsSurfacedWithoutOverride(of:usesMockInitializer:handWrittenDefaults:)`).
		let handWrittenMockDefaultParameters: [TypeDescription: [DefaultParameter]]
		/// The concrete types whose `SafeDIMockConfiguration` is `@Sendable`-typed, from
		/// `TypeFactsSendableConfigurations` across every root. Such a struct stores each labeled
		/// default-valued parameter as a `@Sendable` closure, which the mock body calls where it builds the type,
		/// so the body must know which structs do (`resolveBuilderArguments`).
		let sendableConfigurationTypeNames: Set<String>
		/// What the module's public mocks share, when the module generates one (`generateMock: .public`).
		let publicMockContext: PublicMockContext?
		/// The public mocks other modules generate, by type, whose declarations decide which places of one the mock builds
		/// inline are holes of its module (`ScopeGenerator.holeBuildersByInlinePlace(in:buildersByFamily:foreignPublicMocks:)`).
		let foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock]
		/// The call parts of the module's filled calls of other modules' public mocks, made once for the module, which each
		/// mock root's world reads rather than makes (`MockWorldsGraph.callParts`); empty where the module builds no mock
		/// worlds' graph. Set again only in the driver's serial phase, once the first roots of its shared calls spelled their
		/// fills' functions (`MockWorldsCallParts.store(fillFunctionCode:for:of:)`).
		var publicMockCallParts: MockWorldsCallParts
		/// The facts of every record the driver's serial phase reached in the module's mock graphs, frozen, which each
		/// root's lowering reads rather than makes again (`TypeFactsRecordFacts.ByRecord.init(reading:)`). It holds those
		/// records and their facts for as long as the context lives, which ends with the mock pass.
		let moduleRecordFacts: TypeFactsRecordFacts.ByRecord.Frozen
	}

	/// The fields only a seam's tree, a fill, or a call of another module's public mock sets: every other scope, nearly
	/// all of a tree, holds them at their defaults. A tree has a generator per path, so they are kept behind one
	/// reference (`seamAndFillFieldsStorage`), `nil` where every field is at its default, rather than inline in every
	/// generator; each is read through the accessor of its name.
	struct SeamAndFillFields: Sendable {
		var publicMockCall: PublicMockCall?
		var mockBuilders: DependencyTreeGenerator.ShapedBuilders?
		/// `nil` outside a fill, whose generator reads an empty one.
		var fillCallerReads: FillCallerReads?
		var publicMockLevelFunctions: PublicMockLevelFunctions?
		var fillKey: String?
		var fillFields: [SeamSignature.Hole.Field] = []
		var fillCaseHoles: [SeamSignature.Hole] = []
		var holeCallArguments: [HoleCallArgument] = []
		var builderCallArguments: [BuilderCallArgument] = []
		var fillDispatchers: [FillDispatcher] = []
		var passedUpHoles: [SeamSignature.Hole] = []
		var referencedFillNamesByKey: [String: String] = [:]
		var publicMockLevelReentries: [String: PublicMockLevelFunctions.Reentry] = [:]
		var fillStructBoundLabels: Set<String> = []
		/// A fill's fields it binds from its hole's struct, in field order, which `ScopeGenerator.fillBoundFields` reads:
		/// found once when the fill is made, since every site of the fill reads them. One array per fill generator, held as
		/// long as the generator.
		var fillBoundFields: [SeamSignature.Hole.Field] = []
		var fillDeferredLabelsHiddenByReenteringCalls: [String: Set<String>] = [:]
		var fillDeferredLabelsReadInsideSendableFunction: [String: Set<String>] = [:]
		var fillSendableWrapperReads: [String: [String: Property]] = [:]
		var fillLabelsReadOnlyAsPlaceField: [String: Set<String>] = [:]
		var fillLabelsHandedAsMemo: Set<String> = []
		var fillPlainMemoRoutesOfSendableWrapperReads: [String: [FillDispatcher.PlainMemoRoute]] = [:]
		var fillMemoOriginsByLabel: [String: [SeamSignature.Hole.Field.SeamParameterOrigin]] = [:]
		var fillKeysReferencedFromSendableFunction: Set<String> = []
		var sendableFillKeys: Set<String> = []
		var inlinableFillKeys: Set<String> = []
		var namedFillKeys: Set<String> = []
		var valuesBindings: [SeamHoles.ValuesBinding] = []
		var memberCallsInsideFunction: [SeamHoles.ValuesBinding] = []
		var innerScopesCalledWithForwardedValue: [String] = []
		var namesBoundBySeam: Set<String> = []
		/// At a seam's root, the names its generated initializer binds for its builders (`SeamHoles.namesBoundForBuilders`),
		/// sorted, which every call in its tree reserves; empty at every other scope.
		var namesBoundForBuilders: [String] = []
		var boxedLoops: [Int: String] = [:]
		var loopLevelsTypesInTree: [String: String] = [:]
		var builtInlineSeamComment: String?
		var isUnavailableDependency = false
		var publicMockOverrideBuilders: [String: PublicMockOverrideBuilder]?
		var fillFieldSelection: FillFieldSelection?
		var siteCarrierUse: SeamCarrierValues.Use?
		var siteRouteMembers: [SeamSignature.Hole.RouteStep.Member?] = []
		var fillCarrierUse: SeamCarrierValues.Use?
		var fillJudgementTree: ScopeGenerator?
		var fillsStoodFor: [FillStoodFor] = []
		var buildsFillOfEveryPlace = false

		/// Whether any field differs from its default.
		var holdsAnything: Bool {
			publicMockCall != nil
				|| !fillsStoodFor.isEmpty
				|| buildsFillOfEveryPlace
				|| mockBuilders != nil
				|| fillCallerReads != nil
				|| publicMockLevelFunctions != nil
				|| fillKey != nil
				|| !fillFields.isEmpty
				|| !fillCaseHoles.isEmpty
				|| !holeCallArguments.isEmpty
				|| !builderCallArguments.isEmpty
				|| !fillDispatchers.isEmpty
				|| !passedUpHoles.isEmpty
				|| !referencedFillNamesByKey.isEmpty
				|| !publicMockLevelReentries.isEmpty
				|| !fillStructBoundLabels.isEmpty
				|| !fillDeferredLabelsHiddenByReenteringCalls.isEmpty
				|| !fillDeferredLabelsReadInsideSendableFunction.isEmpty
				|| !fillSendableWrapperReads.isEmpty
				|| !fillLabelsReadOnlyAsPlaceField.isEmpty
				|| !fillLabelsHandedAsMemo.isEmpty
				|| !fillPlainMemoRoutesOfSendableWrapperReads.isEmpty
				|| !fillMemoOriginsByLabel.isEmpty
				|| !fillKeysReferencedFromSendableFunction.isEmpty
				|| !sendableFillKeys.isEmpty
				|| !inlinableFillKeys.isEmpty
				|| !namedFillKeys.isEmpty
				|| !valuesBindings.isEmpty
				|| !memberCallsInsideFunction.isEmpty
				|| !innerScopesCalledWithForwardedValue.isEmpty
				|| !namesBoundBySeam.isEmpty
				|| !namesBoundForBuilders.isEmpty
				|| !boxedLoops.isEmpty
				|| !loopLevelsTypesInTree.isEmpty
				|| builtInlineSeamComment != nil
				|| isUnavailableDependency
				|| publicMockOverrideBuilders != nil
				|| fillFieldSelection != nil
				|| siteCarrierUse != nil
				|| !siteRouteMembers.isEmpty
				|| fillCarrierUse != nil
				|| fillJudgementTree != nil
		}
	}

	/// `SeamAndFillFields` behind a reference.
	final class SeamAndFillFieldsStorage: Sendable {
		init(_ fields: SeamAndFillFields) {
			self.fields = fields
		}

		let fields: SeamAndFillFields

		/// `fields` behind a reference, or `nil` where they hold nothing.
		static func storing(_ fields: SeamAndFillFields) -> SeamAndFillFieldsStorage? {
			fields.holdsAnything ? SeamAndFillFieldsStorage(fields) : nil
		}
	}

	/// A dependency received only if available, which is passed `nil` when an enclosing scope generates
	/// the property that fulfills it after this scope.
	private struct OnlyIfAvailableDependency {
		/// The unwrapped form of the property that fulfills the dependency.
		let unwrappedFulfillingProperty: Property
		/// The properties that are unavailable when the fulfilling property is: the fulfilling property
		/// and, for an aliased dependency of a type, the alias, matching how `Scope.createScopeGenerator`
		/// marks a dependency no ancestor provides.
		let unavailableProperties: [Property]
	}

	/// For a seam call, by the key of each of its fills, the labels of the hole's fields bound from deferred parameters held
	/// in a `LazilyInstantiated` that the fill binds from its struct and that its tree reads inside a `@Sendable` function,
	/// which cannot capture the memo: the fill binds the struct's by-value member for them instead (see
	/// `Scope.fillUnderConstruction`). Empty for nearly every scope.
	/// A place of a seam call whose fill this call did not build, because the fill of another place of its case, built from
	/// values equal to its own in everything that fill's tree reads, stands for it.
	///
	/// A caller generates one function per case, the first place's, and builds a fill for the other places only to judge
	/// each (`DependencyTreeGenerator.validateFills`). A seam reached along thousands of paths has thousands of places in a
	/// few hundred cases, and every place of a case nearly always hands its fill the same values, so the call builds the
	/// fill of the first of them and judges the others against that fill's tree, each with its own hole.
	struct FillStoodFor: Sendable {
		/// The place, which every judgement of it reads.
		let hole: SeamSignature.Hole
		/// The key of the fill the call did not build (`ScopeGenerator.fillKey(of:)`).
		let key: String
		/// The key of the fill that stands for it, a child of the call's generator.
		let standInKey: String
		/// How many fills the call built before this place, in the order of the call's arguments, which the judgement of a
		/// call's places follows.
		let builtFillCountBefore: Int
	}

	/// For a fill of a place whose case is nested by type, which of its fields (by index into `fillFields`) it takes
	/// (`fillParameterFields`, `fillMemberParameterFields(takingPayloadFields:)`), decided once, when the fill's generator is
	/// built: whether the generator it builds its type with reads a field, which these decide, never changes, and a level
	/// function's member asks for them once per call it makes. It holds indices, not fields, and no generator, so it keeps
	/// alive nothing the fill's generator does not.
	final class FillFieldSelection: Sendable {
		init?(hole: SeamSignature.Hole, boundLabels: Set<String>, fields: [SeamSignature.Hole.Field], treeReads: FillTreeReadFacts) {
			guard let enumPlace = hole.enumPlace else { return nil }
			let carried = Set(enumPlace.values.map(\.property.label))
			var firstBoundIndexByLabel = [String: Int]()
			var parameterFieldIndices = [Int]()
			for (index, field) in fields.enumerated() where boundLabels.contains(field.property.label) {
				if firstBoundIndexByLabel[field.property.label] == nil {
					firstBoundIndexByLabel[field.property.label] = index
				}
				if !carried.contains(field.property.label), treeReads.reads(field.property) || treeReads.fieldsCarriedBySites.contains(field.property) {
					parameterFieldIndices.append(index)
				}
			}
			self.parameterFieldIndices = parameterFieldIndices
			// A payload value's field is the first bound field of its label, as a search of the bound fields in order finds it.
			payloadFieldIndices = enumPlace.values.compactMap { value in
				guard let index = firstBoundIndexByLabel[value.property.label],
				      treeReads.reads(value.property) || treeReads.fieldsCarriedBySites.contains(value.property)
				else { return nil }
				return index
			}
		}

		/// The bound fields not carried by the case's payload that the fill's tree reads or a site inside it carries.
		let parameterFieldIndices: [Int]
		/// For each value of the case's payload the fill's tree reads or a site inside it carries, the fill's bound field of
		/// its label.
		let payloadFieldIndices: [Int]
	}

	/// `startsAsCarrier(_:)` of a scope whose place-holding properties are `placeHoldingProperties`.
	nonisolated private static func startsAsCarrier(_ child: ScopeGenerator, placeHoldingProperties: Set<Property>?) -> Bool {
		if let placeHoldingProperties, let property = child.property {
			placeHoldingProperties.contains(property)
		} else {
			child.containsBuildSite
		}
	}

	nonisolated private static func publicMockOverrideBuilders(
		publicMockCall: PublicMockCall?,
		builderCallArguments: [BuilderCallArgument],
		builtInstantiable: Instantiable?,
		publicMockLevelFunctions: PublicMockLevelFunctions?,
		children propertiesToGenerate: [ScopeGenerator],
	) -> [String: PublicMockOverrideBuilder]? {
		guard let publicMockCall, !publicMockCall.takesOverrides else { return nil }
		let builderLabels = Set(builderCallArguments.map(\.label))
		let parameterTypesByLabel = Dictionary(
			(builtInstantiable?.mockInitializer?.arguments ?? []).filter { !builderLabels.contains($0.innerLabel) }.map { ($0.innerLabel, $0.typeDescription) },
			uniquingKeysWith: { first, _ in first },
		)
		var buildersByLabel = [String: PublicMockOverrideBuilder]()
		for builderCallArgument in builderCallArguments {
			switch builderCallArgument.overrideHanding {
			case .none:
				return nil
			case .callersBuilder:
				buildersByLabel[builderCallArgument.label] = .callersBuilder(builderCallArgument.value)
			case .fills:
				// The called mock's one level holds every place the builder reaches, so its root level function's every member is a
				// fill, which takes no value beside its payload. One builder a person writes stands for every place, so every place
				// must be filled by one fill: a fill is generated per place, so a builder with two places gets no closure.
				let members = builderCallArgument.builderStruct?.rootDispatcherKey.flatMap { publicMockLevelFunctions?.rootMembers(ofDispatcherKeyed: $0) } ?? []
				let fillTargets = members.compactMap(\.fillTakingOnlyItsPayload)
				guard fillTargets.count == members.count, Set(fillTargets.map(\.key)).count == 1, let target = fillTargets.first, let fill = propertiesToGenerate.first(where: { $0.fillKey == target.key && $0.fillEmitsCode }), fill.fillHole?.forwardedType == nil || fill.fillReturnsWrapperBuilder else { return nil }
				let fields = fill.fillMemberParameterFields(takingPayloadFields: true)
				guard fields.allSatisfy({ parameterTypesByLabel[$0.property.label] == $0.property.typeDescription }) else { return nil }
				buildersByLabel[builderCallArgument.label] = .fill(
					key: target.key,
					functionName: target.name,
					parameterLabels: fields.map(\.property.label),
					returnsWrapperBuilder: fill.fillReturnsWrapperBuilder,
					forwardsNothing: fill.fillHole?.forwardedType == nil,
				)
			}
		}
		return buildersByLabel
	}

	/// What an override closure of a call of another module's public mock is handed for one builder
	/// (`publicMockOverrideBuilders`).
	enum PublicMockOverrideBuilder: Sendable {
		/// The builder the calling internal mock takes, which it passes up whole.
		case callersBuilder(String)
		/// A function over the fill of `key`, `functionName`, which takes the values of `parameterLabels`. A fill that returns
		/// a wrapper's builder is handed as its call, which returns the builder, unless its place forwards nothing
		/// (`forwardsNothing`): the called `mock()` then takes a builder that takes nothing, so it is handed a closure that
		/// calls the wrapper's builder with `()`.
		case fill(key: String, functionName: String, parameterLabels: [String], returnsWrapperBuilder: Bool, forwardsNothing: Bool)

		/// The expression handed, given the expression the call passes the called mock's parameter of each label, and the
		/// builder `mock()` takes for the places of the fill, if any (`FillPlaceBindings.HoleBuilder`), which the closure calls
		/// in place of the fill where it is passed, so that it is never ignored.
		func expression(argumentByLabel: [String: String], holeBuilder: FillPlaceBindings.HoleBuilder?) -> String {
			switch self {
			case let .callersBuilder(value):
				return value
			case let .fill(_, functionName, parameterLabels, returnsWrapperBuilder, forwardsNothing):
				let arguments = parameterLabels.map { "\($0.spelledAsArgumentLabel): \(argumentByLabel[$0] ?? $0)" }.joined(separator: ", ")
				let call = "\(functionName)(\(arguments))"
				if !returnsWrapperBuilder {
					return holeBuilder?.overrideValue(fillsCall: call) ?? "{ \(call) }"
				} else if forwardsNothing {
					return holeBuilder?.overrideValue(fillsCall: "\(call)(())") ?? "{ \(call)(()) }"
				} else {
					return holeBuilder?.wrapperBuilderValue(fillsCall: call) ?? call
				}
			}
		}
	}

	/// Every argument of `generatePropertyCode` but `codeGeneration`, which is `.dependencyTree` wherever the key is made,
	/// is in this key: a construction memo can share one generator between several
	/// places, each emitting it with its own arguments, and the memo oracle compares construction only, so an emission
	/// argument left out of the key would hand one place the code another place's arguments made.
	private struct UnavailablePropertiesCacheKey: Hashable {
		let unavailableProperties: Set<Property>
		let propertiesGeneratedLater: Set<Property>
		let builderFunctionNames: BuilderFunctionNames
		let fillPlaceBindings: FillPlaceBindings
	}

	/// `computeOrderedPropertyToGenerateIndices(startingCarriersLast:)` of a scope whose children are
	/// `propertiesToGenerate`, before the scope's generator exists.
	@inline(never)
	nonisolated private static func orderedPropertyToGenerateIndices(
		of propertiesToGenerate: [ScopeGenerator],
		receivedBuilderLoops: ReceivedBuilderLoops,
		requiredOnlyIfAvailableAliasProperties: Set<Property>,
		placeHoldingProperties: Set<Property>?,
		startingCarriersLast: Bool,
	) -> [Int] {
		func startsAsCarrier(_ child: ScopeGenerator) -> Bool {
			Self.startsAsCarrier(child, placeHoldingProperties: placeHoldingProperties)
		}
		// No child, or one, has no sibling to order against, and is generated whether or not it declares a property: most
		// scopes of a tree are leaves.
		guard propertiesToGenerate.count > 1 else { return Array(propertiesToGenerate.indices) }
		let siblingGraph = Self.siblingGraph(of: propertiesToGenerate, requiredOnlyIfAvailableAliasProperties: requiredOnlyIfAvailableAliasProperties)
		// Each child is ordered as a unit of its own, but a loop of builders that receive one another, which is ordered as
		// one unit (see `ReceivedBuilderLoops`): a receive inside a loop reads a rebinding in the receiving member's function,
		// so it orders nothing, and creating one member's wrapper uses every member's function, which captures what the
		// member reads, so the unit waits on everything any member waits on outside it, and whatever waits on a member
		// follows the unit. Its members are emitted together, in declaration order, the renames this scope declares of them
		// after the members they rename. A graph without a loop is ordered child by child.
		let unitByIndex = propertiesToGenerate.indices.map { receivedBuilderLoops.loopByChildIndex[$0] ?? $0 }
		var membersByUnit = [Int: [Int]]()
		if !receivedBuilderLoops.loopByChildIndex.isEmpty {
			for index in propertiesToGenerate.indices where receivedBuilderLoops.loopByChildIndex[index] != nil && !propertiesToGenerate[index].isAlias {
				membersByUnit[unitByIndex[index], default: []].append(index)
			}
			for index in propertiesToGenerate.indices where receivedBuilderLoops.loopByChildIndex[index] != nil && propertiesToGenerate[index].isAlias {
				membersByUnit[unitByIndex[index], default: []].append(index)
			}
		}
		var siblingDependencies = siblingGraph.dependencies
		if !membersByUnit.isEmpty {
			var unitDependencies = propertiesToGenerate.indices.map { _ in Set<Int>() }
			for index in propertiesToGenerate.indices {
				for dependencyIndex in siblingDependencies[index] where unitByIndex[dependencyIndex] != unitByIndex[index] {
					unitDependencies[unitByIndex[index]].insert(unitByIndex[dependencyIndex])
				}
			}
			siblingDependencies = unitDependencies
		}
		func dependsOn(_ dependencyIndex: Int, from dependentIndex: Int) -> Bool {
			var visitedIndices = Set<Int>()
			var indicesToVisit = [dependentIndex]
			while let index = indicesToVisit.popLast() {
				guard index != dependencyIndex else { return true }
				for siblingIndex in siblingDependencies[index] where visitedIndices.insert(siblingIndex).inserted {
					indicesToVisit.append(siblingIndex)
				}
			}
			return false
		}

		// Each sibling follows the siblings it depends upon, depth first in index order. The search keeps its own path, since
		// a scope can have as many children depending on one another in turn as the module has types.
		var orderedIndices = [Int]()
		// A seam call's fills declare no property, and each is generated. A loop is visited as the unit its first member
		// stands for.
		var unfulfilledIndices = Set(siblingGraph.siblings.map { unitByIndex[$0.index] }).union(propertiesToGenerate.indices.filter { propertiesToGenerate[$0].property == nil })
		// In a seam's tree, a child that holds a place of one of its holes – a carrier – starts last: first every child
		// that is no carrier and depends on none through the edges above, in index order, then the rest, in index order.
		// Whether a child holds a place is a fact of this scope's type (`startsAsCarrier(_:)`), so every build of the type
		// starts its children in one order, a build on which the child closes a cycle included. No edge is added or
		// dropped, so every receive keeps the availability it has; the start order only puts every sibling that can be
		// built before a site there, so the site's scope struct carries it. Without a carrier the order is the index
		// order. A sibling that depends on a carrier and is declared after a later carrier is built after that one, so a
		// fill of the later carrier's site that reads it is reported, not supported
		// (`FillFinding.Kind.declarationBoundAfterSite`): a deliberate gap, which a finer order could close later.
		let startIndices: [Int] = if startingCarriersLast, propertiesToGenerate.contains(where: startsAsCarrier) {
			{
				let carrierIndices = propertiesToGenerate.indices.filter { startsAsCarrier(propertiesToGenerate[$0]) }.map { unitByIndex[$0] }
				let reachesCarrier = propertiesToGenerate.indices.map { index in
					carrierIndices.contains { dependsOn($0, from: unitByIndex[index]) }
				}
				return propertiesToGenerate.indices.filter { !reachesCarrier[$0] }.map { unitByIndex[$0] } + propertiesToGenerate.indices.filter { reachesCarrier[$0] }.map { unitByIndex[$0] }
			}()
		} else {
			propertiesToGenerate.indices.map { unitByIndex[$0] }
		}
		/// Appends the children `unit` stands for.
		func appendUnit(_ unit: Int) {
			if let members = membersByUnit[unit] {
				orderedIndices.append(contentsOf: members)
			} else {
				orderedIndices.append(unit)
			}
		}
		for startIndex in startIndices where unfulfilledIndices.contains(startIndex) {
			// Mark as fulfilled before descending to prevent cycles.
			unfulfilledIndices.remove(startIndex)
			// Each sibling on the path, with the siblings it depends upon and the position of the next one to fulfill.
			var path = [(index: startIndex, dependencyIndices: siblingDependencies[startIndex].sorted(), nextDependencyPosition: 0)]
			while let (index, dependencyIndices, dependencyPosition) = path.last {
				if dependencyPosition < dependencyIndices.count {
					path[path.count - 1].nextDependencyPosition += 1
					let dependencyIndex = dependencyIndices[dependencyPosition]
					if unfulfilledIndices.remove(dependencyIndex) != nil {
						path.append((index: dependencyIndex, dependencyIndices: siblingDependencies[dependencyIndex].sorted(), nextDependencyPosition: 0))
					}
				} else {
					appendUnit(index)
					path.removeLast()
				}
			}
		}
		return orderedIndices
	}

	/// The edges between the children of one scope that decide their order, and the receives only if available among them
	/// that the order leaves `nil`.
	struct SiblingGraph {
		/// The first child declaring each property, with the property that receives its instance when it is lazily
		/// instantiated, and its index among the children.
		var siblings = [(property: Property, instanceProperty: Property?, index: Int)]()
		/// For each child, the siblings it is built after: those its tree requires, and those it receives only if available
		/// where that closes no cycle among the siblings, considered in sibling order. Never the child itself.
		var dependencies = [Set<Int>]()
		/// The receives only if available that the order leaves `nil` because the sibling received already waits on the
		/// receiver, in the order they were considered, with a child's receive of its own property, which is still being
		/// built inside its tree.
		var receivesLeftNil = [(receiver: Int, sibling: Int)]()
		/// The children whose tree requires the child's own property.
		var childrenRequiringThemselves = Set<Int>()
	}

	/// The edges between `children`, the children of one scope (see `SiblingGraph`).
	///
	/// A child depends on a sibling when the child's subtree receives the sibling. A required receive must be honored, and
	/// the subtree's receive is required when any receiver in it requires the sibling, or requires an `onlyIfAvailable`
	/// alias the sibling fulfills (see `requiredAliasFulfillingProperties`). A `@Received(onlyIfAvailable: true)` receive is
	/// honored only when it does not close a cycle among the siblings — e.g. when `b`'s subtree receives `c` only if
	/// available but `c` receives `b`, `c` cannot be built before `b`. Receives are considered in sibling order, so the
	/// result is deterministic, and it matches a plain topological order whenever every receive can be honored.
	nonisolated private static func siblingGraph(
		of children: [ScopeGenerator],
		requiredOnlyIfAvailableAliasProperties: Set<Property>,
	) -> SiblingGraph {
		var siblingGraph = SiblingGraph()
		// A property can be listed more than once — a mock root promotes a received
		// property that a promoted scope receives even when the root already
		// instantiates it. Only the first child for each property is generated.
		// A lazily instantiated sibling is also received by value, as the instance it creates.
		var listedProperties = Set<Property>()
		for (index, scope) in children.enumerated() {
			if let property = scope.property, listedProperties.insert(property).inserted {
				siblingGraph.siblings.append((property, scope.declaredLazilyInstantiatedInstanceProperty, index))
			}
		}
		let siblings = siblingGraph.siblings
		// Required receives first: they are always honored. A required property whose unwrapped form is
		// the sibling's is the sibling's own non-optional property, which the first test finds, since
		// a required property is never received only if available, or an optional one, which
		// `unwrappedOptionalRequiredReceivedProperties` holds unwrapped.
		// Each child's properties are looked up among the siblings rather than every sibling tested
		// against each child, so a mock root with many children does not pay for every pair.
		var siblingIndexByProperty = [Property: Int]()
		for sibling in siblings {
			siblingIndexByProperty[sibling.property] = sibling.index
		}
		// A lazily instantiated sibling is also received by value, as the instance it creates, unless
		// another sibling declares that property itself. Where siblings of both wrapper kinds create one instance,
		// a by-value receive waits on each, since which one its binding reads is decided where the code is generated.
		var lazilyInstantiatedSiblingIndicesByInstanceProperty = [Property: [Int]]()
		for case let (instanceProperty?, index) in siblings.lazy.map({ ($0.instanceProperty, $0.index) })
			where siblingIndexByProperty[instanceProperty] == nil
		{
			lazilyInstantiatedSiblingIndicesByInstanceProperty[instanceProperty, default: []].append(index)
		}
		var siblingsByLabel = [String: [(property: Property, index: Int)]]()
		for sibling in siblings {
			siblingsByLabel[sibling.property.label, default: []].append((sibling.property, sibling.index))
		}
		var childrenRequiringThemselves = Set<Int>()
		var siblingDependencies = children.enumerated().map { scopeIndex, scope in
			var dependencies = Set<Int>()
			func isRequiredReceive(_ property: Property) -> Bool {
				!scope.onlyIfAvailableUnwrappedReceivedProperties.contains(property.asUnwrappedProperty)
			}
			// A subtree can receive far more properties than this scope has children, or far fewer.
			if scope.receivedProperties.count < siblings.count {
				for property in scope.receivedProperties where isRequiredReceive(property) {
					if let siblingIndex = siblingIndexByProperty[property] {
						dependencies.insert(siblingIndex)
					} else if let siblingIndices = lazilyInstantiatedSiblingIndicesByInstanceProperty[property] {
						dependencies.formUnion(siblingIndices)
					}
				}
			} else {
				func isReceivedAndRequired(_ property: Property) -> Bool {
					scope.receivedProperties.contains(property) && isRequiredReceive(property)
				}
				for sibling in siblings
					where isReceivedAndRequired(sibling.property)
					|| sibling.instanceProperty.map({ siblingIndexByProperty[$0] == nil && isReceivedAndRequired($0) }) == true
				{
					dependencies.insert(sibling.index)
				}
			}
			// A required optional property resolves to a mock root's promoted sibling of its non-optional form, which the
			// mock promotes once for both forms.
			for property in scope.unwrappedOptionalRequiredReceivedProperties {
				if let siblingIndex = siblingIndexByProperty[property] {
					dependencies.insert(siblingIndex)
				} else if let siblingIndices = lazilyInstantiatedSiblingIndicesByInstanceProperty[property] {
					dependencies.formUnion(siblingIndices)
				}
			}
			// A property the child's tree requires through an `onlyIfAvailable` alias is read from the nearest declaration
			// of its label: a sibling that declares the label is built first where it provides a form the alias reads. The
			// child's own property is still being built inside its tree, where the alias is `nil`.
			for property in scope.requiredAliasFulfillingProperties {
				for sibling in siblingsByLabel[property.label, default: []]
					where sibling.index != scopeIndex && Self.provides(sibling.property, aFormReadBy: property)
				{
					dependencies.insert(sibling.index)
				}
			}
			// A child's tree that requires the child's own property receives the declaration being built: an instantiator,
			// which the child's builder function rebinds (see `ReceivedBuilderLoops`). It orders nothing.
			if dependencies.remove(scopeIndex) != nil {
				childrenRequiringThemselves.insert(scopeIndex)
			}
			return dependencies
		}
		func dependsOn(_ dependencyIndex: Int, from dependentIndex: Int) -> Bool {
			var visitedIndices = Set<Int>()
			var indicesToVisit = [dependentIndex]
			while let index = indicesToVisit.popLast() {
				guard index != dependencyIndex else { return true }
				for siblingIndex in siblingDependencies[index] where visitedIndices.insert(siblingIndex).inserted {
					indicesToVisit.append(siblingIndex)
				}
			}
			return false
		}
		// An `onlyIfAvailable` alias a receiver requires is built after the sibling that
		// declares its fulfilling property's label, as a required alias is, where that sibling
		// provides a form the alias reads. A sibling that receives the alias only if available
		// then waits on it only when that does not close a cycle (below).
		for case let (index, aliasProperty?) in children.map(\.property).enumerated()
			where requiredOnlyIfAvailableAliasProperties.contains(aliasProperty)
		{
			guard let fulfillingProperty = children[index].onlyIfAvailableAliasFulfillingProperty else { continue }
			for sibling in siblingsByLabel[fulfillingProperty.label, default: []] where Self.provides(sibling.property, aFormReadBy: fulfillingProperty) {
				siblingDependencies[index].insert(sibling.index)
			}
		}
		// Then each `onlyIfAvailable` receive, in sibling order, unless the sibling it
		// would wait on already waits on the receiver. The `onlyIfAvailable` aliases go
		// first: each waits on the sibling that fulfills it, so it is created once that
		// sibling is built, and a sibling whose tree receives the alias only if available
		// is then generated with the alias unavailable, as it is still being built.
		for considersAliases in [true, false] {
			for (index, scope) in children.enumerated()
				where (scope.onlyIfAvailableAliasFulfillingProperty != nil) == considersAliases
				&& !scope.onlyIfAvailableUnwrappedReceivedProperties.isEmpty
			{
				for sibling in siblings
					where scope.onlyIfAvailableUnwrappedReceivedProperties.contains(sibling.property.asUnwrappedProperty)
					|| sibling.instanceProperty.map(scope.onlyIfAvailableUnwrappedReceivedProperties.contains) == true
				{
					if dependsOn(index, from: sibling.index) {
						siblingGraph.receivesLeftNil.append((receiver: index, sibling: sibling.index))
					} else {
						siblingDependencies[index].insert(sibling.index)
					}
				}
			}
		}
		siblingGraph.dependencies = siblingDependencies
		siblingGraph.childrenRequiringThemselves = childrenRequiringThemselves
		return siblingGraph
	}

	/// The loops among a scope's children, builders whose trees receive one another, and what each member's builder function
	/// rebinds.
	///
	/// Arrows run from each child to each sibling its tree receives, and from a child whose tree receives its own property to
	/// itself. A loop is a strongly connected set of builders – instantiators, and the renames the scope declares of them that
	/// do not erase them – with an arrow inside it. A receive inside a loop is read from a wrapper the receiving member's
	/// function makes again of the received member's function (a rebinding), so no wrapper holds itself and a tree released
	/// by its owner is freed. Validation rejects a cycle of required receives with any other property on it.
	///
	/// A receive only if available is decided in two passes. The first is the order's (see `siblingGraph(of:)`), in sibling
	/// order. The second takes every receive the first left `nil` whose receiver and received sibling are both builders. It
	/// gives a child's receive of its own property always, since that closes no circle but the builder's own, and adds every
	/// other one to the graph at once and gives each exactly when its strongly connected component holds only builders, so
	/// it reads no order: renaming or reordering cannot change it. The loops are then found in the graph of the arrows
	/// the order keeps and the receives the second pass gives, never with a receive it leaves `nil`, which reads nothing: a
	/// loop of builders, one member included, beside a receive left `nil` that closes a circle through a value is still a loop.
	struct ReceivedBuilderLoops: Equatable, Sendable {
		/// For each child on a loop, by its index among the children, the loop it is on, named by the index of its first
		/// member.
		var loopByChildIndex = [Int: Int]()
		/// For each child on a loop, by its index among the children, the properties of the siblings its tree receives
		/// inside the loop – its own among them when its tree receives it – which its builder function rebinds.
		var reboundPropertiesByChildIndex = [Int: Set<Property>]()
	}

	/// Whether `property` is an instantiator of any kind.
	nonisolated static func isBuilder(_ property: Property) -> Bool {
		switch property.propertyType {
		case .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator:
			true
		case .constant, .lazilyInstantiated, .sendableLazilyInstantiated:
			false
		}
	}

	/// The loops among `children`, the children of one scope (see `ReceivedBuilderLoops`).
	nonisolated private static func receivedBuilderLoops(
		of children: [ScopeGenerator],
		requiredOnlyIfAvailableAliasProperties: Set<Property>,
	) -> ReceivedBuilderLoops {
		let isBuilder = children.map { $0.isLoopBuilder(amongSiblings: children) }
		// Nearly every scope has fewer than two builders and receives none of them inside its own tree.
		guard isBuilder.contains(true) else { return ReceivedBuilderLoops() }
		let siblingGraph = siblingGraph(of: children, requiredOnlyIfAvailableAliasProperties: requiredOnlyIfAvailableAliasProperties)
		// The second pass's receives: each the first left `nil` between two builders.
		var candidates = [(receiver: Int, sibling: Int)]()
		// A receive given here is checked like any given receive: a `Sendable` builder's receive of one that is not is
		// `nonSendableWrapperCaptures`' error, as it is outside a loop.
		for receive in siblingGraph.receivesLeftNil where isBuilder[receive.receiver] && isBuilder[receive.sibling] {
			candidates.append(receive)
		}
		guard !candidates.isEmpty || !siblingGraph.childrenRequiringThemselves.isEmpty || siblingGraph.dependencies.indices.contains(where: { index in
			isBuilder[index] && siblingGraph.dependencies[index].contains { isBuilder[$0] }
		}) else { return ReceivedBuilderLoops() }
		/// The strongly connected component of each child in the graph `arrows` describes, and whether each child's component
		/// holds only builders.
		func components(of arrows: [Set<Int>]) -> (componentByIndex: [Int], holdsOnlyBuilders: (Int) -> Bool) {
			let componentByIndex = stronglyConnectedComponents(of: arrows)
			var componentHoldsOnlyBuilders = [Int: Bool]()
			for index in children.indices {
				componentHoldsOnlyBuilders[componentByIndex[index], default: true] = componentHoldsOnlyBuilders[componentByIndex[index], default: true] && isBuilder[index]
			}
			let holdsOnlyBuilders = componentHoldsOnlyBuilders
			return (componentByIndex, { holdsOnlyBuilders[componentByIndex[$0]] == true })
		}
		var arrowsWithEveryCandidate = siblingGraph.dependencies
		for candidate in candidates where candidate.receiver != candidate.sibling {
			arrowsWithEveryCandidate[candidate.receiver].insert(candidate.sibling)
		}
		let candidateComponents = components(of: arrowsWithEveryCandidate)
		// A child's receive of its own property is always given: it closes no circle but the builder's own, which holds only
		// that builder, whatever a receive left `nil` beside it joins the child's component to. Any other candidate is given
		// when its component holds only builders; every other one stays `nil`.
		var givenArrows = siblingGraph.dependencies
		var givenSelfArrows = siblingGraph.childrenRequiringThemselves
		for candidate in candidates
			where candidate.receiver == candidate.sibling
			|| (candidateComponents.componentByIndex[candidate.receiver] == candidateComponents.componentByIndex[candidate.sibling]
				&& candidateComponents.holdsOnlyBuilders(candidate.receiver))
		{
			if candidate.receiver == candidate.sibling {
				givenSelfArrows.insert(candidate.receiver)
			} else {
				givenArrows[candidate.receiver].insert(candidate.sibling)
			}
		}
		// The loops are the components of what is received: the arrows the order keeps and the candidates given. A candidate
		// left `nil` receives nothing, so it never joins a loop of builders, one member included, to a component with a value on
		// it, which would leave its members without the rebindings their functions read.
		let (componentByIndex, isOnLoop) = components(of: givenArrows)
		var loops = ReceivedBuilderLoops()
		for index in children.indices where isOnLoop(index) {
			var reboundProperties = Set<Property>()
			for siblingIndex in givenArrows[index] where componentByIndex[siblingIndex] == componentByIndex[index] {
				if let property = children[siblingIndex].property {
					reboundProperties.insert(property)
				}
			}
			if givenSelfArrows.contains(index), let property = children[index].property {
				reboundProperties.insert(property)
			}
			guard !reboundProperties.isEmpty else { continue }
			loops.reboundPropertiesByChildIndex[index] = reboundProperties
		}
		// A loop's members are the builders of a component that holds only builders and an arrow inside it.
		var componentHoldsArrow = Set<Int>()
		for index in loops.reboundPropertiesByChildIndex.keys {
			componentHoldsArrow.insert(componentByIndex[index])
		}
		var firstMemberByComponent = [Int: Int]()
		for index in children.indices where isOnLoop(index) && componentHoldsArrow.contains(componentByIndex[index]) {
			let firstMember = firstMemberByComponent[componentByIndex[index]] ?? index
			firstMemberByComponent[componentByIndex[index]] = firstMember
			loops.loopByChildIndex[index] = firstMember
		}
		return loops
	}

	/// How generated code spells the attributes of a local function it declares: `@inline(never)` in a seam’s tree
	/// (`LocalFunctionInlining`), then `@Sendable nonisolated` where the function is `@Sendable`. A `Sendable` wrapper calls
	/// its function synchronously from any isolation, so the function must be nonisolated, which is what Swift infers for a
	/// `@Sendable` local function in a module whose declarations default to no isolation. A module whose declarations default to the main actor
	/// (`-default-isolation MainActor`) infers the function to be on the main actor instead, and rejects it as `@Sendable`,
	/// so the spelling says `nonisolated` (`SafeDIToolDefaultMainActorIsolationTests`).
	static func localFunctionPrefix(isSendable: Bool) -> String {
		LocalFunctionInlining.attribute + (isSendable ? "@Sendable nonisolated " : "")
	}

	/// The labels two of `properties` share with other types or forms, read from a list of a scope's children's
	/// properties, so that a mock root's world answers it with no generator. Only a mock root's children have any: it
	/// promotes every form its tree receives of a label (`user: User` and `user: Draft`), and names each apart
	/// (`user_User`, `user_Draft`), so no declaration of the label is in scope there.
	nonisolated static func labelsShared(among properties: [Property]) -> Set<String> {
		var propertyByLabel = [String: Property]()
		var sharedLabels = Set<String>()
		for property in properties {
			if let other = propertyByLabel.updateValue(property, forKey: property.label), other != property {
				sharedLabels.insert(property.label)
			}
		}
		return sharedLabels
	}

	/// The strongly connected component of each node of the graph `arrows` describes, each node's arrows by index, named by
	/// the order Tarjan's algorithm finishes them, visiting nodes and arrows in index order. The search keeps its own stack,
	/// since a scope can have as many children receiving one another in turn as the module has types.
	nonisolated static func stronglyConnectedComponents(of arrows: [Set<Int>]) -> [Int] {
		var indexByNode = [Int?](repeating: nil, count: arrows.count)
		var lowLinkByNode = [Int](repeating: 0, count: arrows.count)
		var isOnStack = [Bool](repeating: false, count: arrows.count)
		var componentByNode = [Int](repeating: 0, count: arrows.count)
		var stack = [Int]()
		var nextIndex = 0
		var componentCount = 0
		let sortedArrows = arrows.map { $0.sorted() }
		for startNode in arrows.indices where indexByNode[startNode] == nil {
			var path = [(node: startNode, nextArrowPosition: 0)]
			indexByNode[startNode] = nextIndex
			lowLinkByNode[startNode] = nextIndex
			nextIndex += 1
			stack.append(startNode)
			isOnStack[startNode] = true
			while let (node, arrowPosition) = path.last {
				if arrowPosition < sortedArrows[node].count {
					path[path.count - 1].nextArrowPosition += 1
					let target = sortedArrows[node][arrowPosition]
					if let targetIndex = indexByNode[target] {
						if isOnStack[target] {
							lowLinkByNode[node] = min(lowLinkByNode[node], targetIndex)
						}
					} else {
						indexByNode[target] = nextIndex
						lowLinkByNode[target] = nextIndex
						nextIndex += 1
						stack.append(target)
						isOnStack[target] = true
						path.append((node: target, nextArrowPosition: 0))
					}
				} else {
					path.removeLast()
					if let parent = path.last?.node {
						lowLinkByNode[parent] = min(lowLinkByNode[parent], lowLinkByNode[node])
					}
					if lowLinkByNode[node] == indexByNode[node] {
						var poppedNode: Int?
						repeat {
							poppedNode = stack.popLast()
							if let poppedNode {
								isOnStack[poppedNode] = false
								componentByNode[poppedNode] = componentCount
							}
						} while poppedNode != nil && poppedNode != node
						componentCount += 1
					}
				}
			}
		}
		return componentByNode
	}

	/// Whether a declaration of `declaredProperty` provides a form an `onlyIfAvailable` alias of `fulfillingProperty`
	/// reads (see `Property.formsReadByOnlyIfAvailableReceive`), so the alias is bound from it.
	nonisolated static func provides(_ declaredProperty: Property, aFormReadBy fulfillingProperty: Property) -> Bool {
		let providedForms = CycleParameter.forms(providedBy: declaredProperty)
		return fulfillingProperty.formsReadByOnlyIfAvailableReceive.contains(where: providedForms.contains)
	}

	/// The properties `child`, at `index` in `orderedPropertiesToGenerate`, receives
	/// `onlyIfAvailable` but must treat as unavailable: those this scope's ancestors
	/// do not generate before this scope (`propertiesNotGeneratedBefore`) and those of
	/// the siblings generated after it. All are unwrapped, so they match a receive of
	/// `x: X?`.
	nonisolated private static func propertiesGeneratedLater(
		thanChildAt index: Int,
		receivedOnlyIfAvailableBy child: ScopeGenerator,
		propertiesNotGeneratedBefore: Set<Property>,
		orderedIndexByUnwrappedProperty: [Property: Int],
	) -> Set<Property> {
		child.onlyIfAvailableUnwrappedReceivedProperties.filter { property in
			if propertiesNotGeneratedBefore.contains(property) {
				true
			} else if let orderedIndex = orderedIndexByUnwrappedProperty[property] {
				orderedIndex > index
			} else {
				false
			}
		}
	}

	/// A child in `orderedPropertiesToGenerate`, with what it is generated with.
	struct OrderedChild {
		let generator: ScopeGenerator
		/// The child's index in `propertiesToGenerate`, which tells it apart from its siblings: two children of one scope can
		/// hold one generator (a construction memo can hand a place a generator a sibling holds).
		let index: Int
		/// The child's `unavailableProperties`, given the properties this scope generates before it.
		let unavailableProperties: Set<Property>
		/// The `propertiesGeneratedLater` to generate the child with (see `generateCode`).
		let propertiesGeneratedLater: Set<Property>
	}

	/// Whether an alias – `onlyIfAvailable` or not, bound from `fulfillingProperty` – is bound to `nil`: an
	/// `onlyIfAvailable` alias is when its fulfilling property is among `unavailableProperties`. Asked of an alias's
	/// scope data alone, which each caller has matched.
	static func aliasIsBoundToNil(onlyIfAvailable: Bool, fulfillingProperty: Property, unavailableProperties: Set<Property>) -> Bool {
		onlyIfAvailable && unavailableProperties.contains(fulfillingProperty)
	}

	/// The first receive of each of `labels` – labels the body of the builder function of the scope that builds
	/// `builtType` for `builtProperty`, the declaration `builtDeclaration`, receives from the scopes enclosing it, each with
	/// a value that is returned beside it (for a cycle parameter, its label's declaration between the function and one of
	/// its cycle-closing scopes) – in the
	/// order a walk of the body meets them: the type's own dependencies, `ownDependencies`, then each of `children`'s
	/// trees, depth first, each scope's dependencies (and a cycle-closing scope's parameters, which it receives for the
	/// function it refers to, where that function's body first receives them) before its children's, all in declaration
	/// order. The order depends only on where the labels are received, never on how they or their types are named, so
	/// renaming a graph never reorders a function's parameters. Every label the body receives is met: a receive comes
	/// from a dependency of a type the walk visits, an alias among the dependencies of the type declaring it, which the
	/// walk visits first, or a cycle-closing scope's parameter.
	private static func inOrderTheBodyFirstReceives<Value>(
		ofLabels labels: [String: Value],
		builtProperty: Property,
		builtDeclaration: BuiltDeclaration,
		builtType: TypeDescription,
		ownDependencies: [Dependency],
		children: [some CycleParameterSearchNode],
	) -> [(label: String, receiver: CycleParameter.Receiver, value: Value)] {
		var unmetLabels = labels
		var firstReceives = [(label: String, receiver: CycleParameter.Receiver, value: Value)]()
		// The types the walk visits, each with the index of the type it is built inside, so that a receiver's chain is
		// spelled only for the receives the walk meets first.
		var visitedTypes: [(type: TypeDescription, parentIndex: Int?)] = [(builtType, nil)]
		/// The types from `builtType` to the one at `index` in `visitedTypes`, both included.
		func chain(endingAt index: Int) -> [TypeDescription] {
			var chain = [TypeDescription]()
			var nextIndex: Int? = index
			while let index = nextIndex {
				chain.append(visitedTypes[index].type)
				nextIndex = visitedTypes[index].parentIndex
			}
			return chain.reversed()
		}
		func meet(_ label: String, receiver: @autoclosure () -> CycleParameter.Receiver) {
			if let value = unmetLabels.removeValue(forKey: label) {
				firstReceives.append((label, receiver(), value))
			}
		}
		/// Meets the receives among `dependencies`, those of the type at `index` in `visitedTypes`.
		func meet(_ dependencies: [Dependency], ofTypeAt index: Int) {
			for (property, dependency) in receivesFromAbove(ofOwnDependencies: dependencies) {
				meet(property.label, receiver: .init(property: property, declarationLocation: dependency.declarationLocation, chain: chain(endingAt: index)))
			}
		}
		meet(ownDependencies, ofTypeAt: 0)
		// The scope visited next is the last one on the stack, so the first child goes last. Each is visited with the index
		// of the type it is built inside.
		var generatorsToVisit = children.reversed().map { (generator: $0, parentIndex: 0) }
		// A generator places share (`construction-memo.md`) is one subtree, which meets the same labels wherever the walk
		// reaches it: the labels it left unmet the first time stay unmet beneath it. So the walk visits each once, or it
		// would visit a loop of builders once per path to each member. The set is this walk's and dies with it.
		var visitedGenerators = Set<ObjectIdentifier>()
		while !unmetLabels.isEmpty, let (generator, parentIndex) = generatorsToVisit.popLast() {
			guard visitedGenerators.insert(generator.searchIdentity).inserted else { continue }
			// An alias is among the dependencies of the type that declares it, which the walk met first.
			var index = parentIndex
			if let builtInstantiable = generator.searchBuiltInstantiable {
				visitedTypes.append((builtInstantiable.concreteInstantiable, parentIndex))
				index = visitedTypes.count - 1
				meet(builtInstantiable.dependencies, ofTypeAt: index)
			}
			// A cycle-closing scope receives the parameters of the function it refers to, where that function's body does.
			for parameter in generator.searchCycleParameters where generator.searchClosesPropertyCycle {
				// This function's own parameter, whose receive this walk met where the scope was given the parameter: a chain
				// through the scope would grow with each pass that finds the parameters, which then never settle. A scope
				// closes on this function when it repeats its declaration, in either form: a lazily instantiated scope repeats a
				// constant declaration of its label and instance type, and a constant scope a lazily instantiated one, while
				// their properties differ. A scope of this function's property that closes on a function built for another
				// concrete type keeps the receiver it was given too; a chain through it would change only diagnostic text.
				meet(parameter.property.label, receiver: generator.searchProperty == builtProperty || generator.searchClosedOnDeclaration == builtDeclaration
					? parameter.receiver
					: .init(property: parameter.receiver.property, declarationLocation: parameter.receiver.declarationLocation, chain: chain(endingAt: parentIndex) + parameter.receiver.chain))
			}
			generatorsToVisit.append(contentsOf: generator.searchChildren.reversed().map { (generator: $0, parentIndex: index) })
		}
		return firstReceives
	}

	// D1 lane hook (lane B): the mock lowering names a level's builder functions apart from the enclosing functions its
	// cycle-closing nodes refer to, as the mock emitter does (`generateMockBodyBindings`).
	/// The name of the builder function of each of `generators`, one level of a mock's tree whose property nodes are bound
	/// as `bindingNames` says, where `builderFunctionNames(for:enclosingFunctionNames:)` renames it, else `nil`; or `nil`
	/// where no property node of the level takes part in a cycle, as the emitter skips such a level. A site of a hole held in
	/// a wrapper is named among them after the property nodes, as the emitter names it. `enclosingFunctionNames` is asked
	/// only for a level that takes part in a cycle.
	nonisolated static func mockLoweringBuilderFunctionNames(
		of generators: [ScopeGenerator],
		boundAs bindingNames: [String?],
		enclosingFunctionNames: () -> [BuiltDeclaration: String],
	) -> [String?]? {
		// A level renames a function only where a node on it closes a cycle or is closed on, which nearly no level has.
		guard generators.contains(where: { !$0.cycleClosedOnDeclarations.isEmpty || $0.isReferencedByCycleClosingScope }) else { return nil }
		var candidates = [BuilderFunctionCandidate]()
		var generatorIndices = [Int]()
		for (index, generator) in generators.enumerated() {
			guard case let .property(_, property, _, _, isPropertyCycle, _) = generator.scopeData, let declaration = generator.declaration else { continue }
			let bindingName = index < bindingNames.count ? bindingNames[index] : nil
			candidates.append(BuilderFunctionCandidate(
				property: property,
				declaration: declaration,
				name: bindingName.flatMap { $0 == property.label ? nil : functionName(toBuildPropertyNamed: $0) },
				declaresFunction: !isPropertyCycle,
				cycleClosedOnDeclarations: generator.cycleClosedOnDeclarations,
				isReferencedByCycleClosingScope: generator.isReferencedByCycleClosingScope,
				referencedFillNames: Set(generator.referencedFillNamesByKey.values),
			))
			generatorIndices.append(index)
		}
		// A site of a hole held in a wrapper declares the function the wrapper is built around, named after the level's
		// properties' functions, as the emitter's `holeSitesBuildingWrappers` are.
		for (index, generator) in generators.enumerated() {
			guard case let .hole(property, _, site) = generator.scopeData, site != nil, !property.propertyType.isConstant else { continue }
			candidates.append(BuilderFunctionCandidate(
				property: property,
				declaration: BuiltDeclaration(property: property, concreteType: property.typeDescription.asInstantiatedType),
				name: generator.holeWrapperFunctionName,
				declaresFunction: true,
				cycleClosedOnDeclarations: [],
				isReferencedByCycleClosingScope: false,
				referencedFillNames: [],
			))
			generatorIndices.append(index)
		}
		guard candidates.contains(where: { !$0.cycleClosedOnDeclarations.isEmpty || $0.isReferencedByCycleClosingScope }) else { return nil }
		var names = [String?](repeating: nil, count: generators.count)
		for (candidateIndex, builderFunctionNames) in builderFunctionNames(for: candidates, enclosingFunctionNames: enclosingFunctionNames()).enumerated() {
			names[generatorIndices[candidateIndex]] = builderFunctionNames.functionName
		}
		return names
	}

	/// What a body asks of one child's code: the child's generator, which is an actor of its own, and the context the body
	/// decided for it before awaiting any child's code. A child's context never depends on another child's code.
	private struct ChildCodeRequest: Sendable {
		/// The child's position among the body's ordered children.
		let index: Int
		let generator: ScopeGenerator
		let unavailableProperties: Set<Property>
		let propertiesGeneratedLater: Set<Property>
		let builderFunctionNames: BuilderFunctionNames
	}

	/// The code of one of a body's children, under the child's position among the body's ordered children. Each child's
	/// task returns its code with its own position, so the body writes each code at the child it is for, whatever order
	/// the tasks finish in. A struct, never a tuple (`taskGroupTupleElement` in `.claude/rules/source-rules.md`).
	private struct ChildCode: Sendable {
		/// The child's position among the body's ordered children (`ChildCodeRequest.index`).
		let index: Int
		let code: GeneratedCode
	}

	/// The code of each of `requests`, in their order, each on a task of its own (`appendConcurrentChildCode`).
	private static func concurrentChildCode(
		of requests: [ChildCodeRequest],
		codeGeneration: CodeGeneration,
		leadingWhitespace: String,
		fillPlaceBindings: FillPlaceBindings,
	) async throws -> [ChildCode] {
		guard requests.count > 1 else {
			var childCodes = [ChildCode]()
			for request in requests {
				try await childCodes.append(ChildCode(
					index: request.index,
					code: request.generator.generateCode(
						codeGeneration: codeGeneration,
						unavailableProperties: request.unavailableProperties,
						propertiesGeneratedLater: request.propertiesGeneratedLater,
						builderFunctionNames: request.builderFunctionNames,
						leadingWhitespace: leadingWhitespace,
						fillPlaceBindings: fillPlaceBindings,
					),
				))
			}
			return childCodes
		}
		ConcurrentChildCode.record(childCount: requests.count)
		let maximumChildrenAtOnce = ConcurrentChildCode.maximumChildrenAtOnce
		let childCodesInFinishingOrder = try await withThrowingTaskGroup(
			of: ChildCode.self,
			returning: [ChildCode].self,
		) { taskGroup in
			var childCodes = [ChildCode]()
			childCodes.reserveCapacity(requests.count)
			for (position, request) in requests.enumerated() {
				// A child that waits for a task to finish holds no frame, so the children planned at once never hold more memory
				// than `maximumChildrenAtOnce` plans do.
				if position >= maximumChildrenAtOnce, let childCode = try await taskGroup.next() {
					childCodes.append(childCode)
				}
				taskGroup.addTask {
					// The child's own body plans its children one after another: planning every body's children at once
					// costs more processor time than it saves.
					let code = try await ConcurrentChildCode.$plansChildrenAtOnce.withValue(false) {
						try await request.generator.generateCode(
							codeGeneration: codeGeneration,
							unavailableProperties: request.unavailableProperties,
							propertiesGeneratedLater: request.propertiesGeneratedLater,
							builderFunctionNames: request.builderFunctionNames,
							leadingWhitespace: leadingWhitespace,
							fillPlaceBindings: fillPlaceBindings,
						)
					}
					if let ordering = ConcurrentChildCode.ordering {
						await ordering.waitForTurn(ofChildAt: position, childCount: requests.count)
					}
					return ChildCode(index: request.index, code: code)
				}
			}
			for try await childCode in taskGroup {
				childCodes.append(childCode)
			}
			return childCodes
		}
		// The tasks finish in any order: each child's code is put back at its own position.
		return childCodesInFinishingOrder.sorted { $0.index < $1.index }
	}

	/// What a body decides of its children before it awaits their code, and what it has written of them since: the
	/// statements of the children it does not inline, and the bodies of the fills it does.
	private struct BodyChildren {
		/// The children in the order the body generates them.
		let orderedChildren: [OrderedChild]
		/// The builder function names of each child, in that order, where they are not the children's own; `nil` where
		/// every child keeps its own.
		let childBuilderFunctionNames: [BuilderFunctionNames?]?
		/// Per loop of builders: the rebinding of each member the body declares, wrapping the function this body names.
		let loopMemberDeclarationsByLoop: [Int: [Property: LoopRebinding]]
		/// The `_received` function of each member, by its index among `orderedChildren`, that takes cycle parameters.
		let receivedFunctionNameByIndex: [Int: String]
		/// Per loop: the places binding its members' payloads (a boxed loop's run structs, then its box), which the body writes
		/// before the member at the index that follows, and the name of a boxed loop's box.
		let valuesBindingPlacesByLoop: [Int: [GeneratedCode]]
		let valuesBindingMemberIndexByLoop: [Int: Int]
		let loopLevelsNameByLoop: [Int: String]
		/// The fills an override closure of the call is handed a function over.
		let overrideFillKeys: Set<String>
		/// The fills a level function's member hands each field of its payload they read, rather than the payload.
		let fillsTakingPayloadFields: Set<String>
		/// What each fill nested by type takes beside its case's payload.
		let fillParametersByKey: [String: [SeamSignature.Hole.Field]]
		/// What each fill and each dispatcher takes.
		let parametersByKey: [String: [SeamSignature.Hole.Field]]
		/// What the root dispatcher passes of each value it reads from this scope, by the parameter a target takes for it,
		/// and of each memo.
		let callerArgumentByParameter: [Property: ArgumentSource]
		let callerMemoArgumentByMemo: [Property: ArgumentSource]
		/// The dispatchers of a seam's caller; empty for a public mock's caller, which declares level functions instead.
		let callDispatchers: [FillDispatcher]
		/// Which fills a dispatcher may hold in its case.
		let fillInlining: FillInlining
		/// The children's statements so far, in order, but for the fills a dispatcher holds.
		var generatedProperties = [GeneratedCode]()
		/// The bodies of the fills a dispatcher holds, by fill.
		var inlinedFills = [String: FillDispatcher.InlinedFill]()
		/// The keys of `inlinedFills` whose tree reads a value neither its case's payload nor its parameters hand it: a
		/// declaration around the call, which the dispatcher holding the fill captures.
		var inlinedFillKeysReadingCallersDeclarations = Set<String>()
		/// The keys of the fills that are root functions (`fillRootFunction(of:code:in:leadingMemberWhitespace:)`).
		var rootFunctionFillKeys = Set<String>()
		/// What the call's fills and dispatchers write that its record names.
		var seamCallBody = SeamCallBody()
	}

	/// What a seam call's fills and dispatchers write that the call's record names (`seamCallRecord`). Empty for any other
	/// scope.
	struct SeamCallBody {
		/// The fills and dispatchers the call's code keeps in place, in the order it declares them: each fill that is neither a
		/// root function nor held by a dispatcher, and each dispatcher that is not a root function.
		var keptFunctionNames = [String]()
		/// Whether a kept fill reads what no record of the call lists, which the code around the call declares: a member of
		/// the struct of the seam whose tree makes the call, which a site inside the fill reads or a call inside it passes up,
		/// or a function of an enclosing call, which a call inside it re-enters.
		var readsWhatNoRecordLists = false
		/// The forms of what the call's fills receive that some fill receiving them finds available: on no route of its tree
		/// is the form unavailable to every scope that receives it.
		var formsAvailableToFills = Set<Property>()
		/// The forms of what the call receives that the scope around it generates after the call, which the call's code hands
		/// every fill as `nil`.
		var formsGeneratedLater = Set<Property>()
	}

	/// A body's statements, and what its seam call's fills and dispatchers write that the call's record names.
	struct BodyStatements {
		let statements: [GeneratedCode]
		let seamCallBody: SeamCallBody
	}

	/// The keys of `dispatchers`, a seam call's, whose text captures nothing of the code around the call, so the root may
	/// declare them once for every call: each that hands no target the caller's declaration (`FillCallerReads`; those are
	/// `capturingKeys`), and whose every case is handed to a fill `inlinedFills` holds, a fill that is a root function
	/// itself (`rootFunctionFillKeys`), such a dispatcher of the call, or a function of an enclosing call, which it calls by
	/// name (and which the root declares beside it or keeps it in place), with no struct of an enclosing call's level to
	/// hand on. `ownFillKeys` are the keys of the call's fills.
	///
	/// `inlinedFills` counts only where `inlinedFillKeysReadingCallersDeclarations` does not hold the key, and `ownFillKeys`
	/// is asked only where some dispatcher may still capture nothing.
	nonisolated private static func rootFunctionDispatcherKeys(of dispatchers: [FillDispatcher], inlinedFills: [String: FillDispatcher.InlinedFill], inlinedFillKeysReadingCallersDeclarations: Set<String>, rootFunctionFillKeys: Set<String>, ownFillKeys: () -> Set<String>, capturingCallerDeclarations capturingKeys: Set<String>) -> Set<String> {
		var keys = Set(dispatchers.filter { !$0.takesPassUp && $0.carriedInnerScopes.isEmpty && !capturingKeys.contains($0.key) }.map(\.key))
		guard !keys.isEmpty else { return keys }
		let ownKeys = ownFillKeys().union(dispatchers.map(\.key))
		var changed = true
		while changed {
			changed = false
			for dispatcher in dispatchers where keys.contains(dispatcher.key) {
				let capturesNothing = dispatcher.cases.allSatisfy { dispatcherCase in
					guard let target = dispatcherCase.target else { return false }
					let isInlinedFillReadingNoCallersDeclaration = inlinedFills[target.key] != nil && !inlinedFillKeysReadingCallersDeclarations.contains(target.key)
					return target.reusedCarriedInnerScopes.isEmpty && (isInlinedFillReadingNoCallersDeclaration || rootFunctionFillKeys.contains(target.key) || keys.contains(target.key) || !ownKeys.contains(target.key))
				}
				if !capturesNothing {
					keys.remove(dispatcher.key)
					changed = true
				}
			}
		}
		return keys
	}

	/// `formsReadWhereAvailable` of a scope that receives `receivedProperties`, whose own dependencies received only if
	/// available are `onlyIfAvailableDependencies`, which finds `unavailableOptionalProperties` unavailable, and which builds
	/// `children`.
	nonisolated private static func formsReadWhereAvailable(
		receivedProperties: Set<Property>,
		onlyIfAvailableDependencies: [OnlyIfAvailableDependency],
		unavailableOptionalProperties: Set<Property>,
		children: [ScopeGenerator],
	) -> Set<Property> {
		var forms = Set<Property>()
		var work = children.count
		for child in children {
			forms.formUnion(child.formsReadWhereAvailable)
			work += child.formsReadWhereAvailable.count
		}
		for form in receivedProperties where form.typeDescription.isOptional && !forms.contains(form) {
			work += children.count
			if !children.contains(where: { $0.receivedProperties.contains(form) }) || onlyIfAvailableDependencies.contains(where: { $0.unavailableProperties.contains(form) }) {
				forms.insert(form)
			}
		}
		GenerationWork.record(work, by: .readingFormsWhereAvailable)
		return forms.intersection(receivedProperties).subtracting(unavailableOptionalProperties)
	}

	/// The keys of the fills of `body`'s call that read in the call's code: each the code keeps, which is neither a root
	/// function nor inlined into a dispatcher, and each a dispatcher the code keeps reaches, through the dispatchers its
	/// cases lead to.
	nonisolated private static func fillKeysReadInCode(of body: BodyChildren, rootFunctionDispatcherKeys: Set<String>) -> Set<String> {
		var keys = Set(body.orderedChildren.compactMap(\.generator.fillKey)).subtracting(body.rootFunctionFillKeys).subtracting(body.inlinedFills.keys)
		let dispatchersByKey = Dictionary(body.callDispatchers.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		var work = body.callDispatchers.filter { !rootFunctionDispatcherKeys.contains($0.key) }
		var visitedKeys = Set(work.map(\.key))
		while let dispatcher = work.popLast() {
			for target in dispatcher.cases.compactMap(\.target) {
				keys.insert(target.key)
				if let next = dispatchersByKey[target.key], visitedKeys.insert(next.key).inserted {
					work.append(next)
				}
			}
		}
		return keys
	}

	/// The body of `fill`, whose function is `code` indented by `leadingMemberWhitespace`, as the dispatcher case that calls
	/// it holds it: the function's body under the names the case binds. `nil` for a fill whose scope parameter is named
	/// apart, because its place carries a field or its tree reads a value labeled `scope`, which the dispatcher's own
	/// parameter would hide: it keeps its function.
	private static func inlinedFill(of fill: ScopeGenerator, code: String, leadingMemberWhitespace: String) -> FillDispatcher.InlinedFill? {
		FillDispatcher.InlinedFill(hole: fill.fillHole, carrierUse: fill.fillCarrierUse, builtProperty: fill.propertiesToGenerate.first?.property, code: code, leadingMemberWhitespace: leadingMemberWhitespace)
	}

	/// `code` with each line indented once more.
	private static func indented(_ code: String) -> String {
		GeneratedCodeText.indentingLines(of: code, by: standardIndent)
	}

	/// The arguments a builder function of a type whose `@Forwarded` properties are `forwardedProperties`, in their order,
	/// is passed from `forwardedValue`: the value itself for one property, and its elements by label for several.
	private static func forwardedArguments(of forwardedProperties: [Property], spreading forwardedValue: String) -> [String] {
		let isOnly = forwardedProperties.count == 1
		return forwardedProperties.map {
			CallArgument(label: $0.label, source: .forwardedSpread(label: $0.label, isOnly: isOnly, spreadName: forwardedValue)).spelled
		}
	}

	/// The declaration of the instantiator `property`, which hands its wrapper the function named `functionName`, called
	/// with `forwardedArguments`, of a type declared through an extension where `isExtension` is set, erased where
	/// `isErased` is set, and read through `inlinePlaceBuilder` where it is set
	/// (`instantiatorDeclaration(handing:forwardedArguments:inlinePlaceBuilder:)`). Where `rename` is set, the declaration is
	/// of that rename of `property`, a member of a loop of builders, with its type annotated: the rename's rebinding, bound to
	/// the wrapper made again of the member's function (`LoopRebinding`).
	static func instantiatorDeclaration(of property: Property, isExtension: Bool, isErased: Bool, handing functionName: String, forwardedArguments: String, onOneLine: Bool = false, declaringRename rename: Property? = nil, inlinePlaceBuilder: FillPlaceBindings.HoleBuilder? = nil) -> String {
		// A type constructed by annotation spells its generic arguments only in the declaration.
		let unwrappedTypeDescription = property
			.typeDescription
			.unwrapped
			.spelledForConstruction
		let expression = instantiatorExpression(of: property, spelledForConstruction: unwrappedTypeDescription, isErased: isErased, handing: functionName, forwardedArguments: forwardedArguments, onOneLine: onOneLine)
		guard let rename else {
			let propertyDeclaration = BindingDeclaration(
				property: property,
				rule: .instantiator(isExtension: isExtension, constructionSpellsPropertyType: property.typeDescription.asSource == unwrappedTypeDescription),
			)
			guard let inlinePlaceBuilder else { return "\(propertyDeclaration.spelled) = \(expression)" }
			return "\(propertyDeclaration.spelled) = \(inlinePlaceBuilder.inlinePlaceValue(construction: expression, overrideExpression: nil, wrappingBuilderIn: unwrappedTypeDescription))"
		}
		return "let \(rename.asSource) = \(expression)"
	}

	/// The wrapper `instantiatorDeclaration(of:isExtension:isErased:handing:forwardedArguments:onOneLine:declaringRename:inlinePlaceBuilder:)`
	/// declares: around the function itself where it is handed nothing and erases nothing, and otherwise around a closure
	/// that calls it, on one line where `onOneLine` holds.
	///
	/// `unwrappedTypeDescription` is the property's unwrapped type as a construction spells it (`spelledForConstruction`),
	/// which the caller spells already.
	private static func instantiatorExpression(of property: Property, spelledForConstruction unwrappedTypeDescription: String, isErased erasedToConcreteExistential: Bool, handing functionName: String, forwardedArguments: String, onOneLine: Bool) -> String {
		guard !forwardedArguments.isEmpty || erasedToConcreteExistential else { return "\(unwrappedTypeDescription)(\(functionName))" }
		let call: Expression = .call(function: functionName, arguments: forwardedArguments)
		let closureBody = erasedToConcreteExistential ? Expression.erasure(call, as: property.typeDescription.unwrapped.asInstantiatedType).spelled : call.spelled
		return wrapperClosure(of: unwrappedTypeDescription, calling: closureBody, onOneLine: onOneLine)
	}

	/// `wrapperType` built around a closure whose one statement is `body`: on one line where `onOneLine` holds, else with
	/// `body` on a line of its own.
	static func wrapperClosure(of wrapperType: String, calling body: String, onOneLine: Bool) -> String {
		if onOneLine {
			"\(wrapperType) { \(body) }"
		} else {
			"""
			\(wrapperType) {
			\(standardIndent)\(body)
			}
			"""
		}
	}

	/// How a member of a loop of builders is wrapped again inside the functions of the members whose trees receive it: its
	/// declaration, and, where the declaration hands the member's own builder function, the cycle-closing place the type key
	/// reads of it. A rebinding is a closer on the function a statement of the loop's body declares, rather than one an
	/// enclosing scope declares (`TypeKeyLayout.read(_:)` resolves it as Swift does).
	struct LoopRebinding: Hashable {
		/// The rebinding, unindented.
		let declaration: String
		/// What the type key reads of the rebinding, or `nil` where it hands a `__safeDI_<label>_received` function, which the
		/// type key does not lay out.
		let closer: Closer?

		struct Closer: Hashable {
			let property: Property
			let isErased: Bool
			let isExtension: Bool
			let functionName: String
			let forwardedProperties: [Property]
			/// The rename of the member `property` the rebinding declares, or `nil` where it declares the member itself.
			var rebindsRenameAs: Property?

			/// This closer, declaring `rename` of its member.
			func rebinding(renameAs rename: Property) -> Closer {
				var closer = self
				closer.rebindsRenameAs = rename
				return closer
			}
		}

		/// The place the type key reads, where it lays the rebinding out.
		var record: PlaceRecord? {
			closer.map { closer in
				.closer(ClosingPlaceRecord(
					property: closer.property,
					isErased: closer.isErased,
					isExtension: closer.isExtension,
					closedOnFunctionName: closer.functionName,
					forwardedProperties: closer.forwardedProperties,
					cycleArguments: [],
					rebindsLoopMember: true,
					rebindsRenameAs: closer.rebindsRenameAs,
				))
			}
		}
	}

	private static func functionName(toBuild property: Property) -> String {
		functionName(toBuildPropertyNamed: property.label)
	}

	/// The name of the builder function for a property bound as `name`, which in a mock is the
	/// property's sibling-disambiguated label.
	static func functionName(toBuildPropertyNamed name: String) -> String {
		"\(ReservedName.builderFunctionNamePrefix)\(name)".spelledAsJoinedIdentifier
	}

	/// A declaration a builder function builds: its property, and the concrete type the scope declaring it builds. A
	/// cycle repeats a declaration only when both are the same (see `closedOnDeclaration`), so two declarations of one
	/// property that `fulfilledByType:` resolves to different types are two functions, and the nearer of the two can
	/// hide the farther's name from a cycle-closing scope beneath both (see `builderFunctionNames`).
	struct BuiltDeclaration: Hashable, Sendable {
		let property: Property
		let concreteType: TypeDescription
	}

	/// The names generated code refers to builder functions by, where they differ from `functionName(toBuild:)`.
	private struct BuilderFunctionNames: Hashable {
		/// The name of the scope's own builder function, or `nil` when it has the name it would have
		/// without renaming: `functionName(toBuild:)`, or in a mock its sibling-disambiguated name.
		var functionName: String?
		/// The names of the builder functions of enclosing scopes that a cycle-closing scope in the
		/// scope's subtree refers to, keyed by the declaration each builds, for those not named `functionName(toBuild:)`.
		var enclosingFunctionNames = [BuiltDeclaration: String]()
		/// For a fill, whether its function is `@Sendable` (see `buildsInSendableFunction(ofFill:)`).
		var fillIsSendable = false
		/// For a fill an override closure of its call is handed a function over (`publicMockOverrideBuilders`), whether its
		/// function takes each field of its case's payload it reads by itself, never the payload, which no other module can make.
		var fillTakesPayloadFields = false
		/// For a fill of a seam call that keeps its function and reads nothing of the code around the call but what it is handed
		/// (`ScopeGenerator.sharesFillBody(handedParameterFields:)`), whether its function calls a function of what it binds,
		/// named after that function's text, which the root declares once for every fill that writes the same text.
		var fillSharesBody = false
		/// For a member of a loop of builders, the declarations with which the members of its loop are wrapped again, by
		/// their property: its builder function rebinds those its tree receives, and its `__safeDI_<label>_received`
		/// function those it passes as parameters a lazy cycle needs (see `ReceivedBuilderLoops`).
		var loopMemberDeclarations = [Property: LoopRebinding]()
		/// For a member of a loop of builders whose function takes parameters a lazy cycle needs, the name of the function
		/// of no such parameters its wrappers hand, which passes them; `nil` for every other scope.
		var receivedFunctionName: String?
		/// Whether the scope is a member of a loop of builders, whose payloads its parent binds with every other member's
		/// before the loop's first member, each a place of its own (`BodyChildren.valuesBindingPlacesByLoop`): a member's
		/// function can call any other member's, which reads that member's payload. Every other scope binds its own
		/// payloads before its builder function.
		var loopBindsPayloads = false
		/// For a member of a loop its parent boxes (`boxedLoops`), the name of the box, from which its builder function
		/// first unboxes its own payloads and levels under their names; `nil` for every other scope.
		var loopLevelsName: String?
	}

	/// A child scope that one generated body holds, as builder function naming sees it.
	private struct BuilderFunctionCandidate {
		/// The property the child scope builds.
		let property: Property
		/// The declaration the child scope builds (see `ScopeGenerator.declaration`).
		let declaration: BuiltDeclaration
		/// The name of the child's builder function, unless it must be renamed, or `nil` when it is
		/// `functionName(toBuild:)`.
		let name: String?
		/// Whether the child may declare a builder function in the body: it is a property's scope
		/// that is not a cycle-closing scope. Renaming a child that declares none, such as a
		/// constant with nothing to build first, changes nothing it generates.
		let declaresFunction: Bool
		/// The child's `cycleClosedOnDeclarations`.
		let cycleClosedOnDeclarations: Set<BuiltDeclaration>
		/// The child's `isReferencedByCycleClosingScope`.
		let isReferencedByCycleClosingScope: Bool
		/// The names of the fills of enclosing calls that calls in the child's subtree refer to.
		let referencedFillNames: Set<String>
	}

	/// The builder function names to generate each of `children`, the child scopes one generated
	/// body holds, with.
	///
	/// A cycle-closing scope declares no builder function: it refers by name to the builder function
	/// of the enclosing scope with its property. Swift resolves that name to the innermost function of
	/// that name in scope, and a local function is in scope throughout the body that declares it, so a
	/// builder function declared in any body between the two must not share the name. A child that
	/// declares a function whose name a cycle-closing scope in this body refers to (from
	/// `enclosingFunctionNames`, or else `functionName(toBuild:)`) is therefore renamed
	/// `<name>_<type identifier>`, with the type it builds as sibling disambiguation names it (see
	/// `identifierSafeNames`), and underscores appended until neither another child nor a referenced
	/// function has that name. Every other child keeps its name, so a body with no such clash is
	/// generated as it was before. The names depend only on this body and the functions enclosing it.
	/// Callers skip a body that holds no scope of a cycle (see `childrenTakePartInCycle`), whose children
	/// all keep their names. A fill is named apart from the fills and builder parameters enclosing it when
	/// it is constructed (see `ScopeGeneratorUnderConstruction`), so a property's builder function is the
	/// only thing this renames.
	///
	/// - Parameter enclosingFunctionNames: The `BuilderFunctionNames.enclosingFunctionNames` of the
	///   scope whose body holds `children`.
	private static func builderFunctionNames(
		for children: [BuilderFunctionCandidate],
		enclosingFunctionNames: [BuiltDeclaration: String],
	) -> [BuilderFunctionNames] {
		let referencedFunctionNames = functionNamesReferenced(beneath: children, enclosingFunctionNames: enclosingFunctionNames)
		let childNames = children.map { $0.name ?? functionName(toBuild: $0.property) }
		let renamedIndices = children.indices.filter {
			children[$0].declaresFunction && referencedFunctionNames.contains(childNames[$0])
		}
		let renamedNames = identifierSafeNames(
			for: renamedIndices.map { index in
				let typeDescription = children[index].property.typeDescription
				return (
					label: childNames[index],
					suffixTypes: [typeDescription.asInstantiatedType.simplified, typeDescription.asInstantiatedType, typeDescription],
				)
			},
			reservedNames: referencedFunctionNames.union(childNames),
		)
		// safedi-source-rule: allow uniqueKeysWithValues — the keys are distinct indices of `children`.
		let renamedNameByIndex = Dictionary(uniqueKeysWithValues: zip(renamedIndices, renamedNames))
		return children.indices.map { index in
			let child = children[index]
			let renamedName = renamedNameByIndex[index]
			// A cycle-closing scope beneath the child refers to the functions enclosing it, and
			// to the child's own function when it is the one the cycle closes on.
			var childEnclosingFunctionNames = child.cycleClosedOnDeclarations.isEmpty ? [:] : enclosingFunctionNames
			let childFunctionName = renamedName ?? childNames[index]
			if child.isReferencedByCycleClosingScope, childFunctionName != functionName(toBuild: child.property) {
				childEnclosingFunctionNames[child.declaration] = childFunctionName
			}
			return BuilderFunctionNames(
				functionName: renamedName,
				enclosingFunctionNames: childEnclosingFunctionNames,
			)
		}
	}

	/// The names of the functions enclosing the body that holds `children` that a scope in a child's subtree refers to by
	/// name, so that no function the body declares may share them: the function each cycle-closing scope closes on, and
	/// each fill of an enclosing seam call that a call inside it passes on.
	/// - Parameter enclosingFunctionNames: The `BuilderFunctionNames.enclosingFunctionNames` of the scope whose body
	///   holds `children`.
	private static func functionNamesReferenced(
		beneath children: [BuilderFunctionCandidate],
		enclosingFunctionNames: [BuiltDeclaration: String],
	) -> Set<String> {
		var referencedDeclarations = Set<BuiltDeclaration>()
		for child in children where !child.cycleClosedOnDeclarations.isEmpty {
			referencedDeclarations.formUnion(child.cycleClosedOnDeclarations)
		}
		// A call inside a fill of its seam's call refers to the fill by name, as a cycle-closing scope refers to the
		// function it closes on, so no builder function between the two may share that name either.
		return Set(referencedDeclarations.map {
			enclosingFunctionNames[$0, default: functionName(toBuild: $0.property)]
		}).union(children.flatMap(\.referencedFillNames))
	}

	static let standardIndent = "    "

	/// The empty enum a seam's or a public mock's module generates beside the code it generates for `typeName`, named for
	/// the signature that code was generated from, which every call of that code names on the line before it
	/// (`SeamCall.guardLine(for:)`, `PublicMockCall.guardLine(for:)`), so that a call generated from another signature
	/// fails to compile there.
	static func guardEnumDeclaration(extending typeName: String, named guardTypeName: String) -> String {
		"""
		extension \(typeName) {
		\(standardIndent)public enum \(guardTypeName) {}
		}
		"""
	}

	// The `@inline(never)` functions below build a place's record, a struct of many fields, in a frame of their own:
	// inlined into `generatePropertyCode`, whose async frame every task planning a scope holds, the record's temporaries
	// grew that frame by about 5.6 KB, and the peak memory of a module of 1,200 seams by about 15 MB.

	/// The place of a scope that closes a cycle, written as `closingCode`.
	/// The place of a fill, `code`, which is hosted as its text until fills are planned (`.claude/rules/emission-decisions.md`).
	/// Never inlined, as the functions below are not, so that the place's plan takes no slot in `generatePropertyCode`'s frame.
	@inline(never)
	private static func fillPlace(_ code: GeneratedCode) -> GeneratedCode {
		.place(PlacePlan(code: code))
	}

	/// The initializer generated for `instantiable`, a root of the dependency tree, or `nil` for a root without
	/// dependencies, for which nothing is generated (`RootInitializer.init(of:argumentList:)`).
	@inline(never)
	static func rootInitializer(of instantiable: Instantiable) throws -> RootInitializer? {
		try RootInitializer(of: instantiable, argumentList: instantiable.generateArgumentList())
	}

	/// The extension `rootInitializer` declares, writing `childCode`, the code of the root's children.
	@inline(never)
	private static func rootCode(of rootInitializer: RootInitializer, writing childCode: consuming [GeneratedCode]) -> GeneratedCode {
		// The type key lays the body out again from the path key's plan, or keeps the path key's body where it cannot.
		// A root the type key leaves on the path layout still declares its root functions once, at its top.
		let hoisting = RootFunctionHoisting.hoisting(childCode, indentation: TypeKeyBody.rootStatementIndentation)
		guard let statements = TypeKeyBody.statements(ofRootBody: childCode, hoisting: hoisting) else {
			return rootInitializer.spelled(writing: BuilderFunctionGraph(body: hoisting.hoistedStatements.map(Statement.verbatim)))
		}
		return rootInitializer.spelled(writing: BuilderFunctionGraph(body: statements.map(Statement.verbatim)))
	}

	/// The wrapper a lazily instantiated `property` is declared as, which calls the builder function named `functionName`
	/// with `cycleArguments` the first time its instance is requested. The wrapper is always spelled with its generic
	/// argument, so the declaration needs no type annotation: an optional property receives the wrapper through optional
	/// promotion.
	/// `lazilyInstantiatedInstantiation(of:callingFunctionNamed:cycleArguments:erasedToConcreteExistential:)`, or, where the
	/// scope is a place of a public mock built inline inside a fill, the wrapper of the builder `mock()` takes for its hole
	/// type and family where it is passed or required (`ScopeGenerator.holeBuildersByInlinePlaceInFills`).
	@inline(never)
	private static func lazilyInstantiatedValue(
		of property: Property,
		callingFunctionNamed functionName: String,
		cycleArguments: String,
		erasedToConcreteExistential: Bool,
		inlinePlaceBuilder: FillPlaceBindings.HoleBuilder?,
	) -> String {
		let instantiation = lazilyInstantiatedInstantiation(of: property, callingFunctionNamed: functionName, cycleArguments: cycleArguments, erasedToConcreteExistential: erasedToConcreteExistential)
		guard let inlinePlaceBuilder else { return instantiation }
		return inlinePlaceBuilder.inlinePlaceValue(construction: instantiation, overrideExpression: nil, wrappingBuilderIn: property.typeDescription.unwrapped.asSource)
	}

	static func lazilyInstantiatedInstantiation(
		of property: Property,
		callingFunctionNamed functionName: String,
		cycleArguments: String,
		erasedToConcreteExistential: Bool,
		onOneLine: Bool = false,
	) -> String {
		let unwrappedTypeDescription = property
			.typeDescription
			.unwrapped
			.asSource
		guard !cycleArguments.isEmpty || erasedToConcreteExistential else { return "\(unwrappedTypeDescription)(\(functionName))" }
		let call: Expression = .call(function: functionName, arguments: cycleArguments)
		let closureBody = erasedToConcreteExistential ? Expression.erasure(call, as: property.typeDescription.asInstantiatedType).spelled : call.spelled
		return wrapperClosure(of: unwrappedTypeDescription, calling: closureBody, onOneLine: onOneLine)
	}

	private static func structDeclaration(named name: String, fields: [SeamSignature.Hole.Field], indent: String, typesDeclaredEscaping: Set<TypeDescription>, isNonisolated: Bool = false) -> String {
		let declarationPrefix = isNonisolated ? "\(indent)nonisolated public struct" : "\(indent)public struct"
		guard !fields.isEmpty else { return "\(declarationPrefix) \(name) {}" }
		let memberIndent = "\(indent)\(standardIndent)"
		let fieldDeclarations = fields.map { field in
			if field.isDeferredParameter {
				"\(memberIndent)\(field.access.spelledOnGeneratedDeclaration) var \(field.property.label.spelledAsMemberDeclarationName): \(field.property.typeDescription.asSource) { \(field.memoName).\(Dependency.lazilyInstantiatedInstancePropertyName) }"
			} else {
				"\(memberIndent)\(field.access.spelledOnGeneratedDeclaration) let \(field.property.label.spelledAsMemberDeclarationName): \(field.property.typeDescription.asSource)"
			}
		}
		let memoFields = fields.filter(\.isDeferredParameter)
		guard !memoFields.isEmpty else {
			return (["\(declarationPrefix) \(name) {"] + fieldDeclarations + ["\(indent)}"]).joined(separator: "\n")
		}
		let memoDeclarations = memoFields.compactMap { field in
			// The memo is as visible as its field, so a fill in another module binds it and reads its instance where its tree
			// reads the value.
			field.memoType.map { "\(memberIndent)\(field.access.spelledOnGeneratedDeclaration) let \(field.memoName): \($0.asSource)" }
		}
		let initializerParameters = fields.map { field in
			"\(field.property.label.spelledAsArgumentLabel): \((field.memoType ?? field.property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)).asSource)"
		}
		let initializerAssignments = fields.map { field in
			if field.isDeferredParameter {
				"\(memberIndent)\(standardIndent)\(field.memoName) = \(field.property.label)"
			} else {
				"\(memberIndent)\(standardIndent)self.\(field.property.label.spelledAsMemberReference) = \(field.property.label)"
			}
		}
		// Appended part by part, for Swift 6.2: it cannot type-check one `+` chain of these arrays in reasonable time.
		var lines = ["\(declarationPrefix) \(name) {"]
		lines += fieldDeclarations
		lines += memoDeclarations
		lines.append("")
		lines.append("\(memberIndent)init(\(initializerParameters.joined(separator: ", "))) {")
		lines += initializerAssignments
		lines.append("\(memberIndent)}")
		lines.append("\(indent)}")
		return lines.joined(separator: "\n")
	}

	/// The declarations of the scope types a seam's or a public mock's own `builders` are handed, in builder order: each own
	/// root enum, with the enums nested in it, the plain root of a hole type declared before its `@Sendable` root even where
	/// it takes no builder of its own. Each `public` declaration that names a type SafeDI reads no declaration of is marked
	/// for the file's comment (`unreadTypeComment`), by its `public` fields and, where `namesForwardedTypes`, the forwarded
	/// values its cases carry.
	static func ownScopeTypeDeclarations(
		builders: [SeamSignature.Builder],
		scopeEnums: [SeamSignature.ScopeEnum],
		holes: [SeamSignature.Hole],
		typesDeclaredEscaping: Set<TypeDescription>,
		unreadTypeComment: UnreadTypeComment?,
		namesForwardedTypes: Bool,
		declaresLevelsWithoutScope: Bool,
	) -> [String] {
		guard let ownType = builders.first?.enumKey.seamType else { return [] }
		let holesBySite = Dictionary(holes.map { ($0.site, $0) }, uniquingKeysWith: { first, _ in first })
		let calledRootsTakingValue = declaresLevelsWithoutScope ? LevelsWithoutScope.calledRootsTakingValue(amongEnumsOf: scopeEnums, filledBy: scopeEnums.filter { $0.key.seamType == ownType }) : []
		// Each level's form is computed once per hole type: the builder structs ask for the form of a level once for every case
		// that holds it.
		var levelFormsByHoleType = [SeamSignature.HoleType: LevelBuilderForms]()
		let ownEnums = scopeEnums.filter { $0.key.seamType == ownType }
		let carrierValues = SeamCarrierValues(scopeEnums: ownEnums, ofSeam: nil)
		let valuesStructs = carrierValues.declarations(fieldsByLevel: SeamCarrierValues.fieldsByLevel(of: ownEnums), typesDeclaredEscaping: typesDeclaredEscaping, indent: standardIndent)
		return valuesStructs + scopeEnums.filter { $0.rootTypeName == nil && $0.key.seamType == ownType }.map { scopeEnum in
			let key = scopeEnum.key
			// A root enum declares the enums of its family's types other than the seam's own, nested inside it; a case spells the
			// enum it holds as its kind gives it, a root or a nested enum of either family.
			let nestedEnums = scopeEnums.filter { $0.key.describedType != nil && $0.key.seamType == key.seamType && $0.key.holeType == key.holeType && $0.key.isSendable == key.isSendable }
			var namedTypes = [TypeDescription]()
			for enumCase in ([scopeEnum] + nestedEnums).flatMap(\.cases) {
				namedTypes += enumCase.values?.fields.filter { $0.access == .public }.map(\.property.typeDescription) ?? []
				switch enumCase.kind {
				case let .place(sites):
					if namesForwardedTypes, let forwardedType = sites.first.flatMap({ holesBySite[$0] })?.forwardedType {
						namedTypes.append(forwardedType)
					}
				case .nested, .inner, .fill:
					break
				}
			}
			var levelForms = levelFormsByHoleType[key.holeType] ?? LevelBuilderForms(enumsOfHoleType: scopeEnums.filter { $0.key.holeType == key.holeType })
			let declaration = scopeEnumDeclaration(of: scopeEnum, nestedEnums: nestedEnums, typesDeclaredEscaping: typesDeclaredEscaping, levelForms: &levelForms, declaresLevelsWithoutScope: declaresLevelsWithoutScope, calledRootsTakingValue: calledRootsTakingValue, carrierValues: carrierValues)
			levelFormsByHoleType[key.holeType] = levelForms
			guard let marker = unreadTypeComment?.markerLine(namedBy: namedTypes, indent: standardIndent) else { return declaration }
			return "\(marker)\n\(declaration)"
		}
	}

	/// The declaration of `scopeEnum`, nested in the seam or the public mock, a namespace no generated code builds or switches
	/// over a case of: each case's payload struct, in the order the generated code first reaches the cases, then, for a root
	/// enum nested by type, each of `nestedEnums`, then its builder struct. `public`, so its access is the seam's.
	/// - Parameters:
	///   - levelForms: The forms of the levels of every enum of the hole type of `scopeEnum`, both families', which decide
	///     the type each level's builder struct takes from the builder a person writes.
	///   - declaresLevelsWithoutScope: Whether each builder struct declares `init(__safeDI_noScope:)`, as a public mock's do:
	///     a seam's levels declare none, and the code that needs a seam's level built from one builder builds it with
	///     functions of its own (`LevelsWithoutScope`).
	///   - calledRootsTakingValue: The called mocks' root enums whose struct takes a builder that takes a value from its
	///     no-scope initializer (`LevelsWithoutScope.calledRootsTakingValue(amongEnumsOf:filledBy:)`).
	static func scopeEnumDeclaration(of scopeEnum: SeamSignature.ScopeEnum, nestedEnums: [SeamSignature.ScopeEnum] = [], typesDeclaredEscaping: Set<TypeDescription>, levelForms: inout LevelBuilderForms, declaresLevelsWithoutScope: Bool, calledRootsTakingValue: Set<SeamSignature.ScopeEnum.Key> = [], carrierValues: SeamCarrierValues = SeamCarrierValues(), indent: String = standardIndent) -> String {
		if ReservedName.seamCarrier(ofEnum: scopeEnum.type) != nil {
			// A seam's levels are carriers, declared side by side in the seam's extension: no namespace and no payload struct.
			var carriers = [String]()
			for level in [scopeEnum] + (scopeEnum.rootTypeName == nil ? nestedEnums : []) where !level.cases.isEmpty {
				carriers.append(builderStructDeclaration(of: level, levelForms: &levelForms, declaresLevelsWithoutScope: declaresLevelsWithoutScope, calledRootsTakingValue: calledRootsTakingValue, typesDeclaredEscaping: typesDeclaredEscaping, carrierValues: carrierValues, indent: indent))
			}
			return carriers.joined(separator: "\n\n")
		}
		let caseIndent = indent + standardIndent
		var payloadStructs = [String]()
		for enumCase in scopeEnum.cases {
			if let values = enumCase.values {
				payloadStructs.append(structDeclaration(named: values.typeName, fields: values.fields, indent: caseIndent, typesDeclaredEscaping: typesDeclaredEscaping, isNonisolated: true))
			} else if let memberValuesTypeName = enumCase.memberValuesTypeName {
				// A case that carries no values – every case of a `@Sendable` enum, and a call's case, which holds the called enum
				// alone – has a member that takes an empty `Sendable` struct.
				payloadStructs.append("\(caseIndent)nonisolated public struct \(memberValuesTypeName): Sendable {}")
			}
		}
		var body = payloadStructs.joined(separator: "\n\n")
		// Only the root declares the enums nested in it; a nested enum's cases spell them from the root.
		if scopeEnum.rootTypeName == nil {
			for nestedEnum in nestedEnums {
				body += (body.isEmpty ? "" : "\n\n") + scopeEnumDeclaration(of: nestedEnum, typesDeclaredEscaping: typesDeclaredEscaping, levelForms: &levelForms, declaresLevelsWithoutScope: declaresLevelsWithoutScope, calledRootsTakingValue: calledRootsTakingValue, indent: caseIndent)
			}
		}
		// A root of the plain family with no case of its own, a namespace for the enums its `@Sendable` root's cases hold,
		// declares no struct: no builder is handed one.
		if !scopeEnum.cases.isEmpty {
			body += (body.isEmpty ? "" : "\n\n") + builderStructDeclaration(of: scopeEnum, levelForms: &levelForms, declaresLevelsWithoutScope: declaresLevelsWithoutScope, calledRootsTakingValue: calledRootsTakingValue, typesDeclaredEscaping: typesDeclaredEscaping, carrierValues: carrierValues, indent: caseIndent)
		}
		return """
		\(indent)nonisolated public enum \(scopeEnum.typeName) {
		\(body)
		\(indent)}
		"""
	}

	/// The forms of the builders a person writes for the levels of one hole type's enums, each computed the first time a
	/// builder struct asks for it, since a level's form is asked for once for every case that holds the level.
	/// `DependencyTreeGenerator.builderForm(ofPlaces:)` reads of its places only the spellings of their wrappers and of the
	/// values they forward, never their order or how many share a spelling, so a level is handed one place per spelling its
	/// places have: reading every place of every level beneath, sorted, made the cost of a seam's enums grow with the
	/// square of its places.
	struct LevelBuilderForms {
		init(enumsOfHoleType: [SeamSignature.ScopeEnum]) {
			enumsByKey = Dictionary(enumsOfHoleType.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		}

		/// The form of the builder a person writes for the places at and beneath the level of `key`, in that level's family.
		mutating func form(ofLevel key: SeamSignature.ScopeEnum.Key) -> DependencyTreeGenerator.BuilderForm {
			if let form = formByKey[key] {
				return form
			} else {
				var placeBySpelling = [PlaceSpelling: Property]()
				var visitedKeys = Set<SeamSignature.ScopeEnum.Key>()
				var keysToVisit = [key]
				while let visitedKey = keysToVisit.popLast() {
					guard visitedKeys.insert(visitedKey).inserted, let scopeEnum = enumsByKey[visitedKey] else { continue }
					placeBySpelling.merge(ownPlaces(of: scopeEnum), uniquingKeysWith: { first, _ in first })
					for enumCase in scopeEnum.cases {
						switch enumCase.kind {
						case .place:
							break
						case let .nested(innerKey, _, _),
						     let .inner(innerKey, _, _),
						     let .fill(_, _, innerKey, _, _):
							keysToVisit.append(innerKey)
						}
					}
				}
				let form = DependencyTreeGenerator.builderForm(ofPlaceProperties: placeBySpelling.sorted { $0.key < $1.key }.map(\.value))
				formByKey[key] = form
				return form
			}
		}

		/// Whether the no-scope initializer of the struct of the level of `key` takes a `@Sendable` builder: where the level
		/// is of the `@Sendable` family, or its initializer hands the builder to the no-scope initializer of a struct that
		/// takes one, a struct of the `@Sendable` family or a level that hands it on so. A level of the plain family whose
		/// call's case re-enters an enclosing call's fill through a builder held in a `Sendable` wrapper returns the called
		/// seam's struct of the `@Sendable` family (`SeamScopeEnumsByType.leadsToPlace(_:reenteringFills:)`), which no builder
		/// that is not `@Sendable` can make; the enclosing call's fill is then built in a `@Sendable` function, so the root
		/// that holds the level is of the `@Sendable` family and hands its own builder down.
		mutating func takesSendableBuilder(atLevel key: SeamSignature.ScopeEnum.Key) -> Bool {
			if let levelsTakingSendableBuilder {
				return levelsTakingSendableBuilder.contains(key)
			} else {
				// The levels that hold each level, from which a level that takes a `@Sendable` builder makes its holders take one.
				var holdersByKey = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
				var takingKeys = Set<SeamSignature.ScopeEnum.Key>()
				for (holderKey, scopeEnum) in enumsByKey {
					// The structs the level's no-scope initializer makes: a call's case for a builder it fills makes the called
					// seam's struct around the fill's level, unless it carries no scope value.
					var heldKeys = [SeamSignature.ScopeEnum.Key]()
					for enumCase in scopeEnum.cases {
						switch enumCase.kind {
						case .place:
							break
						case let .fill(innerKey, _?, heldKey, _, _):
							heldKeys += [innerKey, heldKey]
						case let .nested(heldKey, _, _),
						     let .inner(heldKey, _, _),
						     let .fill(_, _, heldKey, _, _):
							heldKeys.append(heldKey)
						}
					}
					if holderKey.isSendable || heldKeys.contains(where: \.isSendable) {
						takingKeys.insert(holderKey)
					}
					for heldKey in heldKeys {
						holdersByKey[heldKey, default: []].append(holderKey)
					}
				}
				var keysToVisit = Array(takingKeys)
				while let visitedKey = keysToVisit.popLast() {
					for holderKey in holdersByKey[visitedKey, default: []] where takingKeys.insert(holderKey).inserted {
						keysToVisit.append(holderKey)
					}
				}
				levelsTakingSendableBuilder = takingKeys
				return takingKeys.contains(key)
			}
		}

		/// What `DependencyTreeGenerator.builderForm(ofPlaces:)` reads of a place: whether it is held in an instantiator, and
		/// then the wrapper's spelling and that of the value it forwards.
		private struct PlaceSpelling: Hashable, Comparable {
			init(of place: Property) {
				let isAnyInstantiator = place.propertyType.isAnyInstantiator
				self.isAnyInstantiator = isAnyInstantiator
				wrapper = isAnyInstantiator ? place.typeDescription.unwrapped.strippingEscaping.asSource : ""
				forwarded = isAnyInstantiator ? place.typeDescription.forwardedTypeOfWrapper?.strippingEscaping.asSource : nil
			}

			let isAnyInstantiator: Bool
			let wrapper: String
			let forwarded: String?

			static func < (lhs: PlaceSpelling, rhs: PlaceSpelling) -> Bool {
				(lhs.isAnyInstantiator ? 1 : 0, lhs.wrapper, lhs.forwarded ?? "") < (rhs.isAnyInstantiator ? 1 : 0, rhs.wrapper, rhs.forwarded ?? "")
			}
		}

		/// One place of each spelling among the places of `scopeEnum`'s own cases, each the property its site's path ends
		/// with, which a caller reads of another module's seam as that seam's module does.
		private mutating func ownPlaces(of scopeEnum: SeamSignature.ScopeEnum) -> [PlaceSpelling: Property] {
			if let places = ownPlacesByKey[scopeEnum.key] {
				return places
			} else {
				var places = [PlaceSpelling: Property]()
				for enumCase in scopeEnum.cases {
					switch enumCase.kind {
					case let .place(sites):
						// Every place of a case spells alike: its spelling is its property's, which one owner level fixes for every
						// place of a case of the place graph, and one case of the enum for every site it lists.
						if let place = sites.first?.path.last {
							let spelling = PlaceSpelling(of: place)
							places[spelling] = places[spelling] ?? place
						}
					case .nested, .inner, .fill:
						break
					}
				}
				ownPlacesByKey[scopeEnum.key] = places
				return places
			}
		}

		private let enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]
		private var formByKey = [SeamSignature.ScopeEnum.Key: DependencyTreeGenerator.BuilderForm]()
		private var ownPlacesByKey = [SeamSignature.ScopeEnum.Key: [PlaceSpelling: Property]]()
		private var levelsTakingSendableBuilder: Set<SeamSignature.ScopeEnum.Key>?
	}

	/// The builder struct of `scopeEnum`, `__safeDI_Builder<Built>`, or a seam's carrier, indented by `indent`: one stored
	/// function per case, its member, named as the case, which takes the struct the case's member takes
	/// (`ScopeEnum.Case.memberValuesTypeName`) and returns what the place builds – for a place held in an instantiator, the
	/// erased wrapper's `Builder` over what the place forwards, `()` for nothing, since the constrained wrappers cannot be
	/// spelled over `Built` – or the builder struct of the enum the case holds; and the memberwise initializer. A public
	/// mock's struct also declares `init(__safeDI_noScope:)` (`declaresLevelsWithoutScope`), which makes every member call one
	/// builder (`LevelsWithoutScope`). A `@Sendable` enum's struct is `Sendable`, with `@Sendable` members.
	private static func builderStructDeclaration(
		of scopeEnum: SeamSignature.ScopeEnum,
		levelForms: inout LevelBuilderForms,
		declaresLevelsWithoutScope: Bool,
		calledRootsTakingValue: Set<SeamSignature.ScopeEnum.Key>,
		typesDeclaredEscaping: Set<TypeDescription>,
		carrierValues: SeamCarrierValues,
		indent: String,
	) -> String {
		let carrierName = ReservedName.seamCarrier(ofEnum: scopeEnum.type)?.name
		let isSendable = scopeEnum.key.isSendable
		let memberIndent = indent + standardIndent
		let bodyIndent = memberIndent + standardIndent
		let sendableAttribute = isSendable ? "@Sendable " : ""
		let builtTypeName = ReservedName.builderStructGenericParameterName
		let builtType = TypeDescription.simple(name: builtTypeName, generics: [])
		var members = [(name: String, type: String, isLetChild: Bool)]()
		for enumCase in scopeEnum.cases {
			let returnType = LevelsWithoutScope.memberReturnType(of: enumCase, inSendableEnum: isSendable, built: builtType).asSource
			if carrierName != nil {
				// A carrier's member takes the values its level binds before the case's property, in field order: a deferred
				// parameter's as its memo, which a fill reads the instance of where its tree reads the value.
				let fields = enumCase.values?.fields ?? []
				let use = SeamCarrierValues.level(ofEnum: scopeEnum.type).map { carrierValues.use(ofLevel: $0, count: fields.count) }
				var parameters = use?.structType(qualifiedBy: nil).map { [$0.asSource] } ?? []
				parameters += fields[(use?.extras ?? 0..<fields.count)].map { field in
					(field.memoType ?? field.property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)).asSource
				}
				if enumCase.isLetChildOfCarrier(inSendableEnum: isSendable) {
					// A level the member hands no value, outside every loop of levels: the carrier holds the child carrier itself,
					// formed where this carrier is formed.
					members.append((enumCase.name, returnType, true))
				} else {
					members.append((enumCase.name, "\(sendableAttribute)(\(parameters.joined(separator: ", "))) -> \(returnType)", false))
				}
			} else {
				members.append((enumCase.name, "\(sendableAttribute)(\(enumCase.memberValuesTypeName ?? "")) -> \(returnType)", false))
			}
		}
		var lines = [
			"\(indent)/// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.",
			carrierName.map { "\(indent)nonisolated public final class \($0)<\(builtTypeName)>\(isSendable ? ": Sendable" : "") {" }
				?? "\(indent)nonisolated public struct \(ReservedName.builderStructTypeName)<\(builtTypeName)>\(isSendable ? ": Sendable" : "") {",
		]
		// A member is named as its case, which is a label, so it is declared as a member's name is spelled: `Type` and
		// `Protocol` in backticks. No case is named `self`, which the memberwise initializer's parameter would hide the
		// instance behind: the macro requires an initializer parameter named as each dependency, and no initializer can
		// assign a property from a parameter named `self`.
		for member in members {
			lines.append("\(memberIndent)public let \(member.name.spelledAsMemberDeclarationName): \(member.type)")
		}
		lines.append("")
		lines.append("\(memberIndent)public init(\(members.map { "\($0.name): \($0.isLetChild ? "" : "@escaping ")\($0.type)" }.joined(separator: ", "))) {")
		for member in members {
			lines.append("\(bodyIndent)self.\(member.name) = \(member.name)")
		}
		lines.append("\(memberIndent)}")
		if declaresLevelsWithoutScope {
			// Only a call of a public mock calls this initializer, in this module or in one that calls the mock, which this
			// module cannot see.
			let builderParameter = ReservedName.noScopeParameterName
			let arguments = LevelsWithoutScope.memberArgumentsWithoutScope(
				of: scopeEnum,
				levelForms: &levelForms,
				calledRootsTakingValue: calledRootsTakingValue,
				carrierValues: carrierValues,
				builder: builderParameter,
				building: { _, builder in ".init(\(ReservedName.noScopeArgumentLabel): \(builder))" },
				buildingCalledRoot: { _, takesValue, fillLevel in ".init(\(ReservedName.noScopeArgumentLabel): { \(takesValue ? "_ in " : "")\(fillLevel) })" },
			)
			lines.append("")
			lines.append("\(memberIndent)public \(carrierName == nil ? "" : "convenience ")init(\(ReservedName.noScopeArgumentLabel) \(builderParameter): @escaping \(LevelsWithoutScope.builderType(ofLevel: scopeEnum.key, levelForms: &levelForms).asSource)) {")
			lines.append("\(bodyIndent)self.init(\(arguments.joined(separator: ", ")))")
			lines.append("\(memberIndent)}")
		}
		lines.append("\(indent)}")
		return lines.joined(separator: "\n")
	}

	/// `sharedFillBodyFunction(named:parameters:bodyParameters:arguments:argumentLabels:returnType:body:inPlaceBody:isSendable:)`
	/// for a fill declared by `declaration`, its first line, whose body calls `calls` by name: the one rule the tree and node
	/// records both spell a fill's shared body by (`FilledCallRecords.Fill.rootFunctionRecord`), so the two name it alike.
	static func sharedFillBodyFunction(
		declaredBy declaration: String,
		bodyParameters: [String],
		arguments: [String],
		argumentLabels: [String]?,
		returnType: String,
		body: FillBodyLayout,
		inPlaceBody: [GeneratedCode],
		isSendable: Bool,
		calls: [String],
	) -> GeneratedCode {
		let indent = Self.standardIndent
		let prefix = Self.localFunctionPrefix(isSendable: isSendable)
		let signatureAfterName = "(\(bodyParameters.joined(separator: ", "))) -> \(returnType) {"
		// Named after the text of its tree in the path key's layout, which the type key's layout is a function of.
		let statements = GeneratedCode.lines(body.pathStatements)
		let heldNames = RootFunctionHoisting.outermostNames(in: [statements])
		let statementsText = GeneratedCode.omittingRootFunctions(statements, named: heldNames).spelled()
		var hash = SeamSignatureHash()
		hash.combine(prefix + signatureAfterName)
		// The name reads nothing an integration or a checkout spells its own way: a seam call's guard comment, a file's
		// path. The key keeps the whole text, so two bodies that differ only there are two keys of one name, each kept
		// where its call declares it.
		hash.combine(GeneratedCodeText.withoutIntegrationSpellings(statementsText))
		let bodyName = ReservedName.fillBodyFunctionName(hash: hash.hexadecimal)
		let labels = argumentLabels ?? arguments
		let argumentList = zip(labels, arguments).map { "\($0.spelledAsArgumentLabel): \($1)" }.joined(separator: ", ")
		let bodyRecord = RootFunctionRecord(
			key: RootFunctionKey(
				calledSeam: nil,
				level: bodyName,
				isSendable: isSendable,
				inlinedFillKeys: [],
				fillsTakingPayloadFields: [],
				typesDeclaredEscaping: [],
				labelsHiddenByReenteringCalls: [],
				indentation: "",
				text: prefix + signatureAfterName + "\n" + statementsText,
			),
			name: bodyName,
			declaration: .fillBody(
				FillBodyFunction(
					declaration: "\(prefix)func \(bodyName)\(signatureAfterName)",
					body: body,
					isSendable: isSendable,
					call: .text("\(indent)return \(bodyName)(\(argumentList))"),
					inPlace: .lines(inPlaceBody),
				),
				inPlaceIndentation: indent,
			),
			isSendable: isSendable,
			calls: calls,
		)
		return Self.fillFunction(declaredBy: declaration, body: [.rootFunction(bodyRecord)], isSendable: isSendable)
	}

	/// A fill's function, declared by `declaration` around `body`. A `@Sendable` fill's body is marked as a `@Sendable`
	/// function's (`GeneratedCode.sendableFunction(_:)`), so a root function its tree holds that the root declares at its top
	/// is declared `@Sendable` too, which the fill can then call (`RootFunctionHoisting`).
	static func fillFunction(declaredBy declaration: String, body: [GeneratedCode], isSendable: Bool) -> GeneratedCode {
		let statements = GeneratedCode.lines(body)
		return .lines([.text(declaration), isSendable ? .sendableFunction(statements) : statements, .text("}")])
	}

	/// A fill or dispatcher of one seam call, as the walk of which are `@Sendable` sees it.
	private struct SendableFillNode {
		let key: String
		/// The keys of the fills and dispatchers it refers to.
		let references: Set<String>
		let startsSendable: Bool
	}

	/// The fills and dispatchers among `fills`, those of one seam call, whose first function is `@Sendable`, by key, and every
	/// fill or dispatcher of an enclosing call that those functions refer to. One is `@Sendable` when a `@Sendable`-family
	/// argument of the call reaches it (`startsSendable`), a `@Sendable` function that does not enclose it refers to it or
	/// passes it to a seam that takes it `@Sendable` (`referencedFromSendableFunctions`, found beneath this call), or such a
	/// function, fill or dispatcher refers to it: one made `@Sendable` is a `@Sendable` function that refers to what it
	/// refers to. The set only grows, so it is found with a worklist; it reads this call's subtree and the settled signatures
	/// of the seams the subtree calls, and so no seam's own signature can depend on itself through it.
	private static func sendableFills(
		of fills: [SendableFillNode],
		referencedFromSendableFunctions: Set<String>,
	) -> (keys: Set<String>, referencedFillKeys: Set<String>) {
		var fillsToVisit = fills.filter { $0.startsSendable || referencedFromSendableFunctions.contains($0.key) }
		var keys = Set(fillsToVisit.map(\.key))
		var referencedFillKeys = Set<String>()
		while let fill = fillsToVisit.popLast() {
			referencedFillKeys.formUnion(fill.references)
			for referencedFill in fills where fill.references.contains(referencedFill.key) && keys.insert(referencedFill.key).inserted {
				fillsToVisit.append(referencedFill)
			}
		}
		return (keys, referencedFillKeys)
	}

	/// What a seam's narrowest tier declares before its tree's body, which the type key reads as the declarations before a
	/// root's body: each parameter, a deferred one as the memo bound under its label, then each builder under its internal
	/// name; and the names bound around the body, which no function the body declares takes.
	static func seamRootBodyDeclarations(of instantiable: Instantiable, seamRoot: SeamRoot) -> (outerDeclarations: [Property], namesInScope: Set<String>) {
		let signature = seamRoot.signature
		let autoclosureCallByLabel = seamRoot.autoclosureCallByLabel(of: instantiable)
		// A deferred parameter is read through its memo, bound under its label.
		var outerDeclarations = signature.parameters.map { parameter in
			guard case let .deferred(isSendable) = parameter.deferral, autoclosureCallByLabel[parameter.property.label] == nil else { return parameter.property }
			return Property(label: parameter.property.label, typeDescription: .simple(name: isSendable ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType, generics: [parameter.property.typeDescription]))
		}
		outerDeclarations.append(contentsOf: signature.builders.map { Property(label: $0.internalName, typeDescription: $0.parameterType) })
		return (outerDeclarations, Set(signature.parameters.map(\.internalName) + signature.builders.map(\.internalName)))
	}

	/// The code `generateSeamRootCode` writes for the seam `instantiable`, whose narrowest tier writes
	/// `narrowestTierStatements`, its tree's body laid out, and calls the seam's own initializer, passing `nil` for each of
	/// `unavailableProperties`. `typesDeclaredEscaping` and `loopLevelsTypesInTree` are those of the seam's tree.
	static func seamRootCode(
		of instantiable: Instantiable,
		seamRoot: SeamRoot,
		narrowestTierStatements: [GeneratedCode],
		unavailableProperties: Set<Property>,
		typesDeclaredEscaping: Set<TypeDescription>,
		loopLevelsTypesInTree: [String: String],
	) throws -> String {
		let signature = seamRoot.signature
		let typeName = instantiable.concreteInstantiable.asSource
		let initializerKeyword = "\(instantiable.declarationType == .classType ? "convenience " : "")init"
		let bodyIndent = "\(Self.standardIndent)\(Self.standardIndent)"
		// Every initializer carries the attributes a root's generated `init()` carries: a caller can reach any of them,
		// and each calls another.
		let attributesPrefix = instantiable.generatedInitializerAttributes.isEmpty ? "" : "\(instantiable.generatedInitializerAttributes) "
		// Every tier takes every builder, after its parameters: a hole is required. Each tier takes a builder under its own
		// label (`SeamSignature.Builder.narrowerTierLabels`). An initializer people call declares no underscored name, which
		// would keep it out of the module's symbol graph.
		func plainBuilderParameters(inTierAt tier: AccessLevel) -> [String] {
			signature.builders.map { "\($0.label(inTierAt: tier).spelledAsArgumentLabel): \($0.readableParameterType.asSource)" }
		}
		func generatedOnlyBuilderParameters(inTierAt tier: AccessLevel) -> [String] {
			signature.builders.map { builder in
				let label = builder.generatedOnlyArgumentLabel(inTierAt: tier)
				return "\(builder.internalName == label ? builder.internalName : "\(label) \(builder.internalName)"): \(builder.parameterType.asSource)"
			}
		}
		// No parameter has a default: every call writes every argument, so a hand-written call fails to compile when the
		// tree comes to take another parameter, rather than passing `nil` for it.
		func plainParameterList(of parameters: [SeamSignature.Parameter], inTierAt tier: AccessLevel) -> String {
			(parameters.map { $0.plainSpelling(amongTypesDeclaredEscaping: typesDeclaredEscaping) } + plainBuilderParameters(inTierAt: tier)).joined(separator: ", ")
		}
		func generatedOnlyParameterList(of parameters: [SeamSignature.Parameter], inTierAt tier: AccessLevel) -> String {
			(parameters.map { $0.generatedOnlySpelling(amongTypesDeclaredEscaping: typesDeclaredEscaping) } + generatedOnlyBuilderParameters(inTierAt: tier)).joined(separator: ", ")
		}
		// The narrowest tier holds each deferred parameter in a `LazilyInstantiated` under its label, which the tree reads
		// wherever it reads the label, in parameter order – except a parameter the seam's own alias of its label reads.
		let autoclosureCallByLabel = seamRoot.autoclosureCallByLabel(of: instantiable)
		let memoLines = signature.parameters.compactMap { parameter -> String? in
			guard case let .deferred(isSendable) = parameter.deferral, autoclosureCallByLabel[parameter.property.label] == nil else { return nil }
			let wrapperType = TypeDescription.simple(
				name: isSendable ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType,
				generics: [parameter.property.typeDescription],
			)
			return "\(bodyIndent)let \(parameter.property.label) = \(wrapperType.asSource)(\(parameter.internalName))"
		}
		let tierParameters = signature.tiers.map(signature.parameters(ofTierAt:))
		var initializers = [String]()
		for (index, tier) in signature.tiers.enumerated() {
			let parameters = tierParameters[index]
			let body: String
			if index == signature.tiers.count - 1 {
				let argumentList = try instantiable.generateArgumentList(
					unavailableProperties: unavailableProperties,
				)
				var bodyLines = memoLines
				if !narrowestTierStatements.isEmpty {
					bodyLines.append(GeneratedCode.lines(narrowestTierStatements).spelled())
				}
				bodyLines.append("\(bodyIndent)self.init(\(argumentList))")
				body = bodyLines.joined(separator: "\n")
			} else {
				// A wider tier passes `nil` for each parameter it omits: one whose type the tier's callers cannot
				// see, which only a parameter received only if available can be. It passes a deferred parameter it takes
				// as its autoclosure's call, which the narrower tier's autoclosure defers in turn.
				let tierParameterSet = Set(parameters.map(\.property))
				let parameterArguments = tierParameters[index + 1].map { parameter in
					let value = if !tierParameterSet.contains(parameter.property) {
						"nil"
					} else if parameter.isDeferred {
						"\(parameter.internalName)()"
					} else {
						parameter.property.label
					}
					return "\(parameter.generatedOnlyArgumentLabel): \(value)"
				}
				let narrowerTier = signature.tiers[index + 1]
				let builderArguments = signature.builders.map { "\($0.generatedOnlyArgumentLabel(inTierAt: narrowerTier)): \($0.internalName)" }
				body = "\(bodyIndent)self.init(\((parameterArguments + builderArguments).joined(separator: ", ")))"
			}
			let marker = tier == .public
				? seamRoot.unreadTypeComment?.markerLine(namedBy: parameters.map(\.property.typeDescription) + signature.holes.map(\.property.typeDescription), indent: Self.standardIndent).map { "\($0)\n" }
				: nil
			// Each initializer has the type's isolation, or the one `generatedInitializerAttributes` spells, never the seam's own
			// initializer's: it builds the tree, whose isolation the own initializer, which only stores built values, does not
			// tell. A deliberate gap against the tree built in one module, where the caller's isolation builds it.
			let declarationPrefix = "\(Self.standardIndent)\(attributesPrefix)\(tier.spelledOnGeneratedDeclaration) \(initializerKeyword)"
			// A builder the caller passes can be held by a wrapper the seam builds, such as an instantiator, and called later.
			let plainDocumentation = if signature.builders.isEmpty {
				"\(Self.standardIndent)/// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained."
			} else {
				"\(Self.standardIndent)/// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns."
			}
			// A tier that takes no argument has one initializer, `init()`, which the two would both spell and which code of
			// either kind can call, whatever the setting. Otherwise the initializer only generated code calls points code
			// people write at the plain one above it where the module generates it, and at the setting where it does not.
			let takesNoArgument = parameters.isEmpty && signature.builders.isEmpty
			let generatedOnlyDocumentation = if takesNoArgument {
				"\(Self.standardIndent)/// Code you write and code SafeDI generates can both call this initializer."
			} else if seamRoot.generatesPlainInitializers {
				"""
				\(Self.standardIndent)/// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				\(Self.standardIndent)/// From code you write, call the initializer above instead.
				"""
			} else {
				"""
				\(Self.standardIndent)/// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				\(Self.standardIndent)/// To call this type from code you write, set `\(SafeDIConfigurationVisitor.generatePlainDependencyTreeInitializersArgumentLabel): true` in this module’s `#\(SafeDIConfigurationVisitor.macroName)`.
				"""
			}
			let generatedOnlyInitializer = """
			\(generatedOnlyDocumentation)
			\(declarationPrefix)(\(generatedOnlyParameterList(of: parameters, inTierAt: tier))) {
			\(body)
			\(Self.standardIndent)}
			"""
			if seamRoot.generatesPlainInitializers, !takesNoArgument {
				// The plain initializer forwards its values, so the closures the other one holds capture its own parameters
				// and never what its caller wrote.
				// A builder that takes nothing is handed to the generated-only initializer as the levels of its builder, every member
				// of which calls it, built by functions the initializer declares (`LevelsWithoutScope`).
				var levelsWithoutScope = LevelsWithoutScope(scopeEnums: signature.scopeEnums)
				var bodyLines = levelsWithoutScope.functionDeclarations(reachedFrom: signature.builders.map(\.enumKey), indent: bodyIndent)
				let forwardedArguments = parameters.map { "\($0.generatedOnlyArgumentLabel): \($0.property.label)" }
					+ signature.builders.map { builder in
						"\(builder.generatedOnlyArgumentLabel(inTierAt: tier)): \(levelsWithoutScope.call(ofLevel: builder.enumKey, handing: builder.label(inTierAt: tier)))"
					}
				bodyLines.append("\(bodyIndent)self.init(\(forwardedArguments.joined(separator: ", ")))")
				initializers.append("""
				\(marker ?? "")\(plainDocumentation)
				\(declarationPrefix)(\(plainParameterList(of: parameters, inTierAt: tier))) {
				\(bodyLines.joined(separator: "\n"))
				\(Self.standardIndent)}
				""")
				initializers.append(generatedOnlyInitializer)
			} else {
				initializers.append((marker ?? "") + generatedOnlyInitializer)
			}
		}
		// The scope types of the seam's builders before the initializers that build them. A case's forwarded value is as
		// visible as the enum, which is spelled `public` but is no wider than the seam.
		let scopeTypes = Self.ownScopeTypeDeclarations(
			builders: signature.builders,
			scopeEnums: signature.scopeEnums,
			holes: signature.holes,
			typesDeclaredEscaping: typesDeclaredEscaping,
			unreadTypeComment: seamRoot.unreadTypeComment,
			namesForwardedTypes: signature.tiers.first == .public,
			declaresLevelsWithoutScope: false,
		)
		// The class each of the tree's boxes is, after the initializers, in the order of their names (`boxedLoops`).
		var members = scopeTypes + initializers
		for (_, declaration) in loopLevelsTypesInTree.sorted(by: { $0.key < $1.key }) {
			members.append(declaration)
		}
		return """
		extension \(typeName) {
		\(members.joined(separator: "\n\n"))
		}

		\(Self.guardEnumDeclaration(extending: typeName, named: signature.guardTypeName))
		"""
	}

	/// The `let` that binds an alias's `property` to `fulfillingExpression`, a value of
	/// `fulfillingTypeDescription`. When `erasedToConcreteExistential` is set, the fulfilling
	/// value is wrapped in a no-label initializer of the property's type, unwrapped when the
	/// property is optional, as an `@Received(onlyIfAvailable: true)` alias's property must be.
	///
	/// Set `fulfillingValueMayBeOptional` when `fulfillingExpression` may name an optional
	/// binding: a mock binds an `onlyIfAvailable` alias's fulfilling dependency from an
	/// optional override where no enclosing scope provides it, and from a non-optional
	/// value where one does. The wrapper is then mapped over the fulfilling value promoted
	/// to an optional, which compiles either way and binds `nil` when the fulfilling value is `nil`.
	static func aliasDeclaration(
		of property: Property,
		fulfilledBy fulfillingExpression: String,
		ofType fulfillingTypeDescription: TypeDescription,
		erasedToConcreteExistential: Bool,
		fulfillingValueMayBeOptional: Bool,
	) -> String {
		"let \(property.asSource) = \(aliasValue(of: property, fulfilledBy: fulfillingExpression, ofType: fulfillingTypeDescription, erasedToConcreteExistential: erasedToConcreteExistential, fulfillingValueMayBeOptional: fulfillingValueMayBeOptional))"
	}

	/// The value an alias of `property` is bound to from `fulfillingExpression`: that expression, or, for an erased
	/// alias, the existential wrapping it, mapped over an optional value where the expression may be `nil`.
	///
	/// An erased alias of a dependency declared optional (`ofType: Secret?.self`) is always mapped, required or
	/// `onlyIfAvailable`, whatever binding it reads: a forwarded optional, a mock's optional parameter or override, or
	/// the non-optional value a required `token: Secret?` resolves to. It is `nil` where the dependency is, and
	/// `(token as Secret?).map { AnyAuth($0) }` compiles over `Secret` and `Secret?` alike, so production, mocks, and
	/// seams bind it with one expression. Never decide the wrapping from the binding alone.
	private static func aliasValue(
		of property: Property,
		fulfilledBy fulfillingExpression: String,
		ofType fulfillingTypeDescription: TypeDescription,
		erasedToConcreteExistential: Bool,
		fulfillingValueMayBeOptional: Bool,
	) -> String {
		let existentialTypeSource = property.typeDescription.unwrapped.asSource
		return if !erasedToConcreteExistential {
			fulfillingExpression
		} else if fulfillingValueMayBeOptional || fulfillingTypeDescription.isOptional {
			// The fulfilling type's optional form, spelled once: an alias of a property declared optional (`ofType:
			// Secret?.self`) maps over `Secret?`, never `Secret??`.
			"(\(fulfillingExpression) as \(fulfillingTypeDescription.isOptional ? fulfillingTypeDescription.asSource : TypeDescription.optional(fulfillingTypeDescription).asSource)).map { \(existentialTypeSource)($0) }"
		} else {
			"\(existentialTypeSource)(\(fulfillingExpression))"
		}
	}

	/// Follows `code`, an alias's assignment, with a comment naming its `@Received` declaration, `declarationReference`
	/// (`Type.label`, `DependencyTreeGenerator.aliasedDependency(_:fulfilledBy:erasedToConcreteExistential:onlyIfAvailable:declaredBy:)`), which the compiler shows in the
	/// excerpt of a diagnostic it reports at the assignment. The comment names no file or line, so the generated code
	/// is the same whichever integration generates it and wherever the declaration sits in its file.
	///
	/// SafeDI does not validate that an aliased dependency’s declared type can be fulfilled by
	/// the fulfilling dependency’s type; the Swift compiler checks the generated assignment.
	static func referencingDeclaration(
		of code: String,
		by declarationReference: String?,
	) -> String {
		guard let declarationReference else { return code }
		return "\(code) // Declared as \(declarationReference)"
	}

	// MARK: Mock Root Parameters

	/// The hand-written mock a flat parameter of `mock()` – a `@Forwarded` property of the mocked type, or a received
	/// dependency the mock cannot build – defaults to: the one the mock scope map builds a property of the parameter's
	/// type with, when it takes no required argument and the module generating the mock can call it
	/// (`DependencyTreeGenerator.flatParameterMockDefaults(in:emittingModule:)`).
	struct FlatParameterMockDefault: Sendable {
		/// The concrete type whose hand-written mock the default calls.
		let concreteType: TypeDescription
		/// The name of the hand-written mock: `customMockName`, or `mock`.
		let methodName: String
		/// The file that declares the hand-written mock.
		let mockFilePath: String?
		/// The types the default names that the parameter's declaration does not, in modules other than the one the mock
		/// compiles in.
		let fulfillers: Set<FulfillerImports.Fulfiller>

		/// The call of the hand-written mock that takes no argument.
		var expression: String {
			"\(concreteType.asSource).\(methodName)()"
		}
	}

	/// The default value of a `@Forwarded` parameter of `mock()`.
	enum ForwardedParameterDefault {
		/// The default value of the parameter of the mocked type's construction with the forwarded property's label.
		case constructionDefault(String)
		/// The hand-written mock of the forwarded type.
		case handWrittenMock(FlatParameterMockDefault)

		/// The parameter's default expression.
		var expression: String {
			switch self {
			case let .constructionDefault(expression):
				expression
			case let .handWrittenMock(mockDefault):
				mockDefault.expression
			}
		}
	}

	/// The parameters a mock root's `mock()` takes, before the labels of flat parameters that collide are
	/// named apart. `generateMockRootCode` emits them; `DependencyTreeGenerator.mockRequirements(forTypeNamed:)`
	/// reports them.
	struct MockRootParameters {
		/// The names of the mock's tree the parameters were classified from.
		let treeNames: MockTreeNames
		/// The name of each child the mock root builds, by label and property type: its label,
		/// unless a sibling or a `@Forwarded` or default-valued parameter of `mock()` shares the label. See
		/// `disambiguatePropertyLabels`.
		let rootLabelMap: [String: [TypeDescription: String]]
		/// The mocked type's `@Forwarded` dependencies, in the order they are parameters of `mock()`.
		let forwardedDependencies: [Dependency]
		/// The default of each of `forwardedDependencies` that has one, by label: the default `rootConstructionInitializer`
		/// gives the parameter of its label, else the hand-written mock of its type.
		let forwardedParameterDefaults: [String: ForwardedParameterDefault]
		/// The initializer the mock constructs the mocked type with: its hand-written mock when it has one.
		let rootConstructionInitializer: Initializer?
		/// The non-dependency parameters of `rootConstructionInitializer` that have defaults.
		let rootDefaultParameters: [RootDefaultParameter]
		/// The received properties the mock cannot build, as the caller of `mock()` provides them: by value.
		let flatReceivedProperties: [Property]
		/// The hand-written mock each of `flatReceivedProperties` whose type has one defaults to.
		let flatReceivedParameterMockDefaults: [Property: FlatParameterMockDefault]
		/// The received properties every receiver receives only if available and nothing in the mock provides, and
		/// `unavailableDependencyOverrideProperties`.
		let onlyIfAvailableReceivedProperties: [Property]
		/// The properties instantiated only if available that nothing fulfills (`MockTreeNames.unavailableDependencyProperties`)
		/// that `mock()` takes an override of, which the type that declares one binds it from: each but one of the label and
		/// type of a value `mock()` already takes, which stays `nil`, since that value is another declaration's.
		let unavailableDependencyOverrideProperties: Set<Property>
		/// For an internal mock, those of `onlyIfAvailableReceivedProperties` that only the calls of other modules' public mocks
		/// in its tree receive, whose overrides are named apart from the builders and the flat received parameters. Empty for a
		/// public mock, which takes them as parameters that the others are named apart from.
		let onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive: Set<Property>
		/// The `@Instantiated` dependencies, of the mocked type and of the types in its tree, that no node builds, but those a
		/// builder of `seamMockBuilders` builds.
		let flatUncoveredParameters: [UncoveredParameter]
		/// The `@Instantiated` dependencies, of the mocked type and of the types in its tree, that no node builds, each named.
		let uncoveredParameters: [UncoveredParameter]
		/// For the internal mock of a type that generates its dependency tree, the builders `mock()` takes in place of the
		/// parameters of the places they build (`ScopeGenerator.seamMockBuilders(of:otherParameterLabels:builderFunctionNames:namesBoundInTheTree:)`).
		let seamMockBuilders: [SeamMockBuilder]
		/// The builder `mock()` takes for each family, as the records of its calls read it, where `seamMockBuilders` are the
		/// ones the driver made once for the root's one filled call (`SharedFilledCallBuilders.buildersByFamily`).
		var filledCallBuildersByFamilyOfSharedCall: [MockFilledCallBuilder.Family: MockFilledCallBuilder]?
		/// The lazily instantiated dependencies the tree receives and the mock cannot build.
		let lazilyInstantiatedReceivedProperties: [Property]
		/// The `LazilyInstantiated`, among `lazilyInstantiatedReceivedProperties`, that each entry of
		/// `flatReceivedProperties` or `onlyIfAvailableReceivedProperties` is the instance of, for the entries whose label
		/// and type a forwarded property of the mocked type has. Such an entry is named after its `LazilyInstantiated`,
		/// and no receive of the forwarded property is passed it.
		let lazilyInstantiatedPropertyByInstanceBesideForwardedProperty: [Property: Property]
		/// For a public mock, the wrapper it takes in place of each entry of `flatReceivedProperties` or
		/// `onlyIfAvailableReceivedProperties` that is the instance of a `LazilyInstantiated` or `SendableLazilyInstantiated`
		/// its tree receives (`publicMockWrapperParameters(…)`), keyed by that entry. Empty for an internal mock.
		let publicMockWrapperParameterByInstance: [Property: Property]
		/// The properties only the calls of other modules' public mocks in the tree receive that the mock takes no
		/// parameter or override for (`receivedOnlyByPublicMockCallsLeftOut`).
		let receivedOnlyByPublicMockCallsLeftOut: Set<Property>
		/// `ScopeGenerator.typesDeclaredEscaping` of the mock root.
		let typesDeclaredEscaping: Set<TypeDescription>
		/// For a public mock, the builders `mock()` takes (`ScopeGenerator.mockBuilders`); `nil` for a mock that takes none.
		let mockBuilders: DependencyTreeGenerator.ShapedBuilders?

		struct RootDefaultParameter {
			let label: String
			let typeSource: String
			let defaultExpression: String
			/// The parameter's type, without `@escaping`.
			let typeDescription: TypeDescription
		}

		/// A builder the internal mock of a type that generates its dependency tree takes for one hole type in one family, as
		/// the type's readable initializer does: the builder a person writes, which the builder function of each type that
		/// instantiates a place of it calls once per build, or builds the place's wrapper around, as the type's own tree calls
		/// the builder its initializer takes. The mock builds every seam inline, so it hands no struct on. An internal mock whose
		/// tree calls other modules' public mocks takes one too for each hole type and family those calls pass up, as its
		/// production tree's initializer takes one, which the calls are handed.
		struct SeamMockBuilder: Sendable {
			/// The parameter's label.
			let label: String
			/// The name the body calls the builder by: `label`, or a name apart where a binding of the tree has the label.
			var internalName: String
			let family: Family
			/// The uncovered dependencies the builder builds, which `mock()` takes no parameter for.
			let places: [UncoveredParameter]
			/// The places inside the fills of the tree's calls of other modules' public mocks the builder builds (`FillPlace`).
			let fillPlaces: [FillPlace]
			/// The received properties under which the tree's calls of other modules' public mocks pass a builder of the same
			/// hole type and family up, in any form, which `mock()` takes no parameter for: the calls are handed this builder,
			/// or, where a call's form takes a value this builder does not, an adapter of it (`adapters`).
			let passedUpProperties: [Property]
			/// The parameter's type, the type the twin's builder of these places and of the places the calls pass up takes
			/// from a person.
			let parameterType: TypeDescription
			/// The adapters of the builder to the passed-up properties whose form takes a value it does not take.
			var adapters = [PassedUpAdapter]()
			/// The builders of the tree's calls of other modules' public mocks of this builder's hole type and family whose
			/// places a call fills (`FilledCall`), in the order the calls are generated: each call hands the called builder's
			/// struct from this builder, or, where `mock()` takes it optional and is passed `nil`, from its fills.
			var filledCallBuilders = [FilledCallBuilder]()
			/// Whether `mock()` takes the builder optional, `= nil`: a call fills every place of its hole type and family, and
			/// keeps its fills where the builder is `nil`.
			var isOptional = false

			/// A builder of a call of another module's public mock whose places the call fills.
			struct FilledCallBuilder: Sendable {
				/// The generator of the call, or, where the builders are read from the root's world, which holds no generator,
				/// the call's scope record (`FilledFamily.families(ofCallsFillingEveryBuilder:)`), which no reader looks a call up by.
				let call: ObjectIdentifier
				/// The called builder's label.
				let label: String
			}

			/// A local `mock()` binds before its tree, the builder adapted to a call that passes it up in a form that takes a
			/// value, `T.ForwardedProperties`, where the builder takes nothing: the call is handed the adapter, which calls
			/// the builder and drops the value.
			struct PassedUpAdapter {
				/// The passed-up property the adapter stands in for.
				let property: Property
				/// The name `mock()` binds the adapter under.
				let name: String
				/// The adapter's type, as the call passes the builder up, `@Sendable` where a `@Sendable` function captures it.
				let typeDescription: TypeDescription
			}

			/// A builder a call of another module's public mock passes up, which the mock takes as one of its own builders.
			struct PassedUpBuilder {
				let family: Family
				/// The builders of the called mocks the passed-up property stands for, each with what its mock's builders reach.
				let calledBuilders: [(builder: SeamSignature.Builder, calledBuilders: CalledBuilders)]

				/// The properties of the places the called builders reach, in the order of the calls and of each called mock's
				/// holes, which decide, with the mock's own places, the form of a builder that takes the calls' builders where
				/// they pass it up in other forms.
				var placeProperties: [Property] {
					calledBuilders.flatMap { called in
						called.calledBuilders.holesOfItsHoleTypeReached(by: called.builder).map(\.property)
					}
				}
			}

			/// The type a seam's builder of the places of `placeProperties` in `family` takes from a person
			/// (`DependencyTreeGenerator.builderForm(ofPlaceProperties:)`): a closure that takes nothing and returns what the
			/// builder builds, as the first place spells it, `@Sendable` in the `@Sendable` family, or, where every place is an
			/// instantiator, the `Builder` of its wrapper.
			static func parameterType(ofPlaceProperties placeProperties: [Property], in family: Family) -> TypeDescription {
				DependencyTreeGenerator.readableBuilderType(
					of: DependencyTreeGenerator.builderForm(ofPlaceProperties: placeProperties),
					returning: placeProperties.first?.typeDescription.builtTypeOfWrapper ?? family.holeType.builtType,
					isSendable: family.isSendable,
				)
			}

			/// A hole type, and whether its places are built inside a `@Sendable` function or held in a `Sendable` wrapper,
			/// whose builder the seam takes in its `@Sendable` family.
			struct Family: Hashable, Sendable {
				let holeType: SeamSignature.HoleType
				let isSendable: Bool

				init(holeType: SeamSignature.HoleType, isSendable: Bool) {
					self.holeType = holeType
					self.isSendable = isSendable
				}

				/// The family of a place inside a fill (`FillPlace`): the `@Sendable` one where the place is bound inside a
				/// `@Sendable` function or held in a `Sendable` wrapper, as for a place of the type's own tree.
				init(of fillPlace: FillPlace) {
					let property = fillPlace.dependency.property
					self.init(
						holeType: SeamSignature.HoleType(instantiatedType: fillPlace.dependency.asInstantiatedType.spelledCanonically, builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically),
						isSendable: fillPlace.isInsideSendableFunction || property.propertyType.isSendable,
					)
				}
			}
		}

		struct UncoveredParameter: Sendable {
			/// The dependency's property.
			let property: Property
			/// The parameter's name, the dependency's label unless it is named apart from another name in scope.
			let label: String
			/// The type of the value the caller passes, which `mock()` spells as the parameter's type unless
			/// `isSendableAutoclosure`.
			let typeSource: String
			/// The type the dependency instantiates, which no `@Instantiable` declaration fulfills.
			let instantiatedType: TypeDescription
			/// Whether `mock()` takes the parameter as `@autoclosure @escaping @Sendable () -> T`, because a type
			/// built inside a `@Sendable` builder function instantiates the dependency: that function cannot
			/// capture the value when its type is not `Sendable`, and SafeDI cannot tell whether it is, so each
			/// type that instantiates the dependency calls the closure where it is built
			/// (`sendableAutoclosureBindings(for:parameters:indent:)`), which creates the value once per
			/// construction, as production does. The caller still passes a value.
			let isSendableAutoclosure: Bool
			/// The types that create the dependency, each once (`typesCreatingDependencies`).
			let creatingTypes: [TypeDescription]

			/// The lines that document, above `mock()`, a parameter whose one value is handed to several types that each
			/// create the dependency in the app; none for a parameter that one type creates, or for a `@Sendable`
			/// autoclosure, which each type calls for a value of its own. Swift reads a parameter's documented name as
			/// plain text and a code span ends at a backtick, so neither name is spelled with backticks. The lines offer only
			/// a `mockOnly` fake: `safeDIOverrides` has no entry for the mocked type or for a type built beneath a `cycleEdges`
			/// edge, and an override of a type leaves the types beneath it that receive the dependency holding this parameter.
			var sharedValueDocumentation: [String] {
				guard !isSendableAutoclosure, creatingTypes.count > 1 else { return [] }
				let creatingProperties = creatingTypes.map { creatingType in
					"`\("\(creatingType.asSource).\(property.label)".spelledWithoutBackticks)`"
				}
				return [
					"/// - Parameter \(label.spelledWithoutBackticks): Passed to every type that creates this dependency:",
					"///   \(creatingProperties.joinedAsList). The app creates one for each.",
					"///   To give each its own, declare a `mockOnly` fake.",
				]
			}
		}
	}

	/// A `mock()` parameter taken as a `@Sendable` autoclosure (`MockRootParameters.UncoveredParameter.isSendableAutoclosure`),
	/// keyed by its dependency's property where it is passed to the body generators.
	///
	/// The internal mock of a type that generates its dependency tree calls each of its builders the same way
	/// (`MockRootParameters.SeamMockBuilder`), for every place the builder builds.
	struct SendableAutoclosureParameter: Hashable {
		init(name: String, localName: String, valueType: TypeDescription? = nil) {
			self.name = name
			self.localName = localName
			self.valueType = valueType
		}

		/// The parameter's name, `UncoveredParameter.label`.
		let name: String
		/// The name of the local the body reads the closure into before any builder function, so that the binding
		/// of the value under `name` in a scope that instantiates the dependency can call the closure however the
		/// scopes around it bind `name`: `__safeDI_<name>`. The prefix keeps it out of the labels SafeDI is given, and
		/// no builder function in scope has the name, since `name` is apart from every binding in the mock. For a seam's
		/// builder, the name its mock calls it by.
		let localName: String
		/// For a place a seam's builder builds, the type the binding is declared with: the place's.
		let valueType: TypeDescription?

		/// The line that binds the value where the dependency is instantiated: a wrapper, an instantiator or a
		/// `LazilyInstantiated`, is built around the builder, which it calls once per instantiation or when it is first read.
		var binding: String {
			if let valueType, !valueType.propertyType.isConstant {
				"let \(name) = \(valueType.asSource)(\(localName))"
			} else {
				"let \(name)\(valueType.map { ": \($0.asSource)" } ?? "") = \(localName)()"
			}
		}
	}

	/// A place of an internal mock inside a fill of its tree's call of another module's public mock: an `@Instantiated`
	/// dependency of a type the fill's tree builds that no scope builds, nothing the module sees fulfilling it, whose
	/// spelling can be a hole (`DependencyTreeGenerator.canBeHole`). The mock binds it from a builder it takes
	/// (`MockRootParameters.SeamMockBuilder`), as a seam's internal mock binds its hole, where the twin's fill calls the
	/// builder its seam initializer takes.
	struct FillPlace: Sendable {
		/// The generator of the type that instantiates the place, whose builder function binds it.
		let generator: ObjectIdentifier
		let dependency: Dependency
		/// Whether the place is bound inside a `@Sendable` function: the fill's, or a builder function in or around it.
		let isInsideSendableFunction: Bool
		/// The place's position in the walk that found it (`fillPlaces(insideSendableFunction:)`), which orders the bindings
		/// of one type as it declares the places.
		let order: Int
	}

	/// A call of another module's public mock in an internal mock's tree, at the mock root's level or inside a fill, with
	/// whether it is made inside a `@Sendable` function (`fillPlaces(insideSendableFunction:)`). Each builder whose places it
	/// fills is of the family of its hole type that a builder the call passed up would be of: the
	/// `@Sendable` one where the called builder is or the call is made inside a `@Sendable` function, which captures it.
	struct FilledCall {
		let generator: ScopeGenerator
		let isInsideSendableFunction: Bool
		/// The calls whose fills hold this call, nearest first, one of which a call that re-enters an enclosing call's level
		/// function re-enters (`reenteredBuilders`).
		let enclosingCalls: [ScopeGenerator]

		/// Each builder the call fills a place of, with its family, in the order the call passes them.
		var filledBuilders: [(builder: SeamSignature.Builder, family: MockRootParameters.SeamMockBuilder.Family)] {
			guard let publicMockCall = generator.publicMockCall else { return [] }
			return generator.builderCallArguments.compactMap { argument in
				guard argument.builderStruct?.rootDispatcherKey != nil,
				      let builder = publicMockCall.builders.first(where: { $0.label == argument.label })
				else { return nil }
				return (builder, MockRootParameters.SeamMockBuilder.Family(holeType: builder.enumKey.holeType, isSendable: builder.enumKey.isSendable || isInsideSendableFunction))
			}
		}

		/// Each builder the call passes the level function of an enclosing call's builder, re-entering it, with the nearest
		/// enclosing call that passes that function and its label there: the call passes what the enclosing call passes.
		var reenteredBuilders: [(label: String, enclosingCall: ScopeGenerator, enclosingLabel: String)] {
			generator.builderCallArguments.compactMap { argument in
				guard argument.builderStruct == nil, let enclosingFill = argument.enclosingFill else { return nil }
				for enclosingCall in enclosingCalls {
					if let enclosingArgument = enclosingCall.builderCallArguments.first(where: { $0.builderStruct?.rootDispatcherKey == enclosingFill.key }) {
						return (argument.label, enclosingCall, enclosingArgument.label)
					}
				}
				return nil
			}
		}
	}

	/// The bindings of the places inside the fills an internal mock declares (`FillPlace`), by the generator of the type
	/// that instantiates them, in the order the type declares them: each calls the builder `mock()` takes for the place's
	/// hole type and family, once per build of the type.
	/// Also the names a mock root binds received values under apart from their labels.
	struct FillPlaceBindings: Hashable {
		init(bindingsByGenerator: [ObjectIdentifier: [SendableAutoclosureParameter]], rootBindingNames: [String: [TypeDescription: String]] = [:], holeBuildersByCall: [ObjectIdentifier: [String: HoleBuilder]] = [:], holeBuildersByInlinePlace: [ObjectIdentifier: HoleBuilder] = [:]) {
			self.bindingsByGenerator = bindingsByGenerator
			self.rootBindingNames = rootBindingNames
			self.holeBuildersByCall = holeBuildersByCall
			self.holeBuildersByInlinePlace = holeBuildersByInlinePlace
		}

		let bindingsByGenerator: [ObjectIdentifier: [SendableAutoclosureParameter]]
		/// For each call of another module's public mock in the mock's tree, by its generator, the builder `mock()` takes for
		/// each called builder whose places the call fills, by the called builder's label (`SeamMockBuilder.filledCallBuilders`).
		let holeBuildersByCall: [ObjectIdentifier: [String: HoleBuilder]]
		/// For each place of a type another module generates a public mock for that the mock builds inline, rather than
		/// calling that mock, whose type the declaring module sees nothing fulfill, by its node, the builder `mock()` takes
		/// for the place's hole type and family, which the place reads as a call of that public mock would
		/// (`ScopeGenerator.holeBuildersByInlinePlace(in:buildersByFamily:foreignPublicMocks:)`).
		let holeBuildersByInlinePlace: [ObjectIdentifier: HoleBuilder]

		/// The builder `mock()` takes for the places of one called builder a call fills.
		struct HoleBuilder: Hashable {
			/// The name the body calls the builder by.
			let name: String
			/// Whether `mock()` takes it optional, the call's fills building the places where it is `nil`.
			let isOptional: Bool

			/// What the call passes the called builder, given `fillsStruct`, the struct its fills make: the struct of this
			/// builder, or of the fills where an optional builder is `nil`.
			func structValue(fillsStruct: String) -> String {
				MockFilledCallBuilder(name: name, isOptional: isOptional).structValue(fillsStruct: fillsStruct)
			}

			/// What an override closure of the call is handed for the called builder, given `fillsCall`, the call of the
			/// call's fill: a closure that calls this builder, or the fill where an optional builder is `nil`.
			func overrideValue(fillsCall: String) -> String {
				isOptional
					? "{ if let \(name) { \(name)() } else { \(fillsCall) } }"
					: "{ \(name)() }"
			}

			/// What an override closure of the call is handed for a called builder of a wrapper whose place forwards a value,
			/// given `fillsCall`, the call of the call's fill, which returns the wrapper's builder: this builder, or the fill's
			/// where an optional builder is `nil`.
			func wrapperBuilderValue(fillsCall: String) -> String {
				isOptional
					? "\(name) ?? \(fillsCall)"
					: name
			}

			/// What a place of a public mock built inline is bound to, given `construction`, the expression that builds it
			/// otherwise, which reads `overrideExpression`, the place's own override, where it has one: this builder's value
			/// where no override is set, as a call of the public mock hands the place the builder, and `construction` where
			/// one is, or where an optional builder is `nil`. A place held in a wrapper, `wrapperType`, is the wrapper made
			/// of this builder, which takes what the wrapper forwards.
			func inlinePlaceValue(construction: String, overrideExpression: String?, wrappingBuilderIn wrapperType: String? = nil) -> String {
				var conditions = [String]()
				if isOptional {
					conditions.append("let \(name)")
				}
				if let overrideExpression {
					conditions.append("\(overrideExpression) == nil")
				}
				let value = if let wrapperType {
					"\(wrapperType)(\(name))"
				} else {
					"\(name)()"
				}
				guard !conditions.isEmpty else { return value }
				let otherwise = construction.hasPrefix("if ") ? construction : "{ \(construction) }"
				return "if \(conditions.joined(separator: ", ")) { \(value) } else \(otherwise)"
			}
		}

		/// The name the mock root binds each property it binds apart from its label under, by label and type: a flat
		/// parameter, an override, a promoted dependency, or a `LazilyInstantiated` it wraps a parameter in. A fill that reads
		/// the caller's own value from the root's binding binds the label to that name (`FillCallerReads.mockRootBindingByLabel`).
		let rootBindingNames: [String: [TypeDescription: String]]

		static let none = FillPlaceBindings(bindingsByGenerator: [:])
	}

	/// The names of a mock root's flat parameters, which its `mock()` and a public mock's signature share. See
	/// `mockRootParameterNames(of:)`.
	struct MockRootParameterNames {
		/// The names of the tree's bindings at the mock root's level.
		let treeBindingNames: Set<String>
		/// The names the builder functions beneath the mock root's level declare, which no parameter takes.
		let namesDeclaredInBuilderFunctions: Set<String>
		/// The labels of the forwarded, default-valued, uncovered and only-if-available parameters, which keep them.
		let otherFlatLabels: [String]
		/// The name of each of `MockRootParameters.flatReceivedProperties`, in order.
		let flatReceivedNames: [String]
		/// The `onlyIfAvailable` received properties nothing in the mock provides, each with its name.
		let onlyIfAvailableOverrides: [OnlyIfAvailableOverride]
	}

	/// Those of `onlyIfAvailableReceivedProperties` that are among `receivedOnlyByPublicMockCalls`, each matched by the value
	/// it stands for, since a mock spells each as the most explicit of its receivers' spellings and takes a lazily received
	/// one as its instance.
	static func onlyIfAvailableReceivedProperties(_ onlyIfAvailableReceivedProperties: [Property], receivedOnlyBy receivedOnlyByPublicMockCalls: Set<Property>) -> Set<Property> {
		let receivedOnlyByPublicMockCallsByValue = Set(receivedOnlyByPublicMockCalls.map(\.asValidatedForDependencyCycles.asUnwrappedProperty))
		var properties = Set<Property>()
		for property in onlyIfAvailableReceivedProperties where receivedOnlyByPublicMockCallsByValue.contains(property.asValidatedForDependencyCycles.asUnwrappedProperty) {
			properties.insert(property)
		}
		return properties
	}

	/// The properties only the calls of other modules' public mocks in a mock's tree receive that the mock takes no
	/// parameter or override for: those every call omits. A mock takes each a call passes, a public mock as a parameter
	/// and an internal one as an override, but an internal mock leaves out one whose label `labelsReadInsideSendableFunctions`
	/// holds.
	static func receivedOnlyByPublicMockCallsLeftOut(receivedOnlyByPublicMockCalls: Set<Property>, passedByPublicMockCalls: Set<Property>, labelsReadInsideSendableFunctions: Set<String>) -> Set<Property> {
		var leftOut = receivedOnlyByPublicMockCalls.subtracting(passedByPublicMockCalls)
		for property in passedByPublicMockCalls where labelsReadInsideSendableFunctions.contains(property.label) {
			leftOut.insert(property)
		}
		return leftOut
	}

	/// The names of the flat parameters of a public mock root with `parameters`; the lowering names an internal mock's
	/// (`MockLowering.lowerRootSignature`).
	static func mockRootParameterNames(of parameters: MockRootParameters) -> MockRootParameterNames {
		let treeProperties = parameters.treeNames.rootProperties
		let namesDeclaredInBuilderFunctions = parameters.treeNames.namesDeclaredInBuilderFunctions
		let treeBindingNames = Self.bindingNames(of: treeProperties, labels: Set(treeProperties.map(\.label)), labelMap: parameters.rootLabelMap)
		let uncoveredDependencyNames = parameters.flatUncoveredParameters.map(\.label)
		// Disambiguate flat received parameter labels when collisions exist.
		// Include onlyIfAvailable labels so flat params with the same label
		// get disambiguated: an onlyIfAvailable override keeps its label over
		// a flat received parameter.
		// Forwarded parameters keep their original labels (must match init signature).
		// A flat received parameter is named apart from the root's tree bindings too: a tree node with
		// its label and another type does not provide it, and the parameter would be hidden by it.
		var otherFlatLabels = parameters.forwardedDependencies.map(\.property.label)
			+ parameters.rootDefaultParameters.map(\.label)
		otherFlatLabels += uncoveredDependencyNames
			+ parameters.seamMockBuilders.map(\.label)
			+ parameters.onlyIfAvailableReceivedProperties.filter { !parameters.onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive.contains($0) }.map(\.label)
		// Map of (label → (type → disambiguatedLabel)) for flat received
		// parameters whose label collided with another flat parameter. Builder calls
		// for child nodes that would reference the original label must substitute
		// the disambiguated name so the generated code references a real binding.
		let preferredNames = parameters.flatReceivedProperties.map(\.label)
		let namesInScope = Set(otherFlatLabels).union(treeBindingNames)
		// The instance of a `LazilyInstantiated` beside a forwarded property is named after
		// its `LazilyInstantiated`, and is only ever read by the wrapper bound below, so a
		// receive of the forwarded property is not passed it.
		let flatReceivedNames = Self.namesApart(
			preferredNames: preferredNames,
			typeDescriptions: parameters.flatReceivedProperties.map { property in
				parameters.lazilyInstantiatedPropertyByInstanceBesideForwardedProperty[property]?.typeDescription ?? property.typeDescription
			},
			namesInScope: namesInScope,
			reservedNames: namesDeclaredInBuilderFunctions,
		)
		let onlyIfAvailableOverrides: [OnlyIfAvailableOverride] = if parameters.onlyIfAvailableReceivedProperties.isEmpty {
			[]
		} else {
			// A public mock takes what only its calls receive as parameters of its own, so it takes no override named after
			// the others (`onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive` is empty).
			Self.onlyIfAvailableOverrides(
				for: parameters.onlyIfAvailableReceivedProperties,
				namedAfter: parameters.lazilyInstantiatedPropertyByInstanceBesideForwardedProperty,
				namesInMockScope: Set(parameters.forwardedDependencies.map(\.property.label))
					.union(parameters.rootDefaultParameters.map(\.label))
					.union(uncoveredDependencyNames)
					.union(treeBindingNames),
				reservedNames: Set(flatReceivedNames).union(namesDeclaredInBuilderFunctions),
			)
		}
		return MockRootParameterNames(
			treeBindingNames: treeBindingNames,
			namesDeclaredInBuilderFunctions: namesDeclaredInBuilderFunctions,
			otherFlatLabels: otherFlatLabels,
			flatReceivedNames: flatReceivedNames,
			onlyIfAvailableOverrides: onlyIfAvailableOverrides,
		)
	}

	/// The arguments of the initializer, or hand-written mock, that the mock of `instantiable` constructs it with which take
	/// a default value and are none of its dependencies, each with its default: `mock()` takes each under its label
	/// (`MockRootParameters.rootDefaultParameters`), which no binding of its tree keeps.
	static func defaultValuedMockParameterArguments(of instantiable: Instantiable) -> [(argument: Initializer.Argument, defaultExpression: String)] {
		let rootConstructionInitializer = instantiable.mockInitializer ?? instantiable.initializer
		let dependencyLabels = Set(instantiable.dependencies.map(\.property.label))
		return (rootConstructionInitializer?.arguments ?? []).compactMap { argument in
			guard !dependencyLabels.contains(argument.innerLabel),
			      !argument.isLeftToItsDefault,
			      let defaultExpression = argument.defaultValueExpression
			else { return nil }
			return (argument, defaultExpression)
		}
	}

	/// How a mock spells each dependency it binds in a form it does not build itself: a promoted dependency
	/// (`DependencyTreeGenerator.createMockRootScopeGenerator`), a flat `mock()` parameter, and an `onlyIfAvailable` override
	/// or parameter (`mockRootParameters`). `==` reads `any P` and `P` as one type, so the properties a mock's tree receives
	/// would hold whichever spelling a walk met first, and a protocol spelled with `any` could lose it in the mock, which
	/// warns in a module that enables the `ExistentialAny` upcoming feature. A dependency the mocked type receives, directly
	/// or through an alias, takes the mocked type's spelling; any other takes the most explicit of its receivers' spellings
	/// in the tree (`ValueSpellings`), which the sets of received properties keep (`insertKeepingMostExplicitSpelling(_:)`).
	///
	/// A deliberate gap, commented where the closure types are built (`MockLowering.ConstantNode.builderClosureType`) and where the arguments are
	/// bound (`emitReceiverBindings`): the override closure of a type the mock builds, and the bindings of its arguments in
	/// that type's builder function, take that type's initializer's parameters as they are declared.
	struct MockedTypeSpellings {
		/// - Parameter treeReceivedProperties: The properties the mock's tree receives, each in its receivers' most explicit
		///   spelling.
		init(of instantiable: Instantiable, treeReceivedProperties: some Sequence<Property>) {
			// An alias spells the dependency as its property's type does, where that type is the one `ofType:` names, and never
			// as `ofType:` does: `Service.self` is an expression, which the `ExistentialAny` upcoming feature does not flag.
			// A direct receive decides over an alias, whichever the type declares first; of two of one kind, the first decides.
			var aliasSpelledInstanceProperties = [Property: Property]()
			for dependency in instantiable.dependencies {
				switch dependency.source {
				case .received:
					let instanceProperty = ValueSpellings.instanceProperty(of: dependency.property)
					if spelledInstanceProperties[instanceProperty] == nil {
						spelledInstanceProperties[instanceProperty] = instanceProperty
					}
				case let .aliased(fulfillingProperty, _, _):
					let instanceProperty = ValueSpellings.instanceProperty(of: fulfillingProperty)
					let declaredInstanceProperty = ValueSpellings.instanceProperty(of: Property(label: fulfillingProperty.label, typeDescription: dependency.property.typeDescription))
					if declaredInstanceProperty == instanceProperty, aliasSpelledInstanceProperties[instanceProperty] == nil {
						aliasSpelledInstanceProperties[instanceProperty] = declaredInstanceProperty
					}
				case .instantiated, .forwarded:
					continue
				}
			}
			spelledInstanceProperties.merge(aliasSpelledInstanceProperties) { directlyReceivedProperty, _ in directlyReceivedProperty }
			treeSpellings = ValueSpellings(of: treeReceivedProperties)
		}

		/// `property` with the mock's spelling of the dependency it is a form of: its optional, its unwrapped form, and a
		/// `LazilyInstantiated` or `SendableLazilyInstantiated` of its instance are each a form of one dependency, which the
		/// mock binds once.
		func spelling(of property: Property) -> Property {
			let ownSpelling = spelledInstanceProperties.isEmpty ? nil : spelledInstanceProperties[ValueSpellings.instanceProperty(of: property)]
			return if let ownSpelling {
				ValueSpellings.property(property, spellingInstanceAs: ownSpelling)
			} else {
				treeSpellings.spelling(ofValueOf: property)
			}
		}

		/// `properties`, each spelled as `spelling(of:)` spells it.
		func spellings(of properties: Set<Property>) -> Set<Property> {
			Set(properties.lazy.map(spelling(of:)))
		}

		/// The mocked type's own spelling of the instance of each dependency it receives (`ValueSpellings.instanceProperty(of:)`),
		/// keyed by that instance.
		private var spelledInstanceProperties = [Property: Property]()
		/// The most explicit spelling of each dependency the mock's tree receives.
		private let treeSpellings: ValueSpellings
	}

	/// What a mock root binds at its body's top level, beside the mocked type's own aliases and sites of holes.
	struct MockRootTopLevelNames {
		/// Each `LazilyInstantiated` the mock wraps around an instance it cannot build, unwrapped, once per wrapper type.
		let lazilyInstantiatedPropertiesToBind: [Property]
		/// The name each of `lazilyInstantiatedPropertiesToBind` is bound under, in order.
		let lazilyInstantiatedBindingNames: [String]
		/// The name of the wrapper bound for each received `LazilyInstantiated`, by label and type.
		let lazilyInstantiatedBindingNameMap: [String: [TypeDescription: String]]
		/// The names apart that sibling disambiguation gives the property nodes of the root's level, by label and type.
		let siblingDisambiguationMap: [String: [TypeDescription: String]]
		/// The names the property nodes of the root's level are bound under.
		let treePropertyNodeBindingNames: Set<String>
		/// The names the root's level binds: its property nodes, its `onlyIfAvailable` overrides and its wrappers.
		let rootBindingNames: Set<String>
		/// The names an alias of the mocked type, or a site of one of its holes, is bound apart from (`renamingAliases`):
		/// `rootBindingNames`, and the names of the flat received parameters, which an alias whose label one of them has
		/// would hide from the trees that receive it.
		let namesAliasesAreBoundApartFrom: Set<String>
	}

	/// The names a mock root with `parameters` binds at its body's top level. `generateMockRootCode` binds them, and a public
	/// mock's finding of a site of a hole bound apart reads them (`publicMockHoleSiteBoundApartFinding`), so the two agree on
	/// which sites are bound apart.
	static func mockRootTopLevelNames(of parameters: MockRootParameters, parameterNames: MockRootParameterNames) -> MockRootTopLevelNames {
		// Wrap the instance of each lazily instantiated dependency the mock cannot build, under a name of its
		// own. Types that receive the dependency as `LazilyInstantiated` are passed that name. Rebinding it
		// under the dependency's label where they are built would hide the parameter that holds the instance
		// from the types built there that receive it by value. One wrapper is bound for each wrapper type a
		// label is received as: a receive of `x: LazilyInstantiated<X>?` is passed the binding a receive of
		// `x: LazilyInstantiated<X>` is. Wrappers of one kind around instances of different types under one
		// label are named apart by their instance types, as flat parameters sharing a label are, and so is a
		// wrapper whose name the mock's scope already holds: a parameter, an override, or a binding of the
		// tree, or that a builder function beneath it declares. Renaming the generated binding leaves every
		// label the declarations wrote as it is.
		var lazilyInstantiatedPropertiesToBind = [Property]()
		var lazilyInstantiatedPropertiesSeen = Set<Property>()
		for receivedProperty in parameters.lazilyInstantiatedReceivedProperties
			where lazilyInstantiatedPropertiesSeen.insert(receivedProperty.asUnwrappedProperty).inserted
		{
			lazilyInstantiatedPropertiesToBind.append(receivedProperty.asUnwrappedProperty)
		}
		let onlyIfAvailableOverrides = parameterNames.onlyIfAvailableOverrides
		let lazilyInstantiatedBindingNames = Self.namesApart(
			preferredNames: lazilyInstantiatedPropertiesToBind.map { lazilyInstantiatedProperty in
				"\(lazilyInstantiatedProperty.label)_\(lazilyInstantiatedProperty.propertyType.isSendable ? "sendableLazilyInstantiated" : "lazilyInstantiated")".spelledAsJoinedIdentifier
			},
			typeDescriptions: lazilyInstantiatedPropertiesToBind.map(\.asValidatedForDependencyCycles.typeDescription),
			namesInScope: Set(parameterNames.otherFlatLabels + parameters.flatReceivedProperties.map(\.label))
				.union(parameterNames.flatReceivedNames)
				.union(parameters.flatUncoveredParameters.map(\.label))
				.union(onlyIfAvailableOverrides.map(\.name))
				.union(parameterNames.treeBindingNames)
				.union(parameterNames.namesDeclaredInBuilderFunctions),
			reservedNames: [],
		)
		var lazilyInstantiatedBindingNameByProperty = [Property: String]()
		for (lazilyInstantiatedProperty, bindingName) in zip(lazilyInstantiatedPropertiesToBind, lazilyInstantiatedBindingNames) {
			lazilyInstantiatedBindingNameByProperty[lazilyInstantiatedProperty] = bindingName
		}
		// A wrapper a public mock takes as a parameter is that parameter, which binds nothing apart.
		if !parameters.publicMockWrapperParameterByInstance.isEmpty {
			var parameterNameByInstance = [Property: String]()
			for (property, name) in zip(parameters.flatReceivedProperties, parameterNames.flatReceivedNames) {
				parameterNameByInstance[property] = name
			}
			for override in onlyIfAvailableOverrides {
				parameterNameByInstance[override.receivedProperty] = override.name
			}
			for (instance, wrapper) in parameters.publicMockWrapperParameterByInstance {
				lazilyInstantiatedBindingNameByProperty[wrapper.asUnwrappedProperty] = parameterNameByInstance[instance]
			}
		}
		var lazilyInstantiatedBindingNameMap = [String: [TypeDescription: String]]()
		for receivedProperty in parameters.lazilyInstantiatedReceivedProperties {
			lazilyInstantiatedBindingNameMap[receivedProperty.label, default: [:]][receivedProperty.typeDescription] = lazilyInstantiatedBindingNameByProperty[receivedProperty.asUnwrappedProperty]
		}
		// A call of another module's public mock that takes the wrapper only if available is passed the wrapper a required
		// receive of the label makes the mock bind, as it reads that declaration (`NearestDeclarations.resolvingBinding(of:)`): the
		// call receives the optional form, which no parameter of this mock stands for.
		for receivedProperty in parameters.lazilyInstantiatedReceivedProperties where !receivedProperty.typeDescription.isOptional {
			let optionalType = TypeDescription.optional(receivedProperty.typeDescription)
			if lazilyInstantiatedBindingNameMap[receivedProperty.label]?[optionalType] == nil {
				lazilyInstantiatedBindingNameMap[receivedProperty.label]?[optionalType] = lazilyInstantiatedBindingNameByProperty[receivedProperty]
			}
		}

		// Sibling-disambig map renames local `let` bindings when the root's own
		// `.instantiated` dep label collides with a promoted sibling — the return
		// call must reference the renamed local.
		let treeProperties = parameters.treeNames.rootProperties
		var siblingDisambiguationMap = [String: [TypeDescription: String]]()
		for property in treeProperties {
			if let disambiguated = parameters.rootLabelMap[property.label]?[property.typeDescription], disambiguated != property.label {
				siblingDisambiguationMap[property.label, default: [:]][property.typeDescription] = disambiguated
			}
		}
		// The root's own aliases are bound in the same scope as the dependencies promoted
		// to the root and the `onlyIfAvailable` override bindings. Bind an alias whose label
		// one of those already binds under a name of its own, and pass that name to the root
		// and to the alias's receivers in the tree.
		let treePropertyNodeBindingNames = Set(treeProperties.map { property in
			siblingDisambiguationMap[property.label]?[property.typeDescription] ?? property.label
		})
		let rootBindingNames = treePropertyNodeBindingNames
			.union(onlyIfAvailableOverrides.map(\.name))
			.union(lazilyInstantiatedBindingNameMap.values.flatMap(\.values))
		return MockRootTopLevelNames(
			lazilyInstantiatedPropertiesToBind: lazilyInstantiatedPropertiesToBind,
			lazilyInstantiatedBindingNames: lazilyInstantiatedBindingNames,
			lazilyInstantiatedBindingNameMap: lazilyInstantiatedBindingNameMap,
			siblingDisambiguationMap: siblingDisambiguationMap,
			treePropertyNodeBindingNames: treePropertyNodeBindingNames,
			rootBindingNames: rootBindingNames,
			// An alias whose label a flat received parameter has would hide that parameter from the dependencies promoted
			// beside it, whose trees receive it: the alias does not provide the receive (`isProvidedByTree`), or the mock
			// would take no parameter for it – an optional alias beside a required non-optional receive, or an alias of
			// another type. That alias is bound under a name of its own too, so that `mock()` keeps its signature.
			namesAliasesAreBoundApartFrom: rootBindingNames.union(parameterNames.flatReceivedNames),
		)
	}

	/// The parameters this scope's `mock()` takes as a mock root. See `MockRootParameters`.
	/// - Parameter mockDefaults: The hand-written mock a flat parameter of each type defaults to.
	/// What the classification of a mock root's parameters (`mockRootParameters(instantiable:mockDefaults:treeNames:)`)
	/// reads of the mock's tree: the names it binds and declares, and the `@Instantiated` dependencies no node builds.
	struct MockTreeNames {
		/// An `@Instantiated` dependency of the mocked type or of a type of its tree that the mock cannot build.
		struct UncoveredDependency {
			/// The dependency, as the first type to instantiate it declares it.
			let dependency: Dependency
			/// Whether a builder function around a type passed it declares its label.
			let isHiddenWhereReferenced: Bool
			/// Whether a type built inside a `@Sendable` builder function instantiates it.
			let isInstantiatedInSendableFunction: Bool
			/// The types that create it: the mocked type, then the types of its tree depth first, each type's children in the
			/// order it declares them, each type once.
			let creatingTypes: [TypeDescription]
		}

		/// The properties of the property nodes at the root's level, in order.
		let rootProperties: [Property]
		/// The `@Instantiated` dependencies of the mocked type that the mock cannot build, in its declaration order.
		let mockedTypeUncoveredDependencies: [Dependency]
		/// The `@Instantiated` dependencies the mock cannot build, each once by property: the mocked type's, then each type's
		/// in the order a walk of the tree in generation order first meets them.
		let uncoveredDependencies: [UncoveredDependency]
		/// The labels of the dependencies of every node of the tree, which its builder functions declare.
		let namesDeclaredInBuilderFunctions: Set<String>
		/// The names of the builder functions of every node of the tree.
		let builderFunctionNames: Set<String>
		/// The properties the mocked type and the types of its tree instantiate only if available that nothing fulfills, each
		/// once, in the order a walk of the tree in generation order first meets them. One a type built inside a `@Sendable`
		/// builder function declares is left out: it is bound to `nil` there, since the function could not capture an override.
		var unavailableDependencyProperties = [Property]()
		/// The places inside the fills of the tree's calls of other modules' public mocks (`FillPlace`), in the order the calls
		/// are generated, each a place of a builder `mock()` takes. The query and a public mock's promotion read a tree that
		/// holds no internal mock's call, so their names leave these four empty (`treeNames(of:readsFills:)`).
		var fillPlaces = [FillPlace]()
		/// The labels the types of those fills' trees declare.
		var namesDeclaredInFills = Set<String>()
		/// The calls of other modules' public mocks that fill builders, at the root's level or inside fills (`FilledCall`).
		var filledCalls = [FilledCall]()
		/// The families those calls fill places of, where the names are read from the root's world, which holds no
		/// generator for `filledCalls` to name (`MockTreeNamesFromWorld`); `nil` where they are read from the tree.
		var filledFamiliesOfWorld: [FilledFamily]?
		/// The builders the driver made once for the root's one filled call, where the module's roots share it and
		/// `filledFamiliesOfWorld` is its list (`SharedFilledCallBuilders`); `nil` otherwise.
		var sharedFilledCallBuilders: SharedFilledCallBuilders?
		/// The family of each builder the tree's calls pass up, by the property each call's leaf receives it as.
		var passedUpBuilderFamilies = [Property: MockLowering.PassedUpBuilderFamily]()
		/// Every node of the tree that builds a type, a node that closes a cycle included, each before its children, depth
		/// first in generation order.
		var propertyNodes = [PropertyNode]()
		/// The properties the sites of holes at the root's level bind, in generation order.
		var rootHoleSiteProperties = [Property]()

		/// A node of the mock's tree that builds a type: what it builds, and where it is in the tree.
		struct PropertyNode {
			/// The index in `propertyNodes` of the node whose type declares this node's property, or `nil` for a node at the
			/// root's level.
			let parentIndex: Int?
			let property: Property
			/// The declaration the node builds its type from.
			let instantiable: Instantiable
			let erasedToConcreteExistential: Bool
			/// Whether the node closes a cycle, so it builds nothing beneath it.
			let isPropertyCycle: Bool
			/// The node's generator.
			let generator: ScopeGenerator
			/// Whether the node is built inside a `@Sendable` builder function: its own, or one around it.
			let isInsideSendableFunction: Bool

			/// Whether the node builds its type with the type's hand-written mock: where the mock returns the type the
			/// property builds, as `MockConstruction` decides it.
			var usesMockInitializer: Bool {
				instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType)
			}
		}
	}

	/// The parameters of the mock of `instantiable`, classified from what its root receives and declares (`inputs`) and from
	/// `treeNames`: the one classification, which a mock root's generator and its world both fill the inputs of.
	static func mockRootParameters(
		instantiable: Instantiable,
		mockDefaults: [TypeDescription: FlatParameterMockDefault],
		treeNames: MockTreeNames,
		inputs: MockRootParameterInputs,
	) -> MockRootParameters {
		let mockBuilders = inputs.mockBuilders
		let typesDeclaredEscaping = inputs.typesDeclaredEscaping
		let propertiesToDeclare = inputs.propertiesToDeclare
		let requiredReceivedProperties = inputs.requiredReceivedProperties
		let receivedOnlyByPublicMockCalls = inputs.receivedOnlyByPublicMockCalls
		// A public mock another module generated builds what its call does not pass, so `mock()` takes no parameter or
		// override for what every such call omits. It takes what the calls pass, as a receive only if available that
		// defaults to `nil`: a public mock as a parameter, so that its own callers can hand one instance down the chain, and
		// an internal mock as an override, as it takes its own tree's.
		let receivedOnlyByPublicMockCallsLeftOut = Self.receivedOnlyByPublicMockCallsLeftOut(
			receivedOnlyByPublicMockCalls: receivedOnlyByPublicMockCalls,
			passedByPublicMockCalls: inputs.passedByPublicMockCalls,
			labelsReadInsideSendableFunctions: inputs.passedByPublicMockCallLabelsReadInsideSendableFunctions,
		)
		// Each in the mocked type's own spelling where it receives the dependency, and otherwise in the most explicit of its
		// receivers' spellings in the tree, which the flat parameters and the `onlyIfAvailable` overrides and parameters declare.
		let receivedProperties = MockedTypeSpellings(of: instantiable, treeReceivedProperties: inputs.receivedProperties).spellings(of: inputs.receivedProperties.subtracting(receivedOnlyByPublicMockCallsLeftOut))
		let onlyIfAvailableUnwrappedReceivedProperties = receivedOnlyByPublicMockCalls.isEmpty
			? inputs.onlyIfAvailableUnwrappedReceivedProperties
			: inputs.onlyIfAvailableUnwrappedReceivedProperties.filter { property in
				receivedProperties.contains(property) || receivedProperties.contains(property.asOptionalProperty)
			}

		// 2. Identify flat parameters.

		// Forwarded dependencies → flat parameters on mock(). Defaults may be supplied
		// from the construction initializer or from a hand-written mock on the forwarded type.
		let forwardedDependencies = instantiable.dependencies
			.filter { $0.source == .forwarded }
			.sorted { $0.property < $1.property }

		// Root type's own non-dependency defaults (from init or customMock).
		let rootConstructionInitializer: Initializer? = if let mockInitializer = instantiable.mockInitializer {
			mockInitializer
		} else {
			instantiable.initializer
		}
		var rootDefaultParameters = [MockRootParameters.RootDefaultParameter]()
		// The parameters of `mock()` that keep their labels, which a binding of the root's tree would hide: the
		// forwarded parameters, which are passed on under their labels, and the default-valued ones, whose labels
		// are those of the construction initializer.
		var parametersKeepingTheirLabels = forwardedDependencies.map(\.property)
		for (argument, defaultExpression) in Self.defaultValuedMockParameterArguments(of: instantiable) {
			// A throwing `@autoclosure` is taken as one that does not throw, since the mock calls it where it builds the type,
			// outside any function that throws; its default throws nothing, or the parameter is left to it.
			let typeDescription = argument.typeDescription.autoclosureTakenWithoutThrowing
			rootDefaultParameters.append(MockRootParameters.RootDefaultParameter(
				label: argument.label,
				typeSource: typeDescription.asFunctionParameter.asSource,
				defaultExpression: defaultExpression,
				typeDescription: typeDescription.strippingEscaping,
			))
			parametersKeepingTheirLabels.append(Property(label: argument.label, typeDescription: argument.typeDescription))
		}
		// A forwarded parameter takes the default the construction gives the parameter of its label, else the hand-written
		// mock its type has.
		var constructionDefaults = [String: String]()
		for argument in rootConstructionInitializer?.arguments ?? [] {
			constructionDefaults[argument.innerLabel] = argument.defaultValueExpression
		}
		var forwardedParameterDefaults = [String: ForwardedParameterDefault]()
		for dependency in forwardedDependencies {
			if let constructionDefault = constructionDefaults[dependency.property.label] {
				forwardedParameterDefaults[dependency.property.label] = .constructionDefault(constructionDefault)
			} else if let mockDefault = mockDefaults[dependency.property.typeDescription] {
				forwardedParameterDefaults[dependency.property.label] = .handWrittenMock(mockDefault)
			}
		}

		// Non-instantiable received dependencies and uncovered @Instantiated dependencies → flat parameters.
		let treeProperties = treeNames.rootProperties
		let treePropertyLabels = Set(treeProperties.map(\.label))
		let forwardedPropertySet = instantiable.forwardedReceivableProperties
		/// Whether a property the mocked type forwards fulfills a receive of `property`. A forwarded
		/// `x: X` fulfills an `x: X?` too.
		func isFulfilledByForwardedProperty(_ property: Property) -> Bool {
			forwardedPropertySet.contains(property) || forwardedPropertySet.contains(property.asUnwrappedProperty)
		}

		// A tree node binds a non-optional value, even when it is promoted for a required `x: X?`.
		/// Whether the tree provides a received property, as a scope provides one to the scopes beneath it
		/// (`provides`). A promoted node also provides the non-optional form of its optional property: a
		/// mock builds it, so it binds a non-optional value even when it is promoted for a required `x: X?`.
		/// An `onlyIfAvailable` alias of an optional property binds an optional value, so it does not.
		func isProvidedByTree(_ property: Property) -> Bool {
			Self.provides(property, declaredProperties: propertiesToDeclare, forwardedProperties: [])
				|| (!property.typeDescription.isOptional
					&& treePropertyLabels.contains(property.label)
					&& treeProperties.contains { $0.label == property.label && $0.typeDescription == .optional(property.typeDescription) })
		}

		// The lazily instantiated dependencies the tree receives and the mock cannot build. The caller of
		// `mock()` passes the instance of such a dependency, exactly as for one received by value, and the
		// mock wraps it for the types that receive it as `LazilyInstantiated`. A node of another form under
		// the dependency's label, such as an `Instantiator` the mock builds, does not provide it. A node that
		// declares the instance does, though the wrapper cannot be made from it: the node is declared among the
		// tree's bindings, after the wrappers. The mock builds no node for the instance itself beside a received
		// wrapper, which it promotes instead, so that node is a wrapper of the other kind, such as a
		// `SendableLazilyInstantiated<X>` the tree requires beside an `onlyIfAvailable` `LazilyInstantiated<X>?`.
		// An instance the mocked type instantiates and the mock cannot build does provide it, and the wrapper is made
		// from it: `mock()` takes that instance as a parameter, which is in scope before any binding, so the dependency
		// and the wrapper are one instance, as when the mock builds the dependency as the wrapper. The instance of a
		// wrapper the mocked type instantiates and the mock cannot build provides only that wrapper: `mock()` takes the
		// wrapper, which makes no wrapper of the other kind, so the mock takes the instance as well, as it builds a
		// wrapper of the other kind beside a wrapper it builds.
		let mockedTypeUncoveredDependencies = treeNames.mockedTypeUncoveredDependencies
		let mockedTypeUncoveredProperties = Set(mockedTypeUncoveredDependencies.map(\.property))
		let mockedTypeUncoveredWrapperInstanceProperties = Set(mockedTypeUncoveredDependencies.compactMap(\.lazilyInstantiatedInstanceProperty))
		/// Whether the tree provides `property` to the receives the caller of `mock()` would otherwise pass it to by
		/// value: the instance a received wrapper is made from, or a received property itself.
		func isProvidedByTreeByValue(_ property: Property) -> Bool {
			isProvidedByTree(property) && !mockedTypeUncoveredWrapperInstanceProperties.contains(property.asUnwrappedProperty)
		}
		let lazilyInstantiatedReceivedProperties = receivedProperties
			.filter {
				$0.typeDescription.lazilyInstantiatedInstanceType != nil
					&& !isProvidedByTree($0)
					&& (!isProvidedByTreeByValue($0.asValidatedForDependencyCycles) || mockedTypeUncoveredProperties.contains($0.asValidatedForDependencyCycles.asUnwrappedProperty))
					&& !isFulfilledByForwardedProperty($0)
			}
			.sorted()
		// The instance of such a dependency can have the label and type of a property the mocked type forwards. The
		// forwarded value comes from outside the tree, so it is not that instance: `mock()` takes the instance as well,
		// under a name of its own, and a receive of the forwarded property is still passed the forwarded value. Each
		// such instance is keyed to the `LazilyInstantiated` it is named after.
		var lazilyInstantiatedPropertyByInstanceBesideForwardedProperty = [Property: Property]()
		for lazilyInstantiatedProperty in lazilyInstantiatedReceivedProperties.reversed()
			where isFulfilledByForwardedProperty(lazilyInstantiatedProperty.asValidatedForDependencyCycles)
		{
			lazilyInstantiatedPropertyByInstanceBesideForwardedProperty[lazilyInstantiatedProperty.asValidatedForDependencyCycles] = lazilyInstantiatedProperty.asUnwrappedProperty
		}
		let lazilyInstantiatedPropertiesBesideForwardedProperties = Set(lazilyInstantiatedPropertyByInstanceBesideForwardedProperty.values)
		// Received properties as the caller of `mock()` provides them: by value.
		let receivedParameterProperties: Set<Property>
		let onlyIfAvailableUnwrappedReceivedParameterProperties: Set<Property>
		if lazilyInstantiatedReceivedProperties.isEmpty {
			receivedParameterProperties = receivedProperties
			onlyIfAvailableUnwrappedReceivedParameterProperties = onlyIfAvailableUnwrappedReceivedProperties
		} else {
			// A `LazilyInstantiated` the mocked type forwards is passed on as it is, so it is not a parameter. The instance
			// of one beside a forwarded property is classified by its own receives, which may require it when every
			// receive of the forwarded property is only if available, or the other way around.
			func isBesideForwardedProperty(_ property: Property) -> Bool {
				lazilyInstantiatedPropertiesBesideForwardedProperties.contains(property.asUnwrappedProperty)
			}
			// A property received by value and the instance of a `LazilyInstantiated` received under its label are one
			// parameter, which `==` reads as one where the two spell a protocol apart, with and without `any`, so the form the
			// mock's order lists first, the one received by value, decides how the parameter is spelled, on every run.
			var receivedParameterPropertiesInMockOrder = Set<Property>()
			for receivedProperty in receivedProperties.sorted(by: { $0.precedesInMockOrder($1) })
				where !isFulfilledByForwardedProperty(receivedProperty) || isBesideForwardedProperty(receivedProperty)
			{
				receivedParameterPropertiesInMockOrder.insert(receivedProperty.asValidatedForDependencyCycles)
			}
			receivedParameterProperties = receivedParameterPropertiesInMockOrder
			// A dependency some receiver requires, as `LazilyInstantiated` or by value, is required.
			onlyIfAvailableUnwrappedReceivedParameterProperties = Set(onlyIfAvailableUnwrappedReceivedProperties.map(\.asValidatedForDependencyCycles))
				.subtracting(
					requiredReceivedProperties.lazy
						.filter { !isFulfilledByForwardedProperty($0) || isBesideForwardedProperty($0) }
						.map(\.asValidatedForDependencyCycles.asUnwrappedProperty),
				)
		}

		let receivedNonOptionalProperties = Set(
			receivedParameterProperties
				.filter { !$0.typeDescription.isOptional },
		)
		var flatReceivedProperties = [Property]()
		var onlyIfAvailableReceivedProperties = [Property]()
		for receivedProperty in receivedParameterProperties.sorted(by: { $0.precedesInMockOrder($1) }) {
			// A forwarded `x: X` fulfills an `x: X?` too, though not the instance of a `LazilyInstantiated` beside it.
			guard lazilyInstantiatedPropertyByInstanceBesideForwardedProperty[receivedProperty] != nil
				|| !forwardedPropertySet.contains(receivedProperty),
				!receivedProperty.typeDescription.isOptional
				|| (
					!receivedNonOptionalProperties.contains(receivedProperty.asUnwrappedProperty)
						&& (lazilyInstantiatedPropertyByInstanceBesideForwardedProperty[receivedProperty] != nil || !forwardedPropertySet.contains(receivedProperty.asUnwrappedProperty))
				)
			else { continue }
			// Optional, defaulting to `nil`, only when every receiver — directly or
			// through an alias, whose fulfilling property is non-optional — receives it
			// `onlyIfAvailable`. A property any receiver requires is a required parameter.
			// A receive of a property the tree provides is handed that node: the mock root's own
			// receive, or an alias's fulfilling property. A tree node with the label and another
			// type does not provide it: the receivers are handed a parameter or an override of
			// their own type, named apart from that node below. Nor does the instance of a wrapper the
			// mocked type instantiates and the mock cannot build provide a wrapper of the other kind.
			guard !isProvidedByTreeByValue(receivedProperty) else { continue }
			if onlyIfAvailableUnwrappedReceivedParameterProperties.contains(receivedProperty.asUnwrappedProperty) {
				onlyIfAvailableReceivedProperties.append(receivedProperty)
			} else {
				flatReceivedProperties.append(receivedProperty)
			}
		}
		// A property instantiated only if available that nothing fulfills takes an override too, which defaults to `nil`, the
		// value production binds. The type that declares it binds it from the override, so it reads no declaration above it.
		// A public mock takes a builder for it instead, as a seam does, which a module that calls the mock and sees a
		// declaration that fulfills the type fills at each place; one spelled as no hole can be stays `nil` there.
		var unavailableDependencyOverrideProperties = Set<Property>()
		for property in treeNames.unavailableDependencyProperties
			where instantiable.generateMock != .public
			&& !receivedParameterProperties.contains(property)
			&& !receivedParameterProperties.contains(property.asUnwrappedProperty)
			&& !isFulfilledByForwardedProperty(property)
		{
			unavailableDependencyOverrideProperties.insert(property)
			onlyIfAvailableReceivedProperties.append(property)
		}
		if !unavailableDependencyOverrideProperties.isEmpty {
			onlyIfAvailableReceivedProperties.sort(by: { $0.precedesInMockOrder($1) })
		}
		// A received dependency the mock cannot build defaults to the hand-written mock its type has, as a forwarded one does.
		var flatReceivedParameterMockDefaults = [Property: FlatParameterMockDefault]()
		for property in flatReceivedProperties {
			flatReceivedParameterMockDefaults[property] = mockDefaults[property.typeDescription]
		}

		var uncoveredDependencies = UncoveredDependencies()
		for uncovered in treeNames.uncoveredDependencies {
			uncoveredDependencies.add(uncovered.dependency, isHiddenWhereReferenced: uncovered.isHiddenWhereReferenced, isInstantiatedInSendableFunction: uncovered.isInstantiatedInSendableFunction)
		}

		// Every name the mock root's scope generates – a binding of the tree, a parameter, or an override
		// named apart, a lazily instantiated wrapper, or an alias renamed – is referenced inside the builder
		// functions beneath it, so it is named apart from the names those functions declare, too. A
		// declaration there of a name the root's scope generates would hide the root's binding from the code
		// in that function, which would then read the declaration instead.
		let namesDeclaredInBuilderFunctions = treeNames.namesDeclaredInBuilderFunctions
		// A promoted dependency whose label a parameter that keeps its label has is named apart from it, since
		// its binding would hide the parameter from the mocked type and from the receivers of the parameter.
		let rootLabelMap = Self.disambiguatePropertyLabels(
			forProperties: treeProperties,
			besideParametersKeepingTheirLabels: parametersKeepingTheirLabels,
			reservedNames: namesDeclaredInBuilderFunctions,
		)
		let treeBindingNames = Self.bindingNames(of: treeProperties, labels: treePropertyLabels, labelMap: rootLabelMap)

		// An uncovered dependency is a `mock()` parameter under its label, unless another uncovered dependency
		// has the label and another type, a forwarded or default-valued parameter has it, a binding of the
		// root's tree has it, the mocked type receives or aliases a dependency under it, which the mock binds
		// under its label, or a builder function around a type that is passed the dependency declares it,
		// which would hide the parameter there. Those are named apart, and each type that is passed one is
		// passed its name. A parameter or override for a dependency only the tree receives under its label is
		// the one renamed, below.
		let uncoveredDependencyNames = Self.namesApart(
			preferredNames: uncoveredDependencies.properties.map(\.label),
			typeDescriptions: uncoveredDependencies.properties.map(\.typeDescription),
			namesInScope: Set(forwardedDependencies.map(\.property.label))
				.union(rootDefaultParameters.map(\.label))
				.union(treeBindingNames)
				.union(instantiable.dependencies.lazy.compactMap { dependency in
					switch dependency.source {
					case .received, .aliased:
						dependency.property.label
					case .instantiated, .forwarded:
						nil
					}
				}),
			reservedNames: namesDeclaredInBuilderFunctions
				.union(flatReceivedProperties.map(\.label))
				.union(onlyIfAvailableReceivedProperties.map(\.label)),
			hiddenEntries: uncoveredDependencies.indicesHiddenWhereReferenced,
		)
		var creatingTypesByProperty = [Property: [TypeDescription]]()
		for uncovered in treeNames.uncoveredDependencies {
			creatingTypesByProperty[uncovered.dependency.property] = uncovered.creatingTypes
		}
		let uncoveredParameters = uncoveredDependencies.properties.indices.map { index in
			let property = uncoveredDependencies.properties[index]
			let isSendableAutoclosure = uncoveredDependencies.indicesInstantiatedInSendableFunction.contains(index)
			return MockRootParameters.UncoveredParameter(
				property: property,
				label: uncoveredDependencyNames[index],
				// A `@Sendable` autoclosure spells the value it returns, which `@escaping` cannot apply to.
				typeSource: !isSendableAutoclosure && typesDeclaredEscaping.contains(property.typeDescription)
					? property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping).asSource
					: uncoveredDependencies.typeSources[index],
				instantiatedType: uncoveredDependencies.instantiatedTypes[index],
				isSendableAutoclosure: isSendableAutoclosure,
				creatingTypes: creatingTypesByProperty[property] ?? [],
			)
		}
		// A type that generates its dependency tree takes, in its internal mock, a builder for each hole type and family, in
		// place of its places' parameters and of the builders its calls of other modules' public mocks pass up for it
		// (`SeamMockBuilder`). Every other internal mock takes one for each hole type and family its calls pass up. Every
		// internal mock also takes one for each hole type and family of the places inside the fills of its calls
		// (`FillPlace`), where its twin's fill calls the builder its seam takes. The query reads no module's public mocks, so
		// the tree it reads holds no call of one (`MockTreeNames.fillPlaces`).
		//
		// A deliberate gap from the production twin: an internal mock of a type that generates no dependency tree keeps a
		// flat parameter for each type its own tree instantiates that nothing fulfills, outside every fill, as for a seam it
		// builds itself whose hole nothing fills, where the twin takes the seam's builder: flat parameters are its API, and
		// its own tree passes one value per name. Inside a fill it takes a builder, as its twin does. The other site of the
		// gap is `fillPlaces(insideSendableFunction:)`.
		// An internal mock's override of a receive only if available that only the calls of other modules' public mocks in its
		// tree make is named apart from the builders and the flat received parameters, which keep their labels beside it
		// (`mockRootParameterNames(of:)`), so that taking the override renames no parameter of `mock()`.
		let onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive: Set<Property> = if instantiable.generateMock == .public || receivedOnlyByPublicMockCalls.isEmpty {
			[]
		} else {
			Self.onlyIfAvailableReceivedProperties(onlyIfAvailableReceivedProperties, receivedOnlyBy: receivedOnlyByPublicMockCalls)
		}
		let seamMockBuilderLabelsOfOtherParameters = Set(forwardedDependencies.map(\.property.label))
			.union(rootDefaultParameters.map(\.label))
			.union(onlyIfAvailableReceivedProperties.lazy.filter { !onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive.contains($0) }.map(\.label))
			.union(instantiable.generatesDependencyTree ? [] : uncoveredParameters.map(\.label))
			.union([ReservedName.mockOverridesParameterName])
		// The builders the driver made once for the root's one filled call are the root's where the root adds no builder of
		// its own and none of its names is one of their labels: every claim then gives the label the driver's gave, and no
		// builder is called by a name apart (`SharedFilledCallBuilders`).
		let sharedFilledCallBuilders: SharedFilledCallBuilders? = if instantiable.generateMock != .public,
		                                                             let shared = treeNames.sharedFilledCallBuilders,
		                                                             !instantiable.generatesDependencyTree || uncoveredParameters.isEmpty,
		                                                             treeNames.fillPlaces.isEmpty,
		                                                             flatReceivedProperties.allSatisfy({ treeNames.passedUpBuilderFamilies[$0] == nil && !shared.labels.contains($0.label) }),
		                                                             shared.labels.isDisjoint(with: seamMockBuilderLabelsOfOtherParameters),
		                                                             shared.labels.isDisjoint(with: treeBindingNames),
		                                                             shared.labels.isDisjoint(with: namesDeclaredInBuilderFunctions),
		                                                             shared.labels.isDisjoint(with: treeNames.namesDeclaredInFills)
		{
			shared
		} else {
			nil
		}
		let seamMockBuilders: [MockRootParameters.SeamMockBuilder] = if let sharedFilledCallBuilders {
			sharedFilledCallBuilders.builders
		} else if instantiable.generateMock != .public {
			Self.seamMockBuilders(
				of: instantiable.generatesDependencyTree ? uncoveredParameters : [],
				fillPlaces: treeNames.fillPlaces,
				passedUpBuilders: treeNames.passedUpBuilderFamilies,
				otherParameterLabels: seamMockBuilderLabelsOfOtherParameters,
				flatReceivedProperties: flatReceivedProperties,
				filledFamilies: treeNames.filledFamiliesOfWorld ?? Self.filledFamilies(of: treeNames.filledCalls),
				typesDeclaredEscaping: typesDeclaredEscaping,
				builderFunctionNames: treeNames.builderFunctionNames,
				// The fills' labels name the builders apart only where a fill calls one; a builder `mock()` takes optional is
				// read by the calls inside fills too, so its name is apart from them whatever the fills call.
				namesBoundInTheTree: treeBindingNames.union(namesDeclaredInBuilderFunctions).union(treeNames.fillPlaces.isEmpty ? [] : treeNames.namesDeclaredInFills),
				namesBoundInTheFills: treeNames.namesDeclaredInFills,
			)
		} else {
			[]
		}
		let passedUpPropertiesBuiltBySeamMockBuilders = Set(seamMockBuilders.flatMap(\.passedUpProperties))
		flatReceivedProperties.removeAll { passedUpPropertiesBuiltBySeamMockBuilders.contains($0) }
		let builtProperties = Set(seamMockBuilders.flatMap(\.places).map(\.property))
		let flatUncoveredParameters = uncoveredParameters.filter { !builtProperties.contains($0.property) }

		var parameters = MockRootParameters(
			treeNames: treeNames,
			rootLabelMap: rootLabelMap,
			forwardedDependencies: forwardedDependencies,
			forwardedParameterDefaults: forwardedParameterDefaults,
			rootConstructionInitializer: rootConstructionInitializer,
			rootDefaultParameters: rootDefaultParameters,
			flatReceivedProperties: flatReceivedProperties,
			flatReceivedParameterMockDefaults: flatReceivedParameterMockDefaults,
			onlyIfAvailableReceivedProperties: onlyIfAvailableReceivedProperties,
			unavailableDependencyOverrideProperties: unavailableDependencyOverrideProperties,
			onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive: onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive,
			flatUncoveredParameters: flatUncoveredParameters,
			uncoveredParameters: uncoveredParameters,
			seamMockBuilders: seamMockBuilders,
			lazilyInstantiatedReceivedProperties: lazilyInstantiatedReceivedProperties,
			lazilyInstantiatedPropertyByInstanceBesideForwardedProperty: lazilyInstantiatedPropertyByInstanceBesideForwardedProperty,
			publicMockWrapperParameterByInstance: instantiable.generateMock == .public
				? Self.publicMockWrapperParameters(
					replacing: flatReceivedProperties + onlyIfAvailableReceivedProperties,
					lazilyInstantiatedReceivedProperties: lazilyInstantiatedReceivedProperties,
					besideForwardedProperties: lazilyInstantiatedPropertiesBesideForwardedProperties,
					receivedProperties: receivedProperties,
				)
				: [:],
			receivedOnlyByPublicMockCallsLeftOut: receivedOnlyByPublicMockCallsLeftOut,
			typesDeclaredEscaping: typesDeclaredEscaping,
			mockBuilders: mockBuilders,
		)
		parameters.filledCallBuildersByFamilyOfSharedCall = sharedFilledCallBuilders?.buildersByFamily
		return parameters
	}

	/// The wrapper a public mock takes in place of each of `parameters`, the received values it takes, that is the
	/// instance of a `LazilyInstantiated` or `SendableLazilyInstantiated` its tree receives, keyed by the parameter. A
	/// public mock takes such a value as the wrapper, as the type's initializer takes it, optional where the parameter
	/// is, so a caller hands its own wrapper and nothing builds the value before the tree reads it, as in production.
	///
	/// A type of the tree that receives the value by value reads the wrapper's instance where it is built
	/// (`instancesReadThroughPublicMockWrapperParameters(of:mockDefaults:)`), which only a wrapper the mock requires offers.
	///
	/// A deliberate gap from that rule, documented in `public-mock-builders.md`: the mock still takes the instance, and
	/// wraps it, where its tree receives the value in both wrapper kinds, which no one parameter holds; where the mock
	/// names the instance apart beside a forwarded property of its label; and where its tree receives the value only if
	/// available and also by value, since an optional wrapper offers no instance.
	static func publicMockWrapperParameters(
		replacing parameters: [Property],
		lazilyInstantiatedReceivedProperties: [Property],
		besideForwardedProperties: Set<Property>,
		receivedProperties: Set<Property>,
	) -> [Property: Property] {
		guard !lazilyInstantiatedReceivedProperties.isEmpty else { return [:] }
		var wrappersByInstance = [Property: Set<Property>]()
		for wrapper in lazilyInstantiatedReceivedProperties where !besideForwardedProperties.contains(wrapper.asUnwrappedProperty) {
			wrappersByInstance[wrapper.asValidatedForDependencyCycles.asUnwrappedProperty, default: []].insert(wrapper.asUnwrappedProperty)
		}
		var wrapperByParameter = [Property: Property]()
		for parameter in parameters {
			let instance = parameter.asUnwrappedProperty
			guard let wrappers = wrappersByInstance[instance],
			      wrappers.count == 1,
			      let wrapper = wrappers.first
			else { continue }
			if parameter.typeDescription.isOptional {
				guard !receivedProperties.contains(instance), !receivedProperties.contains(instance.asOptionalProperty) else { continue }
				wrapperByParameter[parameter] = wrapper.asOptionalProperty
			} else {
				wrapperByParameter[parameter] = wrapper
			}
		}
		return wrapperByParameter
	}

	/// The calls of other modules' public mocks in the tree of `treePropertyNodes` and inside their fills
	/// (`fillPlaces(insideSendableFunction:)`), in the order the calls' nodes are generated, with every label the fills' trees
	/// declare.
	static func fillPlaces(in treePropertyNodes: [MockTreeNames.PropertyNode]) -> (declaredLabels: Set<String>, calls: [FilledCall]) {
		var declaredLabels = Set<String>()
		var calls = [FilledCall]()
		// The records are in generation order, each before its children. Only a node that calls a public mock fills a
		// builder (`fillsABuilder`).
		for node in treePropertyNodes where node.generator.fillsABuilder {
			let callPlaces = node.generator.fillPlaces(insideSendableFunction: node.isInsideSendableFunction)
			declaredLabels.formUnion(callPlaces.declaredLabels)
			calls.append(FilledCall(generator: node.generator, isInsideSendableFunction: node.isInsideSendableFunction, enclosingCalls: []))
			calls += callPlaces.calls
		}
		return (declaredLabels, calls)
	}

	/// The builders an internal mock takes: for `uncoveredParameters`, the `@Instantiated` dependencies the tree of a type
	/// that generates its dependency tree cannot build, one per hole type and family, as the type's readable initializer
	/// takes them, and one per hole type and family that the tree's calls of other modules' public mocks pass up, as the
	/// readable initializer of the mock's production tree takes it, in label order. A place built inside a `@Sendable`
	/// function, or held in a `Sendable` wrapper, is the `@Sendable` family's. `mock()` lists them among its flat received
	/// parameters by label. A builder a call of another module's public mock passes up (`passedUpBuilders`) is the mock's
	/// builder of its hole type and family, and no parameter of its own (`passedUpProperties`), in whatever form the call
	/// passes it up, so the mock takes one builder per hole type and family, as its twin does, and a second call never
	/// renames the first's builder. Where the forms differ, the builder takes the type the twin takes (`parameterType(of:)`
	/// below), and a call whose form takes a value the builder does not is handed an adapter (`SeamMockBuilder.adapters`).
	///
	/// A builder is labeled from what it builds alone, as a seam's builder is (`DependencyTreeGenerator.stems(of:)`), with
	/// `_` appended while another parameter of `mock()` has the label (`otherParameterLabels`, and the flat received
	/// properties it is not). The body calls it by its label, unless a name the tree binds at any level has it
	/// (`namesBoundInTheTree`): then by a name of its own apart from every builder function of the tree, which `mock()`
	/// binds first.
	///
	/// The places inside the fills of the tree's calls (`fillPlaces`) join the families of the type's own places, so one
	/// builder serves every place of a hole type and family, and add families of their own.
	/// - Parameter passedUpBuilders: The family of each builder the calls pass up, by the property each call's leaf receives
	///   it as, with whether a `@Sendable` builder function captures it, which `mock()` takes `@Sendable`.
	static func seamMockBuilders(
		of uncoveredParameters: [MockRootParameters.UncoveredParameter],
		fillPlaces: [FillPlace],
		passedUpBuilders: [Property: MockLowering.PassedUpBuilderFamily],
		otherParameterLabels: Set<String>,
		flatReceivedProperties: [Property],
		filledFamilies: [FilledFamily],
		typesDeclaredEscaping: Set<TypeDescription>,
		builderFunctionNames: Set<String>,
		namesBoundInTheTree: Set<String>,
		namesBoundInTheFills: Set<String>,
	) -> [MockRootParameters.SeamMockBuilder] {
		var placesByFamily = [MockRootParameters.SeamMockBuilder.Family: [MockRootParameters.UncoveredParameter]]()
		var familiesInOrder = [MockRootParameters.SeamMockBuilder.Family]()
		for uncovered in uncoveredParameters {
			let family = MockRootParameters.SeamMockBuilder.Family(
				holeType: SeamSignature.HoleType(instantiatedType: uncovered.instantiatedType.spelledCanonically, builtType: uncovered.property.typeDescription.builtTypeOfWrapper.spelledCanonically),
				isSendable: uncovered.isSendableAutoclosure || uncovered.property.propertyType.isSendable,
			)
			if placesByFamily[family] == nil {
				familiesInOrder.append(family)
			}
			placesByFamily[family, default: []].append(uncovered)
		}
		var fillPlacesByFamily = [MockRootParameters.SeamMockBuilder.Family: [FillPlace]]()
		for fillPlace in fillPlaces {
			let family = MockRootParameters.SeamMockBuilder.Family(of: fillPlace)
			if placesByFamily[family] == nil, fillPlacesByFamily[family] == nil {
				familiesInOrder.append(family)
			}
			fillPlacesByFamily[family, default: []].append(fillPlace)
		}
		// The type a builder the calls pass up is taken as: `@Sendable` where a `@Sendable` builder function captures it, an
		// instantiator's `Builder` through its `Sendable` twin (`TypeDescription.asSendableBuilder`).
		func passedUpType(of property: Property) -> TypeDescription {
			passedUpBuilders[property]?.isCapturedBySendableFunction == true && !property.typeDescription.isSendableFunction ? property.typeDescription.asSendableBuilder : property.typeDescription
		}
		// Every builder the calls pass up joins the builder of its family, in the order of the flat received properties, which
		// is a sorted order; a family the mock builds no place of is a builder of its own, after those it builds places of.
		var passedUpPropertiesByFamily = [MockRootParameters.SeamMockBuilder.Family: [Property]]()
		for property in flatReceivedProperties {
			guard let family = passedUpBuilders[property]?.family else { continue }
			if placesByFamily[family] == nil, fillPlacesByFamily[family] == nil, passedUpPropertiesByFamily[family] == nil {
				familiesInOrder.append(family)
			}
			passedUpPropertiesByFamily[family, default: []].append(property)
		}
		// Each builder a call fills places of joins the builder of its family where the mock takes one; every other family is a
		// builder `mock()` takes optional, which replaces the calls' fills of its places where it is passed.
		guard !familiesInOrder.isEmpty || !filledFamilies.isEmpty else { return [] }
		GenerationWork.record(filledFamilies.count, by: .makingBuildersOfFilledFamilies)
		let requiredFamilies = Set(familiesInOrder)
		let optionalFamilies = filledFamilies.filter { !requiredFamilies.contains($0.family) }
		var holeTypes = [SeamSignature.HoleType]()
		for family in familiesInOrder where !holeTypes.contains(family.holeType) {
			holeTypes.append(family.holeType)
		}
		let stems = DependencyTreeGenerator.stems(of: holeTypes)
		let optionalStems = Self.stemsOfOptionalBuilders(
			of: optionalFamilies.map { ($0.family.holeType, $0.receivedProperty) },
			besideOwnHoleTypes: familiesInOrder.filter { passedUpPropertiesByFamily[$0] == nil }.map(\.holeType),
			passedUpHoleTypes: familiesInOrder.compactMap { family in passedUpPropertiesByFamily[family]?.first.map { (family.holeType, $0) } },
			requiredStems: stems,
		)
		// The type a family's builder is taken as: where its own places and the calls take it in one type, that type, and
		// where they take it in other forms of a builder that forwards one value – a plain place's builder beside an
		// `Instantiator`'s of a type that conforms to `Instantiable` by hand, which forwards its `ForwardedProperties` – the
		// type the twin takes, the form of its own places and of every place the calls pass up together. Calls whose places
		// forward different values are an error the mock root reports first
		// (`DependencyTreeGenerator.placesForwardingOtherValuesErrors`). A builder taken as a `@Sendable` builder function
		// captures it is of the `@Sendable` family and taken `@Sendable` (`passedUpType(of:)`), so it is one builder with the
		// `@Sendable` builder of its hole type, as an internal mock's own places of a hole type built both directly and inside
		// a `@Sendable` function share one `@Sendable` builder, where a seam's initializer takes a builder of each family.
		func parameterType(of family: MockRootParameters.SeamMockBuilder.Family) -> TypeDescription {
			let ownPlaceProperties = placesByFamily[family, default: []].map(\.property) + fillPlacesByFamily[family, default: []].map(\.dependency.property)
			let propertiesPassedUp = passedUpPropertiesByFamily[family, default: []]
			let agreedType = if ownPlaceProperties.isEmpty, let firstPassedUp = propertiesPassedUp.first {
				passedUpType(of: firstPassedUp).asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)
			} else {
				MockRootParameters.SeamMockBuilder.parameterType(ofPlaceProperties: ownPlaceProperties, in: family)
			}
			guard propertiesPassedUp.contains(where: { passedUpType(of: $0).strippingEscaping.asSource != agreedType.strippingEscaping.asSource }) else { return agreedType }
			return MockRootParameters.SeamMockBuilder.parameterType(
				ofPlaceProperties: ownPlaceProperties + propertiesPassedUp.flatMap { passedUpBuilders[$0]?.placeProperties ?? [] },
				in: family,
			)
		}
		let passedUpProperties = Set(passedUpPropertiesByFamily.values.flatMap(\.self))
		var labels = GeneratedNameAllocator(reserving: otherParameterLabels.union(flatReceivedProperties.filter { !passedUpProperties.contains($0) }.map(\.label)))
		var builders = familiesInOrder.map { family in
			let stem = stems[family.holeType, default: ""]
			let label = labels.claim(family.isSendable ? DependencyTreeGenerator.sendableBuilderLabel(ofStem: stem) : DependencyTreeGenerator.plainBuilderLabel(ofStem: stem))
			var builder = MockRootParameters.SeamMockBuilder(label: label, internalName: label, family: family, places: placesByFamily[family, default: []], fillPlaces: fillPlacesByFamily[family, default: []], passedUpProperties: passedUpPropertiesByFamily[family, default: []], parameterType: parameterType(of: family))
			builder.filledCallBuilders = filledFamilies.first { $0.family == family }?.callBuilders ?? []
			return builder
		}
		// The optional builders claim their labels after every builder `mock()` took before, so none of those labels moves.
		for filled in optionalFamilies {
			let stem = optionalStems[filled.family.holeType, default: ""]
			let label = labels.claim(filled.family.isSendable ? DependencyTreeGenerator.sendableBuilderLabel(ofStem: stem) : DependencyTreeGenerator.plainBuilderLabel(ofStem: stem))
			var builder = MockRootParameters.SeamMockBuilder(label: label, internalName: label, family: filled.family, places: [], fillPlaces: [], passedUpProperties: [], parameterType: MockRootParameters.SeamMockBuilder.parameterType(ofPlaceProperties: filled.placeProperties, in: filled.family))
			builder.filledCallBuilders = filled.callBuilders
			builder.isOptional = true
			builders.append(builder)
		}
		builders.sort { $0.label < $1.label }
		// A builder whose label a name of the tree has is called by a name apart from every builder function of the tree.
		let namesBoundInTheTreeAndFills = namesBoundInTheTree.union(namesBoundInTheFills)
		var names = GeneratedNameAllocator(reserving: builderFunctionNames.union(namesBoundInTheTreeAndFills))
		for index in builders.indices where (builders[index].filledCallBuilders.isEmpty ? namesBoundInTheTree : namesBoundInTheTreeAndFills).contains(builders[index].label) {
			builders[index].internalName = names.claim(functionName(toBuildPropertyNamed: builders[index].label))
		}
		// A call that passes a builder up in a form that takes a value, where the builder takes nothing, is handed an adapter,
		// named apart from the builders, the tree's builder functions and the locals `mock()` binds for its parameters.
		names.reserve(otherParameterLabels.union(flatReceivedProperties.map(\.label)).map { functionName(toBuildPropertyNamed: $0) })
		// Whether a builder of `builderType` takes a value: a wrapper's `Builder`, where a builder that takes nothing is a
		// function type.
		func takesValue(_ builderType: TypeDescription) -> Bool {
			if case .nested = builderType.strippingEscaping {
				true
			} else {
				false
			}
		}
		for index in builders.indices where !takesValue(builders[index].parameterType) {
			for property in builders[index].passedUpProperties where takesValue(passedUpType(of: property)) {
				builders[index].adapters.append(.init(
					property: property,
					name: names.claim(functionName(toBuildPropertyNamed: builders[index].label)),
					typeDescription: passedUpType(of: property).strippingEscaping,
				))
			}
		}
		return builders
	}

	/// The families `filledCalls` fill places of, in the sorted order of the properties the calls would receive their
	/// builders as (`FilledFamily.receivedProperty`), as a lifted gate would pass them up.
	static func filledFamilies(of filledCalls: [FilledCall]) -> [FilledFamily] {
		var filledFamilies = [FilledFamily]()
		var indexByFamily = [MockRootParameters.SeamMockBuilder.Family: Int]()
		for filledCall in filledCalls {
			guard let publicMockCall = filledCall.generator.publicMockCall else { continue }
			for (builder, family) in filledCall.filledBuilders {
				guard let receivedProperty = publicMockCall.passedParameters.first(where: { $0.builder?.label == builder.label })?.dependency.property else { continue }
				let callBuilder = MockRootParameters.SeamMockBuilder.FilledCallBuilder(call: ObjectIdentifier(filledCall.generator), label: builder.label)
				let placeProperties = MockRootParameters.SeamMockBuilder.PassedUpBuilder(family: family, calledBuilders: [(builder, publicMockCall.calledBuilders)]).placeProperties
				if let index = indexByFamily[family] {
					filledFamilies[index].callBuilders.append(callBuilder)
					filledFamilies[index].placeProperties += placeProperties
					filledFamilies[index].receivedProperty = min(filledFamilies[index].receivedProperty, receivedProperty)
				} else {
					indexByFamily[family] = filledFamilies.count
					filledFamilies.append(FilledFamily(family: family, callBuilders: [callBuilder], placeProperties: placeProperties, receivedProperty: receivedProperty))
				}
			}
		}
		// A call that re-enters an enclosing call's level function passes what the enclosing call passes, so reads the builder of
		// the enclosing call's family, or of its `@Sendable` twin where the call is made inside a `@Sendable` function.
		for filledCall in filledCalls {
			for reentered in filledCall.reenteredBuilders {
				let enclosingCall = ObjectIdentifier(reentered.enclosingCall)
				guard let enclosingIndex = filledFamilies.firstIndex(where: { $0.callBuilders.contains { $0.call == enclosingCall && $0.label == reentered.enclosingLabel } }) else { continue }
				let callBuilder = MockRootParameters.SeamMockBuilder.FilledCallBuilder(call: ObjectIdentifier(filledCall.generator), label: reentered.label)
				let enclosingFamily = filledFamilies[enclosingIndex].family
				let family = MockRootParameters.SeamMockBuilder.Family(holeType: enclosingFamily.holeType, isSendable: enclosingFamily.isSendable || filledCall.isInsideSendableFunction)
				if let index = indexByFamily[family] {
					filledFamilies[index].callBuilders.append(callBuilder)
				} else {
					indexByFamily[family] = filledFamilies.count
					filledFamilies.append(FilledFamily(family: family, callBuilders: [callBuilder], placeProperties: filledFamilies[enclosingIndex].placeProperties, receivedProperty: filledFamilies[enclosingIndex].receivedProperty))
				}
			}
		}
		return FilledFamily.sortedByReceivedProperty(filledFamilies)
	}

	/// The stems of the hole types of the builders `mock()` takes optional, each with the property a call would receive its
	/// builder as, in sorted order: from one pass over every hole type of the mock's builders, in the order a lifted gate's
	/// mock would read them (its own and its fills' places, then what its calls pass up in the sorted order of the properties
	/// they are received as), unless that pass would rename one of `requiredStems`, those of the builders the mock takes
	/// required, which then keep theirs while the optional builders' hole types take stems from a pass over themselves
	/// alone.
	static func stemsOfOptionalBuilders(
		of optionalHoleTypes: [(holeType: SeamSignature.HoleType, receivedProperty: Property)],
		besideOwnHoleTypes ownHoleTypes: [SeamSignature.HoleType],
		passedUpHoleTypes: [(holeType: SeamSignature.HoleType, receivedProperty: Property)],
		requiredStems: [SeamSignature.HoleType: String],
	) -> [SeamSignature.HoleType: String] {
		guard !optionalHoleTypes.isEmpty else { return [:] }
		var unionHoleTypes = [SeamSignature.HoleType]()
		for holeType in ownHoleTypes + (passedUpHoleTypes + optionalHoleTypes).sorted(by: { $0.receivedProperty < $1.receivedProperty }).map(\.holeType) where !unionHoleTypes.contains(holeType) {
			unionHoleTypes.append(holeType)
		}
		let unionStems = DependencyTreeGenerator.stems(of: unionHoleTypes)
		if requiredStems.allSatisfy({ unionStems[$0.key] == $0.value }) {
			return unionStems
		} else {
			var optionalOnly = [SeamSignature.HoleType]()
			for (holeType, _) in optionalHoleTypes where !optionalOnly.contains(holeType) {
				optionalOnly.append(holeType)
			}
			return DependencyTreeGenerator.stems(of: optionalOnly)
		}
	}

	// MARK: Mock scope context

	// MARK: MockConstruction

	/// How a mock builds one type: the initializer or hand-written mock it calls and the values worked out from it,
	/// which do not depend on the property a node builds. Every node of a type built the same way within one mock root's
	/// tree shares one (`MockConstructions`), so a tree with a node per path holds these once per type, not once per
	/// node.
	final class MockConstruction: Sendable {
		/// The declaration the construction was worked out from, which a node that shares it must equal.
		let instantiable: Instantiable
		/// Whether a compatible user-defined mock method exists for this type.
		let useMockInitializer: Bool
		/// `PublicMockCall.typesDeclaredEscaping` of the node's call, which `builderParameterTypes` reads.
		let builderTypesDeclaredEscaping: Set<TypeDescription>
		let isExtensionBased: Bool
		let defaultParameters: [DefaultParameter]
		let constructionAttributes: String?
		let dependencies: [Dependency]
		let constructionReturnType: TypeDescription
		let customMockName: String?
		let concreteType: TypeDescription
		let sourceFilePath: String?
		let mockDeclarationLocation: Dependency.DeclarationLocation?
		let forwardedProperties: Set<Property>
		/// The labels of `dependencies`.
		let dependencyInnerLabels: Set<String>
		/// Construction arguments surfaced at the mock call site, with elided non-dependency defaults removed (`Self.isElidedInCallSite`).
		let callSiteArguments: [Initializer.Argument]
		/// The parameter types of the builder closures that override how a node is built, one per call-site argument.
		let builderParameterTypes: [TypeDescription]

		init(
			instantiable: Instantiable,
			useMockInitializer: Bool,
			builderTypesDeclaredEscaping: Set<TypeDescription>,
		) {
			self.instantiable = instantiable
			self.useMockInitializer = useMockInitializer
			self.builderTypesDeclaredEscaping = builderTypesDeclaredEscaping
			let constructionInitializer: Initializer? = if useMockInitializer, let mockInitializer = instantiable.mockInitializer {
				mockInitializer
			} else {
				instantiable.initializer
			}
			let constructionArguments = constructionInitializer?.arguments ?? []
			defaultParameters = constructionInitializer.map { constructionInitializer in
				DefaultParameter.defaultParameters(
					of: constructionInitializer,
					dependencies: instantiable.dependencies,
				)
			} ?? []
			constructionAttributes = constructionInitializer?.spelledAttributes
			isExtensionBased = instantiable.declarationType.isExtension
			dependencies = instantiable.dependencies
			constructionReturnType = (useMockInitializer ? instantiable.mockCallReturnType : nil) ?? instantiable.concreteInstantiable
			customMockName = instantiable.customMockName
			concreteType = instantiable.concreteInstantiable
			sourceFilePath = instantiable.sourceFilePath
			mockDeclarationLocation = instantiable.mockDeclarationLocation
			// Collect forwarded properties for Instantiator edges.
			forwardedProperties = Set(
				instantiable.dependencies
					.filter { $0.source == .forwarded }
					.map(\.property),
			)
			let dependencyInnerLabels = Set(instantiable.dependencies.map(\.property.label))
			self.dependencyInnerLabels = dependencyInnerLabels
			let callSiteArguments = constructionArguments.filter { argument in
				!ScopeGenerator.isElidedInCallSite(argument, dependencyInnerLabels: dependencyInnerLabels)
			}
			self.callSiteArguments = callSiteArguments
			// The override closure of a call of another module's public mock passes what it is handed on to that `mock()`, so
			// a function spelled as a name, such as an erased instantiator's `Builder`, is handed `@escaping` where the called
			// mock takes it so (`PublicMockCall.typesDeclaredEscaping`).
			// A deliberate gap beside `MockedTypeSpellings`, which spells what the mock root binds as the mocked type does, or
			// as the most explicit of the tree's receivers does: the closure takes each argument as the initializer declares
			// it, so a protocol the type spells without `any`, which the mocked type or another receiver spells with it, warns
			// here in a module that enables the `ExistentialAny` upcoming feature. The argument reads whichever declaration of
			// its label is nearest above the node, which a type between the node and the mock root can declare in a spelling of
			// its own, and which the node is not told. The bindings of the arguments in the type's builder function share the
			// gap (`emitReceiverBindings`).
			builderParameterTypes = callSiteArguments.map { argument in
				(argument.typeDescription.strippingEscaping.autoclosureValueType ?? argument.typeDescription).asFunctionParameter(amongTypesDeclaredEscaping: builderTypesDeclaredEscaping)
			}
		}
	}

	/// The constructions one mock root's tree has worked out so far, by concrete type and whether the hand-written mock
	/// builds it, so that a node shares the construction of an earlier node of its type built the same way. A value,
	/// handed down the tree's walk and back, so no task shares it.
	struct MockConstructions: Sendable {
		private struct Key: Hashable {
			let concreteType: TypeDescription
			let useMockInitializer: Bool
		}

		private var constructionsByKey = [Key: [MockConstruction]]()

		/// The construction of `instantiable` built as `useMockInitializer` says, an earlier one where the declaration and
		/// the call's escaping types are equal to its, else a new one, which later nodes share.
		mutating func construction(
			of instantiable: Instantiable,
			useMockInitializer: Bool,
			builderTypesDeclaredEscaping: Set<TypeDescription>,
		) -> MockConstruction {
			let key = Key(concreteType: instantiable.concreteInstantiable, useMockInitializer: useMockInitializer)
			for construction in constructionsByKey[key, default: []] where construction.builderTypesDeclaredEscaping == builderTypesDeclaredEscaping && construction.instantiable == instantiable {
				return construction
			}
			let construction = MockConstruction(
				instantiable: instantiable,
				useMockInitializer: useMockInitializer,
				builderTypesDeclaredEscaping: builderTypesDeclaredEscaping,
			)
			constructionsByKey[key, default: []].append(construction)
			return construction
		}
	}

	// MARK: Mock configuration

	/// The nested configuration struct name (used in struct definitions).
	static let mockConfigurationStructName = "SafeDIMockConfiguration"

	/// Whether this argument is a non-dependency defaulted parameter that the
	/// mock call site elides: a `_`-labeled one, or a throwing `@autoclosure`
	/// whose default throws (`Initializer.Argument.isLeftToItsDefault`). Elided parameters are
	/// filled in by Swift's default-argument thunk in the callee's
	/// declaration context, which preserves `Self`-binding and unqualified
	/// name lookup inside the default expression. Dependency parameters
	/// (even when shaped `_ dep: Dep = …`) are never elided — the override
	/// flow must thread the resolved binding through to the callee.
	/// `validateUnlabeledDefaultShape` on the macro rejects the shapes
	/// where eliding would produce an uncallable signature (non-trailing
	/// `_`-labeled default).
	fileprivate static func isElidedInCallSite(_ argument: Initializer.Argument, dependencyInnerLabels: Set<String>) -> Bool {
		argument.isLeftToItsDefault
			&& !dependencyInnerLabels.contains(argument.innerLabel)
	}

	/// A payload bound before a mock node's builder function, inside the builder function of the node above
	/// (`valuesBindingsBeforeBuilderFunction`).
	struct MockValuesBinding: Sendable {
		let binding: SeamHoles.ValuesBinding
		/// The by-value properties whose fields read the instance of the `LazilyInstantiated` their label names.
		let lazilyInstantiatedInstanceProperties: Set<Property>

		/// The line that binds the payload. A label in `bindingNamesPassedByName`, the bindings the node above is passed
		/// by name (`receivedBindingNamesPassedByName(to:flatParameterDisambiguationMap:lazilyInstantiatedBindingNames:)`),
		/// is read under that name: its builder function does not bind the label again, so the label there names a
		/// farther declaration than the one the node above received, which its level carries.
		/// A field of a wrapper the mock binds apart from its instance's label is read under the name
		/// `lazilyInstantiatedBindingNames` gives it there.
		func line(bindingNamesPassedByName: [String: String], lazilyInstantiatedBindingNames: [String: [TypeDescription: String]]) -> String {
			binding.line(readingInstancesOf: lazilyInstantiatedInstanceProperties, bindingNamesPassedByName: bindingNamesPassedByName, lazilyInstantiatedBindingNames: lazilyInstantiatedBindingNames)
		}
	}

	// MARK: OnlyIfAvailableOverride

	/// A property a mock root's tree receives only if available that nothing in the mock provides.
	/// The generated `mock()` reads it from an optional `SafeDIOverrides` field, which defaults to `nil`,
	/// into a binding of the same name, and hands it to the receivers of the property.
	struct OnlyIfAvailableOverride {
		/// The property the tree receives: a `@Received(onlyIfAvailable: true)` property, or the
		/// non-optional fulfilling property of an `onlyIfAvailable` alias.
		let receivedProperty: Property
		/// The type of the field and the binding: `receivedProperty`'s type, made optional.
		let typeDescription: TypeDescription
		/// The name of the field and the binding (see `onlyIfAvailableOverrides(for:namedAfter:namesInMockScope:reservedNames:)`).
		let name: String
	}

	/// A directed edge in the global type-reference graph that, when removed,
	/// breaks a cycle. Computed once globally (one back-edge per strongly-connected
	/// component of size > 1) and applied uniformly when generating every type's
	/// configuration struct.
	struct CycleEdge: Hashable {
		let parent: String
		let child: String
	}

	/// A concrete type, and whether it is built with its hand-written mock.
	struct ConstructedType: Hashable {
		let concreteType: TypeDescription
		let usesMockInitializer: Bool
	}

	/// The builder `mock()` takes for each place of a public mock of another module that a fill of one of `calls` builds
	/// inline, as `holeBuildersByInlinePlace(in:buildersByFamily:foreignPublicMocks:)` finds them outside every fill, keyed
	/// by the place's scope generator, which the fill's code reads (`propertyCode`). A call inside a fill is one of `calls`
	/// itself, so each fill's tree is walked down to the calls it makes.
	static func holeBuildersByInlinePlaceInFills(
		of calls: [FilledCall],
		buildersByFamily: [MockRootParameters.SeamMockBuilder.Family: FillPlaceBindings.HoleBuilder],
		foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock],
	) throws -> [ObjectIdentifier: FillPlaceBindings.HoleBuilder] {
		guard !buildersByFamily.isEmpty, !foreignPublicMocks.isEmpty else { return [:] }
		var holeBuilders = [ObjectIdentifier: FillPlaceBindings.HoleBuilder]()
		var declaringModulesSight = DeclaringModulesSight()
		// Each scope with whether it is built inside a `@Sendable` function, the public mock built inline nearest above it,
		// and the type its declaration instantiates, which a `fulfilledByType:` names.
		var generatorsToVisit = [(generator: ScopeGenerator, isInsideSendableFunction: Bool, publicMockBuiltInline: SeamResolution.ForeignPublicMock?, instantiatedType: TypeDescription?)]()
		for call in calls {
			for fill in call.generator.propertiesToGenerate where fill.fillHole != nil && fill.fillEmitsCode {
				let fillIsInsideSendableFunction = call.isInsideSendableFunction || call.generator.buildsInSendableFunction(ofFill: fill)
				generatorsToVisit += fill.propertiesToGenerate.map { ($0, fillIsInsideSendableFunction, nil, nil) }
			}
		}
		while let (generator, isInsideSendableFunction, publicMockBuiltInline, declaredInstantiatedType) = generatorsToVisit.popLast() {
			// A scope that closes a cycle builds nothing, and a call's places are the call's.
			guard case let .property(instantiable, property, _, _, false, _) = generator.scopeData, generator.publicMockCall == nil else { continue }
			let instantiatedType = declaredInstantiatedType ?? property.typeDescription.asInstantiatedType
			if let publicMockBuiltInline,
			   try !declaringModulesSight.sees(instantiatedType, declaredBesides: publicMockBuiltInline)
			{
				let family = MockRootParameters.SeamMockBuilder.Family(
					holeType: SeamSignature.HoleType(instantiatedType: instantiatedType.spelledCanonically, builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically),
					isSendable: isInsideSendableFunction || property.propertyType.isSendable,
				)
				holeBuilders[ObjectIdentifier(generator)] = buildersByFamily[family]
			}
			let enclosingPublicMock = foreignPublicMocks[instantiable.concreteInstantiable] ?? publicMockBuiltInline
			let instantiatedTypes = Dictionary(instantiable.dependencies.map { ($0.property, $0.asInstantiatedType) }, uniquingKeysWith: { first, _ in first })
			let childIsInsideSendableFunction = isInsideSendableFunction || generator.buildsInSendableFunction
			generatorsToVisit += generator.propertiesToGenerate.map { child in
				(child, childIsInsideSendableFunction, enclosingPublicMock, child.property.flatMap { instantiatedTypes[$0] })
			}
		}
		return holeBuilders
	}

	/// What the module that declares a public mock built inline sees, resolved once per module and only for a module whose
	/// public mock a tree builds inline (`SeamResolution.ForeignPublicMock.visibleDeclarations`), which the walks of the
	/// places built inline inside and outside fills both read.
	struct DeclaringModulesSight {
		/// Whether the module that declares `publicMock` sees an instantiable of `type`: a type it sees is not a hole of it.
		mutating func sees(_ type: TypeDescription, declaredBesides publicMock: SeamResolution.ForeignPublicMock) throws -> Bool {
			if let instantiables = instantiablesByModule[publicMock.declaringModule] {
				return instantiables[type] != nil
			} else {
				let instantiables = try publicMock.visibleDeclarations().instantiables
				instantiablesByModule[publicMock.declaringModule] = instantiables
				return instantiables[type] != nil
			}
		}

		private var instantiablesByModule = [ModuleIdentity: [TypeDescription: Instantiable]]()
	}

	/// The `@Instantiated` dependencies of a mock's types that the mock cannot build, which `mock()` takes as
	/// parameters, one for each label and type, in the order they are found.
	private struct UncoveredDependencies {
		private(set) var properties = [Property]()
		/// The type each parameter is spelled with.
		private(set) var typeSources = [String]()
		/// The type each dependency instantiates, which no `@Instantiable` declaration fulfills.
		private(set) var instantiatedTypes = [TypeDescription]()
		/// Each dependency.
		private(set) var dependencies = [Dependency]()
		/// The indices of the dependencies whose label a builder function around a type passed them declares.
		private(set) var indicesHiddenWhereReferenced = Set<Int>()
		/// The indices of the dependencies that a type built inside a `@Sendable` builder function instantiates
		/// (`MockRootParameters.UncoveredParameter.isSendableAutoclosure`).
		private(set) var indicesInstantiatedInSendableFunction = Set<Int>()

		/// Adds a dependency the lowering's walk lists once, having merged every type that creates it
		/// (`MockTreeNames.uncoveredDependencies`), so no dependency is added twice.
		mutating func add(_ dependency: Dependency, isHiddenWhereReferenced: Bool, isInstantiatedInSendableFunction: Bool) {
			let property = dependency.property
			let index = properties.count
			properties.append(property)
			// Route through `asFunctionParameter` so closure types surface
			// as `@escaping` — matching the `rootDefaultParameters` and
			// flat-received emission conventions. Idempotent for non-closures.
			typeSources.append(property.propertyType.isConstant
				? property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asFunctionParameter.asSource
				: property.typeDescription.asFunctionParameter.asSource)
			instantiatedTypes.append(dependency.asInstantiatedType)
			dependencies.append(dependency)
			if isHiddenWhereReferenced {
				indicesHiddenWhereReferenced.insert(index)
			}
			if isInstantiatedInSendableFunction {
				indicesInstantiatedInSendableFunction.insert(index)
			}
		}
	}

	// MARK: Mock Parameter Naming

	/// Computes disambiguated property labels for the properties of a list of nodes at the same scope level.
	/// Nodes that share a `propertyLabel` are named by `identifierSafeNames`, preferring the
	/// type each node builds and falling back to its property type: a mock root that declares
	/// `x: X` itself can also be given a promoted `x: Instantiator<X>` or `x: LazilyInstantiated<X>`,
	/// and each needs its own name. A disambiguated label is never one of `reservedNames`.
	/// - Parameter parametersKeepingTheirLabels: The parameters of the function whose body binds `nodes` that
	///   keep their labels, which a node's binding would hide: a mock root's `@Forwarded` and default-valued
	///   parameters. A node that shares a label with one is named apart from it, as from a sibling: a mocked
	///   type that forwards `x: X` while a dependency it receives requires `x: Instantiator<X>` gets the entry
	///   `x_Instantiator__X`.
	/// Returns a dictionary mapping each node's label and property type to its disambiguated label.
	static func disambiguatePropertyLabels(
		forProperties nodes: [Property],
		besideParametersKeepingTheirLabels parametersKeepingTheirLabels: [Property] = [],
		reservedNames: Set<String> = [],
	) -> [String: [TypeDescription: String]] {
		let labels = nodes.map(\.label)
		let parameterLabels = Set(parametersKeepingTheirLabels.map(\.label))
		let collidingLabels = collidingLabels(in: labels).union(parameterLabels.intersection(labels))
		let collidingNodes = nodes.filter { collidingLabels.contains($0.label) }
		let collidingNames = identifierSafeNames(
			for: collidingNodes.map {
				let instantiatedTypeDescription = $0.typeDescription.asInstantiatedType
				return (
					label: $0.label,
					suffixTypes: [instantiatedTypeDescription.simplified, instantiatedTypeDescription, $0.typeDescription],
				)
			},
			besideEntriesKeepingTheirNames: parametersKeepingTheirLabels.compactMap { parameter in
				guard collidingLabels.contains(parameter.label) else { return nil }
				let instantiatedTypeDescription = parameter.typeDescription.asInstantiatedType
				return (
					label: parameter.label,
					suffixTypes: [instantiatedTypeDescription.simplified, instantiatedTypeDescription, parameter.typeDescription],
				)
			},
			// Labels that don't need disambiguation stay as they are, and so do the parameters' labels.
			reservedNames: Set(labels).subtracting(collidingLabels).union(parameterLabels).union(reservedNames),
		)
		var result = [String: [TypeDescription: String]]()
		for node in nodes where !collidingLabels.contains(node.label) {
			result[node.label, default: [:]][node.typeDescription] = node.label
		}
		for (node, name) in zip(collidingNodes, collidingNames) {
			result[node.label, default: [:]][node.typeDescription] = name
		}
		return result
	}

	/// The names `properties`, the property children of one scope whose labels are `labels`, are bound to:
	/// each property’s label, disambiguated as `labelMap`, from `disambiguatePropertyLabels`, names it when
	/// siblings or a parameter that keeps its label share it.
	static func bindingNames(
		of properties: [Property],
		labels: Set<String>,
		labelMap: [String: [TypeDescription: String]],
	) -> Set<String> {
		guard labels.count < properties.count
			|| labelMap.contains(where: { label, namesByTypeDescription in namesByTypeDescription.values.contains { $0 != label } })
		else { return labels }
		return Set(properties.map { labelMap[$0.label]?[$0.typeDescription] ?? $0.label })
	}

	/// The overrides of a mock root's `onlyIfAvailable` received properties, one per property, in the
	/// order of `receivedProperties`, each named for its `SafeDIOverrides` field and its `mock()` binding.
	///
	/// An override is named by its label, unless the label is one of `namesInMockScope` – a `mock()`
	/// parameter the binding would hide, or a binding of the root's tree it would redeclare – or another
	/// override has the same label. Those overrides are named apart by `identifierSafeNames`, as sibling
	/// entries are: by the label followed by the type of the field, never taking a name in
	/// `namesInMockScope`, in `reservedNames`, or that another override is named by. Every input is a label
	/// or a type of the mock root's scope, in an order fixed by them, so the names depend only on what the
	/// declarations say.
	/// - Parameter lazilyInstantiatedPropertyByInstance: The `LazilyInstantiated` a property is the instance of, when
	///   the override is named after it rather than after its own type.
	// D1 lane hook (lane D): the lowering names the overrides and parameters of `mock()` apart as the emitter does.
	static func onlyIfAvailableOverrides(
		for receivedProperties: [Property],
		namedAfter lazilyInstantiatedPropertyByInstance: [Property: Property],
		namesInMockScope: Set<String>,
		reservedNames: Set<String>,
	) -> [OnlyIfAvailableOverride] {
		let typeDescriptions = receivedProperties.map { property in
			property.typeDescription.isOptional ? property.typeDescription : .optional(property.typeDescription)
		}
		let names = namesApart(
			preferredNames: receivedProperties.map(\.label),
			typeDescriptions: receivedProperties.indices.map { index in
				lazilyInstantiatedPropertyByInstance[receivedProperties[index]].map { .optional($0.typeDescription) } ?? typeDescriptions[index]
			},
			namesInScope: namesInMockScope,
			reservedNames: reservedNames,
		)
		return receivedProperties.indices.map { index in
			OnlyIfAvailableOverride(
				receivedProperty: receivedProperties[index],
				typeDescription: typeDescriptions[index],
				name: names[index],
			)
		}
	}

	/// The names of entries bound in one scope, in the order of `preferredNames`: each entry's preferred name,
	/// unless another entry prefers it too, it is one of `namesInScope`, or the entry is in `hiddenEntries`, whose
	/// preferred name a declaration hides where the entry is referenced. Those entries are named apart by
	/// `identifierSafeNames`: by the preferred name followed by the entry's type in `typeDescriptions`, never
	/// taking a name in `namesInScope`, in `reservedNames`, or that another entry prefers or is named by.
	// D1 lane hook (lane D): the lowering names the parameters of `mock()` apart as the emitter does.
	static func namesApart(
		preferredNames: [String],
		typeDescriptions: [TypeDescription],
		namesInScope: Set<String>,
		reservedNames: Set<String>,
		hiddenEntries: Set<Int> = [],
	) -> [String] {
		let collidingNames = collidingLabels(in: preferredNames).union(namesInScope.intersection(preferredNames))
		guard !collidingNames.isEmpty || !hiddenEntries.isEmpty else { return preferredNames }
		let collidingIndices = preferredNames.indices.filter { collidingNames.contains(preferredNames[$0]) || hiddenEntries.contains($0) }
		let disambiguatedNames = identifierSafeNames(
			for: collidingIndices.map { index in
				(label: preferredNames[index], suffixTypes: [typeDescriptions[index].simplified, typeDescriptions[index]])
			},
			reservedNames: namesInScope.union(reservedNames).union(preferredNames),
		)
		var names = preferredNames
		for (index, name) in zip(collidingIndices, disambiguatedNames) {
			names[index] = name
		}
		return names
	}

	/// The labels that appear more than once in `labels`.
	private static func collidingLabels(in labels: [String]) -> Set<String> {
		var seenLabels = Set<String>()
		var collidingLabels = Set<String>()
		for label in labels where !seenLabels.insert(label).inserted {
			collidingLabels.insert(label)
		}
		return collidingLabels
	}

	/// Returns the disambiguated property label for a node, given a disambiguation map.
	static func disambiguatedLabel(
		for property: Property,
		labelMap: [String: [TypeDescription: String]],
	) -> String {
		// safedi-source-rule: allow forceUnwrap — every caller passes the `labelMap` that `disambiguatePropertyLabels` made of properties that include `property`, and it names each of them.
		labelMap[property.label]![property.typeDescription]!
	}

	/// Names apart entries that share a label, deriving every name from type structure so that
	/// each is a valid Swift identifier no matter how its types are spelled.
	///
	/// Each entry lists suffix types in order of preference. An entry is named
	/// `<label>_<suffix type’s asIdentifier>` with the first suffix type whose `asIdentifier`
	/// no other entry with its label shares at the same position, nor any of
	/// `entriesKeepingTheirNames` with its label, or with its last suffix type when every position
	/// is shared. Then, in entry order, underscores are appended until the name is neither reserved
	/// nor already given to an earlier entry. `entriesKeepingTheirNames` are not named: they list
	/// their suffix types only so that an entry is named apart from them as from a sibling, and
	/// list as many as each entry.
	///
	/// - Parameter step: The step whose work the naming counts as (`GenerationWork`), or `nil` where it is not counted: the
	///   callers that name builder functions and a mock's parameters as code is emitted, which no test of the work measures.
	static func identifierSafeNames(
		for entries: [(label: String, suffixTypes: [TypeDescription])],
		besideEntriesKeepingTheirNames entriesKeepingTheirNames: [(label: String, suffixTypes: [TypeDescription])] = [],
		reservedNames: Set<String>,
		countingWorkAs step: GenerationWork.Step? = nil,
	) -> [String] {
		let suffixesPerEntry = entries.map { $0.suffixTypes.map(\.asIdentifier) }
		// How many entries share each label and suffix at each position, and the suffixes of the entries keeping their
		// names, found once for every entry to look up: scanning every entry for every entry grew with the square of the
		// entries, which a seam with a place at thousands of sites has.
		var entryCounts = [LabeledSuffix: Int]()
		for (entry, suffixes) in zip(entries, suffixesPerEntry) {
			for (position, suffix) in suffixes.enumerated() {
				entryCounts[LabeledSuffix(label: entry.label, position: position, suffix: suffix), default: 0] += 1
			}
		}
		var suffixesKeepingTheirNames = Set<LabeledSuffix>()
		for entry in entriesKeepingTheirNames {
			for (position, suffixType) in entry.suffixTypes.enumerated() {
				suffixesKeepingTheirNames.insert(LabeledSuffix(label: entry.label, position: position, suffix: suffixType.asIdentifier))
			}
		}
		GenerationWork.record(suffixesPerEntry.joined().count + entriesKeepingTheirNames.map(\.suffixTypes.count).reduce(0, +), by: step)
		let sharedEntryCounts = GenerationWork.Shared(entryCounts)
		let sharedSuffixesKeepingTheirNames = GenerationWork.Shared(suffixesKeepingTheirNames)
		var takenNames = reservedNames
		return entries.indices.map { index in
			let suffixes = suffixesPerEntry[index]
			let suffix = suffixes.indices.first { position in
				let entryCountBySuffix = GenerationWork.taking(sharedEntryCounts, by: step)
				let suffixesOfEntriesKeepingTheirNames = GenerationWork.taking(sharedSuffixesKeepingTheirNames, by: step)
				let labeledSuffix = LabeledSuffix(label: entries[index].label, position: position, suffix: suffixes[position])
				// The entry itself is the one entry with its label and suffix at this position.
				return entryCountBySuffix[labeledSuffix, default: 0] == 1 && !suffixesOfEntriesKeepingTheirNames.contains(labeledSuffix)
			}.map { suffixes[$0] } ?? suffixes[suffixes.count - 1]
			var name = "\(entries[index].label)_\(suffix)".spelledAsJoinedIdentifier
			while takenNames.contains(name) {
				name = "\(name)_".spelledAsJoinedIdentifier
			}
			takenNames.insert(name)
			return name
		}
	}

	/// A suffix an entry of `identifierSafeNames(for:besideEntriesKeepingTheirNames:reservedNames:countingWorkAs:)` could be
	/// named with: its label, the suffix type's position among the entry's, and that type's `asIdentifier`.
	private struct LabeledSuffix: Hashable {
		let label: String
		let position: Int
		let suffix: String
	}

	/// `expression` as the default of an `@autoclosure` parameter: parenthesized when it is a closure literal, which
	/// Swift otherwise reads as the autoclosure itself, so that `(() -> Void)? = {}` would declare a closure that
	/// returns `()`. In parentheses, it is the value the autoclosure returns.
	static func autoclosureDefault(_ expression: String) -> String {
		var parser = Parser(expression)
		return if ExprSyntax.parse(from: &parser).is(ClosureExprSyntax.self) {
			"(\(expression))"
		} else {
			expression
		}
	}

	// MARK: Mock Override Reads

	/// Reads `safeDIOverrides` values into locals declared before the outermost
	/// `@Sendable` builder function of a sendable subtree.
	///
	/// `SafeDIOverrides` is not `Sendable` whenever any of its stored closures
	/// is not, so code lexically inside a `@Sendable` function — at any depth,
	/// including inside builder functions of nested instantiators — must not
	/// reference it. Every value in a sendable subtree's configuration is
	/// `Sendable`: its closures are generated `@Sendable`, and each of its
	/// defaults is stored as a `@Sendable` closure that the function calls
	/// (`generateConfigurationStruct`). So each value is read into a local
	/// outside the function and the function captures the local instead.
	///
	/// The mock body walk asks the extractor for a local each time it would
	/// otherwise read `safeDIOverrides`, so every extracted local has exactly
	/// one reader. A node's own arguments are read through an enclosing
	/// extractor exactly once, where the node's parent computes them. The
	/// builder that created the extractor then emits the recorded
	/// `let <localName> = <expression>` lines before its function.
	///
	/// A local is named after the function and the override's path, its labels
	/// joined with underscores, which labels may hold too: `header.leaf` and
	/// `header_leaf` join to one name, and a sibling labeled
	/// `screenBuilder__safeDIBuilder` declares the function a local of
	/// `screenBuilder` would be named. So each local is claimed from `names`, the
	/// allocator of the scope the locals are declared in, which holds that scope's
	/// names and those of each scope inside the function the walk has entered,
	/// where the local is read (`reserve(_:)`). A builder function of a scope
	/// enclosing that one needs no reservation: it builds a property on the
	/// override's path, whose label every local of the function spells after
	/// the function's own.
	///
	/// Where the function builds a node whose configuration is `Sendable` (`configurationPath`), the function reads the
	/// whole configuration from one local instead, `<function>__overrides`, and every read beneath it is that local's
	/// member: a configuration of the `Sendable` form whose every field is proven `Sendable` is itself `Sendable`
	/// (`ConfigurationRecord.configurationStruct`), and it holds its fields behind one immutable reference, so the read
	/// gives each field the value the read of the field would.
	final class SendableOverrideExtractor {
		/// - Parameter configurationPath: The path of the configuration of the node whose builder function starts the
		///   extraction, where that configuration is `Sendable`, which the function then reads through one local.
		init(functionName: String, names: GeneratedNameAllocator, configurationPath: String? = nil) {
			self.functionName = functionName
			self.names = names
			self.configurationPath = configurationPath
		}

		/// Records that `expression` is read into a local named after the
		/// outermost `@Sendable` function, and returns that local's name, or the member of the configuration's local
		/// that `expression` reads. An expression read before, as the override path of a type a cycle builds again is
		/// the path of the nearest same-type place above it, returns the local that read it, so one override is read
		/// into one local.
		func extract(_ expression: String, localNameSuffix: String) -> String {
			if let configurationPath, expression.hasPrefix("\(configurationPath).") {
				let localName: String
				if let configurationLocalName {
					localName = configurationLocalName
				} else {
					localName = names.claim("\(functionName)__\(Self.configurationLocalNameSuffix)".spelledAsJoinedIdentifier)
					configurationLocalName = localName
					extractions.append((localName: localName, expression: configurationPath))
				}
				return localName + expression.dropFirst(configurationPath.count)
			} else if let localName = localNameByExpression[expression] {
				return localName
			} else {
				let localName = names.claim("\(functionName)__\(localNameSuffix)".spelledAsJoinedIdentifier)
				extractions.append((localName: localName, expression: expression))
				localNameByExpression[expression] = localName
				return localName
			}
		}

		/// The local each expression extracted so far was read into.
		private var localNameByExpression = [String: String]()

		/// Keeps every later local apart from `names`, which a scope inside the function declares: a local named as one
		/// would be hidden by it where it is read.
		func reserve(_ names: some Sequence<String>) {
			self.names.reserve(names)
		}

		/// The `(localName, expression)` pairs recorded so far, in the order
		/// they were extracted.
		private(set) var extractions = [(localName: String, expression: String)]()

		/// The names of the scope the locals are declared in, the locals among them.
		private(set) var names: GeneratedNameAllocator

		private let functionName: String
		private let configurationPath: String?
		/// The local the configuration at `configurationPath` is read into, once something reads it.
		private var configurationLocalName: String?

		/// The suffix of the name of the local a whole configuration is read into.
		private static let configurationLocalNameSuffix = "overrides"
	}
}

// MARK: - DefaultParameter

extension ScopeGenerator {
	/// A non-dependency default-valued parameter from an init or customMock.
	struct DefaultParameter: Sendable {
		/// The parameter label (e.g., "theme", "isPro").
		let label: String
		/// The type of the parameter, without `@escaping`.
		let typeDescription: TypeDescription
		/// The type of the value the parameter takes: `typeDescription`, or the type an `@autoclosure` parameter's
		/// closure returns.
		let valueTypeDescription: TypeDescription
		/// The default value expression (e.g., ".light", "false").
		let defaultExpression: String
		/// Whether the value's type is spelled as a closure/function type, which a configuration can mark `@Sendable`.
		let isClosureType: Bool
		/// Whether the parameter is declared `@escaping`, so that its type is a function type even when it is a
		/// typealias, which `isClosureType` cannot see through. An `@escaping @autoclosure` parameter's value is not
		/// such a function, so this is `false` for it.
		let isDeclaredEscaping: Bool
		/// Whether the parameter is an `@autoclosure`: a configuration stores a closure that returns the value, which
		/// the mock calls where it builds the type, so the value is evaluated once per construction, as in production.
		var isAutoclosure: Bool {
			typeDescription.autoclosureValueType != nil
		}

		/// Whether this is the default of a parameter with `label` and `typeDescription`. The type check is
		/// load-bearing: a hand-written mock's `count: Double = 0.5` is no default for `init`'s `count: Int`.
		func isDefault(forParameterLabeled label: String, ofType typeDescription: TypeDescription) -> Bool {
			self.label == label && self.typeDescription == typeDescription
		}

		/// The labeled, default-valued parameters of `initializer` that fulfill none of `dependencies`, which a
		/// generated mock offers as overrides.
		static func defaultParameters(of initializer: Initializer, dependencies: [Dependency]) -> [DefaultParameter] {
			let dependencyLabels = Set(dependencies.map(\.property.label))
			return initializer.arguments.compactMap { argument in
				guard !dependencyLabels.contains(argument.innerLabel),
				      !argument.isLeftToItsDefault,
				      let defaultExpression = argument.defaultValueExpression
				else { return nil }
				let typeDescription = argument.typeDescription.strippingEscaping
				if let valueTypeDescription = typeDescription.autoclosureValueType {
					return DefaultParameter(
						label: argument.label,
						typeDescription: typeDescription,
						valueTypeDescription: valueTypeDescription,
						defaultExpression: defaultExpression,
						isClosureType: valueTypeDescription.isClosure,
						isDeclaredEscaping: false,
					)
				} else {
					return DefaultParameter(
						label: argument.label,
						typeDescription: typeDescription,
						valueTypeDescription: typeDescription,
						defaultExpression: defaultExpression,
						isClosureType: typeDescription.isClosure,
						isDeclaredEscaping: argument.typeDescription.isEscaping,
					)
				}
			}
		}
	}
}

// MARK: - Instantiable

extension Instantiable {
	// D1 lane hook (lane D): the mock lowering spells the comment too.
	static let incorrectlyConfiguredComment = "/* @Instantiable type is incorrectly configured. Fix errors from @Instantiable macro to fix this error. */"

	fileprivate func generateArgumentList(
		unavailableProperties: Set<Property>? = nil,
		lazilyInstantiatedInstanceProperties: Set<Property> = [],
	) throws -> String {
		try initializer?
			.createInitializerArgumentList(
				given: dependencies,
				unavailableProperties: unavailableProperties,
				lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties,
			) ?? Self.incorrectlyConfiguredComment
	}
}

// MARK: - Property.PropertyType

extension Property.PropertyType {
	/// Whether the property is an `Instantiator`, `ErasedInstantiator`, or `LazilyInstantiated`, which a
	/// `@Sendable` function cannot capture.
	var isNonSendableWrapper: Bool {
		!isConstant && !isSendable
	}
}

extension SeamSignature.Hole.Field {
	/// This field, declaring `property`, a form of its own property, and keeping everything else it holds.
	func withProperty(_ property: Property) -> SeamSignature.Hole.Field {
		SeamSignature.Hole.Field(
			property: property,
			access: access,
			accessCause: accessCause,
			declaringType: declaringType,
			declarationLocation: declarationLocation,
			isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable,
			parameterTakingType: parameterTakingType,
			deferral: deferral,
			bindsMemo: bindsMemo,
			isSeamParameter: isSeamParameter,
			isBoundByPublicMockRoot: isBoundByPublicMockRoot,
		)
	}

	/// The field as a fill that reads it from its struct binds it: a deferred parameter's binds the memo, its
	/// `LazilyInstantiated` (or `SendableLazilyInstantiated`), under the field's label, so the fill's tree reads its instance
	/// where it reads the value and the value is created when the tree reads it, as inline. The field keeps its own property,
	/// which decides what it satisfies; only the type it is bound as (`boundTypeAsFunctionParameter`) and the spelling of its
	/// reads change (`Scope.fillUnderConstruction`). It stays the seam's parameter (`seamParameterOrigin`), which a place inside
	/// the fill carries on (`SeamBuilderParameters.fields(of:)`).
	var bindingItsMemo: SeamSignature.Hole.Field {
		SeamSignature.Hole.Field(
			property: property,
			access: access,
			accessCause: accessCause,
			declaringType: declaringType,
			declarationLocation: declarationLocation,
			isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable,
			parameterTakingType: parameterTakingType,
			deferral: deferral,
			bindsMemo: true,
			isSeamParameter: isSeamParameter,
			isBoundByPublicMockRoot: isBoundByPublicMockRoot,
			seamParameterOrigin: seamParameterOrigin,
		)
	}

	/// The field as a fill is handed it where it takes `memo`, the memo of a deferred parameter that a level on a carried route
	/// holds, or one its routes make (`FillDispatcher.memosHanded(toFillOf:labels:readingSendableWrapper:among:)`): a field of that parameter's
	/// form and deferral, which the fill binds as the memo, or by value where its tree reads it inside a `@Sendable` function,
	/// as it binds a passed-up place's (`Scope.fillUnderConstruction`). The field the place carries can be another level's
	/// form of the label, further out, such as the wrapper a type above the deferring seam declares; the memo is the value
	/// the route hands.
	func handedAsMemo(_ memo: ScopeGenerator.FillDispatcher.HandedMemo) -> SeamSignature.Hole.Field {
		SeamSignature.Hole.Field(
			property: memo.property,
			access: access,
			accessCause: accessCause,
			declaringType: declaringType,
			declarationLocation: declarationLocation,
			isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable,
			parameterTakingType: parameterTakingType,
			deferral: memo.deferral,
			bindsMemo: bindsMemo,
			isSeamParameter: isSeamParameter,
			seamParameterOrigin: isBoundByPublicMockRoot ? nil : seamParameterOrigin,
		)
	}

	/// The field's label in the type a function that is handed it takes it as (`boundTypeAsFunctionParameter`), with no type
	/// declared escaping: what the root dispatcher hands a target that takes the field's memo is found by it
	/// (`ScopeGenerator.FillCallerReads.memoArgumentByMemo`).
	var memoProperty: Property {
		Property(label: property.label, typeDescription: boundTypeAsFunctionParameter(amongTypesDeclaredEscaping: []))
	}

	/// The type a function that is handed the field takes it as: the memo's where the field `bindsMemo`, else the field's own,
	/// as a function parameter.
	func boundTypeAsFunctionParameter(amongTypesDeclaredEscaping typesDeclaredEscaping: Set<TypeDescription>) -> TypeDescription {
		if bindsMemo, let memoType {
			memoType
		} else {
			property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)
		}
	}

	/// What code reads the field from its struct under: a deferred parameter's memo where the field `bindsMemo`, else the
	/// field's own name.
	func memberName(bindingMemo: Bool) -> String {
		bindingMemo && isDeferredParameter ? memoName : property.label.spelledAsMemberReference
	}
}

extension SeamCall {
	/// The line before a call of the seam's generated initializer that names the seam's guard enum, so that a call generated
	/// from another signature fails to compile there rather than pass `nil` where the initializer expects a value, with a
	/// comment saying what to do then.
	func guardLine(for concreteType: TypeDescription) -> String {
		callGuard(for: concreteType).spelled
	}

	/// The guard line's record, of a call of `concreteType`.
	func callGuard(for concreteType: TypeDescription) -> CallGuard {
		CallGuard(calledType: concreteType, guardTypeName: guardTypeName, comment: comment)
	}
}

extension TypeDescription {
	/// This type, or, for a throwing `@autoclosure`, the `@autoclosure` that does not throw and returns the same value: how a
	/// mock takes a default-valued `@autoclosure` it calls where it builds the type (`Initializer.Argument.isLeftToItsDefault`).
	// D1 lane hook (lane D): the mock lowering takes the parameter so too.
	var autoclosureTakenWithoutThrowing: TypeDescription {
		guard case let .attributed(.closure(arguments, isAsync, true, _, returnType), specifiers, attributes) = self,
		      // safedi-source-rule: allow stringScan — `attributes` is a type’s `[String]` of attributes: membership among a few elements, no scan of text.
		      attributes.contains("autoclosure")
		else { return self }
		return .attributed(.closure(arguments: arguments, isAsync: isAsync, doesThrow: false, thrownType: nil, returnType: returnType), specifiers: specifiers, attributes: attributes)
	}
}

extension ScopeGenerator: CycleParameterSearchNode {
}

extension Instantiable {
	/// The names this declaration's initializers declare `@escaping`, and each name an alias of one of them fulfills it with.
	var typesDeclaredEscapingByItsDeclaration: Set<TypeDescription> {
		var typesDeclaredEscaping = Set(initializer?.typesDeclaredEscaping ?? [])
		typesDeclaredEscaping.formUnion(mockInitializer?.typesDeclaredEscaping ?? [])
		// An alias hands its receiver the value of the property it names, so a name that fulfills a property of a name
		// its initializers declare `@escaping` is a function type too, which a generated parameter of it must also spell
		// `@escaping`: `nameDeclaredEscaping` of that name spelled `@escaping`, which is `nil` for any type but a name. An
		// erased alias hands the value to an initializer instead, which may take any type.
		let initializerTypesDeclaredEscaping = typesDeclaredEscaping
		for dependency in dependencies where initializerTypesDeclaredEscaping.contains(dependency.property.typeDescription) {
			if case let .aliased(fulfillingProperty: fulfillingProperty, erasedToConcreteExistential: false, onlyIfAvailable: _) = dependency.source,
			   let fulfillingName = TypeDescription.attributed(fulfillingProperty.typeDescription, specifiers: [], attributes: ["escaping"]).nameDeclaredEscaping
			{
				typesDeclaredEscaping.insert(fulfillingName)
			}
		}
		return typesDeclaredEscaping
	}
}
