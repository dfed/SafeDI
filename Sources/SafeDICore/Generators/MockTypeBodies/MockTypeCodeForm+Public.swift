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

/// How a public mock spells what it builds: a type it configures is built by a construction function in the type's own
/// extension (`__safeDI_init` or `__safeDI_mock`), which itself calls the builder that overrides the construction.
extension MockTypeCodeForm {
	/// The configuration of `instantiable`, as a function of this mock takes it.
	func configurationType(of instantiable: Instantiable) -> TypeDescription {
		publicMock?.configurationType(of: instantiable.concreteInstantiable) ?? NodeRecords.mockConfigurationType(of: instantiable)
	}

	/// A public mock takes a value for each dependency it promotes, and builds the dependency where it is passed none,
	/// or where a test set an override that comes first (`MockOverridesBeforePassedValues`).
	func bound(_ value: String, at call: TypeCodeCall, wrappedIn wrapper: TypeDescription?) -> String {
		guard let publicMock, bodies[call.caller].isRoot else { return value }
		let property = bodies[call.caller].items[Int(bodies[call.caller].calls[Int(call.call)].spot)].property
		guard publicMock.promotedProperties.contains(property) else { return value }
		let parameter = publicMock.promotedParameterNames[property] ?? property.label
		if let evaluated = boundOnceEvaluated(value, unlessPassed: parameter, for: property, at: call, wrappedIn: wrapper) {
			return evaluated
		}
		let conditions = ["let \(parameter)", isOverrideUnset(at: call)].compactMap(\.self)
		let passed = wrapper.map { "\($0.spelledForConstruction) { \(parameter).\(Dependency.lazilyInstantiatedInstancePropertyName) }" } ?? parameter
		return "if \(conditions.joined(separator: ", ")) { \(passed) } else { \(value) }"
	}

	/// The same where the override holds its values as closures, and tells whether a test set it once they are evaluated: a
	/// wrapper that evaluates them where it builds its instance, and decides there. `nil` for any other override.
	private func boundOnceEvaluated(_ value: String, unlessPassed parameter: String, for property: Property, at call: TypeCodeCall, wrappedIn wrapper: TypeDescription?) -> String? {
		let called = bodies[Int(bodies[call.caller].calls[Int(call.call)].body)]
		guard types.overridesBeforePassedValues.contains(Int(call.call), ofBody: call.caller),
		      types.configurations.tellingWhetherSet.publicTypeNamesEvaluated.contains(called.scope.instantiable.concreteInstantiable.asSource),
		      readsOverrideFromLocal(at: call),
		      !property.propertyType.isConstant
		else { return nil }
		let overrides = localName(of: call)
		let forwarded = called.forwarded.isEmpty ? "" : ReservedName.mockForwardedValuesName
		let instance = property.propertyType.isAnyInstantiator ? "instantiate(\(forwarded))" : Dependency.lazilyInstantiatedInstancePropertyName
		let indentedValue = GeneratedCodeText.indentingNonEmptyLines(of: value, by: ScopeGenerator.standardIndent).dropFirst(ScopeGenerator.standardIndent.count)
		return """
		\((wrapper ?? property.typeDescription.unwrapped).spelledForConstruction) {\(forwarded.isEmpty ? "" : " \(forwarded) in")
		    let \(overrides) = \(overrides).\(ReservedName.mockConfigurationEvaluatedPropertyName)
		    return if let \(parameter), \(overrides).\(ReservedName.mockConfigurationIsUnsetPropertyName) { \(parameter).\(instance) } else { \(indentedValue).\(instance) }
		}
		"""
	}

	/// The call of the construction function of the configured type of the body at `index`: the arguments `construction`
	/// takes, the type's defaults and the builder, each read from the configuration where one reaches the type.
	func publiclySpelled(_ construction: TypeConstruction, ofBody index: Int) -> String {
		let body = bodies[index]
		let type = body.scope.instantiable.concreteInstantiable
		let mockConstruction = ScopeGenerator.MockConstruction(instantiable: body.scope.instantiable, useMockInitializer: body.usesHandWrittenMock, builderTypesDeclaredEscaping: [])
		let configuration = configuration(readBy: index)
		/// `member` of the configuration, or `defaultValue` where nothing overrides the type.
		func read(_ member: String, default defaultValue: String) -> String {
			if types.places.readsNoConfiguration[index] || body.isBuiltInFill {
				defaultValue
			} else if types.places.mayBeLeftOut[index] {
				"\(isLeftOut) ? \(defaultValue) : \(configuration).\(member)"
			} else {
				"\(configuration).\(member)"
			}
		}
		let defaultParameterByLabel = Dictionary(mockConstruction.defaultParameters.map { ($0.label, $0) }, uniquingKeysWith: { first, _ in first })
		let withDefaults = Self.adding(body.mockConstruction.fieldArguments, to: construction, omitting: []) { field in
			let hasProvider = defaultParameterByLabel[field.label]
				.map { MockLowering.DefaultField(of: $0, handWrittenMockDefaultParameters: []).hasPublicProvider } ?? false
			return read(
				"\(field.label.spelledAsMemberReference)\(storesFieldsAsClosures(index) ? "()" : "")",
				default: hasProvider ? MockLowering.publicProviderRead(of: type, label: field.label) : "nil",
			)
		}
		let builder = ReservedName.configurationBuilderPropertyName
		// The function takes each argument by the name its value is bound under.
		let arguments = zip(withDefaults.arguments, mockConstruction.callSiteArguments).map { TypeConstruction.Argument(label: $1.innerLabel.spelledAsArgumentLabel, value: $0.value) }
			+ [TypeConstruction.Argument(label: builder, value: read(builder, default: "nil"))]
		return TypeConstruction(
			target: .mock(type, name: body.usesHandWrittenMock ? ReservedName.publicMockFunctionName : MockLowering.PublicConstructionRecord.initializerFunctionName),
			arguments: arguments,
			erasedType: construction.erasedType,
		).expression.spelled
	}
}
