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

// The records of what a seam call passes for a builder it fills, and of each fill: what the engine spells and hoists by
// record identity, with no text and no allocated name (`lanes/node-records-fills/field-map.md`). A call's record
// (`BuiltPlaceRecord`, with the call's guard and closure arguments) refers to a `BuiltClosure` by a `BuiltClosureID`, its
// index in the record's built closures, and to each fill by the index of the fill's place among its children.

/// What a call passes a builder it fills (`ClosureArgument.built`): the dispatcher the argument calls, every dispatcher that one's enums reach, and
/// the fills their cases reach.
struct BuiltClosure: Sendable {
	/// The key of the dispatcher the argument calls (`DispatcherRecord.key`).
	let rootDispatcherKey: String
	/// Every dispatcher the root dispatcher's enums reach, the root's among them, in the order the call declares them.
	let dispatchers: [DispatcherRecord]
	/// The fills the dispatchers' cases reach, by the index of each fill's place among the call's children.
	let fillChildIndices: [Int]
	/// What the call hands the root dispatcher, in its order: the struct the case of the caller's own enum for the call
	/// returns, for each struct of a level the fills take.
	let carriedStructs: [CarriedStructRead]

	/// A struct a call hands its root dispatcher: under the label the fills take it by, read of the binding the caller's tree
	/// makes of the struct's type for the call's case, never by the name the binding is allocated.
	struct CarriedStructRead: Hashable, Sendable {
		let upName: String
		let structType: TypeDescription
	}

	/// The argument, calling the root dispatcher as `dispatcherName` and handing it each carried struct bound under the name
	/// at its position in `structNames`.
	func spelled(dispatcherName: String, structNames: [String]) -> String {
		"\(dispatcherName)(\(zip(carriedStructs, structNames).map { "\($0.upName.spelledAsArgumentLabel): \($1)" }.joined(separator: ", ")))"
	}
}

/// A function of a call that switches over one level of the called seam's enums and hands each case to a fill or to the
/// dispatcher of the next level.
struct DispatcherRecord: Sendable {
	/// The level the dispatcher switches over, its enum, what it returns and its cases (`ScopeGenerator.FillDispatcher`), each
	/// case's target named by a request, never by an allocated name.
	let dispatcher: ScopeGenerator.FillDispatcher
	/// What the dispatcher takes, labeled and typed as the fields it passes on (`FillDispatcher.dispatcherParameters`).
	let parameters: [SeamSignature.Hole.Field]
	/// Whether the dispatcher is a `@Sendable` function.
	let isSendable: Bool
	/// The level, as a key the call's other records name it by.
	var key: String {
		dispatcher.key
	}
}

/// The function of a fill: the place it fills, built in its body, and how the function takes and binds the case's values.
/// The fill's place is a built place among the call's children whose record holds this signature. The record spells a
/// fill that binds its fields itself (`spelledSignature`) and one that calls a shared body (`sharedBodyFunction`), whose
/// fields are its body's arguments, through the tree's own rule. A deliberate gap: `FillSignatureObservation` observes
/// only the first, whose lines the tree writes up to its tree.
struct FillSignature: Sendable {
	/// How the fill takes the values of its case (`lanes/node-records-fills/fill-body-record.md`).
	enum Form: Sendable {
		/// One payload struct of `valuesType`, whose members the bound values read; `nil` where the place is not nested by
		/// type, which takes no parameter.
		case caseValues(valuesType: TypeDescription?)
		/// A carrier's level whose fill has no carrier use: one positional parameter per case value, read or not.
		case caseArguments
		/// A carrier's level taken as the carrier's member takes it: the struct of the run the values end, then each value
		/// after it.
		case carrierUse(SeamCarrierValues.Use)
		/// The fill returns the builder the place's wrapper keeps, and takes each field a level function's member hands it,
		/// binding none; of those, each struct of the fill's own level, `innerScopeLabels`, as the function the inner seam's
		/// member returns for the place.
		case wrapperBuilder(parameters: [SeamSignature.Hole.Field], innerScopeLabels: Set<String>)
		/// The fill takes each field of its payload by itself, binding none: an override closure's or a level function
		/// member's call.
		case payloadFields(parameters: [SeamSignature.Hole.Field])
	}

	/// A value of the case the fill binds before its tree.
	struct BoundValue: Sendable {
		/// Its position among the case's values.
		let index: Int
		let field: SeamSignature.Hole.Field
		/// Whether the binding is of a deferred parameter's memo (`Field.bindsMemo`).
		let bindsMemo: Bool
	}

	/// The hole the fill fills.
	let hole: SeamSignature.Hole
	/// The stem the fill's function is named from (`ScopeGenerator.fillFunctionName(of:)`); the allocator names it.
	let functionNameStem: String
	let isSendable: Bool
	let form: Form
	/// The case values the fill binds first, in case-value order (forms `caseValues`, `caseArguments`, `carrierUse`).
	let bound: [BoundValue]
	/// What the fill takes after its case's values (`ScopeGenerator.fillParameterFields`): bound labels the payload does
	/// not carry, each in the form the root dispatcher hands, then the inner scope parameters.
	let parameters: [SeamSignature.Hole.Field]
	/// Each label the fill's tree reads and each name it declares, which the parameter that takes the case's values is
	/// named apart from, and which decide whether the fill can be written inline in its dispatcher's case.
	let labelsReadOrDeclared: Set<String>
	/// Whether the fill returns the value its body binds (a constant), rather than the wrapper's builder.
	let returnsBoundValue: Bool

	/// The fields the fill takes by themselves, binding none (forms `wrapperBuilder` and `payloadFields`), but an inner
	/// seam's function, which the fill's tree does not read as the field.
	var fieldsTakenUnbound: [SeamSignature.Hole.Field] {
		switch form {
		case let .wrapperBuilder(parameters, innerScopeLabels):
			parameters.filter { !innerScopeLabels.contains($0.property.label) }
		case let .payloadFields(parameters):
			parameters
		case .caseValues, .caseArguments, .carrierUse:
			[]
		}
	}

	/// Whether the fill returns an instantiator's builder that calls the inner seams it takes with the value the
	/// instantiator forwards, which its body binds before its tree.
	var callsInnerScopesWithForwardedValue: Bool {
		switch form {
		case let .wrapperBuilder(_, innerScopeLabels):
			!innerScopeLabels.isEmpty
		case .payloadFields, .caseValues, .caseArguments, .carrierUse:
			false
		}
	}

	/// The fill's function's first line, named `functionName`, then each line binding a value of its case, indented by
	/// `indent`: what precedes the fill's tree. The function takes its case's values under `scopeParameterName`
	/// (`FillNames.scopeParameterName(ofFill:)`).
	func spelledSignature(functionName: String, scopeParameterName: String, indent: String, typesDeclaredEscaping: Set<TypeDescription>) -> [String] {
		let parts = signatureParts(scopeParameterName: scopeParameterName, typesDeclaredEscaping: typesDeclaredEscaping)
		return [declaration(of: parts, functionName: functionName)] + parts.reads.map { "\(indent)let \($0.field.property.label) = \($0.read)" }
	}

	/// The fill's function's first line, named `functionName`, from `parts`.
	private func declaration(of parts: SignatureParts, functionName: String) -> String {
		"\(ScopeGenerator.localFunctionPrefix(isSendable: isSendable))func \(functionName)(\(parts.parameterList.joined(separator: ", "))) -> \(parts.returnType.asSource) {"
	}

	/// What the fill's function takes and returns, and each value it binds with what reads it of what it is handed.
	private struct SignatureParts {
		let parameterList: [String]
		let returnType: TypeDescription
		/// Each bound value, as bound (its memo where it binds one), with its read.
		let reads: [(field: SeamSignature.Hole.Field, read: String)]
	}

	private func signatureParts(scopeParameterName: String, typesDeclaredEscaping: Set<TypeDescription>) -> SignatureParts {
		let caseValues = hole.enumPlace?.values ?? hole.fields
		var parameterList: [String]
		var returnType = hole.builtType
		var reads = [(field: SeamSignature.Hole.Field, read: String)]()
		func asBound(_ value: BoundValue) -> SeamSignature.Hole.Field {
			value.bindsMemo ? value.field.bindingItsMemo : value.field
		}
		switch form {
		case let .wrapperBuilder(parameters, innerScopeLabels):
			parameterList = parameters.map { field in
				let type = if innerScopeLabels.contains(field.property.label) {
					TypeDescription.attributed(
						DependencyTreeGenerator.erasedBuilderType(
							forwarding: hole.forwardedType?.strippingEscaping ?? .void(.tuple),
							returning: field.property.typeDescription,
							isSendable: hole.enumPlace?.isBuiltBySendableBuilder ?? false,
						),
						specifiers: [],
						attributes: ["escaping"],
					)
				} else {
					field.boundTypeAsFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)
				}
				return "\(field.property.label.spelledAsArgumentLabel): \(type.asSource)"
			}
			returnType = .nested(name: Dependency.wrapperBuilderTypeName, parentType: hole.property.typeDescription.unwrapped, generics: [])
		case let .payloadFields(parameters):
			parameterList = parameters.map { "\($0.property.label.spelledAsArgumentLabel): \($0.property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping).asSource)" }
		case let .caseValues(valuesType):
			parameterList = valuesType.map { ["_ \(scopeParameterName): \($0.asSource)"] } ?? []
			reads = bound.map { (asBound($0), "\(scopeParameterName).\($0.field.memberName(bindingMemo: $0.bindsMemo))") }
		case .caseArguments:
			parameterList = caseValues.map { "_ \(SeamHoles.argumentName(of: $0, inPayloadNamed: scopeParameterName)): \(($0.memoType ?? $0.property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)).asSource)" }
			reads = bound.map { (asBound($0), SeamHoles.argumentRead(of: $0.field, inPayloadNamed: scopeParameterName, bindingMemo: $0.bindsMemo)) }
		case let .carrierUse(use):
			parameterList = zip(use.parameterNames(of: caseValues, inPayloadNamed: scopeParameterName), use.parameterTypes(of: caseValues, qualifiedBy: hole.scopeSeamType, typesDeclaredEscaping: typesDeclaredEscaping)).map { "_ \($0): \($1.asSource)" }
			reads = bound.map { (asBound($0), use.read(ofFieldAt: $0.index, of: caseValues, inPayloadNamed: scopeParameterName, bindingMemo: $0.bindsMemo)) }
		}
		parameterList += parameters.map { "\($0.property.label.spelledAsArgumentLabel): \($0.boundTypeAsFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping).asSource)" }
		return SignatureParts(parameterList: parameterList, returnType: returnType, reads: reads)
	}

	/// The fill's function where it calls a shared body (`ScopeGenerator.sharedFillBodyFunction`), whose tree is `place`,
	/// laid out in the path key's nesting as the statements `tree`, followed by the root functions they hold
	/// (`rootFunctions`), which the root declares: the call the tree makes of that rule, handed what the tree hands it for
	/// the fill's form, so the two name the body alike and write the same bytes.
	func sharedBodyFunction(functionName: String, scopeParameterName: String, indent: String, typesDeclaredEscaping: Set<TypeDescription>, place: GeneratedCode, tree: [GeneratedCode], rootFunctions: [GeneratedCode]) -> GeneratedCode {
		let parts = signatureParts(scopeParameterName: scopeParameterName, typesDeclaredEscaping: typesDeclaredEscaping)
		let bindings = parts.reads.map { GeneratedCode.text("\(indent)let \($0.field.property.label) = \($0.read)") }
		let trailing: [GeneratedCode] = returnsBoundValue ? [.text(indent + "return \(hole.property.label)")] : []
		let bodyParameters: [String]
		let arguments: [String]
		let argumentLabels: [String]?
		let outerDeclarations: [Property]
		switch form {
		case let .wrapperBuilder(fields, _):
			// The fill hands the body each field it takes, as it takes them: a field it binds as a deferred parameter's memo,
			// as the memo, which a read of the field's instance reads through.
			bodyParameters = parts.parameterList
			arguments = fields.map(\.property.label)
			argumentLabels = nil
			outerDeclarations = fields.map(\.takenDeclaration)
		case let .payloadFields(fields):
			// The fill hands the body each field it takes, as it takes them.
			bodyParameters = parts.parameterList
			arguments = fields.map(\.property.label)
			argumentLabels = nil
			outerDeclarations = fields.map(\.property)
		case .caseValues, .caseArguments, .carrierUse:
			// The body takes each value the fill binds, in the order it binds them, as bound, then what the fill takes beside its
			// case's values.
			let taken = parts.reads.map(\.field) + parameters
			bodyParameters = taken.map { "\($0.property.label.spelledAsArgumentLabel): \($0.boundTypeAsFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping).asSource)" }
			arguments = parts.reads.map(\.read) + parameters.map(\.property.label)
			argumentLabels = taken.map(\.property.label)
			outerDeclarations = taken.map { Property(label: $0.property.label, typeDescription: $0.boundTypeAsFunctionParameter(amongTypesDeclaredEscaping: []).strippingEscaping) }
		}
		let treeStatements: [GeneratedCode] = [.indented(.lines(tree), by: indent)] + rootFunctions
		return ScopeGenerator.sharedFillBodyFunction(
			declaredBy: declaration(of: parts, functionName: functionName),
			bodyParameters: bodyParameters,
			arguments: arguments,
			argumentLabels: argumentLabels,
			returnType: parts.returnType.asSource,
			body: FillBodyLayout(leading: [], tree: [.indented(place, by: indent)], pathTree: treeStatements, outerDeclarations: outerDeclarations, trailing: trailing),
			inPlaceBody: bindings + treeStatements + trailing,
			isSendable: isSendable,
			calls: [],
		)
	}
}

/// A fill's function as the tree writes it up to its tree, beside the same lines spelled from the fill's record alone.
public struct FillSignatureObservation: Sendable {
	public let written: [String]
	public let spelledFromRecord: [String]
	/// The parameter the tree names the fill's case's values, beside the one `FillNames` names from the fill's record.
	public let writtenScopeParameterName: String
	public let scopeParameterNameFromRecord: String

	/// Called with each fill as its function is written, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (FillSignatureObservation) -> Void>?
}

/// What a call that fills a builder hands its dispatchers of the caller's scope, shared by every builder it fills.
struct FilledCallFields: Sendable {
	/// What the root dispatcher hands each parameter a target takes of a value of the caller's scope, read of the caller's
	/// nearest declaration (`ScopeGenerator.FillCallerReads`), spelled once for every dispatcher of the call.
	let callerArgumentByParameter: [Property: String]
	/// What the root dispatcher hands each `SendableLazilyInstantiated` memo a target takes, spelled once.
	let callerMemoArgumentByMemo: [Property: String]
	/// The deferred labels a fill that re-enters the call cannot read from outside it.
	let labelsHiddenByReenteringCalls: Set<String>

	init(callerArguments: [Property: ArgumentSource], callerMemoArguments: [Property: ArgumentSource], labelsHiddenByReenteringCalls: Set<String>) {
		callerArgumentByParameter = callerArguments.mapValues(\.spelled)
		callerMemoArgumentByMemo = callerMemoArguments.mapValues(\.spelled)
		self.labelsHiddenByReenteringCalls = labelsHiddenByReenteringCalls
	}

	/// What each function a dispatcher's case can call takes beside its case's values, by key: `fillParametersByKey`, what
	/// each fill takes, then what each level function an enclosing call declares takes of this call
	/// (`FillDispatcher.reusedTargetReads(of:)`), then each of the call's `dispatchers` of a key neither has. Made once for
	/// the call: made for each dispatcher, it grew with the square of the call's dispatchers.
	static func parametersByKey(fillParametersByKey: [String: [SeamSignature.Hole.Field]], among dispatchers: [DispatcherRecord]) -> [String: [SeamSignature.Hole.Field]] {
		var parametersByKey = fillParametersByKey
		parametersByKey.merge(ScopeGenerator.FillDispatcher.reusedTargetReads(of: dispatchers.map(\.dispatcher)), uniquingKeysWith: { fill, _ in fill })
		for dispatcher in dispatchers where parametersByKey[dispatcher.key] == nil {
			parametersByKey[dispatcher.key] = dispatcher.parameters
		}
		return parametersByKey
	}

	/// The declaration of `record`, one of the call's dispatchers, indented by `indent`: as a root function, which
	/// hands on no caller's declaration and takes its attribute where the root declares it, or in the call's body.
	/// - Parameters:
	///   - inlinedFills: The fills the dispatchers hold the bodies of, by key.
	///   - parametersByKey: What each fill and dispatcher takes beside its case's values, by key
	///     (`parametersByKey(fillParametersByKey:among:)`).
	func declaration(
		of record: DispatcherRecord,
		asRootFunction: Bool,
		indent: String,
		inlinedFills: [String: ScopeGenerator.FillDispatcher.InlinedFill],
		parametersByKey: [String: [SeamSignature.Hole.Field]],
		typesDeclaredEscaping: Set<TypeDescription>,
		fillsTakingPayloadFields: Set<String>,
	) -> String {
		record.dispatcher.declarationAndCaptures(
			isSendable: asRootFunction ? false : record.isSendable,
			indent: indent,
			inlinedFills: inlinedFills,
			parametersByKey: parametersByKey,
			callerArgumentByParameter: asRootFunction ? [:] : callerArgumentByParameter,
			callerMemoArgumentByMemo: asRootFunction ? [:] : callerMemoArgumentByMemo,
			typesDeclaredEscaping: typesDeclaredEscaping,
			fillsTakingPayloadFields: fillsTakingPayloadFields,
			labelsHiddenByReenteringCalls: labelsHiddenByReenteringCalls,
		).text
	}
}

/// A dispatcher's declaration as the tree writes it, beside the declaration spelled from the call's records alone.
public struct DispatcherRecordObservation: Sendable {
	public let text: String
	public let spelledFromRecord: String

	/// Called with each dispatcher as its declaration is written, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (DispatcherRecordObservation) -> Void>?
}

/// What the tree a fill builds reads from above it, which decides the values the fill binds and takes
/// (`ScopeGenerator.FillFieldSelection`, `ScopeGeneratorUnderConstruction.callerReads(of:child:labelsHandedToReenteredFunctions:log:)`):
/// the tree's from its generator, node records' from the world's facts.
struct FillTreeReadFacts: Sendable {
	/// The properties the tree receives from above it.
	let received: Set<Property>
	/// Those of `received` some receive requires.
	let required: Set<Property>
	/// Whether the tree reads the scope values the fill is handed (`ScopeGenerator.readsFillInnerScopes`).
	let readsInnerScopes: Bool
	/// The fields a site inside the fill carries (`ScopeGenerator.fieldsCarriedBySites`).
	let fieldsCarriedBySites: Set<Property>

	/// Whether the tree reads `field`: its form, its optional, or the instance of the wrapper it declares.
	func reads(_ field: Property) -> Bool {
		Self.reads(field, among: received)
	}

	/// Whether `received` holds a read of `field` (`reads(_:)`).
	static func reads(_ field: Property, among received: Set<Property>) -> Bool {
		received.contains(field)
			|| received.contains(field.asOptionalProperty)
			// An alias only if available that names its fulfilling type unwrapped (`ofType: X.self`) receives the field
			// unwrapped.
			|| received.contains(field.asUnwrappedProperty)
			|| field.asLazilyInstantiatedInstancePropertyOfDeclaredBinding.map { received.contains($0) || received.contains($0.asOptionalProperty) } == true
	}
}
