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
