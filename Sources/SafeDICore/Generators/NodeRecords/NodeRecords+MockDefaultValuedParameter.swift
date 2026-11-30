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

// The mock kind `mockDefaultValuedParameter`: a node whose construction takes a parameter with a default value, which a
// mock holds as a field of the type's configuration and the node's construction reads.
extension NodeRecords {
	/// Whether a call of `construction` a mock writes passes a value no record makes yet. An argument a dependency of
	/// `dependencies`'s label is passed to is that dependency's read, whatever its type, as the mock's walk passes it
	/// (`mockArgumentsPassedDependencyOfTheirLabel(of:in:)`), a default-valued one no dependency's label names is a field of
	/// the node's configuration (`mockConfigurationFieldArguments(of:in:)`) or left to its default
	/// (`Initializer.Argument.isLeftToItsDefault`), a `@Sendable` `@autoclosure` one read through a local the node's
	/// function binds first (`mockSendableAutoclosureFieldLocal(of:inFunctionNamed:)`), and every other one is refused:
	/// one without a default value that no dependency fulfills, which only a build that compiles no mock generates.
	static func passesValueNoRecordMakes(_ construction: Initializer, given dependencies: [Dependency]) -> Bool {
		construction.arguments.contains { argument in
			guard !dependencies.contains(where: argument.isFulfilled(by:)) else { return false }
			// A dependency of another type is passed only to a default-valued argument of its label, which the construction's
			// arguments leave out (`Initializer.createDependencyAndArgumentBinding(given:)`).
			return !argument.hasDefaultValue
		}
	}

	/// The arguments of the function that builds `declaration`'s node in a mock whose values are fields of the node's
	/// configuration: each default-valued one no dependency fulfills that the call does not leave to its default, with its
	/// position among the arguments the call passes, in the function's order. A node with such a field is configured,
	/// though it builds no child, and is always built in a function of its own, as the mock's walk builds it.
	static func mockConfigurationFieldArguments(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> [(position: Int, argument: Initializer.Argument)] {
		mockConfigurationFieldArguments(of: world.scope(of: declaration).instantiable, builtBy: world.construction(of: declaration))
	}

	/// The fields of the configuration of a node of `instantiable` built by `construction`, as
	/// `mockConfigurationFieldArguments(of:in:)` reads them, from no world: what the module's actor fold reads of a
	/// declaration (`TypeFactsActorFold`).
	static func mockConfigurationFieldArguments(of instantiable: Instantiable, builtBy construction: TypeFactsConstruction) -> [(position: Int, argument: Initializer.Argument)] {
		let dependencies = instantiable.dependencies
		var fieldArguments = [(position: Int, argument: Initializer.Argument)]()
		var position = 0
		for argument in mockConstructionFunction(of: instantiable, builtBy: construction)?.arguments ?? [] {
			if MockLowering.dependency(passedTo: argument, among: dependencies) != nil {
				// A dependency of its label is passed to it, whatever its type (`mockArgumentsPassedDependencyOfTheirLabel(of:in:)`).
				position += 1
			} else if argument.hasDefaultValue, !argument.isLeftToItsDefault {
				fieldArguments.append((position: position, argument: argument))
				position += 1
			}
		}
		return fieldArguments
	}

	/// The arguments of the function that builds `declaration`'s node in a mock that no dependency fulfills and that a
	/// dependency of their label is passed to, whatever its type, as the mock's walk passes it
	/// (`MockLowering.dependency(passedTo:among:)`): a parameter of a `mockOnly` declaration's mock that names a dependency
	/// of another type. Each comes with its position among the arguments the call passes, in the function's order.
	static func mockArgumentsPassedDependencyOfTheirLabel(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> [(position: Int, argument: Initializer.Argument, dependency: Dependency)] {
		let instantiable = world.scope(of: declaration).instantiable
		let dependencies = instantiable.dependencies
		var passedArguments = [(position: Int, argument: Initializer.Argument, dependency: Dependency)]()
		var position = 0
		for argument in mockConstructionFunction(of: instantiable, builtBy: world.construction(of: declaration))?.arguments ?? [] {
			if let dependency = MockLowering.dependency(passedTo: argument, among: dependencies) {
				if !argument.isFulfilled(by: dependency) {
					passedArguments.append((position: position, argument: argument, dependency: dependency))
				}
				position += 1
			} else if argument.hasDefaultValue, !argument.isLeftToItsDefault {
				position += 1
			}
		}
		return passedArguments
	}

	/// The local a mock's builder function named `functionName` reads `argument`'s field into, a `@Sendable` `@autoclosure`
	/// default its construction is passed: the field is a `@Sendable` closure, which the autoclosure can capture where it
	/// cannot capture the configuration.
	static func mockSendableAutoclosureFieldLocal(of argument: Initializer.Argument, inFunctionNamed functionName: String) -> PlaceRead {
		let name = ReservedName.sendableAutoclosureFieldLocalName(ofFunctionNamed: functionName, label: argument.label)
		let type = MockLowering.closureTaken(forAutoclosureReturning: argument.typeDescription.strippingEscaping.autoclosureValueType ?? argument.typeDescription, isSendable: true)
		return PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: type), source: .binding(label: name))
	}

	/// What a construction is passed for `argument`, a field of the configuration `configuration` reads
	/// (`mockConfigurationFieldArguments(of:in:)`): the field, or, where the field is a closure, a call of it, once where
	/// the node is built. The field is a closure for an `@autoclosure` parameter, and for every value that is no function
	/// where the configuration takes the `Sendable` form (`storesFieldsAsClosures`), as the mock's walk reads it.
	static func mockConfigurationFieldValue(of argument: Initializer.Argument, readFrom configuration: ValuePath, storesFieldsAsClosures: Bool) -> ValuePath {
		if mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures) {
			.call(argument.label, of: configuration, arguments: [], argumentsWrapper: nil)
		} else {
			.member(argument.label, of: configuration)
		}
	}

	/// Whether a configuration stores the field `argument` as a closure a construction calls
	/// (`mockConfigurationFieldValue(of:readFrom:storesFieldsAsClosures:)`).
	static func mockConfigurationStoresAsClosure(_ argument: Initializer.Argument, storesFieldsAsClosures: Bool) -> Bool {
		let typeDescription = argument.typeDescription.strippingEscaping
		return typeDescription.autoclosureValueType != nil || storesFieldsAsClosures && !typeDescription.isClosure
	}
}
