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
	/// `dependencies` fulfills is that dependency's read, a default-valued one no dependency's label names is a field of the
	/// node's configuration (`mockConfigurationFieldArguments(of:in:)`) or left to its default
	/// (`Initializer.Argument.isLeftToItsDefault`), and every other one is refused: an argument a dependency's label names
	/// without fulfilling it, which the mock's walk passes that dependency, and a `@Sendable` `@autoclosure`, which it
	/// passes a local the node's function reads the configuration into.
	static func passesValueNoRecordMakes(_ construction: Initializer, given dependencies: [Dependency]) -> Bool {
		construction.arguments.contains { site(ofValueNoRecordMakes: $0, given: dependencies) != nil }
	}

	/// The site of each argument of `construction` a call passes a value no record makes for, in the order of the
	/// arguments, each site once (`passesValueNoRecordMakes(_:given:)`), for a test that observes the sites.
	static func sitesOfValuesNoRecordMakes(_ construction: Initializer, given dependencies: [Dependency]) -> [NodeRecordRefusalSite] {
		var sites = [NodeRecordRefusalSite]()
		for site in construction.arguments.compactMap({ site(ofValueNoRecordMakes: $0, given: dependencies) }) where !sites.contains(site) {
			sites.append(site)
		}
		return sites
	}

	/// The site of `argument` where a call passes it a value no record makes, and `nil` where a record makes its value.
	private static func site(ofValueNoRecordMakes argument: Initializer.Argument, given dependencies: [Dependency]) -> NodeRecordRefusalSite? {
		guard !dependencies.contains(where: argument.isFulfilled(by:)) else { return nil }
		guard !dependencies.contains(where: { $0.property.label == argument.innerLabel }) else { return .argumentNamedLikeDependencyItDoesNotTake }
		guard argument.hasDefaultValue else { return .argumentNothingFulfills }
		return !argument.isLeftToItsDefault && MockLowering.isSendableAutoclosure(argument.typeDescription) ? .sendableAutoclosureArgument : nil
	}

	/// The arguments of the function that builds `declaration`'s node in a mock whose values are fields of the node's
	/// configuration: each default-valued one no dependency fulfills that the call does not leave to its default, with its
	/// position among the arguments the call passes, in the function's order. A node with such a field is configured,
	/// though it builds no child, and is always built in a function of its own, as the mock's walk builds it. Read from
	/// the world, which finds them once per scope and construction (`MockConfigurationFieldArgumentColumn`).
	static func mockConfigurationFieldArguments(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> [(position: Int, argument: Initializer.Argument)] {
		world.mockConfigurationFieldArguments(of: declaration)
	}

	/// The fields of the configuration of a node of `instantiable` built by `construction`, as
	/// `mockConfigurationFieldArguments(of:in:)` reads them, from no world: what the module's actor fold reads of a
	/// declaration (`TypeFactsActorFold`).
	static func mockConfigurationFieldArguments(of instantiable: Instantiable, builtBy construction: TypeFactsConstruction) -> [(position: Int, argument: Initializer.Argument)] {
		// Each argument is asked only of the dependencies of its label: asked of every dependency, a type that takes many
		// compared every argument with every dependency, on every ask of each of its nodes.
		let dependenciesByLabel = Dictionary(grouping: instantiable.dependencies, by: \.property.label)
		var fieldArguments = [(position: Int, argument: Initializer.Argument)]()
		var position = 0
		for argument in mockConstructionFunction(of: instantiable, builtBy: construction)?.arguments ?? [] {
			let dependenciesOfLabel = dependenciesByLabel[argument.innerLabel] ?? []
			GenerationWork.record(dependenciesOfLabel.count, by: .askingConfigurationFieldArgument)
			if dependenciesOfLabel.contains(where: argument.isFulfilled(by:)) {
				position += 1
			} else if argument.hasDefaultValue, !argument.isLeftToItsDefault {
				fieldArguments.append((position: position, argument: argument))
				position += 1
			}
		}
		return fieldArguments
	}

	/// What a construction is passed for `argument`, a field of the configuration `configuration` reads
	/// (`mockConfigurationFieldArguments(of:in:)`): the field, or, where the field is a closure, a call of it, once where
	/// the node is built. The field is a closure for an `@autoclosure` parameter, and for every value that is no function
	/// where the configuration takes the `Sendable` form (`storesFieldsAsClosures`), as the mock's walk reads it.
	/// A public mock's construction function takes an `@autoclosure` field as the optional closure its configuration stores
	/// and calls it where it builds the type (`isReadByPublicConstructionFunction`), so the field is read, not called,
	/// unless the configuration's `Sendable` form stores it behind a closure of its own, as the walk reads it.
	static func mockConfigurationFieldValue(of argument: Initializer.Argument, readFrom configuration: ValuePath, storesFieldsAsClosures: Bool, isReadByPublicConstructionFunction: Bool = false) -> ValuePath {
		let storesAsClosure = if isReadByPublicConstructionFunction {
			publicMockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures)
		} else {
			mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures)
		}
		return if storesAsClosure {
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

	/// Whether a public mock's configuration stores the field `argument` behind a closure its construction function's
	/// caller calls: only in the `Sendable` form, which stores every value that is no function, an `@autoclosure` field's
	/// optional closure included, behind a `@Sendable` closure. The plain form stores an `@autoclosure` field as the
	/// optional closure the construction function takes.
	static func publicMockConfigurationStoresAsClosure(_ argument: Initializer.Argument, storesFieldsAsClosures: Bool) -> Bool {
		let typeDescription = argument.typeDescription.strippingEscaping
		return storesFieldsAsClosures && (typeDescription.autoclosureValueType != nil || !typeDescription.isClosure)
	}
}
