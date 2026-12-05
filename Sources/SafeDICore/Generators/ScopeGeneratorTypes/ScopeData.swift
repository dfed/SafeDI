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

enum ScopeData {
	/// - Parameter seamRoot: What the root emits when it is a seam's, or `nil` for a root of the dependency tree
	///   or a mock root.
	case root(instantiable: Instantiable, seamRoot: SeamRoot?)
	/// - Parameter seamCall: How the scope calls the seam it stands for, or `nil` for a scope that builds its type.
	case property(
		instantiable: Instantiable,
		property: Property,
		forwardedProperties: Set<Property>,
		erasedToConcreteExistential: Bool,
		isPropertyCycle: Bool,
		seamCall: SeamCall?,
	)
	case alias(
		property: Property,
		fulfillingProperty: Property,
		erasedToConcreteExistential: Bool,
		onlyIfAvailable: Bool,
		declarationReference: String,
	)
	/// A site in a seam's tree of a property the builder the seam's generated initializer takes builds. `site` is
	/// `nil` in a tree built only to compute the seam's signature.
	case hole(property: Property, erasedToConcreteExistential: Bool, site: SeamSignature.Hole?)
	/// The function, named `functionName`, a caller of a seam generates to fill the builder for `hole`.
	case fill(hole: SeamSignature.Hole, functionName: String)

	var forwardedProperties: Set<Property> {
		switch self {
		case let .property(_, _, forwardedProperties, _, _, _):
			forwardedProperties
		case .root, .alias, .hole, .fill:
			[]
		}
	}

	var asDOTNode: String {
		switch self {
		case let .root(instantiable, _):
			instantiable.concreteInstantiable.asSource
		case let .property(_, property, _, _, _, _), let .hole(property, _, _):
			"\"\(property.asSource)\""
		case let .alias(property, fulfillingProperty, _, _, _):
			"\"\(property.asSource) <- \(fulfillingProperty.asSource)\""
		case let .fill(hole, _):
			"\"\(hole.property.asSource)\""
		}
	}
}
