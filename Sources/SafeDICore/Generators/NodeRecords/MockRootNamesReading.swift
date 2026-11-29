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

/// What a world's records read of the names a mock root's lowering decides (`MockRootNames`): every question a record
/// can ask of them, which a world's own names answer (`MockRootNames`).
protocol MockRootNamesReading {
	func nameApart(of property: Property) -> String?
	func passesNilWhereverBuilt(toReceiveOf property: Property, on type: TypeDescription) -> Bool
	func pinsFromAbove(label: String) -> Bool
	func promotes(_ property: Property) -> Bool
	func namesApart(label: String) -> Bool
	func unavailableDependencyOverrideName(of property: Property) -> String?
	func passedUpBuilderName(of property: Property) -> String?
	func uncoveredParameterName(of property: Property) -> String?
	func placeBuilderBinding(of property: Property) -> MockPlaceBuilderBinding?
	func filledCallBuilder(of family: MockFilledCallBuilder.Family) -> MockFilledCallBuilder?
	var namesBoundAgain: [String: [TypeDescription: String]] { get }
	var namesApart: [String: [TypeDescription: String]] { get }
	var namesUncoveredParameterApart: Bool { get }
	var labelsOfUncoveredParametersNamedApart: Set<String> { get }
	var wrapperBindingNames: [String: [TypeDescription: String]] { get }
	var edgesConfigurationsLeaveOut: Set<ScopeGenerator.CycleEdge> { get }
	var loopMembersBoundNowhere: Set<Property> { get }
	var sendableConfigurationTypeNames: Set<String> { get }
}

extension MockRootNames: MockRootNamesReading {}
