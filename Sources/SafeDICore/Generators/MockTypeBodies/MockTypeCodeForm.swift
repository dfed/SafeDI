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
	init(of types: MockTypeBodies) {
		self.types = types
	}

	private let types: MockTypeBodies

	private var bodies: [TypeBody] {
		types.module.bodies
	}

	func parameters(ofBody index: Int) -> [Property] {
		let body = bodies[index]
		let instantiable = body.scope.instantiable
		if types.places.takesPlaces[index] {
			return [Property(label: ReservedName.mockEnteredPlacesParameterName, typeDescription: .simple(name: types.places.form(ofBody: index).enteredTypeName, generics: [NodeRecords.mockConfigurationType(of: instantiable)]))]
		} else if body.mockConstruction.hasConfiguration {
			return [Property(label: ReservedName.mockOverridesParameterName, typeDescription: NodeRecords.mockConfigurationType(of: instantiable))]
		} else {
			let closure = MockLowering.BuilderParameters(of: instantiable, usesMockInitializer: body.usesHandWrittenMock)
				.closureType(returning: (body.mockConstruction.builtAs ?? instantiable.concreteInstantiable).asSource)
			return [Property(label: ReservedName.configurationBuilderPropertyName, typeDescription: .unknown(text: "(\(body.isSendable ? "@Sendable " : "")\(closure))?"))]
		}
	}

	func arguments(of call: TypeCodeCall) -> [TypeConstruction.Argument] {
		let called = Int(bodies[call.caller].calls[Int(call.call)].body)
		let override = override(at: call)
		guard types.places.takesPlaces[called] else {
			return [TypeConstruction.Argument(label: bodies[called].mockConstruction.hasConfiguration ? ReservedName.mockOverridesParameterName : ReservedName.configurationBuilderPropertyName, value: override)]
		}
		let entered = types.places.calls[call.caller][Int(call.call)]
		let held = types.places.takesPlaces[call.caller] ? ReservedName.mockEnteredPlacesParameterName : types.places.form(ofBody: called).noneEnteredName
		let places = held + (entered.isCut && types.places.mayBeLeftOut[called] ? ".\(ReservedName.mockEnteredLeavingOutMemberName)" : "")
		let value = if entered.slot >= 0, types.places.readsFieldBeforeNearest {
			"\(places).\(ReservedName.mockEnteringFieldFirstFunctionName)(\(entered.slot), \(override)\(entered.isCut ? ", \(ReservedName.mockEnteringOwnFieldLeftOutArgumentLabel): true" : "")\(Self.argument(ReservedName.mockEnteringSharingWalkKeyArgumentLabel, types.places.slotsSharingKey[Int(entered.slot)]))\(Self.argument(ReservedName.mockEnteringBuiltAlikeArgumentLabel, types.places.slotsBuiltAlike[Int(entered.slot)])))"
		} else if entered.slot >= 0 {
			"\(places).\(ReservedName.mockEnteringFunctionName)(\(entered.slot), \(override)\(entered.readsNearestOfType ? ", \(ReservedName.mockEnteringNearestOfTypeArgumentLabel): true" : ""))"
		} else if entered.entersNearestOfType {
			"\(places).\(ReservedName.mockEnteringNearestFunctionName)(\(override))"
		} else {
			"\(places).\(ReservedName.mockPassingFunctionName)(\(override))"
		}
		return [TypeConstruction.Argument(label: ReservedName.mockEnteredPlacesParameterName, value: value)]
	}

	private static func argument(_ label: String, _ slots: [Int]) -> String {
		slots.isEmpty ? "" : ", \(label): \(slots.map(String.init).joined(separator: ", "))"
	}

	func lines(before call: TypeCodeCall) -> [String] {
		guard readsOverrideFromLocal(at: call) else { return [] }
		return ["let \(localName(of: call)) = \(member(at: call))"]
	}

	func spelled(_ construction: TypeConstruction, ofBody index: Int, inPlaceAt call: TypeCodeCall?) -> String {
		let mockConstruction = bodies[index].mockConstruction
		let override = ReservedName.configurationBuilderPropertyName
		guard mockConstruction.hasConfiguration else {
			// The closure is a parameter, or, where the type is constructed in place, read there.
			let closure = call.map { " = \(self.override(at: $0))" } ?? ""
			return Self.spelled(construction, replacedBy: "let \(override)\(closure)")
		}
		let configuration = configuration(readBy: index)
		let overridden = Self.spelled(adding: mockConstruction.fieldArguments, readFrom: configuration, to: construction, storesFieldsAsClosures: storesFieldsAsClosures(index), replacedBy: "let \(override) = \(configuration).\(override)")
		guard types.places.mayBeLeftOut[index] else { return overridden }
		let instantiable = bodies[index].scope.instantiable
		let readAfresh = NodeRecords.mockFieldArgumentsReadAfresh(of: instantiable, usesHandWrittenMock: mockConstruction.usesHandWrittenMock, among: mockConstruction.fieldArguments)
		let leftOut = Self.adding(readAfresh, readFrom: "\(NodeRecords.mockConfigurationType(of: instantiable).asSource)()", to: construction, omitting: mockConstruction.fieldArguments, storesFieldsAsClosures: storesFieldsAsClosures(index))
		return "if \(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredIsLeftOutMemberName) { \(leftOut.expression.spelled) } else \(overridden)"
	}

	// MARK: What overrides a type

	/// The configuration the body of the index `index` reads its members from: `mock()`'s overrides, or what its function takes.
	private func configuration(readBy index: Int) -> String {
		types.places.takesPlaces[index] ? "\(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredConfigurationMemberName)" : ReservedName.mockOverridesParameterName
	}

	/// The member of the caller's configuration for what `call` builds.
	private func member(at call: TypeCodeCall) -> String {
		"\(configuration(readBy: call.caller)).\(name(ofItemBuiltAt: call))"
	}

	/// What overrides the type `call` builds: the caller's member for it, or nothing where the configurations leave it out.
	private func override(at call: TypeCodeCall) -> String {
		if types.places.calls[call.caller][Int(call.call)].isCut {
			let called = bodies[Int(bodies[call.caller].calls[Int(call.call)].body)]
			return called.mockConstruction.hasConfiguration ? "\(NodeRecords.mockConfigurationType(of: called.scope.instantiable).asSource)()" : "nil"
		} else {
			return readsOverrideFromLocal(at: call) ? localName(of: call) : member(at: call)
		}
	}

	/// Whether a `@Sendable` function reads the override, which can capture neither `mock()`'s overrides nor a configuration
	/// that is not `Sendable`: the caller's function reads it before.
	private func readsOverrideFromLocal(at call: TypeCodeCall) -> Bool {
		let caller = bodies[call.caller]
		guard caller.calls[Int(call.call)].isInSendableFunction, !types.places.calls[call.caller][Int(call.call)].isCut else { return false }
		return caller.isRoot || types.places.takesPlaces[call.caller] || !storesFieldsAsClosures(call.caller)
	}

	private func storesFieldsAsClosures(_ index: Int) -> Bool {
		types.sendableConfigurationTypeNames.contains(bodies[index].scope.instantiable.concreteInstantiable.asSource)
	}

	private func name(ofItemBuiltAt call: TypeCodeCall) -> String {
		let caller = bodies[call.caller]
		return caller.name(of: caller.items[Int(caller.calls[Int(call.call)].spot)].property)
	}

	private func localName(of call: TypeCodeCall) -> String {
		"\(ScopeGenerator.functionName(toBuildPropertyNamed: name(ofItemBuiltAt: call)))__overrides".spelledAsJoinedIdentifier
	}

	// MARK: Constructions

	/// `construction`, unless the closure `binding` binds is given, which is handed every argument.
	private static func spelled(_ construction: TypeConstruction, replacedBy binding: String) -> String {
		"if \(binding) { \(ReservedName.configurationBuilderPropertyName)(\(construction.arguments.map(\.value).joined(separator: ", "))) } else { \(construction.expression.spelled) }"
	}

	private static func spelled(adding fields: [(position: Int, argument: Initializer.Argument)], readFrom configuration: String, to construction: TypeConstruction, storesFieldsAsClosures: Bool, replacedBy binding: String) -> String {
		spelled(adding(fields, readFrom: configuration, to: construction, omitting: [], storesFieldsAsClosures: storesFieldsAsClosures), replacedBy: binding)
	}

	/// `construction` with each of `fields`, read from `configuration`, at its position among the arguments the type takes,
	/// of which those of `omitted` that are none of `fields` are left out.
	private static func adding(_ fields: [(position: Int, argument: Initializer.Argument)], readFrom configuration: String, to construction: TypeConstruction, omitting omitted: [(position: Int, argument: Initializer.Argument)], storesFieldsAsClosures: Bool) -> TypeConstruction {
		var fieldsByPosition = [Int: TypeConstruction.Argument?]()
		for (position, _) in omitted {
			fieldsByPosition[position] = .some(nil)
		}
		for (position, argument) in fields {
			let isCalled = NodeRecords.mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures)
			fieldsByPosition[position] = TypeConstruction.Argument(label: argument.label.spelledAsArgumentLabel, value: "\(configuration).\(argument.label)\(isCalled ? "()" : "")")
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
