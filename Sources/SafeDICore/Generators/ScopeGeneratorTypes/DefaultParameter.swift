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

/// A non-dependency default-valued parameter from an init or customMock.
struct DefaultParameter: Sendable {
	/// The parameter label (e.g., "theme", "isPro").
	let label: String
	/// The type of the parameter, without `@escaping`.
	let typeDescription: TypeDescription
	/// The type of the value the parameter takes: `typeDescription`, or the type an `@autoclosure` parameter's
	/// closure returns.
	let valueTypeDescription: TypeDescription
	/// The default value expression (e.g., ".light", "false").
	let defaultExpression: String
	/// Whether the value's type is spelled as a closure/function type, which a configuration can mark `@Sendable`.
	let isClosureType: Bool
	/// Whether the parameter is declared `@escaping`, so that its type is a function type even when it is a
	/// typealias, which `isClosureType` cannot see through. An `@escaping @autoclosure` parameter's value is not
	/// such a function, so this is `false` for it.
	let isDeclaredEscaping: Bool
	/// Whether the parameter is an `@autoclosure`: a configuration stores a closure that returns the value, which
	/// the mock calls where it builds the type, so the value is evaluated once per construction, as in production.
	var isAutoclosure: Bool {
		typeDescription.autoclosureValueType != nil
	}

	/// Whether this is the default of a parameter with `label` and `typeDescription`. The type check is
	/// load-bearing: a hand-written mock's `count: Double = 0.5` is no default for `init`'s `count: Int`.
	func isDefault(forParameterLabeled label: String, ofType typeDescription: TypeDescription) -> Bool {
		self.label == label && self.typeDescription == typeDescription
	}

	/// The labeled, default-valued parameters of `initializer` that fulfill none of `dependencies`, which a
	/// generated mock offers as overrides.
	static func defaultParameters(of initializer: Initializer, dependencies: [Dependency]) -> [DefaultParameter] {
		let dependencyLabels = Set(dependencies.map(\.property.label))
		return initializer.arguments.compactMap { argument in
			guard !dependencyLabels.contains(argument.innerLabel),
			      !argument.isLeftToItsDefault,
			      let defaultExpression = argument.defaultValueExpression
			else { return nil }
			let typeDescription = argument.typeDescription.strippingEscaping
			if let valueTypeDescription = typeDescription.autoclosureValueType {
				return DefaultParameter(
					label: argument.label,
					typeDescription: typeDescription,
					valueTypeDescription: valueTypeDescription,
					defaultExpression: defaultExpression,
					isClosureType: valueTypeDescription.isClosure,
					isDeclaredEscaping: false,
				)
			} else {
				return DefaultParameter(
					label: argument.label,
					typeDescription: typeDescription,
					valueTypeDescription: typeDescription,
					defaultExpression: defaultExpression,
					isClosureType: typeDescription.isClosure,
					isDeclaredEscaping: argument.typeDescription.isEscaping,
				)
			}
		}
	}
}
