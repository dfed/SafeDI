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

/// What the fold of a world's `@Sendable` captures (`WorldCaptureFold`) reads and reports by: a declaration a receive
/// resolves to, and the projection a capture is reported once for, one per receive, wrapper and capturing function.
enum CaptureFold {
	/// A declaration as the fold sees it: one a declaration of the world makes, or what the root is handed.
	struct Declaration: Hashable, Sendable {
		let property: Property
		/// The by-value property with which receivers read the instance of `property`, when it is lazily instantiated.
		let instanceProperty: Property?
		let declaringType: TypeDescription?
		let declarationLocation: Dependency.DeclarationLocation?

		/// Whether a receive of `unwrappedProperty`, or of its optional form, resolves to this declaration.
		func provides(_ unwrappedProperty: Property) -> Bool {
			property.asUnwrappedProperty == unwrappedProperty || instanceProperty?.asUnwrappedProperty == unwrappedProperty
		}
	}

	/// What a capture is reported once for: the receive, the wrapper and the function that captures it.
	struct Projection: Hashable {
		let receivedProperty: Property
		let declarationLocation: Dependency.DeclarationLocation?
		let sendableBuilder: Property
		let sendableBuilderDeclaringType: TypeDescription
		let capturingSeamType: TypeDescription?
		let wrapperProperty: Property
		let wrapperDeclaringType: TypeDescription?
		let wrapperDeclarationLocation: Dependency.DeclarationLocation?

		init(_ capture: ScopeGenerator.NonSendableWrapperCapture) {
			receivedProperty = capture.receivedProperty
			declarationLocation = capture.declarationLocation
			sendableBuilder = capture.sendableBuilder
			sendableBuilderDeclaringType = capture.sendableBuilderDeclaringType
			capturingSeamType = capture.capturingSeamType
			wrapperProperty = capture.wrapperProperty
			wrapperDeclaringType = capture.wrapperDeclaringType
			wrapperDeclarationLocation = capture.wrapperDeclarationLocation
		}
	}
}
