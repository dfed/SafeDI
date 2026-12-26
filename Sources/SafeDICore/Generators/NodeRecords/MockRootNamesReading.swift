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

/// What a world's records read of the names a mock root's lowering decides (`MockRootNames`): every question a row's
/// record can ask of them. A world's own names answer them (`MockRootNames`); the rows of the mock worlds' shared graph
/// answer them from a world's names and log each answer (`LoggedMockRootNames`), so that a later world that answers the
/// logged questions alike takes the row (`MockWorldsRows`). What only the root's level reads is asked of the world's
/// root-level names, unlogged (`NodeRecordVariantFacts.rootLevelNames`).
protocol MockRootNamesReading {
	func unavailableDependencyOverrideName(of property: Property) -> String?
	func uncoveredParameterName(of property: Property) -> String?
	func placeBuilderBinding(of property: Property) -> MockPlaceBuilderBinding?
	func uncoveredAutoclosureBinding(of property: Property) -> MockPlaceBuilderBinding?
	var namesBoundAgain: [String: [TypeDescription: String]] { get }
	var labelsOfUncoveredParametersNamedApart: Set<String> { get }
	var wrapperBindingNames: [String: [TypeDescription: String]] { get }
	var edgesConfigurationsLeaveOut: Set<ScopeGenerator.CycleEdge> { get }
	var sendableConfigurationTypeNames: Set<String> { get }
}

extension MockRootNames: MockRootNamesReading {}

