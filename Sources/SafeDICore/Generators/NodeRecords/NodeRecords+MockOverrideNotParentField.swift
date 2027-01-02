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

/// How the type that instantiates a place of a seam's own mock binds it from the builder `mock()` takes for the place, as
/// the walk binds it at the top of the type's function (`ScopeGenerator.SendableAutoclosureParameter.binding`).
struct MockPlaceBuilderBinding: Sendable {
	/// The place, under the name the binding declares.
	let property: Property
	/// The binding's statement.
	let text: String
}

/// The builder `mock()` takes for the places of one hole type and family a mock root's calls of other modules' public
/// mocks fill, which each call hands the called builder in place of its fills where it is set.
struct MockFilledCallBuilder: Sendable {
	/// A hole type and family of the places a call fills.
	struct Family: Hashable, Sendable {
		let holeType: SeamSignature.HoleType
		let isSendable: Bool
	}

	/// The name the body calls the builder by.
	let name: String
	/// Whether `mock()` takes it optional, the call's fills building the places where it is `nil`.
	let isOptional: Bool
	/// Whether it is an instantiator's `Builder`, which takes the value its places forward, `Void` where they forward
	/// nothing, rather than a function that takes nothing.
	let takesForwardedValue: Bool

	init(name: String, isOptional: Bool, parameterType: TypeDescription) {
		self.name = name
		self.isOptional = isOptional
		if case .nested(name: Dependency.wrapperBuilderTypeName, parentType: _, generics: _) = parameterType.strippingEscaping.unwrapped.strippingEscaping {
			takesForwardedValue = true
		} else {
			takesForwardedValue = false
		}
	}

	/// The call that builds a place which forwards nothing.
	var callForwardingNothing: String {
		"\(name)(\(takesForwardedValue ? "()" : ""))"
	}

	/// What the call passes the called builder, given `fillsStruct`, the struct its fills make: the struct of this builder,
	/// or of the fills where an optional builder is `nil`.
	func structValue(fillsStruct: String) -> String {
		// No call of a builder that takes a value fills a place the builder of a plain place fills too: a place whose
		// builder takes a value is an instantiator of a type that conforms to `Instantiable` by hand, which no type a
		// caller declares can fulfill, since it would declare that conformance again, so no adapter is needed.
		isOptional
			? "\(name).map { .init(\(ReservedName.noScopeArgumentLabel): $0) } ?? \(fillsStruct)"
			: ".init(\(ReservedName.noScopeArgumentLabel): \(name))"
	}
}
