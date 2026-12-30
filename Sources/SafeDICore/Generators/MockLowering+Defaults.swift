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

/// Stage D1, lane D: a node's default-valued parameters, each a field of its type's `SafeDIMockConfiguration`, which its
/// construction reads as `resolveBuilderArguments` reads it: from the node's configuration where its override is reachable,
/// else from a configuration built afresh, for the defaults the type's hand-written mock declares too.
extension MockLowering {
	/// A field of a configuration for a default-valued parameter of the construction it configures, with the default its
	/// type's hand-written mock declares for the same label and type, else its own.
	struct DefaultField: Sendable, Equatable {
		let label: String
		/// The type of the value the parameter takes.
		let valueTypeDescription: TypeDescription
		let defaultExpression: String
		let isAutoclosure: Bool
		let isClosureType: Bool
		let isDeclaredEscaping: Bool
		/// Whether the parameter is a `@Sendable` `@autoclosure`, whose closure a configuration stores `@Sendable`, since
		/// the autoclosure the construction is passed captures it.
		let isSendableAutoclosure: Bool

		init(of parameter: ScopeGenerator.DefaultParameter, handWrittenMockDefaultParameters: [ScopeGenerator.DefaultParameter]) {
			label = parameter.label
			valueTypeDescription = parameter.valueTypeDescription
			defaultExpression = handWrittenMockDefaultParameters.first(where: {
				$0.isDefault(forParameterLabeled: parameter.label, ofType: parameter.typeDescription)
			})?.defaultExpression ?? parameter.defaultExpression
			isAutoclosure = parameter.isAutoclosure
			isClosureType = parameter.isClosureType
			isDeclaredEscaping = parameter.isDeclaredEscaping
			isSendableAutoclosure = MockLowering.isSendableAutoclosure(parameter.typeDescription)
		}

		/// The field's parameter of the configuration's initializer, at `indent`, and the field its storage holds, in a
		/// configuration that is not `@Sendable`-typed.
		func configurationParameter(indent: String) -> (parameter: String, field: ConfigurationStorage.Field) {
			if isAutoclosure {
				// Evaluated where the type is built: the configuration stores a closure, which the construction calls.
				(
					parameter: "\(indent)\(label): @autoclosure @escaping \(closureTypeSource) = \(ScopeGenerator.autoclosureDefault(defaultExpression))",
					field: Self.field(named: label, typeSource: closureTypeSource, parameterTypeSource: "@escaping \(closureTypeSource)"),
				)
			} else if isClosureType {
				(
					parameter: "\(indent)\(label): @escaping \(valueTypeSource) = \(defaultExpression)",
					field: Self.field(named: label, typeSource: valueTypeSource, parameterTypeSource: "@escaping \(valueTypeSource)"),
				)
			} else {
				(
					parameter: "\(indent)\(label): \(isDeclaredEscaping ? "@escaping " : "")\(valueTypeSource) = \(defaultExpression)",
					field: Self.field(named: label, typeSource: valueTypeSource, parameterTypeSource: "\(isDeclaredEscaping ? "@escaping " : "")\(valueTypeSource)"),
				)
			}
		}

		/// The closure an `@autoclosure` parameter's field stores, spelled: `@Sendable` where the parameter's autoclosure is.
		private var closureTypeSource: String {
			"\(isSendableAutoclosure ? "@Sendable " : "")() -> \(valueTypeSource)"
		}

		/// The type of the value the parameter takes, spelled.
		var valueTypeSource: String {
			valueTypeDescription.asSource
		}

		/// The type of the value a public mock's configuration and construction function take for the field: an
		/// `@autoclosure` parameter's as a closure that returns its value.
		var publicValueType: TypeDescription {
			isAutoclosure ? MockLowering.closureTaken(forAutoclosureReturning: valueTypeDescription, isSendable: isSendableAutoclosure) : valueTypeDescription
		}

		/// The default a public mock resolves the field with: an `@autoclosure` parameter's wrapped in a closure.
		var publicDefaultExpression: String {
			isAutoclosure ? "{ \(defaultExpression) }" : defaultExpression
		}

		/// Whether the type's extension declares a provider of the field's default for a public mock: its value is optional
		/// and its default is no `nil` literal, which a configuration member and a pruned node's argument read through it.
		var hasPublicProvider: Bool {
			publicValueType.isOptional && publicDefaultExpression != "nil"
		}

		/// The field's default for a public mock where it is a plain literal, which a configuration compares a value with.
		var publicDefaultLiteral: PlainLiteral? {
			PlainLiteral(publicDefaultExpression, for: valueTypeDescription)
		}

		private static func field(named name: String, typeSource: String, parameterTypeSource: String) -> ConfigurationStorage.Field {
			ConfigurationStorage.Field(
				name: name,
				typeSource: typeSource,
				parameterTypeSource: parameterTypeSource,
				accessPrefix: "",
				documentation: nil,
				isProvenSendable: false,
			)
		}
	}
}

extension MockLowering {
	/// Whether `typeDescription`, without `@escaping`, is a `@Sendable` `@autoclosure`.
	static func isSendableAutoclosure(_ typeDescription: TypeDescription) -> Bool {
		guard case let .attributed(_, _, attributes) = typeDescription.strippingEscaping else { return false }
		// safedi-source-rule: allow stringScan — `attributes` is a type’s `[String]` of attributes: membership among a few elements, no scan of text.
		return attributes.contains("autoclosure") && attributes.contains("Sendable")
	}

	/// The closure a public mock takes in place of an `@autoclosure` parameter returning `valueType`: `@Sendable` where
	/// the autoclosure is, which captures it.
	static func closureTaken(forAutoclosureReturning valueType: TypeDescription, isSendable: Bool) -> TypeDescription {
		let closure = TypeDescription.closure(arguments: [], isAsync: false, doesThrow: false, returnType: valueType)
		return isSendable ? closure.asSendableFunction : closure
	}
}
