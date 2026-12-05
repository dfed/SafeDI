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

// The value types `ScopeGenerator` held nested, each now in a file of its own beside this one, so that what reads them
// does not depend on the actor, which is deleted with the tree. Each name keeps its old spelling through these
// aliases, which go with the actor.
extension ScopeGenerator {
	typealias BodyStatements = SafeDICore.BodyStatements
	typealias BuilderCallArgument = SafeDICore.BuilderCallArgument
	typealias BuiltDeclaration = SafeDICore.BuiltDeclaration
	typealias CaseFields = SafeDICore.CaseFields
	typealias CodeGeneration = SafeDICore.CodeGeneration
	typealias ConstructedType = SafeDICore.ConstructedType
	typealias CycleEdge = SafeDICore.CycleEdge
	typealias CycleParameterSearch = SafeDICore.CycleParameterSearch
	typealias DeclaringModulesSight = SafeDICore.DeclaringModulesSight
	typealias DefaultParameter = SafeDICore.DefaultParameter
	typealias FillCallerReads = SafeDICore.FillCallerReads
	typealias FillDispatcher = SafeDICore.FillDispatcher
	typealias FillFieldSelection = SafeDICore.FillFieldSelection
	typealias FillPlace = SafeDICore.FillPlace
	typealias FillPlaceBindings = SafeDICore.FillPlaceBindings
	typealias FillStoodFor = SafeDICore.FillStoodFor
	typealias FillStructBindings = SafeDICore.FillStructBindings
	typealias FlatParameterMockDefault = SafeDICore.FlatParameterMockDefault
	typealias ForwardedParameterDefault = SafeDICore.ForwardedParameterDefault
	typealias HoleCallArgument = SafeDICore.HoleCallArgument
	typealias LevelBuilderForms = SafeDICore.LevelBuilderForms
	typealias LoopRebinding = SafeDICore.LoopRebinding
	typealias MockConstruction = SafeDICore.MockConstruction
	typealias MockConstructions = SafeDICore.MockConstructions
	typealias MockContext = SafeDICore.MockContext
	typealias MockRootParameterNames = SafeDICore.MockRootParameterNames
	typealias MockRootParameters = SafeDICore.MockRootParameters
	typealias MockRootTopLevelNames = SafeDICore.MockRootTopLevelNames
	typealias MockValuesBinding = SafeDICore.MockValuesBinding
	typealias MockedTypeSpellings = SafeDICore.MockedTypeSpellings
	typealias NonSendableWrapperCapture = SafeDICore.NonSendableWrapperCapture
	typealias OnlyIfAvailableOverride = SafeDICore.OnlyIfAvailableOverride
	typealias PublicMockOverrideBuilder = SafeDICore.PublicMockOverrideBuilder
	typealias PublicMockTierOmission = SafeDICore.PublicMockTierOmission
	typealias ReceivedBuilderLoops = SafeDICore.ReceivedBuilderLoops
	typealias Receives = SafeDICore.Receives
	typealias ReseatedField = SafeDICore.ReseatedField
	typealias ScopeData = SafeDICore.ScopeData
	typealias SeamAndFillFieldsStorage = SafeDICore.SeamAndFillFieldsStorage
	typealias SeamCallBody = SafeDICore.SeamCallBody
	typealias SeamRoot = SafeDICore.SeamRoot
	typealias SeamTierOmission = SafeDICore.SeamTierOmission
	typealias SendableAutoclosureParameter = SafeDICore.SendableAutoclosureParameter
	typealias SendableOverrideExtractor = SafeDICore.SendableOverrideExtractor
	typealias SiblingGraph = SafeDICore.SiblingGraph
	typealias UnfulfilledReceives = SafeDICore.UnfulfilledReceives
}
