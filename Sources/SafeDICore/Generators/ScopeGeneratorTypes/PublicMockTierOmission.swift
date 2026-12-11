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

/// A value a mock tree holds for a parameter that the tier of a public mock it calls omits, which the call passes
/// `nil` for although the receivers inside the public mock's tree, built inline, would be handed the value.
struct PublicMockTierOmission: Sendable {
	/// The leaf that calls the public mock.
	let publicMockCall: PublicMockCall
	/// The parameter the tier omits.
	let parameter: StoredPublicMockPlan.Parameter
	/// The property the leaf receives for the parameter.
	let receivedProperty: Property
	/// The declaration whose binding the receivers would read built inline: the property it declares, and the type
	/// that declares it, and where.
	let providerProperty: Property
	let providerDeclaringType: TypeDescription
	let providerDeclarationLocation: Dependency.DeclarationLocation?
	/// Whether the provider is a field of the struct the mock of `providerDeclaringType` hands a fill: a value its tree
	/// builds or one its own `mock()` is handed, which the diagnostic names as handed, not as provided by the type.
	let providerIsHandedToFill: Bool
}
