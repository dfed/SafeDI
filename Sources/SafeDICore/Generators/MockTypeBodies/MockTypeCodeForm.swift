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

/// A mock root's form of its types' functions: each takes the configuration that overrides how its type is built, or the
/// one closure that does, and constructs the type with it where it is given.
///
/// Beside what `RootReads` has it capture, a function captures nothing of the mock's but the value with no place entered.
struct MockTypeCodeForm: TypeCodeForm {
	init(of types: MockTypeBodies, publicMock: PublicMockRootNames?, builders: [MockFilledCallBuilder.Family: MockFilledCallBuilder] = [:], namesBoundBeforeTypes: Set<String> = [], bodiesWithoutOverrides: Set<Int>? = nil, hiddenValues: MockValuesHiddenInLoops = .init(), callsSharingCreation: Set<TypeCodeCall>) {
		self.types = types
		self.callsSharingCreation = callsSharingCreation
		self.hiddenValues = hiddenValues
		self.bodiesWithoutOverrides = bodiesWithoutOverrides
		self.publicMock = publicMock
		self.builders = builders
		self.namesBoundBeforeTypes = namesBoundBeforeTypes
	}

	let types: MockTypeBodies
	/// The names `mock()` binds its builders and closures under before the functions of the types, which take none of them.
	let namesBoundBeforeTypes: Set<String>
	/// The calls that create a lazy value that a `Sendable` builder reads too (`RootReads.itemsSharingCreation`).
	let callsSharingCreation: Set<TypeCodeCall>
	/// Where the mock hides the values its loops keep. A function that mocks share is in no loop.
	let hiddenValues: MockValuesHiddenInLoops
	/// The bodies whose functions construct their type, and those they build in place, without asking for a closure instead of
	/// an initializer, since no override arrives there (`MockTypePlaces.bodiesWithoutOverrides(ofMockWriting:in:)`).
	let bodiesWithoutOverrides: Set<Int>?
	/// What the root of a public mock names; `nil` for an internal mock and for a function that mocks share.
	let publicMock: PublicMockRootNames?
	/// The builders `mock()` takes for the places that its calls of other modules' public mocks fill.
	let builders: [MockFilledCallBuilder.Family: MockFilledCallBuilder]

	var mockForm: MockTypeCodeForm? {
		self
	}

	/// The values with no place entered, which `mock()` declares, and the types of the places entered, which it spells. The
	/// closures of the values it takes, which differ from mock to mock, `RootCode` reserves beside them.
	var namesAroundFunctions: [Set<String>] {
		[Self.namesOfPlacesEntered, types.inlinePlaces.flagNames, namesOfForwardedValues]
	}

	/// What a public mock’s builder is called with where it asks at each call whether a test set the override
	/// (`boundOnceEvaluated(_:unlessPassed:for:at:wrappedIn:)`): its closure calls a type’s function with those values (“cannot call value of non-function type”, Swift 6.2).
	private var namesOfForwardedValues: Set<String> {
		publicMock == nil || types.configurations.tellingWhetherSet.publicTypeNamesEvaluated.isEmpty ? [] : [ReservedName.mockForwardedValuesName]
	}

	private static let namesOfPlacesEntered = Set([MockEnteredPlacesDeclarationForm.plain, .sendableBesidePlain].flatMap { [$0.noneEnteredName, $0.enteredTypeName] })

	/// A mock’s plain levels hold builders a test passes. Swift 6.2 takes what a level’s member returns for a value nothing else
	/// holds, so an `actor` whose wrapper captured such a level could call the test’s builder while the test uses what the
	/// builder captures. Inside the wrapper’s closure the read has Swift refuse the mock (“sending 'againBuilder' risks
	/// causing data races”), as it refuses 2.4.6’s.
	var readsPlainLevelsBeforeWrappersOfActorsInLoops: Bool {
		false
	}

	var constructsTypeOfRoot: Bool {
		publicMock != nil
	}

	var bodies: [TypeBody] {
		types.module.bodies
	}

	func parameters(ofBody index: Int) -> [Property] {
		overrideParameters(ofBody: index) + types.inlinePlaces.flags(ofBody: index).map { Property(label: $0, typeDescription: .simple(name: "Bool", generics: [])) }
	}

	private func overrideParameters(ofBody index: Int) -> [Property] {
		let body = bodies[index]
		let instantiable = body.scope.instantiable
		if types.places.takesPlaces[index] {
			return [Property(label: ReservedName.mockEnteredPlacesParameterName, typeDescription: .simple(name: types.places.form(ofBody: index).enteredTypeName, generics: [types.places.takesPlacesAlone[index] ? .void(.tuple) : configurationType(of: instantiable)]))]
		}
		switch body.mockConstruction.override {
		case .none:
			return []
		case .configuration:
			return [Property(label: ReservedName.mockOverridesParameterName, typeDescription: configurationType(of: instantiable))]
		case .overridesOfCalledMock:
			return [Property(label: ReservedName.mockOverridesParameterName, typeDescription: body.typeOfCalledMockOverrides)]
		case .closure, .closureInPlaceOfCall:
			return [Property(label: ReservedName.configurationBuilderPropertyName, typeDescription: .unknown(text: overrideType(ofBody: index)))]
		}
	}

	/// The type of the closure that the function of the body of the index `index` takes in place of a configuration.
	///
	/// The function only calls the closure, so it takes a `@Sendable` one as any other: Swift 6.2 warns “converting
	/// non-Sendable function value to '@Sendable () -> …' may introduce data races” where the parameter spells `@Sendable` and
	/// a `@Sendable` closure hands it a local, in the Swift 5 language mode with main actor isolation by default.
	private func overrideType(ofBody index: Int) -> String {
		let body = bodies[index]
		guard body.mockConstruction.override != .closureInPlaceOfCall else { return "(\(body.closureInPlaceOfCall))?" }
		let closure = MockLowering.BuilderParameters(of: body.scope.instantiable, usesMockInitializer: body.usesHandWrittenMock)
			.closureType(returning: (body.mockConstruction.builtAs ?? body.scope.instantiable.concreteInstantiable).asSource)
		return "(\(closure))?"
	}

	func arguments(of call: TypeCodeCall) -> [TypeConstruction.Argument] {
		overrideArguments(of: call) + types.inlinePlaces.flags(at: call, in: types.module).map { TypeConstruction.Argument(label: $0.name, value: $0.value) }
	}

	func overrideArguments(of call: TypeCodeCall) -> [TypeConstruction.Argument] {
		let called = Int(bodies[call.caller].calls[Int(call.call)].body)
		guard types.places.takesPlaces[called] else {
			let label: String
			var typedNil: String?
			switch bodies[called].mockConstruction.override {
			case .none:
				return []
			case .configuration, .overridesOfCalledMock:
				label = ReservedName.mockOverridesParameterName
			case .closure, .closureInPlaceOfCall:
				label = ReservedName.configurationBuilderPropertyName
				// Swift 6.2 reports “type of expression is ambiguous without a type annotation” for `… ? nil : …` around a
				// `@Sendable` closure that a parameter without `@Sendable` takes, unless the `nil` has the parameter’s type.
				typedNil = storesFieldsAsClosures(call.caller) ? "(nil as \(overrideType(ofBody: called)))" : nil
			}
			return [TypeConstruction.Argument(label: label, value: override(at: call, spellingNil: typedNil))]
		}
		let override = override(at: call)
		let entered = types.places.calls[call.caller][Int(call.call)]
		let held = if startsSendablePlaces(at: call) {
			mayBeLeftOut(at: call) ? localNameOfPlaces(at: call) : types.places.form(ofBody: called).noneEnteredName
		} else {
			types.places.takesPlaces[call.caller] ? ReservedName.mockEnteredPlacesParameterName : types.places.form(ofBody: called).noneEnteredName
		}
		let (allHidden, hiddenForGood) = hiddenValues.valuesHidden(by: bodies[call.caller].calls[Int(call.call)])
		// A value that stays hidden stands in the set with its complement (`MockEnteredSlot.hiddenValuesOfPlace`).
		let hidden = allHidden + hiddenForGood.map { ~$0 }
		let hiding = hidden.isEmpty ? "" : ".\(ReservedName.mockEnteredHidingValuesFunctionName)([\(hidden.map(String.init).joined(separator: ", "))])"
		let places = held + hiding + (entered.isCut && types.places.mayBeLeftOut[called] ? ".\(ReservedName.mockEnteredLeavingOutMemberName)" : "")
		let value = if entered.slot >= 0, types.places.readsFieldBeforeNearest {
			"\(places).\(ReservedName.mockEnteringFieldFirstFunctionName)(\(entered.slot), \(override)\(entered.isCut ? ", \(ReservedName.mockEnteringOwnFieldLeftOutArgumentLabel): true" : "")\(Self.argument(ReservedName.mockEnteringSharingWalkKeyArgumentLabel, types.places.sharedWalkKeyBySlot[Int(entered.slot)]))\(withoutOverrides(at: call))\(Self.argument(ReservedName.mockEnteringBuiltAlikeArgumentLabel, types.places.constructionBySlot[Int(entered.slot)])))"
		} else if entered.slot >= 0 {
			"\(places).\(ReservedName.mockEnteringFunctionName)(\(entered.slot), \(override)\(entered.readsNearestOfType ? ", \(ReservedName.mockEnteringNearestOfTypeArgumentLabel): true" : ""))"
		} else if entered.entersNearestOfType {
			"\(places).\(ReservedName.mockEnteringNearestFunctionName)(\(override))"
		} else {
			"\(places).\(ReservedName.mockPassingFunctionName)(\(override))"
		}
		return [TypeConstruction.Argument(label: ReservedName.mockEnteredPlacesParameterName, value: value)]
	}

	/// The configuration with no overrides that a call hands beside its own, where it may repeat one above it that no override
	/// reaches.
	private func withoutOverrides(at call: TypeCodeCall) -> String {
		let entered = types.places.calls[call.caller][Int(call.call)]
		guard types.places.leavesRepeatsOut, !entered.isCut, types.places.sharedWalkKeyBySlot[Int(entered.slot)] != nil else { return "" }
		return ", \(ReservedName.mockEnteringWithoutOverridesArgumentLabel): \(noOverrides(at: call))"
	}

	private static func argument(_ label: String, _ number: Int?) -> String {
		number.map { ", \(label): \($0)" } ?? ""
	}

	func lines(before call: TypeCodeCall) -> [String] {
		var lines = [String]()
		if startsSendablePlaces(at: call), mayBeLeftOut(at: call) {
			// Whether the caller is left out is all that its places say of what the call builds, and all that `Sendable`
			// places can take over.
			let none = MockEnteredPlacesDeclarationForm.sendableBesidePlain.noneEnteredName
			lines.append("let \(localNameOfPlaces(at: call)) = \(isLeftOut) ? \(none).\(ReservedName.mockEnteredLeavingOutMemberName) : \(none)")
		}
		if readsOverrideFromLocal(at: call) {
			// Places make a configuration where it is first read, and never where the type is left out.
			lines.append("let \(localName(of: call)) = \(types.places.mayBeLeftOut[call.caller] ? "\(isLeftOut) ? \(memberOfNoOverrides(at: call)) : " : "")\(member(at: call))")
		}
		return lines
	}

	/// What the body of the index `body` hands on of the value of the number `value`, which its loop keeps
	/// (`TypeBodies.valuesKeptByLoops(_:)`). Only a type in a loop keeps a value, and each such type's function takes the places entered.
	func valueHandedOn(_ value: Int32, fromBody body: Int) -> ValueHandedOnInLoop {
		guard let isHidden = hiddenValues.isHidden(value, inBody: body) else {
			return .unless(condition: "\(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredHiddenValuesMemberName).contains(\(value))")
		}
		return isHidden ? .nothing : .asEntered
	}

	/// Whether the caller's function was entered left out.
	var isLeftOut: String {
		"\(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredIsLeftOutMemberName)"
	}

	private func startsSendablePlaces(at call: TypeCodeCall) -> Bool {
		types.places.startsSendablePlaces(at: Int(call.call), of: call.caller, in: types.module)
	}

	/// Whether what `call` builds may be left out because its caller is.
	private func mayBeLeftOut(at call: TypeCodeCall) -> Bool {
		types.places.mayBeLeftOut[call.caller] && types.places.mayBeLeftOut[Int(bodies[call.caller].calls[Int(call.call)].body)]
	}

	private func localNameOfPlaces(at call: TypeCodeCall) -> String {
		"\(ScopeGenerator.functionName(toBuildPropertyNamed: name(ofItemBuiltAt: call)))__places".spelledAsJoinedIdentifier
	}

	/// Where the type may be left out, the function constructs it so before it reads a field into a local: reading the field
	/// would make a configuration, and evaluate its defaults, that nothing reads.
	func returning(_ construction: TypeConstruction, fromFunctionOfBody index: Int) -> (linesBefore: [String], value: String) {
		let mockConstruction = bodies[index].mockConstruction
		let override = ReservedName.configurationBuilderPropertyName
		switch mockConstruction.override {
		case .configuration:
			break
		case .none:
			return ([], construction.expression.spelled)
		case .overridesOfCalledMock:
			return ([], Self.handingOverridesOfCalledMock(to: construction))
		case .closure, .closureInPlaceOfCall:
			// The closure is a parameter.
			return ([], Self.spelled(construction, replacedBy: "let \(override)"))
		}
		// A construction function takes each field's value, so its call captures no configuration.
		guard publicMock == nil else { return ([], publiclySpelled(construction, ofBody: index)) }
		let configuration = configuration(readBy: index)
		let fieldsReadFromLocals = fieldsReadFromLocals(index)
		let labelsReadFromLocals = Set(fieldsReadFromLocals.map(\.label))
		let locals = fieldsReadFromLocals.map { "let \(Self.localName(ofField: $0)) = \(configuration).\($0.label.spelledAsMemberReference)" }
		let configured = Self.adding(mockConstruction.fieldArguments, to: construction, omitting: []) { field in
			labelsReadFromLocals.contains(field.label) ? "\(Self.localName(ofField: field))()" : self.field(field, of: configuration, readBy: index)
		}
		let configuredOverride = "let \(override) = \(configuration).\(override)"
		let overridden = Self.spelled(configured, replacedBy: configuredOverride)
		guard types.places.readsNoConfiguration[index] || types.places.mayBeLeftOut[index] else {
			return (locals, bodiesWithoutOverrides?.contains(index) == true ? configured.expression.spelled : overridden)
		}
		let instantiable = bodies[index].scope.instantiable
		let readAfresh = NodeRecords.mockFieldArgumentsReadAfresh(of: instantiable, usesHandWrittenMock: mockConstruction.usesHandWrittenMock, among: mockConstruction.fieldArguments)
		let leftOut = Self.adding(readAfresh, to: construction, omitting: mockConstruction.fieldArguments) { field in
			self.field(field, of: "\(configurationType(of: instantiable).asSource)()", readBy: index)
		}.expression.spelled
		return if types.places.readsNoConfiguration[index] || bodiesWithoutOverrides?.contains(index) == true {
			// A call of the closure would never run, and Swift refuses it where the closure takes two values, each `sending`,
			// that hold one another (6.2: “sending 'service' risks causing data races”).
			([], leftOut)
		} else if locals.isEmpty, leftOut == configured.expression.spelled {
			// One call serves a place left out and a place without a closure: a call names every argument, so writing it twice
			// would grow with the type's dependencies.
			([], Self.spelled(configured, replacedBy: "!\(isLeftOut), \(configuredOverride)"))
		} else if locals.isEmpty {
			([], "if \(isLeftOut) { \(leftOut) } else \(overridden)")
		} else {
			(["guard !\(isLeftOut) else { return \(leftOut) }"] + locals, overridden)
		}
	}

	/// Only a type without a configuration is constructed in place, never a call of another module's mock: at most a closure
	/// overrides it, which the caller reads there.
	func spelled(_ construction: TypeConstruction, ofBody index: Int, inPlaceAt call: TypeCodeCall) -> String {
		switch bodies[index].mockConstruction.override {
		case .none:
			return construction.expression.spelled
		case .configuration, .closure, .closureInPlaceOfCall, .overridesOfCalledMock:
			guard !types.places.calls[call.caller][Int(call.call)].isCut, bodiesWithoutOverrides?.contains(call.caller) != true else { return construction.expression.spelled }
			return Self.spelled(construction, replacedBy: "let \(ReservedName.configurationBuilderPropertyName) = \(override(at: call))")
		}
	}

	private static func handingOverridesOfCalledMock(to construction: TypeConstruction) -> String {
		construction.adding(TypeConstruction.Argument(label: ReservedName.mockOverridesParameterName, value: ReservedName.mockOverridesParameterName)).expression.spelled
	}

	// MARK: What overrides a type

	/// The configuration the body of the index `index` reads its members from: `mock()`'s overrides, or what its function takes.
	func configuration(readBy index: Int) -> String {
		types.places.takesPlaces[index] ? "\(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredConfigurationMemberName)" : ReservedName.mockOverridesParameterName
	}

	/// The member of the caller's configuration for what `call` builds.
	private func member(at call: TypeCodeCall) -> String {
		"\(configuration(readBy: call.caller)).\(name(ofItemBuiltAt: call))"
	}

	/// The caller’s member for what `call` builds, under the name it is read by.
	func heldMember(at call: TypeCodeCall) -> String {
		readsOverrideFromLocal(at: call) ? localName(of: call) : member(at: call)
	}

	/// What overrides the type `call` builds: the caller's member for it, or nothing where the configurations leave it out.
	///
	/// Where the caller is left out, reading its configuration would make one, and evaluate its defaults, that no construction
	/// reads: a call that reads the member itself, rather than hand a place that makes it when read, then reads no override
	/// instead, which `typedNil` spells where the call needs it to name its type.
	func override(at call: TypeCodeCall, spellingNil typedNil: String? = nil) -> String {
		if types.places.calls[call.caller][Int(call.call)].isCut {
			noOverrides(at: call)
		} else if readsOverrideFromLocal(at: call) {
			heldOverride(by: localName(of: call), at: call)
		} else if readsMemberOnlyWhereNotLeftOut(at: call) {
			"\(isLeftOut) ? \(typedNil ?? noOverrides(at: call)) : \(heldOverride(by: member(at: call), at: call))"
		} else {
			heldOverride(by: member(at: call), at: call)
		}
	}

	/// What overrides the type `call` builds, spelled to be compared or to have a member read of it.
	func overrideOperand(at call: TypeCodeCall) -> String {
		let override = override(at: call)
		return readsMemberOnlyWhereNotLeftOut(at: call) ? "(\(override))" : override
	}

	/// `Sendable` places keep the configuration itself, so the call that starts them reads the member itself too.
	private func readsMemberOnlyWhereNotLeftOut(at call: TypeCodeCall) -> Bool {
		types.places.mayBeLeftOut[call.caller] && !readsOverrideFromLocal(at: call)
			&& !types.places.calls[call.caller][Int(call.call)].isCut && (!types.places.takesPlaces[Int(bodies[call.caller].calls[Int(call.call)].body)] || startsSendablePlaces(at: call))
	}

	/// What `member`, the caller's for what `call` builds, holds of it.
	private func heldOverride(by member: String, at call: TypeCodeCall) -> String {
		switch bodies[Int(bodies[call.caller].calls[Int(call.call)].body)].mockConstruction.override {
		case .overridesOfCalledMock:
			overridesOfCalledMock(heldBy: member, at: call)
		case .none, .closure, .configuration, .closureInPlaceOfCall:
			member
		}
	}

	private func noOverrides(at call: TypeCodeCall) -> String {
		let index = Int(bodies[call.caller].calls[Int(call.call)].body)
		guard !types.places.takesPlacesAlone[index] else { return TypeDescription.void(.tuple).asSource }
		let called = bodies[index]
		return switch called.mockConstruction.override {
		case .configuration:
			"\(configurationType(of: called.scope.instantiable).asSource)()"
		case .overridesOfCalledMock:
			"\(called.typeOfCalledMockOverrides.asSource)()"
		case .none, .closure, .closureInPlaceOfCall:
			"nil"
		}
	}

	/// The caller's member for what `call` builds, where it holds no overrides.
	private func memberOfNoOverrides(at call: TypeCodeCall) -> String {
		let called = bodies[Int(bodies[call.caller].calls[Int(call.call)].body)]
		return called.mockConstruction.override == .overridesOfCalledMock && holdsOverridesAsClosure(at: call) ? "nil" : noOverrides(at: call)
	}

	/// Whether a `@Sendable` function reads the override, or a builder that is sent to an actor: by the function that builds the
	/// actor, or on a loop, where the function that makes the builder again may be called for an actor further down, or what
	/// creates a lazy value that a `Sendable` builder reads too. None can
	/// capture `mock()`'s overrides or a configuration that is not `Sendable`: the caller's function reads the override before.
	func readsOverrideFromLocal(at call: TypeCodeCall) -> Bool {
		let caller = bodies[call.caller]
		let called = caller.calls[Int(call.call)]
		let item = caller.items[Int(called.spot)]
		let isSentToActor = (caller.sendsArgumentsToActor || item.loop >= 0 && types.bodiesBuildingActors.contains(Int(called.body))) && !item.property.propertyType.isConstant
		guard called.isInSendableFunction || isSentToActor || callsSharingCreation.contains(call), bodies[Int(called.body)].mockConstruction.override != .none, !types.places.calls[call.caller][Int(call.call)].isCut else { return false }
		return caller.isRoot || types.places.takesPlaces[call.caller] || !storesFieldsAsClosures(call.caller)
	}

	func storesFieldsAsClosures(_ index: Int) -> Bool {
		types.sendableConfigurationTypeNames.contains(bodies[index].scope.instantiable.concreteInstantiable.asSource)
	}

	private func name(ofItemBuiltAt call: TypeCodeCall) -> String {
		let caller = bodies[call.caller]
		return caller.name(of: caller.items[Int(caller.calls[Int(call.call)].spot)].property)
	}

	func localName(of call: TypeCodeCall) -> String {
		"\(ScopeGenerator.functionName(toBuildPropertyNamed: name(ofItemBuiltAt: call)))\(Self.overridesLocalSuffix)".spelledAsJoinedIdentifier
	}

	private static let overridesLocalSuffix = "__overrides"

	/// A local that holds overrides is declared before a call, and the calls after it may call a function of its name. The
	/// local of a field (`localName(ofField:)`) follows every call of its function, so it hides no function from one.
	func mayNameLocal(_ name: String) -> Bool {
		Self.isNameOfOverrides(name)
	}

	/// Whether a function may name a local that holds overrides `name`.
	static func isNameOfOverrides(_ name: String) -> Bool {
		name.spelledWithoutBackticks.hasSuffix(overridesLocalSuffix)
	}

	// MARK: Constructions

	/// `construction`, unless the closure `binding` binds is given, which is handed every argument.
	private static func spelled(_ construction: TypeConstruction, replacedBy binding: String) -> String {
		"if \(binding) { \(ReservedName.configurationBuilderPropertyName)(\(construction.arguments.map { $0.valueInItsPlace ?? $0.value }.joined(separator: ", "))) } else { \(construction.expression.spelled) }"
	}

	/// The value of the field `argument` of `configuration`, which the construction of the body of the index `index` takes.
	func field(_ argument: Initializer.Argument, of configuration: String, readBy index: Int) -> String {
		"\(configuration).\(argument.label.spelledAsMemberReference)\(NodeRecords.mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures(index)) ? "()" : "")"
	}

	/// The fields the construction of the body of the index `index` takes as a `@Sendable` `@autoclosure`, which captures what
	/// it reads: the function binds each field's closure first where what holds it is not `Sendable`.
	private func fieldsReadFromLocals(_ index: Int) -> [Initializer.Argument] {
		let isHeldInSendable = storesFieldsAsClosures(index) && (!types.places.takesPlaces[index] || types.places.takesSendablePlaces[index])
		guard !isHeldInSendable, !types.places.readsNoConfiguration[index] else { return [] }
		return bodies[index].mockConstruction.fieldArguments.map(\.argument).filter { MockLowering.isSendableAutoclosure($0.typeDescription) }
	}

	private static func localName(ofField argument: Initializer.Argument) -> String {
		"\(ScopeGenerator.functionName(toBuildPropertyNamed: argument.label))__default".spelledAsJoinedIdentifier
	}

	/// `construction` with each of `fields`, as `value` spells it, at its position among the arguments the type takes, of which
	/// those of `omitted` that are none of `fields` are left out.
	static func adding(_ fields: [(position: Int, argument: Initializer.Argument)], to construction: TypeConstruction, omitting omitted: [(position: Int, argument: Initializer.Argument)], value: (Initializer.Argument) -> String) -> TypeConstruction {
		var fieldsByPosition = [Int: TypeConstruction.Argument?]()
		for (position, _) in omitted {
			fieldsByPosition[position] = .some(nil)
		}
		for (position, argument) in fields {
			fieldsByPosition[position] = TypeConstruction.Argument(label: argument.label.spelledAsArgumentLabel, value: value(argument))
		}
		var arguments = [TypeConstruction.Argument]()
		var others = construction.arguments[...]
		for position in 0..<(construction.arguments.count + fieldsByPosition.count) {
			if let field = fieldsByPosition[position] {
				arguments += [field].compactMap(\.self)
			} else if let other = others.popFirst() {
				arguments.append(other)
			}
		}
		return TypeConstruction(target: construction.target, arguments: arguments, erasedType: construction.erasedType)
	}
}
