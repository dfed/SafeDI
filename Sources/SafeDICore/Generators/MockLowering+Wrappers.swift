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

extension MockLowering {
	/// The value a node hands its construction for each argument of `initializer` a dependency in `dependencies`
	/// fulfills, in the initializer's order: the dependency's label, or the instance of the lazy wrapper in scope where a
	/// received dependency is read by value through it (`lazilyInstantiatedInstanceProperties`), or `nil` for a receive
	/// only if available that nothing provides where the node is built (`unavailableProperties`), each read under the name
	/// the node is passed it by (`bindingNamesPassedByName`).
	static func argumentValues(
		of initializer: Initializer,
		given dependencies: [Dependency],
		lazilyInstantiatedInstanceProperties: Set<Property>,
		unavailableProperties: Set<Property>,
		bindingNamesPassedByName: [String: String] = [:],
		// The parameters of `mock()` named apart that the node's own uncovered dependencies are.
		uncoveredParameterNames: [String: [TypeDescription: String]] = [:],
	) -> [(label: String, value: String)] {
		initializer.arguments.compactMap { argument in
			// An argument takes the dependency of its label, whatever its type.
			guard let dependency = MockLowering.dependency(passedTo: argument, among: dependencies) else { return nil }
			let value = if dependency.source == .received(onlyIfAvailable: true), unavailableProperties.contains(dependency.property) {
				"nil"
			} else if dependency.source.isReceived, lazilyInstantiatedInstanceProperties.contains(dependency.property.asUnwrappedProperty) {
				"\(bindingNamesPassedByName[argument.innerLabel] ?? argument.innerLabel).\(Dependency.lazilyInstantiatedInstancePropertyName)"
			} else if case .instantiated = dependency.source, let parameterName = uncoveredParameterNames[argument.innerLabel]?[dependency.property.typeDescription] {
				parameterName
			} else {
				bindingNamesPassedByName[argument.innerLabel] ?? argument.innerLabel
			}
			return (label: argument.label.spelledAsArgumentLabel, value: value)
		}
	}

	/// The binding of a wrapper whose type is `typeDescription`, named `bindingName`, around the builder function named
	/// `functionName`, which takes `forwardedProperties` from the wrapper's argument, then `cycleParameterArguments`; the
	/// lines after the first at `indent`. A rename of the wrapper, `declaredProperty`, is bound as its own declaration.
	static func wrapperBindingLines(
		of typeDescription: TypeDescription,
		named bindingName: String,
		declaredAs declaredProperty: Property? = nil,
		handing functionName: String,
		forwardedProperties: [Property],
		cycleParameterArguments: [String] = [],
		indent: String,
	) -> [String] {
		let unwrappedType = typeDescription.unwrapped
		let binding = if let declaredProperty {
			declaredProperty.asSource
		} else if unwrappedType.isConstructedByAnnotation {
			"\(bindingName): \(unwrappedType.asSource)"
		} else {
			bindingName
		}
		let wrapperType = unwrappedType.spelledForConstruction
		guard !forwardedProperties.isEmpty || !cycleParameterArguments.isEmpty else {
			return ["\(indent)let \(binding) = \(wrapperType)(\(functionName))"]
		}
		let arguments = forwardedProperties.map {
			forwardedProperties.count > 1
				? "\($0.label.spelledAsArgumentLabel): $0.\($0.label)"
				: "\($0.label.spelledAsArgumentLabel): $0"
		} + cycleParameterArguments
		return [
			"\(indent)let \(binding) = \(wrapperType) {",
			"\(indent)\(ScopeGenerator.standardIndent)\(functionName)(\(arguments.joined(separator: ", ")))",
			"\(indent)}",
		]
	}
}

extension ScopeGenerator {}
