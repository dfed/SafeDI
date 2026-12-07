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

extension MockLowering {
	/// The family of a builder a call of another module's public mock passes up, by the property the call's leaf receives it
	/// as: whether a `@Sendable` builder function captures it, and the properties of the places the called builders reach, in
	/// the order of the calls (`SeamMockBuilder.PassedUpBuilder.placeProperties`).
	struct PassedUpBuilderFamily {
		let family: ScopeGenerator.MockRootParameters.SeamMockBuilder.Family
		let isCapturedBySendableFunction: Bool
		let placeProperties: [Property]

		/// Adds to `familyByProperty` the family of each builder `call` passes up that its leaf receives, by the property it
		/// receives it as: an internal caller's leaf receives each builder the call passes up, while a `.public` caller's
		/// receives none and passes its own struct's member. A builder of the `@Sendable` family, or one a `@Sendable`
		/// builder function captures (`capturesSendably`), is of the `@Sendable` family. The tree's walk and the world's
		/// (`MockTreeNamesFromWorld`) both add through it.
		static func add(passedUpBy call: PublicMockCall, receivedBy leafDependencies: [Dependency], capturesSendably: Bool, to familyByProperty: inout [Property: PassedUpBuilderFamily]) {
			let passedUpLabels = Set(call.passedUpBuilders.map(\.label))
			let receivedProperties = Set(leafDependencies.map(\.property))
			for parameter in call.passedParameters {
				guard let builder = parameter.builder, passedUpLabels.contains(builder.label), receivedProperties.contains(parameter.dependency.property) else { continue }
				let property = parameter.dependency.property
				let family = ScopeGenerator.MockRootParameters.SeamMockBuilder.Family(holeType: builder.enumKey.holeType, isSendable: builder.enumKey.isSendable || capturesSendably)
				let isCaptured = capturesSendably || familyByProperty[property]?.isCapturedBySendableFunction == true
				let isSendable = family.isSendable || familyByProperty[property]?.family.isSendable == true
				let placeProperties = (familyByProperty[property]?.placeProperties ?? []) + ScopeGenerator.MockRootParameters.SeamMockBuilder.PassedUpBuilder(family: family, calledBuilders: [(builder, call.calledBuilders)]).placeProperties
				familyByProperty[property] = PassedUpBuilderFamily(
					family: ScopeGenerator.MockRootParameters.SeamMockBuilder.Family(holeType: family.holeType, isSendable: isSendable),
					isCapturedBySendableFunction: isCaptured,
					placeProperties: placeProperties,
				)
			}
		}
	}
}
