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
	/// The wrapper property the builder function would capture.
	let wrapperProperty: Property
	/// The type that declares `wrapperProperty`, or `nil` when a mock root's tree receives it
	/// from outside the tree, or when it is a parameter of a builder function a lazy cycle closes on that
	/// the scope declaring the function passes `nil`.
	let wrapperDeclaringType: TypeDescription?
	/// Where `wrapperProperty` is declared, when a type in the tree declares it.
	let wrapperDeclarationLocation: Dependency.DeclarationLocation?
	/// Whether the type that declares `wrapperProperty` forwards it, so that the code that builds the type creates it.
	let isWrapperForwarded: Bool
	/// Whether the receiver would share the wrapper with every thread if the type instantiated it: the wrapper enters a loop
	/// before a `@Sendable` function captures it (`RootReads.itemsSharingCreation`).
	let sharesInstantiatedWrapper: Bool
	/// The other declarations of the wrapper's label that the receive reads first on some path above it, which no capture
	/// reports where the function that captures the wrapper is laid out once for every path: the
	/// receive's type must match them too, so the error's remedy names them.
	/// Where the root is laid out from the module's bodies of types (`RootCaptures`), only the first
	/// `namedOtherWrapperDeclarationCount` in source order.
	var otherWrapperDeclarations = [OtherWrapperDeclaration]()
	/// Whether the receive reads more declarations than `otherWrapperDeclarations` holds.
	var hasMoreOtherWrapperDeclarations = false

	/// How many declarations of the wrapper's label the error's remedy names, in source order, before it says that there are
	/// others.
	static let namedOtherWrapperDeclarationCount = 5

	/// A declaration of the wrapper's label that the receive also reads (`otherWrapperDeclarations`).
	struct OtherWrapperDeclaration: Hashable, Sendable {
		let declaringType: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
		/// Whether the type forwards the wrapper (`isWrapperForwarded`).
		let isForwarded: Bool

		/// Orders declarations by location, and by type name where neither precedes the other.
		static func precedesInSourceOrder(_ lhs: Self, _ rhs: Self) -> Bool {
			Dependency.DeclarationLocation.precedesInSourceOrder(lhs.declarationLocation, rhs.declarationLocation)
				|| (!Dependency.DeclarationLocation.precedesInSourceOrder(rhs.declarationLocation, lhs.declarationLocation) && lhs.declaringType.asSource < rhs.declaringType.asSource)
		}
	}
}
