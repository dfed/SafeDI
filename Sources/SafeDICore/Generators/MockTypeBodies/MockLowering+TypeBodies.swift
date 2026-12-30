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
	/// The statements of the mock of `instantiable`, written from the bodies of the module's types, and what its file imports
	/// for them; `nil` where `types` holds no root of it.
	/// - Parameter publicMock: What the root of a public mock names; `nil` for an internal mock.
	/// - Parameter builders: The builders the mock takes for the places its calls of other modules' public mocks fill.
	/// - Throws: Where a type's function needs a value that `mock()` neither takes nor makes, or would leave out a builder that
	///   `mock()` takes.
	static func typeBodyStatements(of instantiable: Instantiable, from types: MockTypeBodies, bindings: RootBindings, publicMock: PublicMockRootNames?, builders: [MockFilledCallBuilder.Family: MockFilledCallBuilder]) throws -> (statements: RootStatements, fulfillers: Set<FulfillerImports.Fulfiller>)? {
		guard let position = types.root(of: instantiable) else { return nil }
		let module = types.module
		var reads = types.reads(ofRoot: module.roots[position], attributes: instantiable.mockAttributes)
		try reads.throwPlacesLostInFills(in: module, root: instantiable)
		try reads.throwMissingValue(in: module, root: instantiable)
		let types = types.enteringPlaces(ofMockWriting: reads)
		let hiddenValues = types.valuesKeptByLoops.hidden(inMockWriting: reads, of: module)
		reads.leaveOut(hiddenValues.rowsLeftOut)
		let slotsFollowingNearestLeftOut = types.places.slotsFollowingNearestLeftOut(ofMockWriting: reads, isPublic: publicMock != nil, in: module)
		let form = MockTypeCodeForm(of: types, publicMock: publicMock, builders: builders, bodiesWithoutOverrides: publicMock == nil ? types.places.bodiesWithoutOverrides(ofMockWriting: reads, in: module) : nil, slotsFollowingNearestLeftOut: slotsFollowingNearestLeftOut, hiddenValues: hiddenValues)
		let formsOfPlaces = Set(reads.functions.filter { types.places.takesPlaces[$0.body] }.map { types.places.form(ofBody: $0.body) })
		var moduleEnteredPlacesUse = formsOfPlaces.isEmpty ? nil : types.places.use
		moduleEnteredPlacesUse?.forms = formsOfPlaces
		moduleEnteredPlacesUse?.findsNearestLeftOut = !slotsFollowingNearestLeftOut.isEmpty
		if publicMock != nil, !slotsFollowingNearestLeftOut.isEmpty {
			let bodiesTakingPlaces = reads.functions.map(\.body).filter { types.places.takesPlaces[$0] }
			GenerationWork.record(bodiesTakingPlaces.reduce(0) { $0 + module.bodies[$1].calls.count }, by: .findingPlacesOfMockTypes)
			moduleEnteredPlacesUse?.findsNearestLeftOutInPlainPlaces = bodiesTakingPlaces.contains { body in
				zip(module.bodies[body].calls, types.places.calls[body]).contains { call, entered in
					!types.places.takesSendablePlaces[Int(call.body)] && form.followsNearestLeftOut(entered, calling: Int(call.body))
				}
			}
		}
		moduleEnteredPlacesUse?.hidesValues = !hiddenValues.valuesAskedFor.isEmpty
		moduleEnteredPlacesUse?.keepsValuesHidden = !hiddenValues.valuesAskedFor.isEmpty && reads.functions.contains { module.bodies[$0.body].calls.contains { !hiddenValues.valuesHidden(by: $0).forGood.isEmpty } }
		var lines = types.closuresOfValues(readBy: reads, ofRoot: position).map { "\(RootCode.rootStatementIndentation)\($0.line)" }
		lines += [MockEnteredPlacesDeclarationForm.plain, .sendableBesidePlain].filter(formsOfPlaces.contains).map { "\(RootCode.rootStatementIndentation)let \($0.noneEnteredName) = \($0.enteredTypeName)(\(ReservedName.mockEnteredConfigurationMemberName): ())" }
		var rootCode = RootCode(of: reads, in: module, writtenAs: form)
		try rootCode.declareFunctionsForActorsOnce()
		let body = try rootCode.body()
		if !body.isEmpty {
			lines.append(body)
		}
		var bindings = bindings
		bindings.namesOfValuesUnread = reads.namesUnreadByRoot
		return (
			(
				statements: lines.joined(separator: "\n"),
				surface: types.configurations.surface(ofRoot: position, in: module, places: types.places),
				bindings: bindings,
				calledHomeRows: types.calledHomes(of: reads),
				moduleEnteredPlacesUse: moduleEnteredPlacesUse,
			),
			types.fulfillers(of: reads),
		)
	}
}

extension MockLowering.RootSignature {
	/// What the mocked type instantiates only if available, nothing builds and no override of `mock()` sets, among the
	/// `nodes` of the root's level: its construction is passed `nil`, whatever a type beneath it requires under the label.
	func propertiesWithoutOverride(amongUnavailable nodes: [MockLowering.LevelNode]) -> Set<Property> {
		let overridden = Set(onlyIfAvailableOverrides.map(\.receivedProperty))
		return Set(nodes.compactMap { node in
			switch node {
			case let .property(property, isUnavailableDependency): isUnavailableDependency && !overridden.contains(property) ? property : nil
			case .alias, .other: nil
			}
		})
	}

	/// The signature with the overrides of what `instantiable` itself instantiates and nothing can build bound under their
	/// own names. A name apart keeps such a binding from a function nested beneath another declaration of its label, which
	/// hides it there; a function written from the bodies takes the value as a parameter where it declares the label itself.
	///
	/// `instantiable` may forward the optional form of what the types beneath it receive only if available under another name.
	/// An app hands them the forwarded value, so that value stands in for the override while nobody sets it. A forwarded
	/// lazy wrapper stands in so for the wrapper that the mock makes of an override.
	func bindingOverridesAsTypeBodiesReadThem(of instantiable: Instantiable) -> Self {
		let instantiated = Set(instantiable.dependencies.filter(\.source.isInstantiated).map(\.property))
		var signature = self
		for override in onlyIfAvailableOverrides where instantiated.contains(override.receivedProperty) && unavailableDependencyOverrideNames[override.receivedProperty] != nil {
			signature.unavailableDependencyOverrideNames[override.receivedProperty] = override.name
		}
		// One look-up per override, however many properties the mocked type forwards.
		var forwardedNames = [Property: String]()
		for forwarded in forwardedParameters {
			forwardedNames[forwarded.property] = forwarded.name
		}
		for index in onlyIfAvailableOverrides.indices where !onlyIfAvailableOverrides[index].receivedProperty.typeDescription.isOptional {
			signature.onlyIfAvailableOverrides[index].forwardedParameterName = forwardedNames[onlyIfAvailableOverrides[index].receivedProperty.asOptionalProperty]
		}
		let labelsByBindingName = Dictionary(lazilyInstantiatedBindingNamesByLabelAndType.flatMap { label, names in names.values.map { ($0, label) } }, uniquingKeysWith: { first, _ in first })
		for index in lazilyInstantiatedBindings.indices {
			let binding = lazilyInstantiatedBindings[index]
			guard let label = labelsByBindingName[binding.name], let forwarded = forwardedNames[Property(label: label, typeDescription: binding.boundType)] else { continue }
			signature.lazilyInstantiatedBindings[index].value = "\(binding.value) ?? \(forwarded)"
		}
		GenerationWork.record(forwardedParameters.count + onlyIfAvailableOverrides.count + lazilyInstantiatedBindings.count, by: .readingForwardedValuesOfOverrides)
		return signature
	}
}

extension RootReads {
	/// - Throws: Where a type that a public mock builds for another module’s place would get `nil` in place of what the builder that
	///   `mock()` takes makes, though a type around it there reads that builder: every such place.
	func throwPlacesLostInFills(in module: TypeBodies, root: Instantiable) throws {
		var reported = Set<PlaceLostInFill>()
		let errors = functions.flatMap { module.bodies[$0.body].placesLostInFill }.filter { reported.insert($0).inserted }.map { place in
			DependencyTreeGenerator.DependencyTreeGeneratorError.unreachableMockBuilder(.init(
				mockedType: root.concreteInstantiable,
				builtAgainType: place.heldType,
				holeType: place.holeType,
				reason: .heldAsValue(by: place.holder, property: place.heldProperty, namesFulfillingType: place.namesFulfillingType),
				declarationLocation: place.declarationLocation,
			))
		}
		if let error = DependencyTreeGenerator.DependencyTreeGeneratorError.reportingAll(of: errors) {
			throw error
		}
	}

	/// - Throws: Where the mock needs a value that `mock()` neither takes nor makes: the first, in the order its own body
	///   reads them. A value that a function further in needs and no caller has is one the mock's own body reads from above.
	func throwMissingValue(in module: TypeBodies, root: Instantiable) throws {
		let needed = module.bodies[functions[0].body].rows
		if let missing = needed.indices.first(where: { needed[$0].isRequired && !rows[$0].exists }) {
			let value = module.values[Int(needed[missing].value)]
			if let key = value.level?.keys.last, !key.isSendable {
				// `mock()` hands the levels of its builders to every type it builds, except where a `@Sendable` function builds
				// the type and the builder is plain.
				throw DependencyTreeGenerator.DependencyTreeGeneratorError.unreachableMockBuilder(.init(
					mockedType: root.concreteInstantiable,
					builtAgainType: key.describedType ?? root.concreteInstantiable,
					holeType: key.holeType,
					reason: .builtInSendableFunction,
					declarationLocation: root.declarationLocation,
				))
			} else {
				throw DependencyTreeGenerator.DependencyTreeGeneratorError.notLaidOut(
					.mockValueMissing(value: value.property.asSource, type: root.concreteInstantiable.asSource),
					root: root,
				)
			}
		}
		try throwValueMissingBesideLazyOne(in: module, root: root)
	}

	/// The instance of a lazy value that may be missing can’t be read by value (`form(of:givenBy:)`), so a type that reads it
	/// only if available gets `nil`. A mock that hands a place a value bound beside the mocked type’s own label is refused
	/// rather than built with that `nil`.
	/// - Throws: For the first such value, where a type of the mock reads the instance of a lazy value that nothing hands it.
	private func throwValueMissingBesideLazyOne(in module: TypeBodies, root: Instantiable) throws {
		let body = module.bodies[functions[0].body]
		guard body.items.contains(where: \.isBuiltBesideOwnLabel) else { return }
		let instances = Set(body.items.lazy.filter(\.property.typeDescription.isOptional).compactMap { item in
			item.property.asUnwrappedProperty.typeDescription.lazilyInstantiatedInstanceType.map { Property(label: item.property.label, typeDescription: $0) }
		})
		// The mocked type itself has the instance only where the mock binds it too, for a type that requires it.
		let isMissingForMockedType = root.dependencies.contains { dependency in
			instances.contains(dependency.property.asUnwrappedProperty) && !body.items.contains { $0.boundProperty == dependency.property.asUnwrappedProperty }
		}
		let isMissingBeneath = body.rows.indices.contains { !rows[$0].exists && instances.contains(module.values[Int(body.rows[$0].value)].property.asUnwrappedProperty) }
		guard isMissingForMockedType || isMissingBeneath else { return }
		/// The value beside the mocked type’s own label that `answer` hands to what doesn’t take its optional.
		func builtBesideOwnLabel(answering value: Int32, by answer: TypeBody.Answer) -> TypeBody.Item? {
			guard case let .item(index) = answer else { return nil }
			let item = body.items[Int(index)]
			let value = module.values[Int(value)]
			return item.isBuiltBesideOwnLabel && item.property.typeDescription.isOptional && !value.acceptsOptional && value.property == item.boundProperty ? item : nil
		}
		let handed = body.reads.lazy.filter(\.isRequired).compactMap { builtBesideOwnLabel(answering: $0.value, by: $0.answer) }.first
			?? body.calls.lazy.flatMap { call in zip(module.bodies[Int(call.body)].rows, call.answers) }.filter(\.0.isRequired).compactMap { builtBesideOwnLabel(answering: $0.0.value, by: $0.1) }.first
		if let handed {
			throw DependencyTreeGenerator.DependencyTreeGeneratorError.notLaidOut(
				.mockValueMissing(value: handed.boundProperty.asSource, type: root.concreteInstantiable.asSource),
				root: root,
			)
		}
	}
}
