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

/// A `mock()` parameter taken as a `@Sendable` autoclosure (`MockRootParameters.UncoveredParameter.isSendableAutoclosure`),
/// keyed by its dependency's property where it is passed to the body generators.
///
/// The internal mock of a type that generates its dependency tree calls each of its builders the same way
/// (`MockRootParameters.SeamMockBuilder`), for every place the builder builds.
struct SendableAutoclosureParameter: Hashable {
	init(name: String, localName: String, valueType: TypeDescription? = nil) {
		self.name = name
		self.localName = localName
		self.valueType = valueType
	}

	/// The parameter's name, `UncoveredParameter.label`.
	let name: String
	/// The name of the local the body reads the closure into before any builder function, so that the binding
	/// of the value under `name` in a scope that instantiates the dependency can call the closure however the
	/// scopes around it bind `name`: `__safeDI_<name>`. The prefix keeps it out of the labels SafeDI is given, and
	/// no builder function in scope has the name, since `name` is apart from every binding in the mock. For a seam's
	/// builder, the name its mock calls it by.
	let localName: String
	/// For a place a seam's builder builds, the type the binding is declared with: the place's.
	let valueType: TypeDescription?

	/// The line that binds the value where the dependency is instantiated: a wrapper, an instantiator or a
	/// `LazilyInstantiated`, is built around the builder, which it calls once per instantiation or when it is first read.
	var binding: String {
		if let valueType, !valueType.propertyType.isConstant {
			"let \(name) = \(valueType.asSource)(\(localName))"
		} else {
			"let \(name)\(valueType.map { ": \($0.asSource)" } ?? "") = \(localName)()"
		}
	}
}
