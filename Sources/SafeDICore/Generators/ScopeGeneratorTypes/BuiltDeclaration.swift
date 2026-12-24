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

/// A declaration a builder function builds: its property, and the concrete type the scope declaring it builds. A
/// cycle repeats a declaration only when both are the same (see `closedOnDeclaration`), so two declarations of one
/// property that `fulfilledByType:` resolves to different types are two functions, and the nearer of the two can
/// hide the farther's name from a cycle-closing scope beneath both (see `builderFunctionNames`).
struct BuiltDeclaration: Codable, Hashable, Sendable {
	let property: Property
	let concreteType: TypeDescription

	/// The declaration as dependency cycle validation sees it (`Property.asValidatedForDependencyCycles`).
	var identity: Self {
		Self(property: property.asValidatedForDependencyCycles, concreteType: concreteType)
	}
}
