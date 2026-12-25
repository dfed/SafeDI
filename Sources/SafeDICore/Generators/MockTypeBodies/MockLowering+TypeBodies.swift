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
	/// - Throws: Where a type's function needs a value that `mock()` neither takes nor makes.
	static func typeBodyStatements(of instantiable: Instantiable, from types: MockTypeBodies, bindings: RootBindings, publicMock: PublicMockRootNames?, builders: [MockFilledCallBuilder.Family: MockFilledCallBuilder]) throws -> (statements: RootStatements, fulfillers: Set<FulfillerImports.Fulfiller>)? {
		guard let position = types.root(of: instantiable) else { return nil }
		let module = types.module
		let reads = types.reads(ofRoot: module.roots[position], attributes: instantiable.mockAttributes)
		try reads.throwMissingValue(in: module, root: instantiable)
		let types = types.enteringPlaces(ofMockWriting: reads)
		let form = MockTypeCodeForm(of: types, publicMock: publicMock, builders: builders)
		let formsOfPlaces = Set(reads.functions.filter { types.places.takesPlaces[$0.body] }.map { types.places.form(ofBody: $0.body) })
		var moduleEnteredPlacesUse = formsOfPlaces.isEmpty ? nil : types.places.use
		moduleEnteredPlacesUse?.forms = formsOfPlaces
		var lines = types.closuresOfValues(readBy: reads, ofRoot: position).map { "\(TypeKeyBody.rootStatementIndentation)\($0.line)" }
		lines += [MockEnteredPlacesDeclarationForm.plain, .sendableBesidePlain].filter(formsOfPlaces.contains).map { "\(TypeKeyBody.rootStatementIndentation)let \($0.noneEnteredName) = \($0.enteredTypeName)(\(ReservedName.mockEnteredConfigurationMemberName): ())" }
		lines += overrideAloneLines(of: module.bodies[module.roots[position]], reads: reads)
		let statements = try RootCode(of: reads, in: module, writtenAs: form).statements()
		if !statements.isEmpty {
			lines.append(GeneratedCode.lines(statements).spelled())
		}
		MockRootTreeChecksObservation.observesMockFromTypeBodies?(instantiable.concreteInstantiable.asSource)
		if let observer = NodeRecordsObservation.observer {
			var report = NodeRecordsReport(root: instantiable.concreteInstantiable.asSource, refusal: nil, everyRefusal: [], isLaidOutFromNodeRecords: true, differences: [], recordCount: reads.functions.count, treeForcers: [])
			report.isMockRoot = true
			observer(report)
		}
		return (
			(
				statements: lines.joined(separator: "\n"),
				surface: types.configurations.surface(ofRoot: position, in: module, places: types.places),
				bindings: bindings,
				calledHomeRows: types.calledHomes(of: reads),
				homeClaims: nil,
				callsOwnHome: false,
				moduleEnteredPlacesUse: moduleEnteredPlacesUse,
			),
			types.fulfillers(of: reads),
		)
	}

	/// What binds each override that a type beneath `root` reads without the value it stands in front of
	/// (`TypeBody.OverrideAlone`), in the order `mock()` declares them. The work grows with what the root's own calls hand,
	/// in a mock that has such an override.
	private static func overrideAloneLines(of root: TypeBody, reads: RootReads) -> [String] {
		guard !root.overridesAlone.isEmpty else { return [] }
		GenerationWork.record(root.calls.reduce(root.forwarded.count) { $0 + $1.answers.count }, by: .readingForwardedValuesOfOverrides)
		var positionsRead = Set<Int>()
		for call in root.calls where !call.isInPlace {
			let called = reads.function(ofBody: call.body)
			for case let (row, .forwarded(position)) in call.answers.enumerated() where reads.rows[reads.index(ofRow: Int32(row), in: called)].exists {
				positionsRead.insert(Int(position))
			}
		}
		return root.forwarded.indices.compactMap { position in
			guard positionsRead.contains(position), let override = root.overridesAlone[position] else { return nil }
			return "\(TypeKeyBody.rootStatementIndentation)let \(override.name): \(root.forwarded[position].typeDescription.asSource) = \(ReservedName.mockOverridesParameterName).\(override.memberName)"
		}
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
					declarationLocation: root.declarationLocation,
				))
			} else {
				throw DependencyTreeGenerator.DependencyTreeGeneratorError.notLaidOut(
					.mockValueMissing(value: value.property.asSource, type: root.concreteInstantiable.asSource),
					root: root,
				)
			}
		}
	}
}
