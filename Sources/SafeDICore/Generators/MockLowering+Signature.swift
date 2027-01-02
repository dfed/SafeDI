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

/// Stage D1, lane D: the parameters of a mock root's `mock()` other than its overrides, lowered from the mocked type's
/// declaration and its finished generator, as `mockRootParameters(instantiable:mockDefaults:)` computes them for
/// `generateMockRootCode`.
extension MockLowering {
	/// The parameters `mock()` takes before its overrides, each under its label, in the order `mock()` declares them.
	struct RootSignature {
		/// A parameter of `mock()`: the property it binds under its name, and its default, if it has one.
		struct Parameter {
			init(property: Property, defaultExpression: String?, typeSource: String? = nil, name: String? = nil, isSendableAutoclosure: Bool = false) {
				self.property = property
				self.defaultExpression = defaultExpression
				self.typeSource = typeSource
				self.name = name ?? property.label
				self.isSendableAutoclosure = isSendableAutoclosure
			}

			let property: Property
			let defaultExpression: String?
			/// The parameter's type as `mock()` declares it, where that is not the property's type as a parameter.
			let typeSource: String?
			/// The parameter's name: its property's label, unless `mock()` names it apart from another name in its scope.
			let name: String
			/// Whether `mock()` takes the parameter as a `@Sendable` autoclosure, which the types that instantiate its value
			/// call (`ScopeGenerator.SendableAutoclosureParameter`).
			let isSendableAutoclosure: Bool

			/// What the parameter declares in `mock()`'s body: its property under its name, or, for a `@Sendable`
			/// autoclosure, the function it is there, which no read of the value reads.
			var declaration: Property {
				Property(label: name, typeDescription: isSendableAutoclosure ? MockLowering.closureTaken(forAutoclosureReturning: property.typeDescription, isSendable: true) : property.typeDescription)
			}
		}

		/// The mocked type's `@Forwarded` properties, in property order.
		let forwardedParameters: [Parameter]
		/// The arguments of the mocked type's initializer that take a default and are none of its dependencies, in order.
		let rootDefaultParameters: [Parameter]
		/// The dependencies the tree receives that the mock cannot build, in the mock's order (`precedesInMockOrder`).
		let flatReceivedParameters: [Parameter]
		/// The `@Instantiated` dependencies of the mocked type and of the types of its tree that the mock cannot build, the
		/// mocked type's first, then in the order the walk of the tree first meets them.
		let uncoveredParameters: [Parameter]
		/// The same uncovered parameters, each named as `mock()` takes it, with the types that create it, as
		/// `MockRootParameters.flatUncoveredParameters` holds them.
		let uncoveredRootParameters: [ScopeGenerator.MockRootParameters.UncoveredParameter]
		/// The lines that document, above `mock()`, each uncovered parameter several types create
		/// (`MockRootParameters.UncoveredParameter.sharedValueDocumentation`).
		let sharedValueDocumentation: [String]
		/// The overrides of what the tree receives only if available that nothing in it provides, each a field of the
		/// overrides and a binding of `mock()`, in the mock's order (`precedesInMockOrder`), named apart after the parameters.
		var onlyIfAvailableOverrides: [ScopeGenerator.OnlyIfAvailableOverride]
		/// The name a receive of each label and type is handed where a flat received parameter or an override of it is named
		/// apart from its label, as the emitter's `renamedFlatParameterAndOverrideMap`.
		let renamesByLabelAndType: [String: [TypeDescription: String]]
		/// The name each uncovered parameter named apart from its label is passed to the types that instantiate it under, by
		/// label and type, as the emitter's `uncoveredDependencyNameMap`.
		let uncoveredParameterNamesByLabelAndType: [String: [TypeDescription: String]]
		/// The names the constructions of the root's tree declare `@escaping`, which the parameters spell so.
		let typesDeclaredEscaping: Set<TypeDescription>
		// The wrappers an internal mock binds around the instances it is passed of the
		// `LazilyInstantiated` values its tree receives and cannot build, each name, value and type, optional where the
		// instance is, in property order.
		var lazilyInstantiatedBindings: [(name: String, value: String, boundType: TypeDescription)]
		/// The name each receive of such a wrapper, by label and type, is passed by, never bound again under its label.
		let lazilyInstantiatedBindingNamesByLabelAndType: [String: [TypeDescription: String]]
		/// By lazy wrapper that the mocked type is forwarded and an override stands in front of, the name of a second binding that
		/// holds the wrapper of the override alone. What stands above the mocked type reads that one.
		var wrapperNamesBesideForwardedValues = [Property: String]()
		// The labels the builder functions of the root's tree declare, which a root alias named apart
		// is named apart from too (`renamingAliases`' reserved names).
		let namesDeclaredInBuilderFunctions: NamesBoundInMockTree

		// The builders the calls of other modules' public mocks pass up, in label order, each one
		// parameter of `mock()` among the flat received parameters.
		var passedUpBuilders = [PassedUpBuilder]()

		/// Every builder an internal mock takes, from the one classification of its parameters (`seamMockBuilders`), which the
		/// calls' builders and the places inside their fills read (`filledCallBuilders`).
		var seamMockBuilders = [ScopeGenerator.MockRootParameters.SeamMockBuilder]()

		/// The name of the override of each property instantiated only if available that nothing fulfills
		/// (`MockRootParameters.unavailableDependencyOverrideProperties`), which the type that declares the property binds it
		/// from.
		var unavailableDependencyOverrideNames = [Property: String]()

		/// The values whose wrapper a public mock's `mock()` takes in their place, which every read of them by value or by a
		/// rename in its tree reads as the wrapper's instance (`ScopeGenerator.MockRootParameters.publicMockWrapperParameterByInstance`).
		var instancesReadThroughWrapperParameters = Set<Property>()

		/// The name of the closure of each value `mock()` takes, or of each place a builder builds, by the label of the parameter,
		/// where the name such a closure is given (`MockLowering.sendableAutoclosureLocalName(of:)`) is another’s in `mock()`.
		var closureNamesApart = [String: String]()

		/// The name `mock()` binds the closure of the parameter labeled `label` under.
		func closureName(of label: String) -> String {
			closureNamesApart[label] ?? MockLowering.sendableAutoclosureLocalName(of: label)
		}

		/// The names `mock()` binds its builders, their adapters and the locals of its autoclosure parameters under, which no
		/// function of a type takes: a call of the one would reach the other (“argument passed to call that takes no arguments”,
		/// Swift 6.2).
		var namesBoundBeforeTypes: Set<String> {
			namesOfBuilders.union(uncoveredRootParameters.filter(\.isSendableAutoclosure).map { closureName(of: $0.label) })
		}

		/// The names that a generated mock’s code gives to what stands around the types it builds, which no closure of a value that
		/// `mock()` takes is named.
		private static let namesBoundInMocks: Set<String> = [
			ReservedName.mockEnteredPlacesParameterName, ReservedName.mockEnteredSendablePlacesName, ReservedName.mockIsBeneathPublicMockParameterName, ReservedName.mockForwardedValuesName,
			ReservedName.mockConfigurationLeftOutName, ReservedName.mockEnteredTypeName, ReservedName.mockEnteredSendableTypeName, ReservedName.mockEnteredPlaceTypeName,
			ReservedName.mockEnteredSendablePlaceTypeName, ReservedName.mockEnteredConfiguredTypeName, ReservedName.mockEnteredSendableConfiguredTypeName, ReservedName.mockEnteredMadeTypeName,
			ReservedName.levelPlaceBuilderParameterName, ReservedName.levelSentToActorName, ReservedName.selfParameterName, ReservedName.noScopeParameterName,
		]

		private var namesOfBuilders: Set<String> {
			Set(seamMockBuilders.flatMap { [$0.internalName] + $0.adapters.map(\.name) })
		}

		/// `closureNamesApart`, once every other name is given: a builder is bound as `__safeDI_footerBuilder` where its label is a
		/// name of the tree, which is also the name for the closure of a place labeled `footerBuilder` (“invalid redeclaration of
		/// '__safeDI_footerBuilder'”, Swift 6.2). The closure is the one named apart, whatever the order of the properties.
		var namingClosuresApart: [String: String] {
			let labels = Set(uncoveredRootParameters.map(\.label) + passedUpBuilders.flatMap(\.places).map(\.label)).sorted()
			var boundNames = Self.namesBoundInMocks
			boundNames.formUnion(namesOfBuilders)
			boundNames.formUnion(lazilyInstantiatedBindings.map(\.name))
			var names = GeneratedNameAllocator(reserving: boundNames.union(labels.map(MockLowering.sendableAutoclosureLocalName(of:))))
			return labels.reduce(into: [:]) { namesApart, label in
				let name = MockLowering.sendableAutoclosureLocalName(of: label)
				guard boundNames.contains(name) || MockTypeCodeForm.isNameOfOverrides(name) else { return }
				namesApart[label] = names.claim(name)
			}
		}

		/// A builder `mock()` takes for every builder of one hole type and family its tree's calls pass up
		/// (`MockRootParameters.SeamMockBuilder`).
		struct PassedUpBuilder {
			/// The parameter's label.
			let label: String
			/// The name `mock()` binds the parameter under before anything else, apart from the names of the tree, or the label.
			let internalName: String
			/// The properties the calls' leaves receive the builder as, in the mock's order.
			let properties: [Property]
			/// The parameter's type as `mock()` declares it.
			let typeSource: String
			/// The parameter's type.
			let parameterType: TypeDescription
			/// The parameter's default: a builder that returns `nil` for a builder of places instantiated only if available,
			/// whose type is optional, the value production gives a place nothing fulfills.
			let defaultExpression: String?
			// The places of a seam's own internal mock the builder builds, each the uncovered dependency
			// it stands for, named as its parameter would have been (`ScopeGenerator.seamMockBuilders`).
			let places: [ScopeGenerator.MockRootParameters.UncoveredParameter]
			// The hole type and family the builder builds, which a call's builder of that family joins.
			let family: ScopeGenerator.MockRootParameters.SeamMockBuilder.Family
			/// The adapters of the builder to the properties whose form takes a value it does not take.
			var adapters: [Adapter]

			/// A builder that takes nothing, adapted to a call's form that takes a value, which it drops.
			struct Adapter {
				let property: Property
				let name: String
				let typeDescription: TypeDescription

				var typeSource: String {
					typeDescription.asSource
				}
			}
		}

		// The builders that only build places, which no call passes up, each listed among the flat
		// received parameters by its label, in label order.
		var placeOnlyBuilderDeclarations: [(label: String, declaration: String)] {
			passedUpBuilders.compactMap { builder in
				builder.properties.isEmpty ? (builder.label, "\(builder.label): \(builder.typeSource)\(builder.defaultExpression.map { " = \($0)" } ?? "")") : nil
			}
		}

		/// The builder `mock()` takes for the places of each hole type and family its calls of other modules' public mocks
		/// fill, which the records of those calls read.
		var filledCallBuildersByFamily: [MockFilledCallBuilder.Family: MockFilledCallBuilder] {
			filledCallBuildersByFamilyOfSharedCall ?? Self.filledCallBuildersByFamily(of: seamMockBuilders)
		}

		/// The builder `mock()` takes for the places of each hole type and family that a place of another module's public mock
		/// its world builds inline reads: the builder
		/// its calls fill places of, else the one its calls pass up, as the walk reads `buildersByFamily`
		/// (`ScopeGenerator.filledCallBuilders(of:context:seamMockBuilders:optionalBuilderNames:)`).
		var inlinePlaceBuildersByFamily: [MockFilledCallBuilder.Family: MockFilledCallBuilder] {
			var builders = filledCallBuildersByFamily
			// The builder the called mocks take `@Sendable` comes before one that is `@Sendable` for its captures alone.
			for builder in seamMockBuilders.filter({ !$0.family.isLabeledPlain }) + seamMockBuilders.filter(\.family.isLabeledPlain) where !builder.passedUpProperties.isEmpty {
				let family = MockFilledCallBuilder.Family(holeType: builder.family.holeType, isSendable: builder.family.isSendable)
				guard builders[family] == nil else { continue }
				builders[family] = MockFilledCallBuilder(name: builder.internalName, isOptional: false, parameterType: builder.parameterType)
			}
			return builders
		}

		/// The same map where `seamMockBuilders` are the ones the driver made once for the root's one filled call, which
		/// made the map with them (`SharedFilledCallBuilders`); `nil` where the root made its own.
		var filledCallBuildersByFamilyOfSharedCall: [MockFilledCallBuilder.Family: MockFilledCallBuilder]?

		/// The builder of each family among `seamMockBuilders` that a call fills places of.
		static func filledCallBuildersByFamily(of seamMockBuilders: [ScopeGenerator.MockRootParameters.SeamMockBuilder]) -> [MockFilledCallBuilder.Family: MockFilledCallBuilder] {
			Dictionary(
				seamMockBuilders.filter { !$0.filledCallBuilders.isEmpty }.map { (MockFilledCallBuilder.Family(holeType: $0.family.holeType, isSendable: $0.family.isSendable), MockFilledCallBuilder(name: $0.internalName, isOptional: $0.isOptional, parameterType: $0.parameterType)) },
				uniquingKeysWith: { first, _ in first },
			)
		}

		/// The declarations of the builders `mock()` takes only for the places its calls fill, which a root left unbuilt
		/// declares as the walk does (`ScopeGenerator.filledCallBuilders(of:context:seamMockBuilders:optionalBuilderNames:)`):
		/// optional where it replaces its calls' fills, and required where it builds a place inside a fill that nothing the
		/// module sees fulfills, which the fill binds from it.
		var filledCallBuilderDeclarations: [(label: String, declaration: String)] {
			seamMockBuilders.filter { $0.places.isEmpty && $0.passedUpProperties.isEmpty }.map { builder in
				builder.isOptional
					? (builder.label, "\(builder.label): \(TypeDescription.optional(builder.parameterType.strippingEscaping).asSource) = nil")
					: (builder.label, "\(builder.label): \(builder.parameterType.asSource)")
			}
		}

		// The properties of the places the builders build, which `mock()` takes no parameter of.
		var placeProperties: [Property] {
			passedUpBuilders.flatMap { $0.places.map(\.property) }
		}

		/// The name each property a call's leaf receives a passed-up builder as reads it under.
		var passedUpBuilderNames: [Property: String] {
			var names = [Property: String]()
			for builder in passedUpBuilders {
				for property in builder.properties {
					names[property] = builder.internalName
				}
				for adapter in builder.adapters {
					names[adapter.property] = adapter.name
				}
			}
			return names
		}

		/// Of `overrides`, those that the mock binds: each but for those under one of `unreadNames` that no wrapper the mock binds
		/// is made of.
		func overridesBound(among overrides: [ScopeGenerator.OnlyIfAvailableOverride], leavingOut unreadNames: Set<String>) -> [ScopeGenerator.OnlyIfAvailableOverride] {
			guard !unreadNames.isEmpty else { return overrides }
			let wrapped = Set(lazilyInstantiatedBindings.lazy.filter { !unreadNames.contains($0.name) }.map(\.value.nameAtStartOfAccess))
			return overrides.filter { !unreadNames.contains($0.name) || wrapped.contains(Substring($0.name)) }
		}

		/// The lines that bind the wrappers around the instances `mock()` is passed, but for those under one of `unreadNames`, at
		/// `indent`.
		func lazilyInstantiatedBindingLines(leavingOut unreadNames: Set<String>, indent: String) -> [String] {
			lazilyInstantiatedBindings.filter { !unreadNames.contains($0.name) }.map { "\(indent)let \($0.name) = \($0.value)" }
		}

		/// The properties the forwarded, received and uncovered parameters bind, which every node of the tree is built after.
		/// The default-valued ones are the initializer's alone.
		var properties: Set<Property> {
			// Every property a call's leaf receives a passed-up builder as, in whichever form.
			// Also the properties of the places the builders build.
			Set((forwardedParameters + flatReceivedParameters + uncoveredParameters).map(\.property)).union(passedUpBuilders.flatMap(\.properties)).union(placeProperties)
		}

		/// The names the parameters and the overrides' bindings bind, which no node of the tree may bind again.
		var labels: Set<String> {
			// A builder a call passes up that `mock()` binds apart is in scope under that name alone,
			// which the tree's names are apart from, so a node may bind its label.
			let internalNameByLabel = Dictionary(passedUpBuilders.map { ($0.label, $0.internalName) }, uniquingKeysWith: { first, _ in first })
			return Set(parameters.map { internalNameByLabel[$0.name] ?? $0.name })
				.union(onlyIfAvailableOverrides.map(\.name))
				// A builder that only builds places is in scope under its internal name.
				.union(passedUpBuilders.filter(\.properties.isEmpty).map(\.internalName))
		}

		/// The properties of the `@Instantiated` dependencies the mock cannot build, which a type of the tree is passed.
		var uncoveredProperties: Set<Property> {
			Set(uncoveredParameters.map(\.property)).union(placeProperties)
		}

		/// The lines that document, above `mock()`, each parameter several types create, at `indent`.
		func sharedValueDocumentationLines(indent: String) -> [String] {
			sharedValueDocumentation.map { "\(indent)\($0)" }
		}

		/// Every parameter, in the order `mock()` declares them.
		var parameters: [Parameter] {
			forwardedParameters + rootDefaultParameters + flatReceivedParameters + uncoveredParameters
		}

		/// The parameters' declarations in `mock()`, at `indent`, with `builders` (label-sorted, each the full
		/// `label: Type = default` text) listed among the flat received parameters as the emitter lists a seam's own mock's
		/// builders: each before the first flat received parameter whose property's label sorts after the builder's, the rest
		/// after the last, before the uncovered parameters.
		/// The binding of each dependency `mock()` takes as a `@Sendable` autoclosure, by its property, as the type that
		/// instantiates it binds it at the top of its function from the local `mock()` reads the parameter into
		/// (`autoclosureLocals`), which node records read as a rename of that local.
		var uncoveredAutoclosureBindings: [Property: MockPlaceBuilderBinding] {
			var bindings = [Property: MockPlaceBuilderBinding]()
			for parameter in uncoveredRootParameters where parameter.isSendableAutoclosure {
				let localName = closureName(of: parameter.label)
				bindings[parameter.property] = MockPlaceBuilderBinding(
					property: Property(label: parameter.label, typeDescription: parameter.property.typeDescription),
					text: ScopeGenerator.SendableAutoclosureParameter(name: parameter.label, localName: localName).binding,
				)
			}
			return bindings
		}

		/// The builders `mock()` takes, as the declarations its body is declared inside, after its parameters, and the binding
		/// of each place a builder builds, by the place's property, as the type that instantiates it binds it from the builder,
		/// or `mock()` binds it before its nodes where the mocked type
		/// instantiates it. The walk of a tree and a root left unbuilt read one answer
		/// (`ScopeGenerator.lowerMockRootWithTree(of:context:worldRoot:)`, `MockLowering.outerDeclarations(of:signature:)`).
		var builderDeclarationsAndPlaceBindings: (declarations: [Property], placeBuilderBindings: [Property: MockPlaceBuilderBinding], fillPlaceBuilderBindings: [Property: MockPlaceBuilderBinding]) {
			let parameterDeclarations = parameters.map(\.declaration)
			var declarations = [Property]()
			for builder in passedUpBuilders {
				for property in builder.properties.prefix(1) {
					let builderType = property.typeDescription.strippingEscaping
					declarations.append(Property(label: builder.label, typeDescription: builderType))
					if builder.internalName != builder.label {
						declarations.append(Property(label: builder.internalName, typeDescription: builderType))
					}
				}
				// Each adapter of the builder to a call that passes it up in a form that takes a value, which `mock()` binds
				// before its nodes (`MockLowering.passedUpBuilderAdapterLines(of:bodyIndent:)`).
				for adapter in builder.adapters {
					declarations.append(Property(label: adapter.name, typeDescription: adapter.typeDescription))
				}
			}
			// A builder of a seam's own places is a parameter of `mock()` too, which the type that instantiates a place calls.
			var placeBuilderBindings = [Property: MockPlaceBuilderBinding]()
			for builder in passedUpBuilders where !builder.places.isEmpty {
				let builderType = builder.parameterType.strippingEscaping
				if builder.properties.isEmpty {
					declarations.append(Property(label: builder.label, typeDescription: builderType))
					if builder.internalName != builder.label {
						declarations.append(Property(label: builder.internalName, typeDescription: builderType))
					}
				}
				for place in builder.places {
					placeBuilderBindings[place.property] = MockPlaceBuilderBinding(
						property: Property(label: place.label, typeDescription: place.property.typeDescription),
						text: ScopeGenerator.SendableAutoclosureParameter(name: place.label, localName: builder.internalName, valueType: place.property.typeDescription).binding,
					)
				}
			}
			// A place inside a fill of a call of another module's public mock is bound from its builder by the type in the fill
			// that instantiates it. A place bound inside a `@Sendable` function is
			// built by its family's `@Sendable` builder (`SeamMockBuilder.Family(of:)`), which the function captures; it is
			// bound so only where no fill binds the property outside one, whose builder that function could not capture. Where
			// the mock also takes a flat parameter for the property, which its own tree reads outside its fills, the place has
			// no binding, so that no node outside a fill binds it from the builder; the fill that instantiates it binds it from
			// the builder all the same (`fillPlaceBuilderBindings`), as the walk does.
			let flatParameterProperties = Set(uncoveredRootParameters.map(\.property))
			var fillPlaceBuilderBindings = [Property: MockPlaceBuilderBinding]()
			let propertiesBoundOutsideSendableFunctions = Set(seamMockBuilders.flatMap(\.fillPlaces).filter { !$0.isInsideSendableFunction }.map(\.dependency.property))
			for builder in seamMockBuilders {
				let builderProperty = Property(label: builder.internalName, typeDescription: builder.parameterType.strippingEscaping)
				for place in builder.fillPlaces where (!place.isInsideSendableFunction || !propertiesBoundOutsideSendableFunctions.contains(place.dependency.property)) && placeBuilderBindings[place.dependency.property] == nil && fillPlaceBuilderBindings[place.dependency.property] == nil {
					let isAlsoFlatParameter = flatParameterProperties.contains(place.dependency.property)
					let binding = MockPlaceBuilderBinding(
						property: place.dependency.property,
						text: ScopeGenerator.SendableAutoclosureParameter(name: place.dependency.property.label, localName: builder.internalName, valueType: place.dependency.property.typeDescription).binding,
					)
					if isAlsoFlatParameter {
						fillPlaceBuilderBindings[place.dependency.property] = binding
					} else {
						placeBuilderBindings[place.dependency.property] = binding
					}
					// The builder is a parameter of `mock()`, which the fill that binds the place captures.
					if !parameterDeclarations.contains(builderProperty), !declarations.contains(builderProperty) {
						declarations.append(builderProperty)
					}
				}
			}
			return (declarations, placeBuilderBindings, fillPlaceBuilderBindings)
		}

		/// Each `@Sendable` autoclosure parameter read into its local, as a line before any builder function, with the local
		/// it declares: the types that instantiate its value call the local (`ScopeGenerator.SendableAutoclosureParameter`).
		var autoclosureLocals: [(line: String, declaration: Property)] {
			uncoveredRootParameters.filter(\.isSendableAutoclosure).map { parameter in
				let localName = closureName(of: parameter.label)
				return (line: "let \(localName) = \(parameter.label)", declaration: Property(label: localName, typeDescription: MockLowering.closureTaken(forAutoclosureReturning: parameter.property.typeDescription, isSendable: true)))
			}
		}

		func parameterLines(indent: String, builders: [(label: String, declaration: String)] = []) -> [String] {
			var lines = (forwardedParameters + rootDefaultParameters).map { line(of: $0, indent: indent) }
			var buildersToList = builders[...]
			for parameter in flatReceivedParameters {
				while let builder = buildersToList.first, builder.label < parameter.property.label {
					lines.append("\(indent)\(builder.declaration)")
					buildersToList = buildersToList.dropFirst()
				}
				lines.append(line(of: parameter, indent: indent))
			}
			lines.append(contentsOf: buildersToList.map { "\(indent)\($0.declaration)" })
			lines.append(contentsOf: uncoveredParameters.map { line(of: $0, indent: indent) })
			return lines
		}

		private func line(of parameter: Parameter, indent: String) -> String {
			let typeSource = parameter.typeSource ?? parameter.property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping).asSource
			return if let defaultExpression = parameter.defaultExpression {
				"\(indent)\(parameter.name): \(typeSource) = \(defaultExpression)"
			} else {
				"\(indent)\(parameter.name): \(typeSource)"
			}
		}
	}
}

extension ScopeGenerator {
	/// The parameters of the mock of `instantiable` other than its overrides, from the names of its tree, `tree`, and what
	/// its root receives and declares, `inputs`, which a mock root's generator and its world both fill.
	static func lowerRootSignature(
		of instantiable: Instantiable,
		flatParameterMockDefaults: [TypeDescription: FlatParameterMockDefault],
		tree: TreeNames,
		inputs: MockRootParameterInputs,
	) -> MockLowering.RootSignature {
		// The one classification of the mock's parameters (`mockRootParameters(instantiable:mockDefaults:treeNames:inputs:)`).
		let typesDeclaredEscaping = inputs.typesDeclaredEscaping
		let parameters = mockRootParameters(instantiable: instantiable, mockDefaults: flatParameterMockDefaults, treeNames: tree.names, inputs: inputs)
		let forwardedParameters = parameters.forwardedDependencies.map { dependency in
			MockLowering.RootSignature.Parameter(property: dependency.property, defaultExpression: parameters.forwardedParameterDefaults[dependency.property.label]?.expression)
		}
		var rootDefaultParameters = [MockLowering.RootSignature.Parameter]()
		for (argument, defaultExpression) in Self.defaultValuedMockParameterArguments(of: instantiable) {
			// `mock()` takes an `@autoclosure` as one and passes its call, so the value is evaluated where the type is built. A
			// throwing one is taken as one that does not throw, since `mock()` calls it outside any function that throws.
			rootDefaultParameters.append(MockLowering.RootSignature.Parameter(
				property: Property(label: argument.label, typeDescription: argument.typeDescription),
				defaultExpression: defaultExpression,
				// safedi-source-rule: allow parameterWithoutEscapingNames — the initializer’s argument spells `@escaping` itself, as a name of a function type needs.
				typeSource: argument.typeDescription.autoclosureTakenWithoutThrowing.asFunctionParameter.asSource,
			))
		}
		// A public mock takes the wrapper its tree receives in place of the instance it stands for
		// (`publicMockWrapperParameterByInstance`), and binds no wrapper for it.
		let wrapperParameterByInstance = parameters.publicMockWrapperParameterByInstance
		let flatReceivedProperties = parameters.flatReceivedProperties.map { wrapperParameterByInstance[$0] ?? $0 }
		let onlyIfAvailableReceivedProperties = parameters.onlyIfAvailableReceivedProperties.map { wrapperParameterByInstance[$0] ?? $0 }
		let wrappersTakenAsParameters = Set(wrapperParameterByInstance.values.map(\.asUnwrappedProperty))
		let wrapperByInstanceBesideForwardedProperty = parameters.lazilyInstantiatedPropertyByInstanceBesideForwardedProperty
		let forwardedAndDefaultLabels = Set(forwardedParameters.map(\.name)).union(rootDefaultParameters.map(\.name))
		let treeBindingNames = Self.bindingNames(of: tree.names.rootProperties, labels: Set(tree.names.rootProperties.map(\.label)), labelMap: parameters.rootLabelMap)
		let namesDeclaredInBuilderFunctions = tree.names.namesDeclaredInBuilderFunctions
		let namedUncoveredParameters = parameters.uncoveredParameters
		// A type that generates its dependency tree takes, in its internal mock, a builder for each hole type and family of its
		// places in place of their parameters (`seamMockBuilders`), which keep the names their parameters would have had.
		let flatUncoveredParameters = parameters.flatUncoveredParameters
		let flatUncoveredNames = flatUncoveredParameters.map(\.label)
		// An internal mock's override of what only calls of other modules' public mocks receive is
		// named after the others, and apart from them and the flat received parameters, which keep their names beside it.
		let onlyPublicMockCallsReceive = parameters.onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive
		// The builders `mock()` takes for its own places and for what its calls pass up, each listed among the flat received
		// parameters by its label; the classification takes no flat parameter of what they build.
		let passedUpBuilders = parameters.seamMockBuilders.compactMap { builder -> MockLowering.RootSignature.PassedUpBuilder? in
			guard !builder.isOptional, !builder.places.isEmpty || !builder.passedUpProperties.isEmpty else { return nil }
			return MockLowering.RootSignature.PassedUpBuilder(
				label: builder.label,
				internalName: builder.internalName,
				properties: builder.passedUpProperties,
				typeSource: builder.parameterType.asSource,
				parameterType: builder.parameterType,
				defaultExpression: builder.family.holeType.builtType.isOptional ? ReservedName.nilBuilderSource : nil,
				places: builder.places,
				family: builder.family,
				adapters: builder.adapters.map { .init(property: $0.property, name: $0.name, typeDescription: $0.typeDescription) },
			)
		}
		let builderLabels = Set(passedUpBuilders.map(\.label))
		let otherFlatReceivedNames = Self.namesApart(
			preferredNames: flatReceivedProperties.map(\.label),
			// A public mock's wrapper parameter is named apart by the value it stands for, as the
			// emitter names the instance it takes as that wrapper (`publicMockWrapperParameters`).
			typeDescriptions: flatReceivedProperties.map { property in
				instantiable.generateMock == .public && property.typeDescription.lazilyInstantiatedInstanceType != nil
					? property.asValidatedForDependencyCycles.typeDescription
					: wrapperByInstanceBesideForwardedProperty[property]?.typeDescription ?? property.typeDescription
			},
			namesInScope: forwardedAndDefaultLabels
				.union(flatUncoveredNames)
				.union(builderLabels)
				.union(onlyIfAvailableReceivedProperties.filter { !onlyPublicMockCallsReceive.contains($0) }.map(\.label))
				.union(treeBindingNames),
			reservedNames: namesDeclaredInBuilderFunctions,
		)
		var flatReceivedNames = otherFlatReceivedNames
		let ownOverrides = Self.onlyIfAvailableOverrides(
			for: onlyIfAvailableReceivedProperties.filter { !onlyPublicMockCallsReceive.contains($0) },
			namedAfter: wrapperByInstanceBesideForwardedProperty,
			namesInMockScope: forwardedAndDefaultLabels.union(flatUncoveredNames).union(treeBindingNames),
			reservedNames: namesDeclaredInBuilderFunctions.union(otherFlatReceivedNames).union(builderLabels),
		)
		let overridesOnlyPublicMockCallsReceive = onlyPublicMockCallsReceive.isEmpty ? [] : Self.onlyIfAvailableOverrides(
			for: onlyIfAvailableReceivedProperties.filter { onlyPublicMockCallsReceive.contains($0) },
			namedAfter: wrapperByInstanceBesideForwardedProperty,
			namesInMockScope: forwardedAndDefaultLabels.union(flatUncoveredNames).union(treeBindingNames).union(otherFlatReceivedNames).union(builderLabels).union(ownOverrides.map(\.name)),
			reservedNames: namesDeclaredInBuilderFunctions.union(otherFlatReceivedNames).union(builderLabels),
		)
		var ownOverridesInOrder = ownOverrides.makeIterator()
		var overridesOnlyPublicMockCallsReceiveInOrder = overridesOnlyPublicMockCallsReceive.makeIterator()
		var onlyIfAvailableOverrides = onlyIfAvailableReceivedProperties.compactMap { property in
			onlyPublicMockCallsReceive.contains(property) ? overridesOnlyPublicMockCallsReceiveInOrder.next() : ownOverridesInOrder.next()
		}
		// A public mock names its parameters as the one function that names a public mock root's does
		// (`mockRootParameterNames(of:)`), whose overrides stand for the instances its wrapper parameters take the place of.
		let parameterNames: MockRootParameterNames
		if instantiable.generateMock == .public {
			parameterNames = Self.mockRootParameterNames(of: parameters)
			flatReceivedNames = parameterNames.flatReceivedNames
			onlyIfAvailableOverrides = parameterNames.onlyIfAvailableOverrides.map { override in
				guard let wrapper = wrapperParameterByInstance[override.receivedProperty] else { return override }
				// Named by the wrapper that isn't optional, as every other override is by the value it stands for, so that a forwarded
				// wrapper is found for it (`bindingOverridesAsTypeBodiesReadThem(of:)`).
				return OnlyIfAvailableOverride(receivedProperty: wrapper.asUnwrappedProperty, typeDescription: .optional(wrapper.typeDescription.unwrapped), name: override.name)
			}
		} else {
			parameterNames = MockRootParameterNames(
				treeBindingNames: treeBindingNames,
				namesDeclaredInBuilderFunctions: namesDeclaredInBuilderFunctions,
				otherFlatLabels: Array(forwardedAndDefaultLabels.union(flatUncoveredNames).union(onlyIfAvailableReceivedProperties.filter { !onlyPublicMockCallsReceive.contains($0) }.map(\.label))),
				flatReceivedNames: flatReceivedNames,
				onlyIfAvailableOverrides: onlyIfAvailableOverrides,
			)
		}
		// A wrapper a public mock takes in place of the instance is no rename: its receivers, and the types that read its
		// instance, are passed it by name (`lazilyInstantiatedBindingNameMap`).
		var renamesByLabelAndType = [String: [TypeDescription: String]]()
		for (index, (property, name)) in zip(flatReceivedProperties, flatReceivedNames).enumerated()
			where name != property.label && wrapperByInstanceBesideForwardedProperty[property] == nil
			&& wrapperParameterByInstance[parameters.flatReceivedProperties[index]] == nil
		{
			renamesByLabelAndType[property.label, default: [:]][property.typeDescription] = name
		}
		for (index, override) in onlyIfAvailableOverrides.enumerated()
			where override.name != override.receivedProperty.label && wrapperByInstanceBesideForwardedProperty[override.receivedProperty] == nil
			&& wrapperParameterByInstance[parameters.onlyIfAvailableReceivedProperties[index]] == nil
		{
			renamesByLabelAndType[override.receivedProperty.label, default: [:]][override.receivedProperty.typeDescription] = override.name
		}
		// `mock()` binds each wrapper around the instance it is passed, under a name apart from its label, which the types that
		// receive the wrapper, the mocked type included, are passed by name (`mockRootTopLevelNames`).
		let topLevelNames = Self.mockRootTopLevelNames(of: parameters, parameterNames: parameterNames)
		var lazilyInstantiatedBindings = [(name: String, value: String, boundType: TypeDescription)]()
		for (property, bindingName) in zip(topLevelNames.lazilyInstantiatedPropertiesToBind, topLevelNames.lazilyInstantiatedBindingNames) where !wrappersTakenAsParameters.contains(property) && !inputs.offeredUnread.contains(property.asUnwrappedProperty) {
			let instanceProperty = property.asValidatedForDependencyCycles
			let wrapperTypeSource = property.typeDescription.asSource
			// The parameter may be named apart from its label; an optional instance, or an override, is mapped.
			if let index = flatReceivedProperties.firstIndex(of: instanceProperty) {
				lazilyInstantiatedBindings.append((bindingName, "\(wrapperTypeSource) { \(flatReceivedNames[index]) }", property.typeDescription))
			} else if tree.mockedTypeUncoveredProperties.contains(instanceProperty),
			          let parameter = flatUncoveredParameters.first(where: { $0.property == instanceProperty })
			{
				// The instance is the parameter of a dependency the mocked type instantiates, which is always passed.
				lazilyInstantiatedBindings.append((bindingName, "\(wrapperTypeSource) { \(parameter.label) }", property.typeDescription))
			} else if let index = flatReceivedProperties.firstIndex(of: Property(label: instanceProperty.label, typeDescription: .optional(instanceProperty.typeDescription))) {
				lazilyInstantiatedBindings.append((bindingName, "\(flatReceivedNames[index]).map { instance in \(wrapperTypeSource) { instance } }", .optional(property.typeDescription)))
			} else {
				let instanceName = onlyIfAvailableOverrides.first { $0.receivedProperty.asUnwrappedProperty == instanceProperty }?.name ?? instanceProperty.label
				lazilyInstantiatedBindings.append((bindingName, "\(instanceName).map { instance in \(wrapperTypeSource) { instance } }", .optional(property.typeDescription)))
			}
		}
		let lazilyInstantiatedBindingNamesByLabelAndType = topLevelNames.lazilyInstantiatedBindingNameMap
		var uncoveredParameterNamesByLabelAndType = [String: [TypeDescription: String]]()
		for parameter in namedUncoveredParameters where parameter.label != parameter.property.label {
			uncoveredParameterNamesByLabelAndType[parameter.property.label, default: [:]][parameter.property.typeDescription] = parameter.label
		}
		var flatReceivedParameters = zip(flatReceivedProperties, flatReceivedNames).map { property, name in
			MockLowering.RootSignature.Parameter(
				property: property,
				defaultExpression: flatParameterMockDefaults[property.typeDescription]?.expression,
				name: name,
			)
		}
		// A builder a call passes up is listed among the flat received parameters by its label, once
		// for the properties it joins.
		for builder in passedUpBuilders {
			guard let property = builder.properties.first else { continue }
			let position = flatReceivedParameters.firstIndex { $0.property.label > builder.label } ?? flatReceivedParameters.endIndex
			flatReceivedParameters.insert(.init(property: property, defaultExpression: builder.defaultExpression, typeSource: builder.typeSource, name: builder.label), at: position)
		}
		var signature = MockLowering.RootSignature(
			forwardedParameters: forwardedParameters,
			rootDefaultParameters: rootDefaultParameters,
			flatReceivedParameters: flatReceivedParameters,
			uncoveredParameters: flatUncoveredParameters.map {
				MockLowering.RootSignature.Parameter(property: $0.property, defaultExpression: nil, typeSource: $0.isSendableAutoclosure ? "@autoclosure @escaping @Sendable () -> \($0.typeSource)" : $0.typeSource, name: $0.label, isSendableAutoclosure: $0.isSendableAutoclosure)
			},
			uncoveredRootParameters: flatUncoveredParameters,
			sharedValueDocumentation: flatUncoveredParameters.flatMap(\.sharedValueDocumentation),
			onlyIfAvailableOverrides: onlyIfAvailableOverrides,
			renamesByLabelAndType: renamesByLabelAndType,
			uncoveredParameterNamesByLabelAndType: uncoveredParameterNamesByLabelAndType,
			typesDeclaredEscaping: typesDeclaredEscaping,
			lazilyInstantiatedBindings: lazilyInstantiatedBindings,
			lazilyInstantiatedBindingNamesByLabelAndType: lazilyInstantiatedBindingNamesByLabelAndType,
			namesDeclaredInBuilderFunctions: namesDeclaredInBuilderFunctions,
		)
		signature.passedUpBuilders = passedUpBuilders
		signature.seamMockBuilders = parameters.seamMockBuilders
		signature.filledCallBuildersByFamilyOfSharedCall = parameters.filledCallBuildersByFamilyOfSharedCall
		signature.instancesReadThroughWrapperParameters = Set(parameters.publicMockWrapperParameterByInstance.keys)
		// An override that a type binds beneath another declaration of its label, which hides `mock()`'s binding of the
		// label there, is bound under a name apart, which the type binds the label from, as 2.4.5 binds it from the override
		// there (read review A-19: `T7`'s `v2: Q?`, beneath `T5`'s `v2: Instantiator<T6>`). Its field keeps the label. So is one
		// of the label of a place the mocked type holds, whose value `mock()` binds under it (“invalid redeclaration of
		// 'header'”, Swift 6.2).
		let propertiesOfMockedType = Set(MockLowering.mockedTypeUncoveredProperties(of: instantiable, signature: signature))
		let labelsOfPlacesOfMockedType = Set(passedUpBuilders.flatMap(\.places).filter { propertiesOfMockedType.contains($0.property) }.map(\.label))
		let namesTaken = forwardedAndDefaultLabels.union(flatUncoveredNames).union(treeBindingNames).union(flatReceivedNames).union(builderLabels).union(onlyIfAvailableOverrides.map(\.name)).union(labelsOfPlacesOfMockedType)
		let unavailableOverrides = onlyIfAvailableOverrides.filter { parameters.unavailableDependencyOverrideProperties.contains($0.receivedProperty) }
		for override in unavailableOverrides {
			signature.unavailableDependencyOverrideNames[override.receivedProperty] = override.name
		}
		let overridesNamedApart = unavailableOverrides.filter { override in
			parameters.treeNames.unavailableDependencyPropertiesHiddenBeneath.contains(override.receivedProperty) || labelsOfPlacesOfMockedType.contains(override.name)
		}
		if !overridesNamedApart.isEmpty {
			// One call for all of them reads the names taken once. A call for each would read them once for each.
			let names = ScopeGenerator.namesApart(
				preferredNames: overridesNamedApart.map(\.name),
				typeDescriptions: overridesNamedApart.map(\.typeDescription),
				namesInScope: GenerationWork.taking(namesTaken, by: .workingOutMockParameters),
				reservedNames: namesDeclaredInBuilderFunctions,
				hiddenEntries: Set(overridesNamedApart.indices),
			)
			for (override, name) in zip(overridesNamedApart, names) {
				signature.unavailableDependencyOverrideNames[override.receivedProperty] = name
			}
		}
		let propertiesForwarded = Set(forwardedParameters.map(\.property))
		let overridesOfForwardedValues = onlyIfAvailableOverrides.indices.filter { index in
			let received = onlyIfAvailableOverrides[index].receivedProperty
			return !received.typeDescription.isOptional && propertiesForwarded.contains(received.asOptionalProperty)
		}
		// The mocked type forwards a label once, so each label has one such wrapper at most. A public mock offers the wrapper
		// itself as the override.
		let wrappersOffered = Set(overridesOfForwardedValues.map { onlyIfAvailableOverrides[$0].receivedProperty.asOptionalProperty })
		let wrappersOfForwardedValues = lazilyInstantiatedBindingNamesByLabelAndType.flatMap { label, namesByType in
			namesByType.lazy.map { (property: Property(label: label, typeDescription: $0.key), name: $0.value) }.filter { propertiesForwarded.contains($0.property) && !wrappersOffered.contains($0.property) }
		}.sorted { $0.name < $1.name }
		if !overridesOfForwardedValues.isEmpty || !wrappersOfForwardedValues.isEmpty {
			let names = ScopeGenerator.namesApart(
				preferredNames: (overridesOfForwardedValues.map { onlyIfAvailableOverrides[$0].name } + wrappersOfForwardedValues.map(\.name)).map { "\($0)_override".spelledAsJoinedIdentifier },
				typeDescriptions: overridesOfForwardedValues.map { onlyIfAvailableOverrides[$0].typeDescription } + wrappersOfForwardedValues.map(\.property.typeDescription),
				namesInScope: namesTaken.union(lazilyInstantiatedBindings.map(\.name)),
				reservedNames: namesDeclaredInBuilderFunctions,
			)
			for (index, name) in zip(overridesOfForwardedValues, names) {
				signature.onlyIfAvailableOverrides[index].nameBesideForwardedValue = name
			}
			for (wrapper, name) in zip(wrappersOfForwardedValues, names.dropFirst(overridesOfForwardedValues.count)) {
				signature.wrapperNamesBesideForwardedValues[wrapper.property] = name
			}
		}
		signature.closureNamesApart = signature.namingClosuresApart
		// A type beneath can’t receive the instance of a wrapper that the mocked type forwards.
		// The overrides' bindings, and the receives of parameters and overrides named apart, are
		// `mock()`'s and the walk's (`lowerMockRootWithTree(of:context:)`).
		return signature
	}

	/// What the names of `mock()`'s parameters are chosen from in the tree of a mock root: its bindings, the names its
	/// builder functions declare, and the `@Instantiated` dependencies the mock cannot build.
	struct TreeNames {
		/// What the classification reads of the tree.
		let names: ScopeGenerator.MockTreeNames
		/// The `@Instantiated` dependencies of the mocked type itself that the mock cannot build.
		let mockedTypeUncoveredProperties: Set<Property>
	}
}

/// What the classification of a mock's parameters (`ScopeGenerator.mockRootParameters(instantiable:mockDefaults:treeNames:inputs:)`)
/// reads of its mock root beside its tree's names. A mock root's generator fills it from itself
/// (`ScopeGenerator.mockRootParameterInputs(of:)`); a mock root's world fills it before any tree is built, where it can.
/// Each field is a plain value, so another reader can fill it.
struct MockRootParameterInputs {
	/// What the root's tree receives from above it, each in the most explicit spelling its receivers give.
	let receivedProperties: Set<Property>
	/// Of those, what some receiver requires.
	let requiredReceivedProperties: Set<Property>
	/// Of those, what every receiver receives only if available, unwrapped.
	let onlyIfAvailableUnwrappedReceivedProperties: Set<Property>
	/// The names the root's tree declares `@escaping`.
	let typesDeclaredEscaping: Set<TypeDescription>
	/// What the root's scope declares (`Scope.propertiesToDeclare`).
	let propertiesToDeclare: Set<Property>
	/// What only the calls of other modules' public mocks in the tree receive.
	let receivedOnlyByPublicMockCalls: Set<Property>
	/// What those calls pass.
	let passedByPublicMockCalls: Set<Property>
	/// The labels of `passedByPublicMockCalls` a receiver reads inside a `@Sendable` function, for an internal mock.
	let passedByPublicMockCallLabelsReadInsideSendableFunctions: Set<String>
	/// The builders a public mock's tree takes, or `nil`: a world's inputs hold none, which a public mock's plan read from its
	/// world sets to the builders its facts shape.
	var mockBuilders: DependencyTreeGenerator.ShapedBuilders?
	/// Of `receivedProperties`, unwrapped, what nothing in the tree reads: no type requires it, each that receives it only if
	/// available gets `nil` (`TypeFactsReceives.offeredUnread`), and no type instantiates it where the mock can’t build it.
	private(set) var offeredUnread: Set<Property>

	/// These inputs, where a type of the tree reads what `names` says it instantiates and the mock can’t build.
	func readingUnbuiltDependencies(of names: ScopeGenerator.MockTreeNames) -> MockRootParameterInputs {
		guard !offeredUnread.isEmpty else { return self }
		var inputs = self
		for property in names.uncoveredDependencies.map(\.dependency.property) + names.unavailableDependencyProperties {
			let unwrapped = property.asUnwrappedProperty
			inputs.offeredUnread.remove(unwrapped)
			inputs.offeredUnread.remove(unwrapped.asValidatedForDependencyCycles)
		}
		return inputs
	}

	/// Of `overrides`, those something in the tree reads, as themselves or through a wrapper of them. `mock()` binds no
	/// other, since the compiler warns of a value nothing reads.
	func overridesRead(among overrides: [ScopeGenerator.OnlyIfAvailableOverride]) -> [ScopeGenerator.OnlyIfAvailableOverride] {
		guard !offeredUnread.isEmpty else { return overrides }
		var received = Set<Property>()
		var read = Set<Property>()
		for property in receivedProperties.lazy.map(\.asUnwrappedProperty) {
			received.insert(property.asValidatedForDependencyCycles)
			if !offeredUnread.contains(property) {
				read.insert(property.asValidatedForDependencyCycles)
			}
		}
		return overrides.filter { override in
			let instance = override.receivedProperty.asUnwrappedProperty.asValidatedForDependencyCycles
			return !received.contains(instance) || read.contains(instance)
		}
	}
}
