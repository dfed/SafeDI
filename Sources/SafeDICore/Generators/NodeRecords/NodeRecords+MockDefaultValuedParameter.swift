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

// The mock kind `mockDefaultValuedParameter`: a node whose construction takes a parameter with a default value, which a
// mock holds as a field of the type's configuration and the node's construction reads.
extension NodeRecords {

	/// The arguments of `construction`, the function that builds a node of a type with `dependencies` in a mock, without a
	/// default value that no dependency's label names, each with its position among the arguments the call passes, in the
	/// function's order: each is passed the value of its own name, as a fill's call of a hand-written mock passes it
	/// (`Initializer.createHandWrittenMockArgumentList`). Such an argument takes a dependency only an `#if` clause the
	/// build does not select declares, in a build that compiles no generated mock, since
	/// `DependencyTreeGenerator.validateHandWrittenMocksTakeOnlyFulfilledParameters` reports it in every other build: the
	/// mock is inside the mock condition the build leaves inactive, so no compiler reads the call. The mock's walk reads a
	/// member of the node's override there, which no override has; the records write the fill's form instead, a
	/// difference from the walk that only a run leaving the mock condition inactive shows. The positions count
	/// as `mockConfigurationFieldArguments(of:builtBy:)` counts them.
	static func argumentsPassedTheirOwnName(of construction: Initializer?, given dependencies: [Dependency]) -> [(position: Int, argument: Initializer.Argument)] {
		guard let construction else { return [] }
		let dependencyLabels = Set(dependencies.map(\.property.label))
		var passed = [(position: Int, argument: Initializer.Argument)]()
		var position = 0
		for argument in construction.arguments {
			if dependencyLabels.contains(argument.innerLabel) {
				position += 1
			} else if !argument.hasDefaultValue {
				passed.append((position: position, argument: argument))
				position += 1
			} else if !argument.isLeftToItsDefault {
				position += 1
			}
		}
		return passed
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
			if !dependenciesOfLabel.isEmpty {
				// The walk passes the dependency of the argument's label, whatever its type (`MockLowering.dependency(passedTo:among:)`).
				position += 1
			} else if !argument.hasDefaultValue {
				// Passed the value of its own name (`argumentsPassedTheirOwnName(of:given:)`).
				position += 1
			} else if !argument.isLeftToItsDefault {
				fieldArguments.append((position: position, argument: argument))
				position += 1
			}
		}
		return fieldArguments
	}

	/// Whether a configuration stores the field `argument` as a closure a construction calls
	/// (`mockConfigurationFieldValue(of:readFrom:storesFieldsAsClosures:)`).
	static func mockConfigurationStoresAsClosure(_ argument: Initializer.Argument, storesFieldsAsClosures: Bool) -> Bool {
		let typeDescription = argument.typeDescription.strippingEscaping
		return typeDescription.autoclosureValueType != nil || storesFieldsAsClosures && !typeDescription.isClosure
	}

}
