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

/// What the type key (`TypeKeyBody`) reads of one place of a production body's walk, recorded where the path key's emitter
/// writes the place: enough to spell the place again in the type key's layout, and to check that layout against the path
/// key's. A place the emitter writes with anything the type key does not plan yet – a seam's call or hosted code, a fill, a
/// public mock's call, a hand-written mock, a member of a loop of builders, a payload binding – records nothing, and its
/// root keeps the path key's body.
enum PlaceRecord: Sendable {
	/// A property the place builds: by a builder function of its own, or, for a constant whose function would write nothing
	/// but its value, in place.
	case built(BuiltPlaceRecord)
	/// A scope that closes a cycle on the function of an enclosing place.
	case closer(ClosingPlaceRecord)
	/// A rename of a value.
	case alias(AliasPlaceRecord)
}

extension PlaceRecord {
	/// The property the place binds.
	var boundProperty: Property {
		switch self {
		case let .built(record):
			record.property
		case let .closer(record):
			record.boundProperty
		case let .alias(record):
			record.property
		}
	}
}

/// A read a construction or a call makes: the argument it passes, the label it reads, the property its receiver declares,
/// and where the path key reads it from.
struct PlaceRead: Hashable, Sendable {
	/// The argument's label at the call.
	let argumentLabel: String
	/// The label the argument reads.
	let label: String
	/// The property the receiver declares.
	let property: Property
	/// Where the path key reads the value: the nearest declaration of `label`, its lazy wrapper's instance, or `nil`.
	let source: ArgumentSource
	/// Whether the value cannot cross into a `@Sendable` function, so that no function sharing puts its read in one
	/// captures it.
	var staysOutsideSendableFunctions = false
	/// The name the mock root's body reads the value by, where each body that builds the place reads its own name of the
	/// label and the root's body sees it under the name the mock binds apart (`NodeRecords.labelsReadInRootBody`).
	var rootBodyLabel: String?

	/// The read as the mock root's body makes it: of `rootBodyLabel`, where the root's body reads the label by a name of its
	/// own.
	var readInRootBody: PlaceRead {
		guard let rootBodyLabel else { return self }
		return PlaceRead(argumentLabel: argumentLabel, label: rootBodyLabel, property: Property(label: rootBodyLabel, typeDescription: property.typeDescription), source: .binding(label: rootBodyLabel), staysOutsideSendableFunctions: staysOutsideSendableFunctions)
	}
}

/// A place that builds `property`.
struct BuiltPlaceRecord: Sendable {
	/// The record's fields, in one box, so that a copy of the record retains the box only; a change of a field makes a new box.
	private var fields: BuiltPlaceRecordFields

	init(property: Property, isErased: Bool, concreteType: TypeDescription, isExtension: Bool, target: ConstructionTarget, arguments: [PlaceRead], forwardedProperties: [Property], cycleParameters: [Property], callCycleArguments: [PlaceRead], functionName: String, isSendable: Bool, typesDeclaredEscaping: Set<TypeDescription>, lineEnd: String, hasFunction: Bool, children: [GeneratedCode], node: PlanNode, sharingFields: PlaceSharingFields? = nil, callFields: CallFields? = nil, returnsPropertyType: Bool = false, functionAlwaysWritesReturn: Bool = false, wrapsCallOnOneLine: Bool = false, declaresOnlyItsFunction: Bool = false, returnsInsteadOfBindingItsWrapper: Bool = false, wrapperValueTriedFirst: String? = nil, row: Int32? = nil, labelsCallPassesNil: Set<String> = [], leadingLineBefore: String? = nil, omitsTargetLeadingLine: Bool = false) {
		fields = BuiltPlaceRecordFields(property: property, isErased: isErased, concreteType: concreteType, isExtension: isExtension, target: target, arguments: arguments, forwardedProperties: forwardedProperties, cycleParameters: cycleParameters, callCycleArguments: callCycleArguments, functionName: functionName, isSendable: isSendable, typesDeclaredEscaping: typesDeclaredEscaping, lineEnd: lineEnd, hasFunction: hasFunction, children: children, node: node, sharingFields: sharingFields, callFields: callFields, wrapperValueTriedFirst: wrapperValueTriedFirst, row: row, labelsCallPassesNil: labelsCallPassesNil, leadingLineBefore: leadingLineBefore)
		self.returnsPropertyType = returnsPropertyType
		self.functionAlwaysWritesReturn = functionAlwaysWritesReturn
		self.wrapsCallOnOneLine = wrapsCallOnOneLine
		self.declaresOnlyItsFunction = declaresOnlyItsFunction
		self.returnsInsteadOfBindingItsWrapper = returnsInsteadOfBindingItsWrapper
		self.omitsTargetLeadingLine = omitsTargetLeadingLine
	}

	/// The property the place binds: a mock root's own place of a child it names apart binds the name apart where another
	/// parent's place of the same record binds the label (`NodeRecords.rootPlaceKeepsNameApart(_:in:)`).
	var property: Property {
		get { fields.property }
		set { fields = BuiltPlaceRecordFields(property: newValue, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: fields.node, sharingFields: fields.sharingFields, callFields: fields.callFields, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: fields.row, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: fields.leadingLineBefore) }
	}

	var isErased: Bool {
		fields.isErased
	}

	var concreteType: TypeDescription {
		fields.concreteType
	}

	/// Whether the built type is declared through an extension, which decides how its bindings are annotated.
	var isExtension: Bool {
		fields.isExtension
	}

	/// What the construction calls: a kind may set another function of the built type, which takes the same arguments
	/// and more (`NodeRecords+PublicMockRoot.swift`).
	var target: ConstructionTarget {
		get { fields.target }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: newValue, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: fields.node, sharingFields: fields.sharingFields, callFields: fields.callFields, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: fields.row, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: fields.leadingLineBefore) }
	}

	/// The construction's arguments, in the initializer's order.
	var arguments: [PlaceRead] {
		get { fields.arguments }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: newValue, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: fields.node, sharingFields: fields.sharingFields, callFields: fields.callFields, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: fields.row, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: fields.leadingLineBefore) }
	}

	/// The properties the place's wrapper forwards, sorted.
	var forwardedProperties: [Property] {
		fields.forwardedProperties
	}

	/// The parameters the path key's function takes for a lazy cycle that closes on it.
	var cycleParameters: [Property] {
		fields.cycleParameters
	}

	/// What the place's binding passes those parameters.
	var callCycleArguments: [PlaceRead] {
		get { fields.callCycleArguments }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: newValue, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: fields.node, sharingFields: fields.sharingFields, callFields: fields.callFields, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: fields.row, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: fields.leadingLineBefore) }
	}

	/// The path key's name of the place's function.
	var functionName: String {
		fields.functionName
	}

	var isSendable: Bool {
		fields.isSendable
	}

	var typesDeclaredEscaping: Set<TypeDescription> {
		fields.typesDeclaredEscaping
	}

	/// What ends the line that constructs the type.
	var lineEnd: String {
		fields.lineEnd
	}

	/// Whether the place declares a builder function: `false` only for a constant built in place.
	var hasFunction: Bool {
		fields.hasFunction
	}

	/// The code of the places the function's body builds, in order.
	var children: [GeneratedCode] {
		get { fields.children }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: newValue, node: fields.node, sharingFields: fields.sharingFields, callFields: fields.callFields, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: fields.row, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: fields.leadingLineBefore) }
	}

	/// The place's code as one node of the plan: made once each time a generator writes its code for a context, and
	/// shared by every place that reads that code from the generator's cache.
	var node: PlanNode {
		get { fields.node }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: newValue, sharingFields: fields.sharingFields, callFields: fields.callFields, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: fields.row, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: fields.leadingLineBefore) }
	}

	/// What a place records beyond a call of its target, held in one box that most places leave `nil`, so a record stays
	/// as small to copy as one that holds none of it.
	var sharingFields: PlaceSharingFields? {
		get { fields.sharingFields }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: fields.node, sharingFields: newValue, callFields: fields.callFields, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: fields.row, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: fields.leadingLineBefore) }
	}

	/// What a place that calls another module's code records beyond a built place (`CallFields`), in a box of its own
	/// that every other place leaves `nil`.
	var callFields: CallFields? {
		get { fields.callFields }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: fields.node, sharingFields: fields.sharingFields, callFields: newValue, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: fields.row, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: fields.leadingLineBefore) }
	}

	/// Whether the place's function returns the property's type, its construction erased to it where the place is erased,
	/// so that its call erases nothing: a mock's erased node, whose override returns the property's type
	/// (`NodeRecords+MockErased.swift`). Every other place's function returns `concreteType`.
	var returnsPropertyType: Bool
	/// Whether the place's function writes `return` before its value though its body holds no statement: a constant a kind
	/// builds in a function of its own whatever its body holds (`NodeRecords+MockConstruction.swift`). Every other
	/// function writes it only after statements (`BuilderBody.returnKeyword`).
	var functionAlwaysWritesReturn: Bool
	/// Whether a wrapper built around a call of the place's function that is handed arguments spells its closure on one
	/// line, `Instantiator<T> { f(…) }`, rather than the call on a line of its own between the braces.
	var wrapsCallOnOneLine: Bool
	/// Whether the place declares its builder function and binds its value nowhere: other places call the function, and
	/// nothing reads the value. A member of a root's loop of builders that nothing outside its loop reads is one, and
	/// so is a loop member whose function takes cycle parameters, which the statement after it binds through a function of
	/// its own that calls this one (`AliasPlaceRecord.function`).
	var declaresOnlyItsFunction: Bool
	/// Whether the place binds no wrapper of its property but returns what the wrapper would wrap: the value a lazy
	/// wrapper's function builds, or the builder an instantiator keeps, a closure that hands the function what it is
	/// forwarded. A fill of a wrapper's place is such a place (`NodeRecordsObservation.recordsFilledCalls`).
	var returnsInsteadOfBindingItsWrapper: Bool
	/// The optional value a binding reads first, `if let <name> { <name> } else { <call> }`: the value a public mock's
	/// caller passes for a property its root promotes. A wrapper's function, building the wrapped value, cannot return
	/// it, and a constant's function would build its children before reading it, so each binding of a call reads it
	/// first, as the walk does; a constant built in line reads it as its first alternative. `nil` for every other place.
	var wrapperValueTriedFirst: String? {
		get { fields.wrapperValueTriedFirst }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: fields.node, sharingFields: fields.sharingFields, callFields: fields.callFields, wrapperValueTriedFirst: newValue, row: fields.row, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: fields.leadingLineBefore) }
	}

	/// The row of the module's shared subtrees the place is built from, or `nil` for a place its world makes of its own.
	/// Every place built from one row records the same, so a layout can spell the row's function once and replay it in
	/// another world with that world's names.
	var row: Int32? {
		get { fields.row }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: fields.node, sharingFields: fields.sharingFields, callFields: fields.callFields, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: newValue, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: fields.leadingLineBefore) }
	}

	/// The labels this place's call passes `nil` though a declaration of each is visible where it is made: a mock root's call
	/// beneath a required receive of its own type that pins the binding the callee's function reads, where another call of
	/// that function is not beneath it (`NodeRecords.MockNamesReadApart.namesPassedNilByRootCall`). Its function takes each as
	/// a parameter, and the call resolves each to none.
	var labelsCallPassesNil: Set<String> {
		get { fields.labelsCallPassesNil }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: fields.node, sharingFields: fields.sharingFields, callFields: fields.callFields, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: fields.row, labelsCallPassesNil: newValue, leadingLineBefore: fields.leadingLineBefore) }
	}

	/// A line written before this place, which another place's target leads with: the guard line of a call of another
	/// module's public mock, written before the local its parent binds the call's override closure to, as the walk writes
	/// it (`NodeRecords`' bound place). `nil` for every other place.
	var leadingLineBefore: String? {
		get { fields.leadingLineBefore }
		set { fields = BuiltPlaceRecordFields(property: fields.property, isErased: fields.isErased, concreteType: fields.concreteType, isExtension: fields.isExtension, target: fields.target, arguments: fields.arguments, forwardedProperties: fields.forwardedProperties, cycleParameters: fields.cycleParameters, callCycleArguments: fields.callCycleArguments, functionName: fields.functionName, isSendable: fields.isSendable, typesDeclaredEscaping: fields.typesDeclaredEscaping, lineEnd: fields.lineEnd, hasFunction: fields.hasFunction, children: fields.children, node: fields.node, sharingFields: fields.sharingFields, callFields: fields.callFields, wrapperValueTriedFirst: fields.wrapperValueTriedFirst, row: fields.row, labelsCallPassesNil: fields.labelsCallPassesNil, leadingLineBefore: newValue) }
	}

	/// Whether the place leaves its target's leading line out, since the place before it writes the line
	/// (`leadingLineBefore`).
	var omitsTargetLeadingLine: Bool

	/// The line written before the place's construction, or before its builder function.
	var leadingLine: String? {
		leadingLineBefore ?? (omitsTargetLeadingLine ? nil : target.leadingLine)
	}

	/// The statement the place's builder function begins with, before its children.
	var leadingStatement: CallGuard? {
		callFields?.leadingStatement
	}

	/// What the construction hands each closure parameter after `arguments`.
	var closureArguments: [ClosureArgumentEntry] {
		callFields?.closureArguments ?? []
	}

	/// The values the place's function is handed on every call (`PassedArgument`), after `cycleParameters`.
	var passedArguments: [PassedArgument] {
		get { sharingFields?.passedArguments ?? [] }
		set { sharingFields = PlaceSharingFields(passedArguments: newValue, constructionValue: constructionValue, alternatives: alternatives, argumentValues: argumentValues, functionReturnType: functionReturnType) }
	}

	/// Where set, the construction is this value (a `ValuePath.call`) in place of the call of `target`.
	var constructionValue: ConstructionValue? {
		get { sharingFields?.constructionValue }
		set { sharingFields = PlaceSharingFields(passedArguments: passedArguments, constructionValue: newValue, alternatives: alternatives, argumentValues: argumentValues, functionReturnType: functionReturnType) }
	}

	/// The optional closures the construction tries first, in order, before calling `target` or its construction value.
	var alternatives: [ConstructionAlternative] {
		get { sharingFields?.alternatives ?? [] }
		set { sharingFields = PlaceSharingFields(passedArguments: passedArguments, constructionValue: constructionValue, alternatives: newValue, argumentValues: argumentValues, functionReturnType: functionReturnType) }
	}

	/// The values of the construction's arguments that are no read, by the argument's position in `arguments`, whose read
	/// still names the parameter and its type: a member of a value, or a call of one, which the construction evaluates
	/// once, where the argument is passed.
	var argumentValues: [Int: ValuePath] {
		get { sharingFields?.argumentValues ?? [Int: ValuePath]() }
		set { sharingFields = PlaceSharingFields(passedArguments: passedArguments, constructionValue: constructionValue, alternatives: alternatives, argumentValues: newValue, functionReturnType: functionReturnType) }
	}

	/// Where set, the type the place's function returns in place of `concreteType`: its construction and every
	/// alternative are made this type inside the function, an erased place's erasure among them, so its calls read the
	/// value as it is.
	var functionReturnType: TypeDescription? {
		get { sharingFields?.functionReturnType }
		set { sharingFields = PlaceSharingFields(passedArguments: passedArguments, constructionValue: constructionValue, alternatives: alternatives, argumentValues: argumentValues, functionReturnType: newValue) }
	}
}

/// The fields of a `BuiltPlaceRecord`, held once however often the record is copied.
private final class BuiltPlaceRecordFields: Sendable {
	let property: Property
	let isErased: Bool
	let concreteType: TypeDescription
	let isExtension: Bool
	let target: ConstructionTarget
	let arguments: [PlaceRead]
	let forwardedProperties: [Property]
	let cycleParameters: [Property]
	let callCycleArguments: [PlaceRead]
	let functionName: String
	let isSendable: Bool
	let typesDeclaredEscaping: Set<TypeDescription>
	let lineEnd: String
	let hasFunction: Bool
	let children: [GeneratedCode]
	let node: PlanNode
	let sharingFields: PlaceSharingFields?
	let callFields: CallFields?
	let wrapperValueTriedFirst: String?
	let row: Int32?
	let labelsCallPassesNil: Set<String>
	let leadingLineBefore: String?

	init(property: Property, isErased: Bool, concreteType: TypeDescription, isExtension: Bool, target: ConstructionTarget, arguments: [PlaceRead], forwardedProperties: [Property], cycleParameters: [Property], callCycleArguments: [PlaceRead], functionName: String, isSendable: Bool, typesDeclaredEscaping: Set<TypeDescription>, lineEnd: String, hasFunction: Bool, children: [GeneratedCode], node: PlanNode, sharingFields: PlaceSharingFields?, callFields: CallFields?, wrapperValueTriedFirst: String?, row: Int32?, labelsCallPassesNil: Set<String>, leadingLineBefore: String?) {
		self.property = property
		self.isErased = isErased
		self.concreteType = concreteType
		self.isExtension = isExtension
		self.target = target
		self.arguments = arguments
		self.forwardedProperties = forwardedProperties
		self.cycleParameters = cycleParameters
		self.callCycleArguments = callCycleArguments
		self.functionName = functionName
		self.isSendable = isSendable
		self.typesDeclaredEscaping = typesDeclaredEscaping
		self.lineEnd = lineEnd
		self.hasFunction = hasFunction
		self.children = children
		self.node = node
		self.sharingFields = sharingFields
		self.callFields = callFields
		self.wrapperValueTriedFirst = wrapperValueTriedFirst
		self.row = row
		self.labelsCallPassesNil = labelsCallPassesNil
		self.leadingLineBefore = leadingLineBefore
	}
}

/// The box of `BuiltPlaceRecord.sharingFields`. It holds its values for as long as a record holds it.
final class PlaceSharingFields: Sendable {
	let passedArguments: [PassedArgument]
	let constructionValue: ConstructionValue?
	let alternatives: [ConstructionAlternative]
	let argumentValues: [Int: ValuePath]
	let functionReturnType: TypeDescription?

	init(passedArguments: [PassedArgument], constructionValue: ConstructionValue?, alternatives: [ConstructionAlternative], argumentValues: [Int: ValuePath], functionReturnType: TypeDescription?) {
		self.passedArguments = passedArguments
		self.constructionValue = constructionValue
		self.alternatives = alternatives
		self.argumentValues = argumentValues
		self.functionReturnType = functionReturnType
	}
}

/// The identity of one node of a root's plan (`BuiltPlaceRecord.node`), compared by identity.
final class PlanNode: Hashable, Sendable {
	static func == (lhs: PlanNode, rhs: PlanNode) -> Bool {
		lhs === rhs
	}

	func hash(into hasher: inout Hasher) {
		hasher.combine(ObjectIdentifier(self))
	}
}

/// A place that closes a cycle on the function the path key names `closedOnFunctionName`.
struct ClosingPlaceRecord: Sendable {
	/// The record's fields, in one box, so that a copy of the record retains the box only; a change of a field makes a new box.
	private var fields: ClosingPlaceRecordFields

	init(property: Property, isErased: Bool, isExtension: Bool, closedOnFunctionName: String, forwardedProperties: [Property], cycleArguments: [PlaceRead], passedArguments: [PassedArgument] = [], targetVariant: Int? = nil, rebindsLoopMember: Bool = false, callsFunctionDeclaredWhereItsPlaceIs: Bool = false, rebindsRenameAs: Property? = nil, wrapperValueTriedFirst: String? = nil) {
		fields = ClosingPlaceRecordFields(property: property, isErased: isErased, isExtension: isExtension, closedOnFunctionName: closedOnFunctionName, forwardedProperties: forwardedProperties, cycleArguments: cycleArguments, passedArguments: passedArguments, targetVariant: targetVariant, rebindsRenameAs: rebindsRenameAs, wrapperValueTriedFirst: wrapperValueTriedFirst)
		self.rebindsLoopMember = rebindsLoopMember
		self.callsFunctionDeclaredWhereItsPlaceIs = callsFunctionDeclaredWhereItsPlaceIs
	}

	var property: Property {
		fields.property
	}

	var isErased: Bool {
		fields.isErased
	}

	/// Whether the type the closed-on function builds is declared through an extension.
	var isExtension: Bool {
		fields.isExtension
	}

	var closedOnFunctionName: String {
		fields.closedOnFunctionName
	}

	/// The properties the place's wrapper forwards, sorted.
	var forwardedProperties: [Property] {
		fields.forwardedProperties
	}

	/// What the place passes the parameters of the function it calls.
	var cycleArguments: [PlaceRead] {
		get { fields.cycleArguments }
		set { fields = ClosingPlaceRecordFields(property: fields.property, isErased: fields.isErased, isExtension: fields.isExtension, closedOnFunctionName: fields.closedOnFunctionName, forwardedProperties: fields.forwardedProperties, cycleArguments: newValue, passedArguments: fields.passedArguments, targetVariant: fields.targetVariant, rebindsRenameAs: fields.rebindsRenameAs, wrapperValueTriedFirst: fields.wrapperValueTriedFirst) }
	}

	/// What the place hands the passed arguments of the function it calls (`BuiltPlaceRecord.passedArguments`), in order.
	/// Unlike a built place's, these and their count are part of the closer's structural key: the closer's call must match
	/// the function it closes on.
	var passedArguments: [PassedArgument] {
		get { fields.passedArguments }
		set { fields = ClosingPlaceRecordFields(property: fields.property, isErased: fields.isErased, isExtension: fields.isExtension, closedOnFunctionName: fields.closedOnFunctionName, forwardedProperties: fields.forwardedProperties, cycleArguments: fields.cycleArguments, passedArguments: newValue, targetVariant: fields.targetVariant, rebindsRenameAs: fields.rebindsRenameAs, wrapperValueTriedFirst: fields.wrapperValueTriedFirst) }
	}

	/// The variant of the per-type plan of the root's cycles the place calls, by its index among the variants the layout is
	/// handed, or `nil` where the place closes on the enclosing function `closedOnFunctionName` names. The layout names a
	/// variant's function, so a call of one is never resolved by name.
	var targetVariant: Int? {
		get { fields.targetVariant }
		set { fields = ClosingPlaceRecordFields(property: fields.property, isErased: fields.isErased, isExtension: fields.isExtension, closedOnFunctionName: fields.closedOnFunctionName, forwardedProperties: fields.forwardedProperties, cycleArguments: fields.cycleArguments, passedArguments: fields.passedArguments, targetVariant: newValue, rebindsRenameAs: fields.rebindsRenameAs, wrapperValueTriedFirst: fields.wrapperValueTriedFirst) }
	}

	/// Whether the place is a member of a loop of builders wrapped again inside a sibling's function
	/// (`ScopeGenerator.LoopRebinding`).
	var rebindsLoopMember: Bool
	/// Whether the place makes again a member of a loop of builders that its parent's body builds through the member's
	/// own function, declared where its place is, as a call of a seam is (`NodeRecords.init`'s loop members), never through
	/// a `_received` function: a `_received` function that holds the place stays where its statement is
	/// (`CallingFunction.isDeclaredWhereEveryFunctionIs`), in sight of that function.
	var callsFunctionDeclaredWhereItsPlaceIs: Bool
	/// Where the place rebinds a rename of the loop member `property` (`ScopeGenerator.LoopRebinding`), the rename's own
	/// property, which the place declares, with its type annotated, bound to the wrapper made again of the member's function;
	/// `nil` for every other place.
	var rebindsRenameAs: Property? {
		get { fields.rebindsRenameAs }
		set { fields = ClosingPlaceRecordFields(property: fields.property, isErased: fields.isErased, isExtension: fields.isExtension, closedOnFunctionName: fields.closedOnFunctionName, forwardedProperties: fields.forwardedProperties, cycleArguments: fields.cycleArguments, passedArguments: fields.passedArguments, targetVariant: fields.targetVariant, rebindsRenameAs: newValue, wrapperValueTriedFirst: fields.wrapperValueTriedFirst) }
	}

	/// The optional value the place's binding reads first, `if let <name> { <name> } else { <wrapper> }`: the member a
	/// public mock's caller passes for a loop member its root promotes, which every rebinding of the member reads, as the
	/// root's binding does (`BuiltPlaceRecord.wrapperValueTriedFirst`). `nil` for every other place.
	var wrapperValueTriedFirst: String? {
		get { fields.wrapperValueTriedFirst }
		set { fields = ClosingPlaceRecordFields(property: fields.property, isErased: fields.isErased, isExtension: fields.isExtension, closedOnFunctionName: fields.closedOnFunctionName, forwardedProperties: fields.forwardedProperties, cycleArguments: fields.cycleArguments, passedArguments: fields.passedArguments, targetVariant: fields.targetVariant, rebindsRenameAs: fields.rebindsRenameAs, wrapperValueTriedFirst: newValue) }
	}

	/// The property the place declares: the rename it rebinds, or else `property`.
	var boundProperty: Property {
		rebindsRenameAs ?? property
	}
}

/// The fields of a `ClosingPlaceRecord`, held once however often the record is copied.
private final class ClosingPlaceRecordFields: Sendable {
	let property: Property
	let isErased: Bool
	let isExtension: Bool
	let closedOnFunctionName: String
	let forwardedProperties: [Property]
	let cycleArguments: [PlaceRead]
	let passedArguments: [PassedArgument]
	let targetVariant: Int?
	let rebindsRenameAs: Property?
	let wrapperValueTriedFirst: String?

	init(property: Property, isErased: Bool, isExtension: Bool, closedOnFunctionName: String, forwardedProperties: [Property], cycleArguments: [PlaceRead], passedArguments: [PassedArgument], targetVariant: Int?, rebindsRenameAs: Property?, wrapperValueTriedFirst: String?) {
		self.property = property
		self.isErased = isErased
		self.isExtension = isExtension
		self.closedOnFunctionName = closedOnFunctionName
		self.forwardedProperties = forwardedProperties
		self.cycleArguments = cycleArguments
		self.passedArguments = passedArguments
		self.targetVariant = targetVariant
		self.rebindsRenameAs = rebindsRenameAs
		self.wrapperValueTriedFirst = wrapperValueTriedFirst
	}
}

extension ClosingPlaceRecord {
	/// The record of a call place of the per-type plan (`PlanStatement.call`): a call of the function of the variant at
	/// index `variant`, which builds `property`, handing each parameter the variant's `answers` give it (its cycle
	/// parameters, one per label its declaration reads from above, in the order of `labels`) what `arguments` answers
	/// where the call is made: the nearest declaration, the instance of a lazily instantiated one, or `nil` where nothing
	/// provides a label the variant takes optionally. A call answers a label as the variant does, but for one the variant
	/// takes optionally, which each call answers by its own declaration or `nil`.
	init(callingVariant variant: Int, property: Property, isErased: Bool, isExtension: Bool, forwardedProperties: [Property], labels: [String], answers: [Answer], arguments: [Answer]) {
		self.init(
			property: property,
			isErased: isErased,
			isExtension: isExtension,
			closedOnFunctionName: ScopeGenerator.functionName(toBuildPropertyNamed: property.label),
			forwardedProperties: forwardedProperties,
			cycleArguments: zip(labels, zip(answers, arguments)).compactMap { label, answerAndArgument in
				answerAndArgument.0.parameter(labeled: label).map { parameter in
					PlaceRead(argumentLabel: label, label: label, property: parameter, source: answerAndArgument.1.argumentSource(labeled: label))
				}
			},
		)
		targetVariant = variant
	}
}

/// A place written as text, as the path key writes it: a rename of a value, or another place whose code the engine copies
/// as written. Two such places are alike when their text, their property and their reads' labels are, and each read
/// resolves to an equal declaration.
struct AliasPlaceRecord: Sendable {
	/// The record's fields, in one box, so that a copy of the record retains the box only; a change of a field makes a new box.
	private var fields: AliasPlaceRecordFields

	init(property: Property, fulfillingProperty: Property?, text: String, reads: [PlaceRead]? = nil, otherBindings: [Property] = [], readsOnlyIfAvailable: Bool = false, bindsNil: Bool = false, textBoundToNil: String? = nil, textReadingDeclaredWrapper: String? = nil, textInsideSendableFunctions: String? = nil, textReadingNonOptionalWrapper: String? = nil, textReadingValue: String? = nil, textReadingOptionalValue: String? = nil, textReadingOptionalWrapper: String? = nil, calledFunctionNames: [String] = [], declaredFunctionNames: [String] = [], calledRootFunctionNames: [String] = [], listsEveryRootFunctionOfPlan: Bool = false, keptFunctionNames: [String] = [], call: InPlaceCall? = nil, function: CallingFunction? = nil, bindsNothing: Bool = false) {
		fields = AliasPlaceRecordFields(property: property, fulfillingProperty: fulfillingProperty, text: text, reads: reads, otherBindings: otherBindings, textBoundToNil: textBoundToNil, textReadingDeclaredWrapper: textReadingDeclaredWrapper, textInsideSendableFunctions: textInsideSendableFunctions, textReadingNonOptionalWrapper: textReadingNonOptionalWrapper, textReadingValue: textReadingValue, textReadingOptionalValue: textReadingOptionalValue, textReadingOptionalWrapper: textReadingOptionalWrapper, calledFunctionNames: calledFunctionNames, declaredFunctionNames: declaredFunctionNames, calledRootFunctionNames: calledRootFunctionNames, keptFunctionNames: keptFunctionNames, call: call, function: function)
		self.readsOnlyIfAvailable = readsOnlyIfAvailable
		self.bindsNil = bindsNil
		self.listsEveryRootFunctionOfPlan = listsEveryRootFunctionOfPlan
		self.bindsNothing = bindsNothing
	}

	var property: Property {
		fields.property
	}

	/// The property the rename reads, or `nil` where it is bound to `nil`.
	var fulfillingProperty: Property? {
		fields.fulfillingProperty
	}

	/// The place's code, its lines unindented.
	var text: String {
		fields.text
	}

	/// Every read the text makes, as the path key resolves it; `nil` where the emitter cannot list them, which keeps the
	/// place and the bodies enclosing it one per path, unless the place is a rename, whose one read is `fulfillingProperty`.
	var reads: [PlaceRead]? {
		get { fields.reads }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: newValue, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// The labels the text binds besides `property`, which code after it may read.
	var otherBindings: [Property] {
		get { fields.otherBindings }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: newValue, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// Whether the rename reads `fulfillingProperty` only if available where the path key binds it optionally, so the
	/// text takes `nil` and requires nothing of the function it is in: the path key takes that cycle parameter
	/// optionally. A rename only if available of a value the path holds non-optional is written for that value, and
	/// requires it.
	var readsOnlyIfAvailable: Bool
	/// Whether the place binds its label to `nil` and reads nothing, so a read that resolves to it reads `nil`, which the
	/// path key's look-up gives as no declaration (`TypeKeyLayout.normalized(_:)`): a mock's binding to `nil` of a
	/// receive a required receive pins (`NodeRecords.MockReceiveBoundAgain`).
	var bindsNil: Bool
	/// The text of a rename only if available, bound to `nil`, for a place where no declaration answers its fulfilling
	/// label, as 2.4.6 writes it there: the variant's one record binds the label for every call of its function, and a
	/// call that sees no declaration of it, as one made before the label is bound or outside the loop whose member
	/// declares it, finds none at its place (`OnlyIfAvailableAnswers`). The type key writes it only where its look-up
	/// finds no declaration (`TypeKeyLayout.spelledStatement(_:inClass:at:)`), which the path key's look-up confirms
	/// (`checkEveryRead`). `nil` for a rename with no fulfilling label, a required one, or one called as an autoclosure.
	var textBoundToNil: String? {
		get { fields.textBoundToNil }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: newValue, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// The text of a rename that reads a lazy wrapper's instance through the optional parameter of its function, which a call
	/// that sees no wrapper passes `nil` (`text`), for a place where the wrapper is a non-optional declaration, which has no
	/// optional to read through: a class the layout gives no such parameter, its look-up finding the wrapper itself
	/// (`TypeKeyLayout.spelledStatement(_:inClass:at:)`). `nil` for every other rename.
	var textReadingDeclaredWrapper: String? {
		get { fields.textReadingDeclaredWrapper }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: newValue, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// The text of a mock's property nothing fulfills, bound to `nil`, for a place in a `@Sendable` function, as the walk
	/// writes it there, while `text` binds `mock()`'s override of it elsewhere: one declaration can be built by bodies inside
	/// and outside `@Sendable` functions, and the override is not `Sendable`
	/// (`NodeRecords.mockUnavailableDependencyRecord(of:in:)`). The type key writes it where the class that holds the place is
	/// `@Sendable` (`TypeKeyLayout.spelledStatement(_:inClass:at:)`). `nil` for any other place.
	var textInsideSendableFunctions: String? {
		get { fields.textInsideSendableFunctions }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: newValue, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// The text of a rename that reads a lazy wrapper's instance through the optional parameter a function takes from its
	/// calls (`x?.instance ?? nil`), reading it from a non-optional wrapper (`x.instance`), for a place where the type key's
	/// look-up finds the label declared non-optional: a `@Sendable` copy of the function that only calls handing the wrapper
	/// reach takes it non-optional (`TypeKeyLayout.spelledStatement(_:inClass:at:)`). `nil` for any other rename.
	var textReadingNonOptionalWrapper: String? {
		get { fields.textReadingNonOptionalWrapper }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: newValue, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// The text of a rename whose `text` reads a lazy wrapper's instance, reading its fulfilling label as a value instead,
	/// for a place where the type key's look-up finds the label declared as a value: a cycle member's function that takes
	/// the label as a value, as it does where one call holds the wrapper and another the value
	/// (`TypeKeyLayout.parameterType(combining:)`), as 2.4.6 writes it there
	/// (`TypeKeyLayout.spelledStatement(_:inClass:at:)`). `nil` for any other rename.
	var textReadingValue: String? {
		get { fields.textReadingValue }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: newValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// `textReadingValue` for a place where the look-up finds the label declared as an optional value, where an erased
	/// rename maps the value (`(x as X?).map { … }`) and so spells it otherwise; `nil` where the two spell alike.
	var textReadingOptionalValue: String? {
		get { fields.textReadingOptionalValue }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: newValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// The text of a rename whose `text` reads a non-optional lazy wrapper's instance, reading it through the optional
	/// instead (`x?.instance`), for a place where the type key's look-up finds the wrapper declared optional: a cycle
	/// member's function that takes the wrapper optionally, as it does where a call passes `nil`
	/// (`TypeKeyLayout.spelledStatement(_:inClass:at:)`). `nil` for any other rename.
	var textReadingOptionalWrapper: String? {
		get { fields.textReadingOptionalWrapper }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: newValue, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// The names of the functions the text calls, compared as text: where sharing would name a callee apart, the engine
	/// rewrites the name in the text or keeps the place one per path, never assuming the name stays.
	var calledFunctionNames: [String] {
		get { fields.calledFunctionNames }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: newValue, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// The names of the functions the text declares in the body that holds it, which no function the engine declares in
	/// that body or around it takes. A call of one of them is not among `calledFunctionNames`.
	var declaredFunctionNames: [String] {
		get { fields.declaredFunctionNames }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: newValue, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// The names of the root functions the text calls (`RootFunctionRecord`), which the text does not declare: the root
	/// declares them, from the place's plan, and nothing renames them, so none is among `calledFunctionNames`.
	var calledRootFunctionNames: [String] {
		get { fields.calledRootFunctionNames }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: newValue, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: fields.function) }
	}

	/// Whether `calledRootFunctionNames` lists every root function the place's plan reaches, in the order a walk of the
	/// plan reaches them (`RootFunctionHoisting.names(in:)`), so that a walk of code holding the place takes
	/// the list rather than reading the plan again.
	var listsEveryRootFunctionOfPlan: Bool
	/// The names of the functions a seam call's text declares inside its builder function: the fills and dispatchers it
	/// keeps in place rather than leaving to the root, and the level functions a builder argument's closure declares
	/// (`LevelsWithoutScope`). The text calls them where it declares them, so nothing outside the text
	/// reads them, and none is among `declaredFunctionNames` or `calledFunctionNames`.
	var keptFunctionNames: [String] {
		get { fields.keptFunctionNames }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: newValue, call: fields.call, function: fields.function) }
	}

	/// The call the engine spells where the place is written, in place of `text`, which it equals; `nil` where the engine
	/// writes `text`.
	var call: InPlaceCall? {
		get { fields.call }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: newValue, function: fields.function) }
	}

	/// The function the place declares before its binding, which is among `declaredFunctionNames` and which the binding
	/// hands its wrapper: a body of its own whose value is a call of another function; `nil` where the place declares none
	/// the engine plans. Where it is set, `text` is the binding alone, which the engine writes after the function it
	/// spells.
	var function: CallingFunction? {
		get { fields.function }
		set { fields = AliasPlaceRecordFields(property: fields.property, fulfillingProperty: fields.fulfillingProperty, text: fields.text, reads: fields.reads, otherBindings: fields.otherBindings, textBoundToNil: fields.textBoundToNil, textReadingDeclaredWrapper: fields.textReadingDeclaredWrapper, textInsideSendableFunctions: fields.textInsideSendableFunctions, textReadingNonOptionalWrapper: fields.textReadingNonOptionalWrapper, textReadingValue: fields.textReadingValue, textReadingOptionalValue: fields.textReadingOptionalValue, textReadingOptionalWrapper: fields.textReadingOptionalWrapper, calledFunctionNames: fields.calledFunctionNames, declaredFunctionNames: fields.declaredFunctionNames, calledRootFunctionNames: fields.calledRootFunctionNames, keptFunctionNames: fields.keptFunctionNames, call: fields.call, function: newValue) }
	}

	/// Whether the place declares its function and binds no wrapper around it: no statement after it reads the wrapper,
	/// and a call elsewhere calls the function (`NodeRecords`' mock place of a loop member that takes its level's
	/// overrides).
	var bindsNothing: Bool
}

/// The fields of a `AliasPlaceRecord`, held once however often the record is copied.
private final class AliasPlaceRecordFields: Sendable {
	let property: Property
	let fulfillingProperty: Property?
	let text: String
	let reads: [PlaceRead]?
	let otherBindings: [Property]
	let textBoundToNil: String?
	let textReadingDeclaredWrapper: String?
	let textInsideSendableFunctions: String?
	let textReadingNonOptionalWrapper: String?
	let textReadingValue: String?
	let textReadingOptionalValue: String?
	let textReadingOptionalWrapper: String?
	let calledFunctionNames: [String]
	let declaredFunctionNames: [String]
	let calledRootFunctionNames: [String]
	let keptFunctionNames: [String]
	let call: InPlaceCall?
	let function: CallingFunction?

	init(property: Property, fulfillingProperty: Property?, text: String, reads: [PlaceRead]?, otherBindings: [Property], textBoundToNil: String?, textReadingDeclaredWrapper: String?, textInsideSendableFunctions: String?, textReadingNonOptionalWrapper: String?, textReadingValue: String?, textReadingOptionalValue: String?, textReadingOptionalWrapper: String?, calledFunctionNames: [String], declaredFunctionNames: [String], calledRootFunctionNames: [String], keptFunctionNames: [String], call: InPlaceCall?, function: CallingFunction?) {
		self.property = property
		self.fulfillingProperty = fulfillingProperty
		self.text = text
		self.reads = reads
		self.otherBindings = otherBindings
		self.textBoundToNil = textBoundToNil
		self.textReadingDeclaredWrapper = textReadingDeclaredWrapper
		self.textInsideSendableFunctions = textInsideSendableFunctions
		self.textReadingNonOptionalWrapper = textReadingNonOptionalWrapper
		self.textReadingValue = textReadingValue
		self.textReadingOptionalValue = textReadingOptionalValue
		self.textReadingOptionalWrapper = textReadingOptionalWrapper
		self.calledFunctionNames = calledFunctionNames
		self.declaredFunctionNames = declaredFunctionNames
		self.calledRootFunctionNames = calledRootFunctionNames
		self.keptFunctionNames = keptFunctionNames
		self.call = call
		self.function = function
	}
}

/// A function whose body is a call of another function (`AliasPlaceRecord.function`):
/// `func <name>(<parameters>) -> <returnType> { <call> }`. A reference, as `InPlaceCall` is, so
/// that an alias place that holds none stays as small as it was.
final class CallingFunction: Sendable {
	let name: String
	let isSendable: Bool
	/// The values the function takes, which a wrapper forwards, sorted.
	let parameters: [Property]
	let typesDeclaredEscaping: Set<TypeDescription>
	let returnType: TypeDescription
	/// The statements before the call: each a member of the function's loop of builders made again, a call of that
	/// member's own `_received` function, which the call's cycle arguments read in place of the declarations around the
	/// function.
	let rebindings: [ClosingPlaceRecord]
	/// The call the body returns: a closing place on the function it calls, whose cycle arguments read the declarations
	/// around the function.
	let returnedCall: ClosingPlaceRecord
	/// Whether the wrapper the place binds around the function erases what it returns, which the engine spells after
	/// the function (`TypeKeyBody.spelledBinding(ofFunctionOf:)`): the place's text is empty.
	let bindingIsErased: Bool
	/// What a mock's place hands the member's function beside what the wrapper forwards (the places entered, a level's
	/// overrides), and what it hands each mate its rebindings make again, named apart
	/// (`NodeRecords.receivedFunctionParameterName(of:rebinding:)`): the function takes them as parameters of its own,
	/// after `parameters`, and is declared where every other function is (`TypeKeyLayout.isHoistedCallingFunctionClass`).
	/// The binding passes each its value, read where the place is, and a mate's rebinding what its own function holds.
	let bindingArguments: [PassedArgument]

	/// Whether the function is declared where every other function is (`TypeKeyLayout.isHoistedCallingFunctionClass`): it
	/// takes what its binding hands it as parameters (`bindingArguments`), or reads nothing of the body its statement is
	/// in, each value its rebindings and its returned call read being a mate an earlier rebinding makes again.
	/// Declared there, the function is found by every function that calls it by name: a mate's function the type key
	/// declares beside the body's own, at a level that holds no place of the member (`rebindingCalls(of:)`).
	var isDeclaredWhereEveryFunctionIs: Bool {
		guard bindingArguments.isEmpty else { return true }
		guard !rebindings.contains(where: \.callsFunctionDeclaredWhereItsPlaceIs) else { return false }
		var reboundLabels = Set<String>()
		for rebinding in rebindings {
			guard rebinding.cycleArguments.allSatisfy({ Self.readsNothingOfTheBody($0, reboundLabels: reboundLabels) }) else { return false }
			reboundLabels.insert(rebinding.property.label)
		}
		return returnedCall.cycleArguments.allSatisfy { Self.readsNothingOfTheBody($0, reboundLabels: reboundLabels) }
	}

	/// Whether `read` is of a mate an earlier rebinding makes again. A read of anything else, `nil` too, keeps the function
	/// where its statement is, as every such function was declared before.
	private static func readsNothingOfTheBody(_ read: PlaceRead, reboundLabels: Set<String>) -> Bool {
		guard case let .binding(label) = read.source else { return false }
		return reboundLabels.contains(label)
	}

	/// The parameters the function takes of `bindingArguments`.
	var passedParameters: [Property] {
		bindingArguments.map { Property(label: $0.parameterName, typeDescription: $0.type) }
	}

	init(name: String, isSendable: Bool, parameters: [Property], typesDeclaredEscaping: Set<TypeDescription>, returnType: TypeDescription, rebindings: [ClosingPlaceRecord], returnedCall: ClosingPlaceRecord, bindingIsErased: Bool, bindingArguments: [PassedArgument] = []) {
		self.name = name
		self.isSendable = isSendable
		self.parameters = parameters
		self.typesDeclaredEscaping = typesDeclaredEscaping
		self.returnType = returnType
		self.rebindings = rebindings
		self.returnedCall = returnedCall
		self.bindingIsErased = bindingIsErased
		self.bindingArguments = bindingArguments
	}
}

/// A call written where its place is, in the body that holds it: its builder function, which declares the statements of
/// its body and returns its construction, then the binding of the function's result. The function stays in that body,
/// so it reads what it captures there by its label. A reference, as `CallFields` is, so that an alias place that holds
/// none, every other, stays as small as it was: each `PlaceRecord` is as large as its largest case.
final class InPlaceCall: Sendable {
	/// The construction and the function: its name, `@Sendable` mark, escaping types, leading statement and line end.
	let record: BuiltPlaceRecord
	/// The statements of the function's body before its leading statement, and after it, as the tree writes them.
	let statementsBeforeLeadingStatement: [GeneratedCode]
	let statementsAfterLeadingStatement: [GeneratedCode]

	init(record: BuiltPlaceRecord, statementsBeforeLeadingStatement: [GeneratedCode], statementsAfterLeadingStatement: [GeneratedCode]) {
		self.record = record
		self.statementsBeforeLeadingStatement = statementsBeforeLeadingStatement
		self.statementsAfterLeadingStatement = statementsAfterLeadingStatement
	}
}

/// A value reached from a declaration by members and calls: what a passed argument, an alternative or a construction
/// reads. A value rooted at a root declaration that stays outside `@Sendable` functions stays outside them too.
indirect enum ValuePath: Hashable, Sendable {
	/// A declaration at the root's top (`RootDeclarationRecord`), which a function that reads it captures.
	case rootDeclaration(String)
	/// An ordinary read of the body that holds the value: a statement, a forwarded property, or a parameter, as the path key
	/// reads it.
	case read(PlaceRead)
	/// A passed argument of the enclosing function, by its parameter's name, which the function is handed on every call.
	case passedArgument(String)
	/// The member `name` of a value (`member(_:of:)`).
	case memberRead(String, of: ValuePathBase)
	/// A call of the member `name` of a value, spelled `<value>.<name>(<argumentsWrapper>(<label>: <source>, …))`, or
	/// `<value>.<name>(<label>: <source>, …)` where `argumentsWrapper` is `nil`: each argument a read the engine checks.
	case call(String, of: ValuePath, arguments: [PlaceRead], argumentsWrapper: TypeDescription?)
	/// A call of the implicit member `name` of the type the value is passed as, spelled `.<name>(<label>: <source>, …)`:
	/// each argument a read the engine checks.
	case implicitMemberCall(String, arguments: [PlaceRead])
	/// A new value of a type made by its initializer that takes no argument, spelled `<type>()`: it reads no declaration,
	/// so it is a value of every call alike, and keyed as itself.
	case emptyInitialization(TypeDescription)
	/// Values, text and functions spelled one after another, as an argument written as an expression the engine does not
	/// otherwise model: each value a read the engine checks, each text as written, and each function one a statement
	/// before the value's in the same body declares (`ValueSegment.declaredFunction`).
	case spliced([ValueSegment])
}

extension ValuePath {
	/// The member `name` of `base`.
	static func member(_ name: String, of base: ValuePath) -> ValuePath {
		.memberRead(name, of: ValuePathBase(base))
	}

	/// The overrides the body that builds a record's node hands its children, before the body is known: a record reads
	/// its own configuration as a member of it, so that its text is the same under every body that places it. The body
	/// that places the record resolves it (`resolvingHandedToChildrenByPlacingBody(to:)`) before any of it is spelled, and
	/// no path the writer is handed holds it. It is a root declaration under a name no body declares
	/// (`ReservedName.handedToChildrenByPlacingBody`), so every read of a path treats it as one, and a path that still
	/// held it would spell a name the generated code does not declare, which its compile checks reject.
	static let handedToChildrenByPlacingBody = ValuePath.rootDeclaration(ReservedName.handedToChildrenByPlacingBody)

	/// A call of the member `name` of `value` that hands it `handed`, spelled
	/// `<value>.<name>(<slot>, <handed>, <flag>: true, …)`: the slot's number first where `slot` is set, and `true`
	/// under each label of `flags` last. It is the two values spliced with the text between them, so it reads what they
	/// read, and where neither reads a declaration it is the same text wherever its function is called.
	static func callHanding(_ name: String, of value: ValuePath, slot: Int?, value handed: ValuePath, flags: [String]) -> ValuePath {
		var opening = ".\(name)("
		if let slot {
			opening += "\(slot), "
		}
		var closing = ""
		for flag in flags {
			closing += ", \(flag.spelledAsArgumentLabel): true"
		}
		closing += ")"
		return .spliced([.value(value), .text(opening), .value(handed), .text(closing)])
	}

	/// One of two values by a flag of a third, spelled `<value>.<flag> ? <whenSet> : <otherwise>`: the three values
	/// spliced with the text between them, so it reads what they read.
	static func choice(byMember flag: String, of value: ValuePath, whenSet: ValuePath, otherwise: ValuePath) -> ValuePath {
		.spliced([.value(.member(flag, of: value)), .text(" ? "), .value(whenSet), .text(" : "), .value(otherwise)])
	}
}

/// The value a member of a value path is read from. A mock's override of a node reads a member of its parent's, so a
/// path is as deep as the mock's tree, and an indirect case would release each level from within the release of the one
/// above it, which a concurrency thread's stack cannot hold for a tree thousands of types deep: the base holds its value in
/// a `DeferredReleaseSlot`, which releases one level at a time.
final class ValuePathBase: Hashable, Sendable {
	init(_ value: ValuePath) {
		slot = DeferredReleaseSlot([value])
	}

	/// The value the member is read from.
	var value: ValuePath {
		// The slot holds the one value `init` stores until the base is released.
		slot.value[0]
	}

	static func == (lhs: ValuePathBase, rhs: ValuePathBase) -> Bool {
		lhs === rhs || lhs.value == rhs.value
	}

	func hash(into hasher: inout Hasher) {
		hasher.combine(value)
	}

	private let slot: DeferredReleaseSlot<[ValuePath]>
}

/// A segment of a spliced value (`ValuePath.spliced`).
enum ValueSegment: Hashable, Sendable {
	/// Text spelled as written, which reads no declaration.
	case text(String)
	/// A value, spelled and checked as any value path is.
	case value(ValuePath)
	/// The name of a function an earlier statement of the body that holds the reading statement declares
	/// (`AliasPlaceRecord.declaredFunctionNames`). A name no such statement declares keeps the root one per path: a
	/// function declared in another body is never in scope where the engine declares the reading statement's function.
	case declaredFunction(String)
}

/// A value a call hands the function it calls on every call, which the function never captures: places that share one
/// function can each be handed another value. A call spells it from the values it reads itself (`ValuePath`), so it is a
/// read of every call site that the engine checks as it checks a `PlaceRead`, and part of a built place's structural key
/// only through its parameter's name and type.
struct PassedArgument: Hashable, Sendable {
	/// The parameter's name in the called function.
	let parameterName: String
	/// The parameter's type.
	let type: TypeDescription
	/// The value the call hands it.
	let value: ValuePath
	/// Whether the value cannot cross into a `@Sendable` function: a call made inside one cannot hand it on, so no
	/// function sharing moves such a call into one.
	let staysOutsideSendableFunctions: Bool
}

/// A construction that is a value other than a call of the built type: `value`, wrapped in `resultWrapper` where set.
struct ConstructionValue: Hashable, Sendable {
	let value: ValuePath
	/// The type the value is wrapped in, where it differs from the place's; `nil` where it is the place's value.
	let resultWrapper: TypeDescription?
}

/// A piece of an argument a closure is called with (`ConstructionAlternative.argumentsMadeOfOtherArguments`).
enum CalledArgumentPiece: Hashable, Sendable {
	case text(String)
	/// The value the closure is called with at this position.
	case argument(at: Int)
}

/// An optional closure a construction tries before its call: `if let <bindingName> = <closure>, <each absent> == nil {
/// <closure's result> } else <the next alternative, or the call>`.
struct ConstructionAlternative: Sendable {
	/// The closure.
	let closure: ValuePath
	/// The name the closure is bound to where it is optional; `nil` where it is not, and is used as read.
	let bindingName: String?
	/// Values that must be `nil` for the closure to be used: a builder a public mock's caller hands a place built inline is
	/// used only where the place's own override is not set (`NodeRecords.readingInlinePlaceBuilder(_:of:variant:in:)`).
	let requiresAbsent: [ValuePath]
	/// How the closure gives the place's value.
	let use: Use
	/// The type the closure's result is wrapped in, as the call's result is erased; `nil` where it returns the value.
	let resultWrapper: TypeDescription?
	/// The positions of the construction's arguments the closure is called with as the place reads them, where it is
	/// called with the construction's arguments, though the record replaces their values for the construction
	/// (`BuiltPlaceRecord.argumentValues`): a value the construction wraps before passing it on, which the closure takes
	/// as it is.
	var positionsCalledWithArgumentAsRead = Set<Int>()
	/// The arguments the closure is called with in place of the construction's, by position, where it is called with the
	/// construction's arguments: each made of text and of the values the closure is called with at other positions, such as
	/// a function over a function the place declares, which the construction is passed a struct of.
	var argumentsMadeOfOtherArguments = [Int: [CalledArgumentPiece]]()
	/// Whether the closure is tried before the place's body builds anything, where the alternative is the construction's
	/// first: a builder a public mock's caller hands a place built inline replaces the place whole, so a function that
	/// builds the place returns the builder's value before it builds the place's children, as the mock's caller tries the
	/// builder where it makes the place's instantiator (`NodeRecords.readingInlinePlaceBuilder(_:of:variant:in:)`).
	var isTriedBeforeChildren = false

	enum Use: Hashable, Sendable {
		/// Called with the values of the construction's arguments, by position.
		case calledWithConstructionArguments
		/// Called with no arguments.
		case calledWithNoArguments
		/// Called with the values of the construction's arguments at these positions alone, in this order.
		case calledWithArguments(at: [Int])
		/// Called with one tuple of the values of the construction's arguments at these positions, in this order, each
		/// labeled as its argument: a builder of a wrapper whose built type forwards more than one value takes them as one
		/// tuple, its `ForwardedProperties`.
		case calledWithTupleOfArguments(at: [Int])
		/// The value itself, once it is bound: `if let <bindingName> { <bindingName> }`.
		case boundValue
		/// Handed to the place's wrapper of this type, which calls it with what it forwards.
		case wrapped(in: TypeDescription)
		/// No closure: the closure is a flag, and where it is set the place is the construction itself, called with only
		/// the arguments at these positions, which leaves the others to their defaults.
		case constructionWhenSet(keepingArgumentsAt: [Int])
	}
}

/// A value a root binds at its top that is no place. The engine reads it as a declaration of the root, which every
/// function that reads it captures; it never moves.
struct RootDeclarationRecord: Sendable {
	let property: Property
	/// The name the root binds it as: its label, or a name apart from it.
	let bindingName: String
	/// Whether the value cannot cross into a `@Sendable` function.
	let staysOutsideSendableFunctions: Bool
	/// The statement, its lines unindented.
	let text: String
}

extension Answer {
	/// The parameter a variant's function takes for `label` under this answer: none where nothing above the call provides
	/// the label or the declaration is still being built, since the body is built with `nil` for it; else the
	/// declaration, in its own type. A lazily instantiated declaration whose instance the body reads is taken as the
	/// wrapper, so the instance is created where it is first read and never at the call.
	func parameter(labeled label: String) -> Property? {
		switch self {
		case .none,
		     .declared(_, isBeingBuilt: true):
			nil
		case let .declared(declaration, isBeingBuilt: false),
		     let .declaredMadeAgainAtCall(declaration),
		     let .instance(of: declaration):
			Property(label: label, typeDescription: declaration.typeDescription)
		}
	}

	/// What a call passes for `label` under this answer, to a parameter: the nearest declaration of the label where the
	/// call is made, a wrapper whose instance the body reads included, or `nil` where nothing provides a label the
	/// function takes optionally. The one place a call's argument form is decided.
	///
	/// A deliberate gap while nothing emits from the plan: a member of a loop of builders made again at the call
	/// (`declaredMadeAgainAtCall`) is spelled as its binding here, which the call would read before its declaration.
	/// The layout of a loop member's call owes that wrapper before the plan's code is generated for such a loop.
	func argumentSource(labeled label: String) -> ArgumentSource {
		switch self {
		case .none:
			.nil
		case .declared,
		     .declaredMadeAgainAtCall,
		     .instance:
			.binding(label: label)
		}
	}
}
