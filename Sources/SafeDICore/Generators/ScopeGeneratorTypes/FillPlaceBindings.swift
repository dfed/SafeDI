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

/// The bindings of the places inside the fills an internal mock declares (`FillPlace`), by the generator of the type
/// that instantiates them, in the order the type declares them: each calls the builder `mock()` takes for the place's
/// hole type and family, once per build of the type.
/// Also the names a mock root binds received values under apart from their labels.
struct FillPlaceBindings: Hashable {
	init(bindingsByGenerator: [ObjectIdentifier: [SendableAutoclosureParameter]], rootBindingNames: [String: [TypeDescription: String]] = [:], holeBuildersByCall: [ObjectIdentifier: [String: HoleBuilder]] = [:], holeBuildersByInlinePlace: [ObjectIdentifier: HoleBuilder] = [:]) {
		self.bindingsByGenerator = bindingsByGenerator
		self.rootBindingNames = rootBindingNames
		self.holeBuildersByCall = holeBuildersByCall
		self.holeBuildersByInlinePlace = holeBuildersByInlinePlace
	}

	let bindingsByGenerator: [ObjectIdentifier: [SendableAutoclosureParameter]]
	/// For each call of another module's public mock in the mock's tree, by its generator, the builder `mock()` takes for
	/// each called builder whose places the call fills, by the called builder's label (`SeamMockBuilder.filledCallBuilders`).
	let holeBuildersByCall: [ObjectIdentifier: [String: HoleBuilder]]
	/// For each place of a type another module generates a public mock for that the mock builds inline, rather than
	/// calling that mock, whose type the declaring module sees nothing fulfill, by its node, the builder `mock()` takes
	/// for the place's hole type and family, which the place reads as a call of that public mock would
	/// (`ScopeGenerator.holeBuildersByInlinePlace(in:buildersByFamily:foreignPublicMocks:)`).
	let holeBuildersByInlinePlace: [ObjectIdentifier: HoleBuilder]

	/// The builder `mock()` takes for the places of one called builder a call fills.
	struct HoleBuilder: Hashable {
		/// The name the body calls the builder by.
		let name: String
		/// Whether `mock()` takes it optional, the call's fills building the places where it is `nil`.
		let isOptional: Bool

		/// What the call passes the called builder, given `fillsStruct`, the struct its fills make: the struct of this
		/// builder, or of the fills where an optional builder is `nil`.
		func structValue(fillsStruct: String) -> String {
			MockFilledCallBuilder(name: name, isOptional: isOptional).structValue(fillsStruct: fillsStruct)
		}

		/// What an override closure of the call is handed for the called builder, given `fillsCall`, the call of the
		/// call's fill: a closure that calls this builder, or the fill where an optional builder is `nil`.
		func overrideValue(fillsCall: String) -> String {
			isOptional
				? "{ if let \(name) { \(name)() } else { \(fillsCall) } }"
				: "{ \(name)() }"
		}

		/// What an override closure of the call is handed for a called builder of a wrapper whose place forwards a value,
		/// given `fillsCall`, the call of the call's fill, which returns the wrapper's builder: this builder, or the fill's
		/// where an optional builder is `nil`.
		func wrapperBuilderValue(fillsCall: String) -> String {
			isOptional
				? "\(name) ?? \(fillsCall)"
				: name
		}

		/// What a place of a public mock built inline is bound to, given `construction`, the expression that builds it
		/// otherwise, which reads `overrideExpression`, the place's own override, where it has one: this builder's value
		/// where no override is set, as a call of the public mock hands the place the builder, and `construction` where
		/// one is, or where an optional builder is `nil`. A place held in a wrapper, `wrapperType`, is the wrapper made
		/// of this builder, which takes what the wrapper forwards.
		func inlinePlaceValue(construction: String, overrideExpression: String?, wrappingBuilderIn wrapperType: String? = nil) -> String {
			var conditions = [String]()
			if isOptional {
				conditions.append("let \(name)")
			}
			if let overrideExpression {
				conditions.append("\(overrideExpression) == nil")
			}
			let value = if let wrapperType {
				"\(wrapperType)(\(name))"
			} else {
				"\(name)()"
			}
			guard !conditions.isEmpty else { return value }
			let otherwise = construction.hasPrefix("if ") ? construction : "{ \(construction) }"
			return "if \(conditions.joined(separator: ", ")) { \(value) } else \(otherwise)"
		}
	}

	/// The name the mock root binds each property it binds apart from its label under, by label and type: a flat
	/// parameter, an override, a promoted dependency, or a `LazilyInstantiated` it wraps a parameter in. A fill that reads
	/// the caller's own value from the root's binding binds the label to that name (`FillCallerReads.mockRootBindingByLabel`).
	let rootBindingNames: [String: [TypeDescription: String]]

	static let none = FillPlaceBindings(bindingsByGenerator: [:])
}
