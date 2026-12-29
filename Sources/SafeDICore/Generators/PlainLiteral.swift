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

import SwiftParser
import SwiftSyntax

/// A default that is a plain literal, which generated code compares a value with: evaluating it again runs no code of the
/// project's where the value's type is the one Swift gives such a literal by itself, or another of Swift’s number types.
///
/// Generated code asks Swift whether the type is, with a function for that type beside one for every other type
/// (`isDefaultDeclarations(comparing:indent:)`): a type that a project declares may take the same literal, or be named `String`
/// or `Int64`.
struct PlainLiteral: Hashable, Sendable {
	/// `nil` where `expression` is no such literal, as a string with an interpolation isn't.
	///
	/// - Parameter typeDescription: The type that the declaration spells for the value.
	init?(_ expression: String, for typeDescription: TypeDescription) {
		var parser = Parser(expression)
		let syntax = ExprSyntax.parse(from: &parser)
		let unsigned = syntax.as(PrefixOperatorExprSyntax.self).flatMap { $0.operator.tokenKind == .prefixOperator("-") ? $0.expression : nil } ?? syntax
		if unsigned.is(IntegerLiteralExprSyntax.self) {
			kind = Kind(ofIntegerFor: typeDescription)
		} else if unsigned.is(FloatLiteralExprSyntax.self) {
			kind = Self.nameOfNumberType(typeDescription) == "Float" ? .singlePrecisionFloat : .float
		} else if syntax.is(BooleanLiteralExprSyntax.self) {
			kind = .boolean
		} else if let string = syntax.as(StringLiteralExprSyntax.self), string.openingQuote.tokenKind == .stringQuote, string.segments.allSatisfy({ $0.is(StringSegmentSyntax.self) }) {
			kind = .string
		} else {
			return nil
		}
		source = expression
	}

	let source: String
	let kind: Kind

	/// What says that the value `name` is this literal, in a type that declares the functions of
	/// `isDefaultDeclarations(comparing:indent:)`.
	func isDefaultTest(of name: String) -> String {
		"Self.\(ReservedName.mockConfigurationIsDefaultFunctionName)(\(name), \(source))"
	}

	/// The functions that compare a value with a literal of one of `kinds`, one for each kind and one more: Swift takes a
	/// kind’s own where the value is of its type, and the other for any other type, whose `==` may be the project’s. Both take an
	/// optional, so that Swift chooses between them alike for a value that isn’t one.
	static func isDefaultDeclarations(comparing kinds: Set<Kind>, indent: String) -> [String] {
		guard !kinds.isEmpty else { return [] }
		let name = ReservedName.mockConfigurationIsDefaultFunctionName
		return ["", "\(indent)/// Whether a value is its type’s default. One that only code of the project can compare counts as set."]
			+ Kind.allCases.filter(kinds.contains).map { kind in
				"\(indent)private static func \(name)(_ value: \(kind.typeSource)?, _ defaultValue: \(kind.typeSource)) -> Bool { value == defaultValue }"
			}
			+ ["\(indent)private static func \(name)<Value>(_: Value?, _: Value) -> Bool { false }"]
	}

	/// The type that a literal has where the value it is compared with is of that type.
	enum Kind: CaseIterable {
		case string
		case integer
		case float
		case boolean
		case int8
		case int16
		case int32
		case int64
		case uint
		case uint8
		case uint16
		case uint32
		case uint64
		case singlePrecisionFloat

		/// The kind of an integer literal for a value of the type `typeDescription`.
		fileprivate init(ofIntegerFor typeDescription: TypeDescription) {
			self = switch PlainLiteral.nameOfNumberType(typeDescription) {
			case "Int8": .int8
			case "Int16": .int16
			case "Int32": .int32
			case "Int64": .int64
			case "UInt": .uint
			case "UInt8": .uint8
			case "UInt16": .uint16
			case "UInt32": .uint32
			case "UInt64": .uint64
			case "Float": .singlePrecisionFloat
			case "Double": .float
			default: .integer
			}
		}

		/// Swift’s name for the type, which for a literal that takes its type from nothing else is the one it has then.
		var typeSource: String {
			switch self {
			case .string: "Swift.StringLiteralType"
			case .integer: "Swift.IntegerLiteralType"
			case .float: "Swift.FloatLiteralType"
			case .boolean: "Swift.BooleanLiteralType"
			case .int8: "Swift.Int8"
			case .int16: "Swift.Int16"
			case .int32: "Swift.Int32"
			case .int64: "Swift.Int64"
			case .uint: "Swift.UInt"
			case .uint8: "Swift.UInt8"
			case .uint16: "Swift.UInt16"
			case .uint32: "Swift.UInt32"
			case .uint64: "Swift.UInt64"
			case .singlePrecisionFloat: "Swift.Float"
			}
		}
	}

	/// The name that `typeDescription` spells, with or without `Swift` before it and optional or not; `nil` for any other type.
	private static func nameOfNumberType(_ typeDescription: TypeDescription) -> String? {
		if case let .simple(name, generics) = typeDescription.unwrapped, generics.isEmpty {
			name
		} else if case let .nested(name, .simple(name: "Swift", _), generics) = typeDescription.unwrapped, generics.isEmpty {
			name
		} else {
			nil
		}
	}
}
