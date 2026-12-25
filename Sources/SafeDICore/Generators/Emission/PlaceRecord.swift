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

}

/// A place that builds `property`.
struct BuiltPlaceRecord: Sendable {
	/// The record's fields but the Bool flags it changes and `arguments`, in one box, so that a copy of the record retains the box and that
	/// array; `arguments` stays stored because loops change it one element at a time. A change of a boxed field makes a new box
	/// (`changeFields`).
	private var storage: BuiltPlaceRecordStorage

	/// The construction's arguments, in the initializer's order.
	var arguments: [PlaceRead]

	/// The place's code as one node of the plan: made once each time a generator writes its code for a context, and
	/// shared by every place that reads that code from the generator's cache.
	var node: PlanNode {
		get { storage.fields.node }
		set { changeFields { $0.node = newValue } }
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

	/// Whether the place leaves its target's leading line out, since the place before it writes the line
	/// (`leadingLineBefore`).
	var omitsTargetLeadingLine: Bool

	/// Changes the record's boxed fields through one copy of them, in a frame of its own (generator-design.md, "Working
	/// state is a class of lets"): an inlined setter would otherwise hold a copy of every field in its caller's frame.
	@inline(never)
	private mutating func changeFields(_ change: (inout BuiltPlaceRecordFields) -> Void) {
		var fields = storage.fields
		change(&fields)
		storage = BuiltPlaceRecordStorage(fields)
	}
}

/// The fields of a `BuiltPlaceRecord` that its box holds: every field but the Bool flags it changes and `arguments`.
private struct BuiltPlaceRecordFields: Sendable {
	var property: Property
	var isErased: Bool
	var concreteType: TypeDescription
	var isExtension: Bool
	var target: ConstructionTarget
	var forwardedProperties: [Property]
	var cycleParameters: [Property]
	var callCycleArguments: [PlaceRead]
	var functionName: String
	var isSendable: Bool
	var typesDeclaredEscaping: Set<TypeDescription>
	var lineEnd: String
	var hasFunction: Bool
	var children: [GeneratedCode]
	var node: PlanNode
	var sharingFields: PlaceSharingFields?
	var callFields: CallFields?
	var wrapperValueTriedFirst: String?
	var row: Int32?
	var labelsCallPassesNil: Set<String>
	var leadingLineBefore: String?
}

/// The box of a `BuiltPlaceRecord`'s fields, held once however often the record is copied.
private final class BuiltPlaceRecordStorage: Sendable {
	let fields: BuiltPlaceRecordFields

	init(_ fields: BuiltPlaceRecordFields) {
		self.fields = fields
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
	/// The record's fields but the Bool flags it changes and `passedArguments`, in one box, so that a copy of the record retains the box and that
	/// array; `passedArguments` stays stored because loops change it one element at a time. A change of a boxed field makes a new box
	/// (`changeFields`).
	private var storage: ClosingPlaceRecordStorage

	/// What the place hands the passed arguments of the function it calls (`BuiltPlaceRecord.passedArguments`), in order.
	/// Unlike a built place's, these and their count are part of the closer's structural key: the closer's call must match
	/// the function it closes on.
	var passedArguments: [PassedArgument]

	/// Whether the place is a member of a loop of builders wrapped again inside a sibling's function
	/// (`ScopeGenerator.LoopRebinding`).
	var rebindsLoopMember: Bool
	/// Whether the place makes again a member of a loop of builders that its parent's body builds through the member's
	/// own function, declared where its place is, as a call of a seam is (`NodeRecords.init`'s loop members), never through
	/// a `_received` function: a `_received` function that holds the place stays where its statement is
	/// (`CallingFunction.isDeclaredWhereEveryFunctionIs`), in sight of that function.
	var callsFunctionDeclaredWhereItsPlaceIs: Bool

}

/// The fields of a `ClosingPlaceRecord` that its box holds: every field but the Bool flags it changes and `passedArguments`.
private struct ClosingPlaceRecordFields: Sendable {
	var property: Property
	var isErased: Bool
	var isExtension: Bool
	var closedOnFunctionName: String
	var forwardedProperties: [Property]
	var cycleArguments: [PlaceRead]
	var targetVariant: Int?
	var rebindsRenameAs: Property?
	var wrapperValueTriedFirst: String?
	var reentryUse: ReentryUse?
}

/// The box of a `ClosingPlaceRecord`'s fields, held once however often the record is copied.
private final class ClosingPlaceRecordStorage: Sendable {
	let fields: ClosingPlaceRecordFields

	init(_ fields: ClosingPlaceRecordFields) {
		self.fields = fields
	}
}

/// A place written as text, as the path key writes it: a rename of a value, or another place whose code the engine copies
/// as written. Two such places are alike when their text, their property and their reads' labels are, and each read
/// resolves to an equal declaration.
struct AliasPlaceRecord: Sendable {
	/// The record's fields but the Bool flags it changes and `otherBindings`, in one box, so that a copy of the record retains the box and that
	/// array; `otherBindings` stays stored because loops change it one element at a time. A change of a boxed field makes a new box
	/// (`changeFields`).
	private var storage: AliasPlaceRecordStorage

	/// The labels the text binds besides `property`, which code after it may read.
	var otherBindings: [Property]

	/// Whether the rename reads `fulfillingProperty` only if available where the path key binds it optionally, so the
	/// text takes `nil` and requires nothing of the function it is in: the path key takes that cycle parameter
	/// optionally. A rename only if available of a value the path holds non-optional is written for that value, and
	/// requires it.
	var readsOnlyIfAvailable: Bool
	/// Whether the place binds its label to `nil` and reads nothing, so a read that resolves to it reads `nil`, which the
	/// path key's look-up gives as no declaration (`TypeKeyLayout.normalized(_:)`): a mock's binding to `nil` of a
	/// receive a required receive pins (`NodeRecords.MockReceiveBoundAgain`).
	var bindsNil: Bool

	/// Whether `calledRootFunctionNames` lists every root function the place's plan reaches, in the order a walk of the
	/// plan reaches them (`RootFunctionHoisting.names(in:)`), so that a walk of code holding the place takes
	/// the list rather than reading the plan again.
	var listsEveryRootFunctionOfPlan: Bool

	/// Whether the place declares its function and binds no wrapper around it: no statement after it reads the wrapper,
	/// and a call elsewhere calls the function (`NodeRecords`' mock place of a loop member that takes its level's
	/// overrides).
	var bindsNothing: Bool

}

/// The fields of an `AliasPlaceRecord` that its box holds: every field but the Bool flags it changes and `otherBindings`.
private struct AliasPlaceRecordFields: Sendable {
	var property: Property
	var fulfillingProperty: Property?
	var text: String
	var reads: [PlaceRead]?
	var textBoundToNil: String?
	var textReadingDeclaredWrapper: String?
	var textInsideSendableFunctions: String?
	var textReadingNonOptionalWrapper: String?
	var textReadingValue: String?
	var textReadingOptionalValue: String?
	var textReadingOptionalWrapper: String?
	var loopFunctionValue: LoopFunctionValue?
	var reentryHeld: ReentryUse.Reentry?
	var calledFunctionNames: [String]
	var declaredFunctionNames: [String]
	var calledRootFunctionNames: [String]
	var call: InPlaceCall?
	var function: CallingFunction?
}

/// The box of a `AliasPlaceRecord`'s fields, held once however often the record is copied.
private final class AliasPlaceRecordStorage: Sendable {
	let fields: AliasPlaceRecordFields

	init(_ fields: AliasPlaceRecordFields) {
		self.fields = fields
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
	/// The dispatchers the construction calls by name, where the call is one a fill's tree builds again
	/// (`NodeRecords.inPlaceCallRecords`): a fill's shared body that holds it calls them too.
	let calledDispatcherNames: [String]

	init(record: BuiltPlaceRecord, statementsBeforeLeadingStatement: [GeneratedCode], statementsAfterLeadingStatement: [GeneratedCode], calledDispatcherNames: [String] = []) {
		self.record = record
		self.statementsBeforeLeadingStatement = statementsBeforeLeadingStatement
		self.statementsAfterLeadingStatement = statementsAfterLeadingStatement
		self.calledDispatcherNames = calledDispatcherNames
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
	/// The members `names` of a value read one after another, the member read of the value first (`member(_:of:)`). The
	/// value is never itself a member read and `names` is never empty: a mock's override of a node reads a member of its
	/// parent's, so a chain of member reads is as deep as the mock's tree, and held flat it is compared, hashed, walked and
	/// released in a loop, where a member read of a member read recursed once per member.
	case memberRead([String], of: ValuePath)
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
	/// Whether the closure answers with nothing the place's body builds: a builder a public mock's caller hands a wrapper
	/// place built inline is called with what the wrapper forwards alone
	/// (`NodeRecords.readingInlinePlaceBuilder(_:of:variant:in:)`), so the place's function tries it before its body builds
	/// the place's children, and builds none where it answers, as 2.4.5 decides at the place's wrapper
	/// (`TypeKeyLayout.spelledEarlyReturns(of:argumentValues:argumentValuesAsRead:erasingKeptCallTo:inClass:before:)`).
	var answersBeforeBody = false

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

