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

/// A value the tree holds for a parameter of a seam's generated initializer that the tier it calls omits, which
/// the call passes `nil` for although the receivers inside the seam, built inline, would be handed the value.
struct SeamTierOmission: Sendable {
	/// The seam's leaf: the call.
	let seam: Instantiable
	let seamCall: SeamCall
	/// The parameter the tier omits, or that no tier takes.
	let parameter: SeamSignature.Parameter
	/// Whether no tier of the seam takes the parameter.
	let isNoTierParameter: Bool
	/// The declaration whose binding the call would read built inline: the property it declares, the type that
	/// declares it – `nil` for a parameter of the seam whose tree this is – and where.
	let providerProperty: Property
	let providerDeclaringType: TypeDescription?
	let providerDeclarationLocation: Dependency.DeclarationLocation?
	/// Where the module refers to what leads to the call, as `DependencyTreeGenerator`'s construction check finds it:
	/// the closest dependency on the path to it that a type in one of the module's own files declares, or the
	/// declaration of the tree's root. The error is reported there when the provider's file cannot be read.
	let referenceLocation: Dependency.DeclarationLocation?
	/// When the provider is a pass-through parameter of the seam whose tree this is, the receives in that tree that
	/// make it one, which the error notes beside the omitted parameter's receivers; empty otherwise.
	var providerReceivers = [SeamSignature.Receiver]()
}
