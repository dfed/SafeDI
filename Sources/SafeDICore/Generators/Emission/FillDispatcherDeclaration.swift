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

extension ScopeGenerator.FillDispatcher {
	/// The body of a fill generated in the one case of a dispatcher that calls it, in place of a function of its own
	/// (see `ScopeGenerator.inlinableFillKeys`): what the case binds, and the fill's body, indented for the case.
	struct InlinedFill {
		/// Whether the case carries a payload struct, which the fill is handed as its scope.
		let carriesPayload: Bool
		/// Whether the body reads the scope; a case that binds a value it never reads draws a warning.
		let readsScope: Bool
		let body: [String]

		init(carriesPayload: Bool, readsScope: Bool, body: [String]) {
			self.carriesPayload = carriesPayload
			self.readsScope = readsScope
			self.body = body
		}

		/// The body of the fill of `hole`, which builds `builtProperty` and whose function is `code` indented by
		/// `leadingMemberWhitespace`, as the dispatcher case that calls it holds it: the function's body under the names the
		/// case binds. `nil` for a fill whose scope parameter is named apart, because its place carries a field or its tree
		/// reads a value labeled `scope`, which the dispatcher's own parameter would hide: it keeps its function.
		/// - Parameter carrierUse: How a member of the seam's carrier takes the case's values, where it does.
		init?(hole: SeamSignature.Hole?, carrierUse: SeamCarrierValues.Use?, builtProperty _: Property?, code: String, leadingMemberWhitespace: String) {
			// A fill is its function's declaration, its body, and the line closing it.
			let lines = GeneratedCodeText.lines(of: code)
			let valuesType = hole?.valuesType(qualifiedBy: nil)
			let carriesPayload = valuesType != nil
			// A seam's carrier hands the fill the payload's fields as arguments, the first named `scope_<label>`
			// (`SeamHoles.argumentName(of:inPayloadNamed:)`), where a builder struct hands it the payload named `scope`.
			let argumentFields: [SeamSignature.Hole.Field]? = if case let .nested(_, enumType, _)? = valuesType, ReservedName.seamCarrier(ofEnum: enumType) != nil {
				hole.map { $0.enumPlace?.values ?? $0.fields } ?? []
			} else {
				nil
			}
			let scopePrefix = argumentFields.map { fields in (carrierUse?.parameterNames(of: fields, inPayloadNamed: "scope") ?? fields.map { SeamHoles.argumentName(of: $0, inPayloadNamed: "scope") }).first.map { "(_ \($0): " } ?? "(" } ?? "(_ scope: "
			guard lines.count > 2,
			      !carriesPayload || lines[0].contains(scopePrefix),
			      lines[lines.count - 1] == leadingMemberWhitespace + "}"
			else { return nil }
			let body = lines[1..<(lines.count - 1)].map { ScopeGenerator.standardIndent + $0 }
			// The fill binds the fields its tree reads first, each from the scope; nothing after them reads the scope.
			// safedi-source-rule: allow stringScan — reads the first line of one inlined fill, once per fill.
			let readsScope = carriesPayload && lines[1].hasPrefix(leadingMemberWhitespace + ScopeGenerator.standardIndent + "let ") && (lines[1].contains(" = scope.") || (argumentFields != nil && lines[1].contains(" = scope_")))
			self.init(carriesPayload: carriesPayload, readsScope: readsScope, body: body)
		}
	}

	/// What a level function hands a target of one label: `expression`, of `type`, a deferred parameter's memo where
	/// `isMemo`, else the value, which can be a `LazilyInstantiated` or its `Sendable` twin a type declares.
	struct HandedSource {
		let expression: String
		let type: TypeDescription?
		let isMemo: Bool

		init(expression: String, type: TypeDescription?, isMemo: Bool) {
			self.expression = expression
			self.type = type
			self.isMemo = isMemo
		}

		/// `field` read as `expression`: its memo where `readsMemo` and it is a deferred parameter's, else its value.
		init(_ field: SeamSignature.Hole.Field, readsMemo: Bool, expression: String) {
			let isMemo = readsMemo && field.isDeferredParameter
			self.init(expression: expression, type: isMemo ? field.memoType : field.property.typeDescription, isMemo: isMemo)
		}

		/// The expression `parameter` is handed: the memo's instance where it takes the value, the memo where it takes a memo
		/// of the same type, and else a `LazilyInstantiated` of the parameter's memo type made of what is handed, which reads
		/// the instance of a memo or of a type's `LazilyInstantiated` when its own instance is read, so the value is created
		/// where the target's tree reads it. Where `capturingExpression`, the expression reads the payload, which the closure
		/// of a memo made of it reads first, so it captures no payload.
		func handed(to parameter: SeamSignature.Hole.Field, capturingExpression: Bool) -> String {
			guard parameter.bindsMemo, let memoType = parameter.memoType else {
				return isMemo ? "\(expression).\(Dependency.lazilyInstantiatedInstancePropertyName)" : expression
			}
			guard type != memoType else { return expression }
			let readsInstance = isMemo || type.map { $0.propertyType.isLazilyInstantiated && !$0.isOptional } == true
			let read = readsInstance ? ".\(Dependency.lazilyInstantiatedInstancePropertyName)" : ""
			return capturingExpression
				? "\(memoType.asSource)({ [handed = \(expression)] in handed\(read) })"
				: "\(memoType.asSource)({ \(expression)\(read) })"
		}
	}

	/// Whether `target` is a fill rather than a dispatcher.
	private static func isFill(_ target: Case.Target) -> Bool {
		!target.key.hasPrefix("dispatcher ")
	}
}
