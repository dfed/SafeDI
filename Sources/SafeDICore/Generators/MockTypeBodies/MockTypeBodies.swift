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

/// The bodies of the types a module's mocks build (`TypeBodies`), with what each mock adds to them: the configurations
/// that override how a type is built, and the places the loops of the module's types enter (`MockTypePlaces`).
///
/// Made once for the module, in the driver's serial phase, and read by every mock root's lowering. The work and the memory
/// grow with the module's declarations; what a root adds is its own (`RootReads`).
struct MockTypeBodies: Sendable {
	/// - Parameter roots: The module's mock roots, in type order.
	/// - Returns: `nil` where the module holds something these bodies do not build yet; its mocks then keep their node
	///   records, all of them, since the mocks of a module share its types' configurations.
	init?(of roots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)], cycleEdges: Set<ScopeGenerator.CycleEdge>, handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]], sendableConfigurationTypeNames: Set<String>, declaredTypeNames: DeclaredTypeNames, isDeclaredInModule: (Instantiable) -> Bool) throws {
		var boundByRoots = [TypeBody.RootBindings]()
		for (instantiable, unbuilt) in roots {
			guard Self.supports(unbuilt, of: instantiable), let bound = Self.bindings(of: unbuilt, of: instantiable) else { return nil }
			boundByRoots.append(bound)
		}
		var typeFacts = TypeFactsModuleSet()
		let declarations = typeFacts.declarations(of: roots.map(\.unbuilt.worldRoot.scope), forMockGeneration: true)
		guard declarations.graph.nodes.allSatisfy(Self.supports) else { return nil }
		module = try TypeBodies(of: declarations, boundByRoots: boundByRoots, declaredTypeNames: declaredTypeNames, instantiables: [:])
		self.sendableConfigurationTypeNames = sendableConfigurationTypeNames
		for (position, (instantiable, _)) in roots.enumerated() {
			rootByMockedType[instantiable.concreteInstantiable] = position
		}
		// A read in a type's function finds the nearest declaration of its label and type, where a value only the mock takes
		// is meant.
		let valuesOfMocks = Set(roots.flatMap { $0.unbuilt.signature.uncoveredParameters.map(\.property) })
		guard module.bodies.allSatisfy({ body in
			body.isRoot || valuesOfMocks.isEmpty || !(body.items.map(\.property) + body.forwarded).contains(where: valuesOfMocks.contains)
		}) else { return nil }
		typesBuiltAsTwo = TypesBuiltAsTwo(in: module)
		places = MockTypePlaces(of: module, cycleEdges: cycleEdges, readsFieldBeforeNearest: !typesBuiltAsTwo.isEmpty)
		placesOfMocksBuildingEachTypeAsOne = typesBuiltAsTwo.isEmpty ? nil : MockTypePlaces(of: module, cycleEdges: cycleEdges, readsFieldBeforeNearest: false)
		guard places.canBeHanded(in: module, sendableConfigurationTypeNames: sendableConfigurationTypeNames) else { return nil }
		homes = MockTypeHomes(of: module, roots: roots.map { (mockedType: $0.instantiable.concreteInstantiable, scope: $0.unbuilt.worldRoot.scope) }, places: places, sendableConfigurationTypeNames: sendableConfigurationTypeNames, isDeclaredInModule: isDeclaredInModule)
		unprovidedValues = MockUnprovidedValues(of: module, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		configurations = MockTypeConfigurations(of: module, places: places, homes: homes, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
	}

	let module: TypeBodies
	/// The places the module's mocks enter, where one of them builds a type of its loops as two types those of such a mock.
	/// Every function that takes other places takes these too.
	private(set) var places: MockTypePlaces
	/// The places of the module's other mocks, where some mock may build a type of its loops as two types.
	private let placesOfMocksBuildingEachTypeAsOne: MockTypePlaces?
	private let typesBuiltAsTwo: TypesBuiltAsTwo
	let configurations: MockTypeConfigurations
	let homes: MockTypeHomes
	let unprovidedValues: MockUnprovidedValues
	/// The types whose configurations store their members as `@Sendable` closures
	/// (`ScopeGenerator.MockContext.sendableConfigurationTypeNames`).
	let sendableConfigurationTypeNames: Set<String>
	/// The position of each mocked type's root among the module's.
	private var rootByMockedType = [TypeDescription: Int]()

	/// The position of the root of `instantiable`'s mock.
	func root(of instantiable: Instantiable) -> Int? {
		rootByMockedType[instantiable.concreteInstantiable]
	}

	/// The module's bodies as the mock that writes the functions of `reads` enters the places: whether it builds a type of
	/// its loops as two types decides which override a type built again takes (`TypesBuiltAsTwo`).
	///
	/// Asked only where some mock of the module may build one so. The work grows with the functions the mock itself writes.
	func enteringPlaces(ofMockWriting reads: RootReads) -> Self {
		guard let placesOfMocksBuildingEachTypeAsOne else { return self }
		let loops = Set(reads.functions.lazy.map { module.bodies[$0.body] }.filter(\.isInLoopOfCalls).map(\.loopOfCalls))
		GenerationWork.record(reads.functions.count, by: .findingLoopsOfMock)
		guard !typesBuiltAsTwo.areBuilt(inLoops: loops) else { return self }
		var types = self
		types.places = placesOfMocksBuildingEachTypeAsOne
		return types
	}

	// MARK: What the bodies build

	private static func supports(_ root: UnbuiltMockRoot, of instantiable: Instantiable) -> Bool {
		let signature = root.signature
		return instantiable.generateMock != .public
			&& signature.passedUpBuilders.isEmpty
			&& signature.seamMockBuilders.isEmpty
			&& signature.instancesReadThroughWrapperParameters.isEmpty
			&& signature.labelsPassedNilByPublicMockCalls.isEmpty
			&& !signature.parameters.contains(where: \.isSendableAutoclosure)
			&& root.treeNames.names.unavailableDependencyPropertiesUncertainVisitsName.isEmpty
	}

	private static func supports(_ declaration: TypeFactsDeclaration) -> Bool {
		let scope = declaration.scope
		return declaration.key.leaf != .hole
			&& !declaration.key.isFill
			&& scope.seamCall == nil
			&& scope.publicMockCall == nil
			&& scope.builtInlineSeamComment == nil
	}

	/// What `mock()` binds before the root's items, and the names it binds apart from their labels. `nil` where two of its
	/// values are of one label and type.
	private static func bindings(of root: UnbuiltMockRoot, of instantiable: Instantiable) -> TypeBody.RootBindings? {
		let signature = root.signature.bindingOverridesAsTypeBodiesReadThem(of: instantiable)
		var bindings = TypeBody.RootBindings()
		var positionByValue = [Property: Int]()
		func bind(_ property: Property, as name: String, from origin: TypeBody.ValueOrigin) -> Bool {
			guard positionByValue.updateValue(bindings.values.count, forKey: property) == nil else { return false }
			bindings.values.append(property)
			bindings.origins.append(origin)
			if name != property.label {
				bindings.namesApart[property] = name
			}
			return true
		}
		let dependencyByLabel = Dictionary(instantiable.dependencies.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first })
		let forwarded = Set(signature.forwardedParameters.map(\.property))
		let received = Set(signature.flatReceivedParameters.map(\.property))
		for parameter in signature.forwardedParameters + signature.flatReceivedParameters + signature.uncoveredParameters {
			let property = parameter.property
			let origin: TypeBody.ValueOrigin = if received.contains(property), !property.typeDescription.isOptional, forwarded.contains(property.asOptionalProperty) {
				.takenInFrontOfForwarded
			} else if dependencyByLabel[property.label]?.declares(property) == true {
				.declaredByType
			} else {
				.takenForTypesBeneath
			}
			guard bind(property, as: parameter.name, from: origin) else { return nil }
		}
		for override in signature.onlyIfAvailableOverrides {
			let property = Property(label: override.receivedProperty.label, typeDescription: override.typeDescription)
			if override.forwardedParameterName != nil, let position = positionByValue[property] {
				bindings.namesHandedOn[property] = override.name
				bindings.origins[position] = .declaredByTypeBehindOverride
				bindings.overridesAlone[bindings.values.count] = TypeBody.OverrideAlone(
					name: MockTypeCodeForm.localName(ofOverrideAlone: override.name),
					memberName: override.name,
				)
				bindings.values.append(property)
				bindings.origins.append(.overrideOfOnlyIfAvailable)
				continue
			}
			// A value of the same label and type that the mock takes for a type that instantiates it is another value: that type
			// and those it builds read it, and every other type reads the override (`TypeBodies.valuesInOrder`).
			guard bind(property, as: signature.unavailableDependencyOverrideNames[override.receivedProperty] ?? override.name, from: .overrideOfOnlyIfAvailable) else { return nil }
		}
		let propertiesPassedNil = MockLowering.rootUnavailableProperties(of: instantiable, signature: signature, nodeProperties: MockLowering.nodeProperties(of: root.rootLevelNodes), receivesPassedNil: root.worldRoot.receivesPassedNil)
		let overrides = Set(signature.onlyIfAvailableOverrides.map { Property(label: $0.receivedProperty.label, typeDescription: $0.typeDescription).instanceOrValue })
		bindings.overridesReceived = Set(instantiable.dependencies.lazy.filter { $0.source == .received(onlyIfAvailable: true) && !propertiesPassedNil.contains($0.property) }.map(\.property.instanceOrValue)).intersection(overrides)
		for (label, namesByType) in signature.lazilyInstantiatedBindingNamesByLabelAndType.sorted(by: { $0.key < $1.key }) {
			for (type, name) in namesByType.sorted(by: { $0.key < $1.key }) {
				let wrapper = Property(label: label, typeDescription: type)
				// A wrapper around an override is that override in the form a type reads it lazily in.
				if forwarded.contains(wrapper), let position = positionByValue[wrapper] {
					// The mocked type itself is constructed with the override too, as on 2.4.6.
					bindings.namesApart[wrapper] = name
					bindings.origins[position] = .declaredByTypeBehindOverride
					continue
				}
				let isAroundOverride = positionByValue[wrapper.asValidatedForDependencyCycles].map { bindings.origins[$0].isOverride } ?? false
				guard bind(wrapper, as: name, from: isAroundOverride ? .overrideOfOnlyIfAvailable : .takenForTypesBeneath) else { return nil }
			}
		}
		for (position, (property, loop)) in zip(root.childrenInBuildOrder, root.loopsOfChildren).enumerated() {
			bindings.placesOfChildren[property] = TypeBody.ChildPlace(position: position, loop: loop)
		}
		let levelNames = MockLowering.rootLevelDeclarations(of: instantiable, signature: signature, rootLevelNodes: root.rootLevelNodes).names
		for (label, namesByType) in levelNames.namesApart {
			for (type, name) in namesByType where positionByValue[Property(label: label, typeDescription: type)] == nil {
				bindings.namesApart[Property(label: label, typeDescription: type)] = name
			}
		}
		return bindings
	}
}
