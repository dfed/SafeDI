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

/// A family of hole type whose places the calls of other modules' public mocks in a mock's tree fill (`FilledCall`), with
/// the calls' builders of it, the properties of the places they reach, and the property a call would receive the builder
/// as if it passed it up, the first in sorted order, which orders the family's stem and label among the builders a call
/// passes up.
struct FilledFamily: Sendable {
	let family: ScopeGenerator.MockRootParameters.SeamMockBuilder.Family
	var callBuilders: [ScopeGenerator.MockRootParameters.SeamMockBuilder.FilledCallBuilder]
	var placeProperties: [Property]
	var receivedProperty: Property

	/// `families` in the order of `(receivedProperty, family.isSendable ? 1 : 0)`, with each property's type spelled
	/// once, where `<` on `Property` spells both types of every comparison.
	static func sortedByReceivedProperty(_ families: [FilledFamily]) -> [FilledFamily] {
		families
			.map { (filledFamily: $0, type: $0.receivedProperty.typeDescription.asSource) }
			.sorted {
				if $0.filledFamily.receivedProperty == $1.filledFamily.receivedProperty {
					($0.filledFamily.family.isSendable ? 1 : 0) < ($1.filledFamily.family.isSendable ? 1 : 0)
				} else {
					($0.filledFamily.receivedProperty.label, $0.type) < ($1.filledFamily.receivedProperty.label, $1.type)
				}
			}
			.map(\.filledFamily)
	}

	/// The families the calls of a mock root's world fill (`MockTreeNamesFromWorld`): `calls` are its calls of other
	/// modules' public mocks that fill builders, none inside a fill, each with whether it is made inside a `@Sendable`
	/// function, in the order the tree generates them. Each builder such a call does not pass up is of a family, and no call
	/// re-enters another; a builder a call passes up is the caller's leaf's (`MockLowering.PassedUpBuilderFamily`).
	static func families(ofCallsFillingEveryBuilder calls: [(call: PublicMockCall, record: ObjectIdentifier, isInsideSendableFunction: Bool)]) -> [FilledFamily] {
		GenerationWork.record(calls.count, by: .listingFilledFamiliesOfCalls)
		var filledFamilies = [FilledFamily]()
		var indexByFamily = [ScopeGenerator.MockRootParameters.SeamMockBuilder.Family: Int]()
		for (call, record, isInsideSendableFunction) in calls {
			// A builder the call passes up is no family it fills: the caller's leaf receives it (`PassedUpBuilderFamily`).
			let passedUpLabels = Set(call.passedUpBuilders.map(\.label))
			for builder in call.builders where !passedUpLabels.contains(builder.label) {
				guard let receivedProperty = call.passedParameters.first(where: { $0.builder?.label == builder.label })?.dependency.property else { continue }
				let family = ScopeGenerator.MockRootParameters.SeamMockBuilder.Family(holeType: builder.enumKey.holeType, isSendable: builder.enumKey.isSendable || isInsideSendableFunction)
				let callBuilder = ScopeGenerator.MockRootParameters.SeamMockBuilder.FilledCallBuilder(call: record, label: builder.label)
				let placeProperties = ScopeGenerator.MockRootParameters.SeamMockBuilder.PassedUpBuilder(family: family, calledBuilders: [(builder, call.calledBuilders)]).placeProperties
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
		return sortedByReceivedProperty(filledFamilies)
	}
}

/// The builders a mock root takes for the families its one filled call fills, made once for every root of the module
/// that makes the call, as a root with no other builder and no name among their labels makes them
/// (`seamMockBuilders`): each optional, labeled from its family alone and called by its label. A root uses them only
/// where it is such a root (`mockRootParameters`), since a label another parameter has, or a name its tree binds,
/// would name a builder apart. Memory: one builder per family, and one entry of `buildersByFamily` per family, held
/// by the module's call parts and shared, not copied, by each root that reads them.
struct SharedFilledCallBuilders: Sendable {
	init(families: [FilledFamily]) {
		self.families = families
		builders = ScopeGenerator.seamMockBuilders(
			of: [],
			fillPlaces: [],
			passedUpBuilders: [:],
			otherParameterLabels: [ReservedName.mockOverridesParameterName],
			flatReceivedProperties: [],
			filledFamilies: families,
			typesDeclaredEscaping: [],
			builderFunctionNames: NamesBoundInMockTree(),
			namesBoundInTheTree: NamesBoundInMockTree(),
			namesBoundInTheFills: NamesBoundInMockTree(),
		)
		labels = Set(builders.map(\.label))
		buildersByFamily = MockLowering.RootSignature.filledCallBuildersByFamily(of: builders)
	}

	/// The families the call fills (`FilledFamily.families(ofCallsFillingEveryBuilder:)`).
	let families: [FilledFamily]
	/// The builder of each family, in label order.
	let builders: [ScopeGenerator.MockRootParameters.SeamMockBuilder]
	/// The builders' labels, which no other name of a root that uses them equals.
	let labels: Set<String>
	/// The builder of each family as the records of the call read it.
	let buildersByFamily: [MockFilledCallBuilder.Family: MockFilledCallBuilder]
}
