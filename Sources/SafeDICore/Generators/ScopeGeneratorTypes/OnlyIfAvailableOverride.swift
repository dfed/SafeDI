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
	/// The parameter of `mock()` that gives the value while the field isn’t set, where the mock is written from its module’s
	/// type bodies: the optional form of `receivedProperty` that the mocked type forwards, which an app hands the receivers.
	var forwardedParameterName: String?
	/// Where the mocked type forwards the optional form of `receivedProperty`, the name of a second binding that holds what the
	/// field holds and nothing else. A type beneath that declares the value itself, where nothing builds it, reads that one, as
	/// what the mocked type forwards isn’t its value.
	var nameBesideForwardedValue: String?

	/// Where a public mock takes the lazy wrapper itself, which may be `nil`: the name of the wrapper that `mock()` makes around
	/// what may be its instance, which each type that receives the instance only if available reads.
	var nameOfWrapperAroundInstance: String?

	/// The type of the wrapper named `nameOfWrapperAroundInstance`; `nil` where the override is no lazy wrapper.
	var typeOfWrapperAroundInstance: TypeDescription? {
		let wrapper = typeDescription.unwrapped
		guard let instance = wrapper.lazilyInstantiatedInstanceType else { return nil }
		return .simple(name: wrapper.propertyType.isSendable ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType, generics: [.optional(instance)])
	}
}
