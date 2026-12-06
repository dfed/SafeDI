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
	/// The family of a builder a call of another module's public mock passes up, by the property the call's leaf receives it
	/// as: whether a `@Sendable` builder function captures it, and the properties of the places the called builders reach, in
	/// the order of the calls (`SeamMockBuilder.PassedUpBuilder.placeProperties`).
	struct PassedUpBuilderFamily {
		let family: ScopeGenerator.MockRootParameters.SeamMockBuilder.Family
		let isCapturedBySendableFunction: Bool
		let placeProperties: [Property]

		/// Adds to `familyByProperty` the family of each builder `call` passes up that its leaf receives, by the property it
		/// receives it as: an internal caller's leaf receives each builder the call passes up, while a `.public` caller's
		/// receives none and passes its own struct's member. A builder of the `@Sendable` family, or one a `@Sendable`
		/// builder function captures (`capturesSendably`), is of the `@Sendable` family. The tree's walk and the world's
		/// (`MockTreeNamesFromWorld`) both add through it.
		static func add(passedUpBy call: PublicMockCall, receivedBy leafDependencies: [Dependency], capturesSendably: Bool, to familyByProperty: inout [Property: PassedUpBuilderFamily]) {
			let passedUpLabels = Set(call.passedUpBuilders.map(\.label))
			let receivedProperties = Set(leafDependencies.map(\.property))
			for parameter in call.passedParameters {
				guard let builder = parameter.builder, passedUpLabels.contains(builder.label), receivedProperties.contains(parameter.dependency.property) else { continue }
				let property = parameter.dependency.property
				let family = ScopeGenerator.MockRootParameters.SeamMockBuilder.Family(holeType: builder.enumKey.holeType, isSendable: builder.enumKey.isSendable || capturesSendably)
				let isCaptured = capturesSendably || familyByProperty[property]?.isCapturedBySendableFunction == true
				let isSendable = family.isSendable || familyByProperty[property]?.family.isSendable == true
				let placeProperties = (familyByProperty[property]?.placeProperties ?? []) + ScopeGenerator.MockRootParameters.SeamMockBuilder.PassedUpBuilder(family: family, calledBuilders: [(builder, call.calledBuilders)]).placeProperties
				familyByProperty[property] = PassedUpBuilderFamily(
					family: ScopeGenerator.MockRootParameters.SeamMockBuilder.Family(holeType: family.holeType, isSendable: isSendable),
					isCapturedBySendableFunction: isCaptured,
					placeProperties: placeProperties,
				)
			}
		}

	}

	/// A node of a mock's tree that calls another module's public mock, which builds the node's whole tree.
	struct PublicMockCallNode {
		let property: Property
		/// The type whose public mock the node calls.
		let calledType: TypeDescription
		let call: PublicMockCall
		/// Whether the member that configures the call is a `@Sendable` closure: the call is built inside a `@Sendable`
		/// function, or the configuration that holds the member is `@Sendable`-typed.
		let overridesAreSendable: Bool
		/// For a call of a mock that takes no overrides, the type of the closure that builds the called type, where the call
		/// offers one (`ScopeGenerator.publicMockOverrideBuilders`).
		let overrideClosureType: String?

		/// The member of the calling mock's overrides that configures the call: the called mock's own `SafeDIOverrides`, or,
		/// for a mock that takes none, the closure that builds the called type, where the call offers one.
		var overridesField: OverridesField? {
			if call.takesOverrides {
				overridesAreSendable
					? OverridesField(
						name: property.label,
						typeSource: "(@Sendable () -> \(calledType.asSource).\(ReservedName.mockOverridesTypeName))?",
						defaultValue: "nil",
						sendability: .always,
					)
					: OverridesField(
						name: property.label,
						typeSource: "\(calledType.asSource).\(ReservedName.mockOverridesTypeName)",
						defaultValue: ".init()",
						sendability: .never,
					)
			} else if let overrideClosureType {
				OverridesField(
					name: property.label,
					typeSource: "(\(overridesAreSendable ? "@Sendable " : "")\(overrideClosureType))?",
					defaultValue: "nil",
					sendability: overridesAreSendable ? .always : .never,
				)
			} else {
				nil
			}
		}

		/// The member that configures the call in a configuration `@Sendable`-typed, always a `@Sendable` closure
		/// (`ScopeGenerator.configurationField(of:named:parentRequiresSendable:sendableConfigurationTypeNames:)`).
		var sendableConfigurationFieldForm: ConfigurationRecord.ChildField.SendableForm? {
			if call.takesOverrides {
				.init(typeSource: "(@Sendable () -> \(calledType.asSource).\(ReservedName.mockOverridesTypeName))?", defaultValue: "nil", configuredTypeName: nil)
			} else {
				overrideClosureType.map { .init(typeSource: "(@Sendable \($0))?", defaultValue: "nil", configuredTypeName: nil) }
			}
		}
	}
}

extension MockLowering {
	/// The builders `mock()` takes optional for the places its root-level calls of other modules' public mocks fill
	/// (`ScopeGenerator.filledCallBuilders(of:context:)`), and the calls, in generation order, each taken by the walk as it reaches it.
	struct FilledCallBuilders {
		/// A call that fills builders, with the `propertiesGeneratedLater` its fills are generated with.
		struct Call {
			let generator: ScopeGenerator
			let propertiesGeneratedLater: Set<Property>
		}

		/// The calls the walk has not reached yet.
		var calls: [Call]
		/// Each builder's label and its declaration, in label order.
		let parameters: [(label: String, declaration: String)]
		/// The builders each call hands its called builders, which its fills are generated with.
		private(set) var fillPlaceBindings: ScopeGenerator.FillPlaceBindings

		/// These builders with the names the mock root binds each value apart from its label under, by label and type, which a
		/// fill reading the caller's own value from the root's binding binds the label to (`FillPlaceBindings.rootBindingNames`):
		/// known once the walk names the root's level.
		mutating func bindingRootNames(_ rootBindingNames: [String: [TypeDescription: String]]) {
			fillPlaceBindings = ScopeGenerator.FillPlaceBindings(
				bindingsByGenerator: fillPlaceBindings.bindingsByGenerator,
				rootBindingNames: rootBindingNames,
				holeBuildersByCall: fillPlaceBindings.holeBuildersByCall,
				holeBuildersByInlinePlace: fillPlaceBindings.holeBuildersByInlinePlace,
			)
		}

		/// The name `mock()` binds each builder a call passes up under, by the property the call's leaf receives it as
		/// (`RootSignature.passedUpBuilders`).
		var passedUpBuilderNames: [Property: String] = [:]
		/// The families of hole type the calls fill, in the order `filledFamilies(of:)` gives, which a public mock's plan names.
		var families = [FilledFamily]()
		/// The labels the calls' fills declare, which a public mock's optional builders are named apart from.
		var namesFillsDeclare = Set<String>()
		/// The lines that bind each builder `mock()` takes for the calls' places under its internal name where that is not
		/// its label, with the label, which orders them among the signature's passed-up builders (`RootSignature.passedUpBuilders`).
		var builderBindingLines = [(label: String, line: String)]()
		/// The builder `mock()` takes that each place of another module's public mock the tree builds inline outside every
		/// fill reads, by the place's path of child indices beneath the root (`MockLowering.Walk.childIndexPath`).
		var holeBuildersByInlinePlace = [[Int]: ScopeGenerator.FillPlaceBindings.HoleBuilder]()

		/// No call fills a builder.
		static let none = FilledCallBuilders(calls: [], parameters: [], fillPlaceBindings: ScopeGenerator.FillPlaceBindings(bindingsByGenerator: [:]))
	}
}

extension MockLowering {
	/// A place of another module's public mock the tree builds inline outside every fill, a hole of that mock, which reads the
	/// builder `mock()` takes for its hole type and family, as a call of the public mock hands the place the builder
	/// (`ScopeGenerator.FillPlaceBindings.holeBuildersByInlinePlace`).
	struct InlinePlace {
		/// The builder the place reads.
		let builder: ScopeGenerator.FillPlaceBindings.HoleBuilder
		/// The read of the place's override where its wrapper is bound, outside its builder function.
		let overrideRead: String?

		/// The statements that bind a place held in a wrapper, `typeDescription`, as `bindingName`: the wrapper made of the
		/// builder where no override is set, or else around the builder function `functionName`, as `wrapperBindingLines`
		/// makes it (`ScopeGenerator.generateInstantiatorBinding`).
		func wrapperBindingLines(of typeDescription: TypeDescription, named bindingName: String, handing functionName: String, forwardedProperties: [Property], cycleParameterArguments: [String], indent: String) -> [String] {
			let unwrappedType = typeDescription.unwrapped
			let binding = unwrappedType.isConstructedByAnnotation ? "\(bindingName): \(unwrappedType.asSource)" : bindingName
			let bindingPrefix = "\(indent)let \(binding) = "
			let wrapperLines = MockLowering.wrapperBindingLines(of: typeDescription, named: bindingName, handing: functionName, forwardedProperties: forwardedProperties, cycleParameterArguments: cycleParameterArguments, indent: indent)
			let construction = String(MockLowering.joinedLines(wrapperLines).dropFirst(bindingPrefix.count))
			let value = builder.inlinePlaceValue(construction: construction, overrideExpression: overrideRead, wrappingBuilderIn: unwrappedType.spelledForConstruction)
			return GeneratedCodeText.lines(of: "\(bindingPrefix)\(value)")
		}
	}
}
