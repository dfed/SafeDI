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
	/// The module's mock roots, in type order, with what each binds.
	struct BoundRoots {
		init(_ roots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)]) {
			var typeFacts = TypeFactsModuleSet()
			declarations = typeFacts.declarations(of: roots.map(\.unbuilt.worldRoot.scope), forMockGeneration: true)
			closuresOfTakenValues = MockTypeBodies.closuresOfTakenValues(of: roots.map(\.unbuilt.signature), in: declarations)
			buildersOfFillPlaces = MockTypeBodies.buildersOfFillPlaces(of: roots.map(\.unbuilt.signature))
			for (instantiable, unbuilt) in roots {
				let closuresOfValues = MockTypeBodies.closuresOfValues(takenBy: unbuilt.signature, amongClosuresOfTakenValues: closuresOfTakenValues)
				let bound = MockTypeBodies.bindings(of: unbuilt, of: instantiable, closuresOfValues: closuresOfValues, amongClosuresOfTakenValues: closuresOfTakenValues, buildersOfFillPlaces: buildersOfFillPlaces)
				boundByRoots.append(bound)
				closuresOfValuesByRoot.append(closuresOfValues)
			}
			self.roots = roots
		}

		fileprivate let roots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)]
		fileprivate let declarations: TypeFactsModuleDeclarations
		fileprivate let closuresOfTakenValues: [Property: TypeBodies.ClosuresOfTakenValue]
		fileprivate let buildersOfFillPlaces: [Property: TypeBodies.BuildersOfFillPlace]
		fileprivate private(set) var boundByRoots = [TypeBody.RootBindings]()
		fileprivate private(set) var closuresOfValuesByRoot = [[ClosureOfValue]]()
	}

	init(of bound: BoundRoots, cycleEdges: Set<ScopeGenerator.CycleEdge>, handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]], sendableConfigurationTypeNames: Set<String>, declaredTypeNames: DeclaredTypeNames, instantiables: [TypeDescription: Instantiable], mentionedDeclarations: @escaping @Sendable () -> TypeAccessProof.MentionedDeclarations, foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock], isDeclaredInModule: (Instantiable) -> Bool) throws {
		let roots = bound.roots
		var holeTypesOfBuilders = Set(roots.flatMap { $0.unbuilt.signature.inlinePlaceBuildersByFamily.keys.map(\.holeType) })
		if roots.contains(where: { $0.instantiable.generateMock == .public }) {
			// A public mock's plan, made for its file, takes builders for what its calls fill.
			for node in bound.declarations.graph.nodes {
				holeTypesOfBuilders.formUnion(node.scope.publicMockCall?.calledBuilders.builders.lazy.map(\.enumKey.holeType) ?? [])
			}
		}
		module = try TypeBodies(of: bound.declarations, boundByRoots: bound.boundByRoots, closuresOfTakenValues: bound.closuresOfTakenValues, buildersOfFillPlaces: bound.buildersOfFillPlaces, placesOfInlineMocks: foreignPublicMocks.isEmpty ? [] : holeTypesOfBuilders, declaredTypeNames: declaredTypeNames, instantiables: instantiables, mentionedDeclarations: mentionedDeclarations)
		closuresOfValuesByRoot = bound.closuresOfValuesByRoot
		self.sendableConfigurationTypeNames = sendableConfigurationTypeNames
		for (position, (instantiable, _)) in roots.enumerated() {
			if instantiable.concreteInstantiable.asSource == "PlantedRemovedPlace" {
				fatalError("removed place reached: the planted app")
			}
			if rootByMockedType[instantiable.concreteInstantiable] != nil {
				fatalError("removed place reached: two mocks of one type")
			}
			rootByMockedType[instantiable.concreteInstantiable] = position
		}
		typesBuiltAsTwo = TypesBuiltAsTwo(in: module)
		bodiesBuildingActors = MockTypeHomes.bodiesBuildingActors(in: module)
		places = MockTypePlaces(of: module, cycleEdges: cycleEdges, readsFieldBeforeNearest: !typesBuiltAsTwo.isEmpty, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		placesOfMocksBuildingEachTypeAsOne = typesBuiltAsTwo.isEmpty ? nil : MockTypePlaces(of: module, cycleEdges: cycleEdges, readsFieldBeforeNearest: false, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		inlinePlaces = try MockInlinePlaces(of: module, takingBuildersFor: holeTypesOfBuilders, foreignPublicMocks: foreignPublicMocks)
		loopsWithSendableWay = MockLoopsWithSendableWay(in: module, buildsPlacesInline: !inlinePlaces.bodies.isEmpty)
		homes = MockTypeHomes(of: module, roots: roots.filter { $0.instantiable.generateMock != .public }.map { (mockedType: $0.instantiable.concreteInstantiable, scope: $0.unbuilt.worldRoot.scope) }, places: places, inlinePlaces: inlinePlaces, sendableConfigurationTypeNames: sendableConfigurationTypeNames, isDeclaredInModule: isDeclaredInModule)
		let closuresOfPlainValuesByRoot = zip(module.roots, closuresOfValuesByRoot).reduce(into: [Int: Set<Property>]()) { closures, root in
			closures[root.0] = Set(root.1.lazy.filter(\.isOfPlainValue).map(\.closure))
		}
		unprovidedValues = MockUnprovidedValues(of: module, closuresOfPlainValuesByRoot: closuresOfPlainValuesByRoot, bodiesBuildingActors: bodiesBuildingActors, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		overridesBeforePassedValues = MockOverridesBeforePassedValues(of: module)
		valuesKeptByLoops = MockValuesKeptByLoops(of: module)
		configurations = MockTypeConfigurations(of: module, places: places, homes: homes, overridesBeforePassedValues: overridesBeforePassedValues, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
	}

	let module: TypeBodies
	/// The places the module's mocks enter, where one of them builds a type of its loops as two types those of such a mock.
	/// Every function that takes other places takes these too.
	private(set) var places: MockTypePlaces
	/// The places of the module's other mocks, where some mock may build a type of its loops as two types.
	private let placesOfMocksBuildingEachTypeAsOne: MockTypePlaces?
	private let typesBuiltAsTwo: TypesBuiltAsTwo
	let overridesBeforePassedValues: MockOverridesBeforePassedValues
	let valuesKeptByLoops: MockValuesKeptByLoops
	let configurations: MockTypeConfigurations
	let homes: MockTypeHomes
	let inlinePlaces: MockInlinePlaces
	let loopsWithSendableWay: MockLoopsWithSendableWay
	let unprovidedValues: MockUnprovidedValues
	/// See `MockTypeHomes.bodiesBuildingActors(in:)`.
	let bodiesBuildingActors: Set<Int>
	/// The types whose configurations store their members as `@Sendable` closures
	/// (`ScopeGenerator.MockContext.sendableConfigurationTypeNames`).
	let sendableConfigurationTypeNames: Set<String>
	/// The closures the mock of each root makes of values it takes plainly (`closuresOfValues(readBy:ofRoot:)`).
	private let closuresOfValuesByRoot: [[ClosureOfValue]]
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

	/// What the mock at `root`, which writes the functions of `reads`, binds before them: each closure they evaluate that the
	/// mock makes of a value it takes plainly. The work grows with what the functions the mock itself writes bind.
	func closuresOfValues(readBy reads: RootReads, ofRoot root: Int) -> [ClosureOfValue] {
		let closuresOfValues = closuresOfValuesByRoot[root]
		guard !closuresOfValues.isEmpty else { return [] }
		GenerationWork.record(reads.functions.reduce(0) { $0 + 1 + module.bodies[$1.body].items.count }, by: .findingClosuresOfValues)
		var evaluated = Set<Property>()
		for function in reads.functions {
			for case let .evaluated(closure, _, _) in module.bodies[function.body].items.lazy.map(\.kind) {
				evaluated.insert(closure)
			}
		}
		return closuresOfValues.filter { evaluated.contains($0.closure) }
	}

	/// A closure `mock()` makes of a value it takes plainly, or of a builder it takes for the places of a library type.
	struct ClosureOfValue {
		let closure: Property
		/// The closure's name in the mock.
		let name: String
		/// The parameter that holds what the closure returns.
		let source: Source

		enum Source: Equatable {
			/// The parameter of the given name is the value, of the given type.
			case value(name: String, type: TypeDescription)
			/// The parameter bound under the given name builds the value, or what `wrapper` holds.
			case builder(name: String, wrapper: String?)
		}

		/// Whether the mock takes the value, or the builder of it, in a form that a `@Sendable` function can’t call.
		var isOfPlainValue: Bool {
			switch source {
			case .value: true
			case .builder: !closure.typeDescription.isSendableFunction
			}
		}

		/// The line of `mock()` that makes the closure.
		///
		/// What returns a value is a local function: Swift 6.2 counts what captures one by the values it captures, but
		/// what captures a closure that isn’t `@Sendable` as holding the closure, however `Sendable` the value is. An
		/// `actor`’s initializer takes no builder that does (“sending 'againBuilder' risks causing data races”).
		/// What such a closure returns counts as a new value, so Swift would also let an `actor` hold a value that isn’t
		/// `Sendable` while the test goes on using it.
		var line: String {
			switch source {
			case let .value(name: valueName, type: type):
				"func \(name)() -> \(type.asSource) { \(valueName) }"
			case let .builder(name: builderName, wrapper: wrapper):
				"let \(name): \(closure.typeDescription.asSource) = { \(wrapper.map { "\($0)(\(builderName))" } ?? "\(builderName)()") }"
			}
		}
	}

	// MARK: What the bodies build

	/// The closure a mock holds of a value it takes for the types that instantiate it, under the name every mock without a
	/// clash binds it.
	private static func closure(of property: Property, isSendable: Bool = true) -> Property {
		Property(label: MockLowering.sendableAutoclosureLocalName(of: property.label), typeDescription: MockLowering.closureTaken(forAutoclosureReturning: property.typeDescription, isSendable: isSendable))
	}

	/// The closures of each value the mocks of `signatures` take for types that instantiate it, by its property, where the
	/// function of such a type evaluates the closure instead of reading the value by its label and type. A read finds the
	/// nearest declaration, so a value is read so only where every mock takes it as a value, no mock receives another of
	/// the same label and type, and no type declares one, forwarded or renamed. The mock of a library type takes a builder
	/// for the value, which is no `@Sendable` closure where no `@Sendable` function builds the value.
	///
	/// The work grows with the parameters of the mocks and the dependencies of the module's types.
	private static func closuresOfTakenValues(of signatures: [MockLowering.RootSignature], in declarations: TypeFactsModuleDeclarations) -> [Property: TypeBodies.ClosuresOfTakenValue] {
		var taken = Set<Property>()
		var evaluated = Set<Property>()
		var builtPlainly = Set<Property>()
		for signature in signatures {
			for builder in signature.passedUpBuilders {
				for place in builder.places {
					evaluated.insert(place.property)
					if !builder.family.isSendable {
						builtPlainly.insert(place.property)
					}
				}
			}
			guard !signature.uncoveredRootParameters.isEmpty else { continue }
			let received = Set((signature.forwardedParameters + signature.flatReceivedParameters).map(\.property))
			for parameter in signature.uncoveredRootParameters {
				taken.insert(parameter.property)
				if parameter.isSendableAutoclosure || received.contains(parameter.property) {
					evaluated.insert(parameter.property)
				}
			}
		}
		if !taken.isEmpty {
			for dependency in declarations.graph.nodes.lazy.flatMap(\.scope.instantiable.dependencies) where taken.contains(dependency.property) {
				switch dependency.source {
				case .forwarded, .aliased: evaluated.insert(dependency.property)
				case .instantiated, .received: break
				}
			}
		}
		return evaluated.reduce(into: [:]) { closures, property in
			closures[property] = TypeBodies.ClosuresOfTakenValue(sendable: closure(of: property), plain: closure(of: property, isSendable: !builtPlainly.contains(property)))
		}
	}

	/// The closures the mock of `signature` makes of the values it takes plainly, and of the builders it takes, whose closure
	/// the functions of the types that instantiate them evaluate in every mock (`closuresOfTakenValues(of:in:)`).
	private static func closuresOfValues(takenBy signature: MockLowering.RootSignature, amongClosuresOfTakenValues closures: [Property: TypeBodies.ClosuresOfTakenValue]) -> [ClosureOfValue] {
		signature.uncoveredRootParameters.compactMap { parameter in
			guard !parameter.isSendableAutoclosure, let closure = closures[parameter.property]?.plain else { return nil }
			return ClosureOfValue(closure: closure, name: MockLowering.sendableAutoclosureLocalName(of: parameter.label), source: .value(name: parameter.label, type: parameter.property.typeDescription))
		} + signature.passedUpBuilders.flatMap { builder in
			builder.places.map { place in
				ClosureOfValue(
					closure: closure(of: place.property, isSendable: builder.family.isSendable),
					name: MockLowering.sendableAutoclosureLocalName(of: place.label),
					source: .builder(name: builder.internalName, wrapper: place.property.propertyType.isConstant ? nil : place.property.typeDescription.asSource),
				)
			}
		}
	}

	/// What the function of a type inside a fill reads to build a place, a dependency the type instantiates that nothing in
	/// the module can build, by the place's property: the builder that every mock whose fills hold the place takes for it.
	/// The functions of the types outside fills read the value `mock()` takes instead, under the place's own label.
	///
	/// The work grows with the builders the mocks take and the places they build.
	private static func buildersOfFillPlaces(of signatures: [MockLowering.RootSignature]) -> [Property: TypeBodies.BuildersOfFillPlace] {
		var sendable = [Property: Property]()
		var plain = [Property: Property]()
		for builder in signatures.lazy.flatMap(\.seamMockBuilders) {
			for place in builder.fillPlaces.lazy.map(\.dependency.property) {
				let read = Property(label: "\(ReservedName.mockFillPlaceBuilderNamePrefix)\(place.label)".spelledAsJoinedIdentifier, typeDescription: builder.parameterType.strippingEscaping)
				if builder.family.isSendable {
					sendable[place] = sendable[place] ?? read
				} else {
					plain[place] = plain[place] ?? read
				}
			}
		}
		// Where no mock takes a builder of one form, the functions of that form read the other's: a `@Sendable` function is
		// in none of the mocks that take only the plain one.
		return sendable.merging(plain) { sendable, _ in sendable }.reduce(into: [:]) { builders, place in
			builders[place.key] = TypeBodies.BuildersOfFillPlace(sendable: place.value, plain: plain[place.key] ?? place.value)
		}
	}

	/// What `mock()` binds before the root's items, and the names it binds apart from their labels. Two of its values may be
	/// of one label and type: what a type beneath the mocked type instantiates and nothing builds, what others receive, and
	/// what the mocked type is forwarded. Where each comes from says which a type beneath reads
	/// (`TypeBodies.valuesInOrder(_:for:at:in:)`).
	private static func bindings(of root: UnbuiltMockRoot, of instantiable: Instantiable, closuresOfValues: [ClosureOfValue], amongClosuresOfTakenValues closuresOfTakenValues: [Property: TypeBodies.ClosuresOfTakenValue], buildersOfFillPlaces: [Property: TypeBodies.BuildersOfFillPlace]) -> TypeBody.RootBindings {
		let signature = root.signature.bindingOverridesAsTypeBodiesReadThem(of: instantiable)
		var bindings = TypeBody.RootBindings()
		// The first value bound of each label and type.
		var positionByValue = [Property: Int]()
		func bind(_ property: Property, as name: String, from origin: TypeBody.ValueOrigin) {
			// What nothing reads needs no name, and what `mock()` takes for it reaches no type.
			guard !root.inputs.offeredUnread.contains(property.asUnwrappedProperty) else { return }
			if positionByValue[property] == nil {
				positionByValue[property] = bindings.values.count
			}
			bindings.append(property, as: name, from: origin)
		}
		// A builder is listed among the received parameters by its label, and its readers read it by the name `mock()` binds.
		let labelsOfBuilders = Set(signature.passedUpBuilders.map(\.label))
		let flatReceivedParameters = signature.flatReceivedParameters.filter { !labelsOfBuilders.contains($0.name) }
		let namesReadThroughClosures = Set(closuresOfValues.compactMap { closure in
			switch closure.source {
			case let .value(name: name, type: _): name
			case .builder: nil
			}
		})
		let dependencyByLabel = Dictionary(instantiable.dependencies.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first })
		func originOfTaken(_ property: Property) -> TypeBody.ValueOrigin {
			dependencyByLabel[property.label]?.declares(property) == true ? .declaredByType : .takenForTypesBeneath
		}
		let forwarded = Set(signature.forwardedParameters.map(\.property))
		let received = Set(flatReceivedParameters.map(\.property))
		let instantiatedByType = Set(MockLowering.mockedTypeUncoveredProperties(of: instantiable, signature: signature))
		let instantiatedBeneath = Set(signature.uncoveredParameters.lazy.filter { !instantiatedByType.contains($0.property) }.map(\.name))
		for parameter in signature.forwardedParameters + flatReceivedParameters + signature.uncoveredParameters.filter({ !$0.isSendableAutoclosure }) {
			let property = parameter.property
			let origin = if received.contains(property), !property.typeDescription.isOptional, forwarded.contains(property.asOptionalProperty) {
				TypeBody.ValueOrigin.takenInFrontOfForwarded
			} else if instantiatedBeneath.contains(parameter.name) {
				TypeBody.ValueOrigin.takenForInstantiatingType
			} else {
				originOfTaken(property)
			}
			// A value of the label and type of one the mocked type receives is read through its closure alone.
			guard positionByValue[property] == nil || !namesReadThroughClosures.contains(parameter.name) else { continue }
			bind(property, as: parameter.name, from: origin)
		}
		for builder in signature.passedUpBuilders {
			let adapted = Set(builder.adapters.map(\.property))
			for (property, name) in builder.properties.filter({ !adapted.contains($0) }).map({ ($0, builder.internalName) }) + builder.adapters.map({ ($0.property, $0.name) }) {
				bind(property, as: name, from: originOfTaken(property))
			}
		}
		for parameter in signature.uncoveredRootParameters where parameter.isSendableAutoclosure {
			// The locals `mock()` reads each closure, and the value of one its own type instantiates, into
			// (`MockLowering.rootAutoclosureBindings(of:signature:)`).
			bind(Self.closure(of: parameter.property), as: MockLowering.sendableAutoclosureLocalName(of: parameter.label), from: .takenForTypesBeneath)
			if instantiatedByType.contains(parameter.property) {
				bind(parameter.property, as: parameter.label, from: originOfTaken(parameter.property))
			}
		}
		for place in signature.passedUpBuilders.flatMap(\.places) where instantiatedByType.contains(place.property) {
			bind(place.property, as: place.label, from: originOfTaken(place.property))
		}
		for made in closuresOfValues {
			bind(made.closure, as: made.name, from: .takenForTypesBeneath)
		}
		// A function that isn’t `@Sendable` may take the same closure as one that isn’t, as other mocks make it.
		let sendablyBuilt = signature.uncoveredRootParameters.filter(\.isSendableAutoclosure) + signature.passedUpBuilders.filter(\.family.isSendable).flatMap(\.places)
		for parameter in sendablyBuilt {
			guard let plain = closuresOfTakenValues[parameter.property]?.plain, positionByValue[plain] == nil else { continue }
			bind(plain, as: MockLowering.sendableAutoclosureLocalName(of: parameter.label), from: .takenForTypesBeneath)
		}
		for builder in signature.seamMockBuilders {
			for place in builder.fillPlaces {
				guard let builders = buildersOfFillPlaces[place.dependency.property] else { continue }
				let read = builder.family.isSendable ? builders.sendable : builders.plain
				if positionByValue[read] == nil {
					bind(read, as: builder.internalName, from: .takenForTypesBeneath)
				}
			}
		}
		// A function that isn’t `@Sendable` reads the `@Sendable` builder of a mock that takes no other.
		for builder in signature.seamMockBuilders where builder.family.isSendable {
			for place in builder.fillPlaces {
				guard let plain = buildersOfFillPlaces[place.dependency.property]?.plain, positionByValue[plain] == nil else { continue }
				bind(plain, as: builder.internalName, from: .takenForTypesBeneath)
			}
		}
		for override in signature.onlyIfAvailableOverrides {
			let property = Property(label: override.receivedProperty.label, typeDescription: override.typeDescription)
			if override.forwardedParameterName != nil, let position = positionByValue[property] {
				bindings.namesOfValuesHandedOn[position] = override.name
				bindings.origins[position] = .declaredByTypeBehindOverride
				if let name = override.nameBesideForwardedValue {
					bind(property, as: name, from: .overrideOfOnlyIfAvailable)
					if instantiable.generateMock == .public, let forwarded = override.forwardedParameterName {
						bind(property, as: forwarded, from: .declaredByTypeBesideOverride)
					}
				}
				continue
			}
			// A value of the same label and type that the mock takes for a type that instantiates it is another value: that type
			// and those it builds read it, and every other type reads the override (`TypeBodies.valuesInOrder`).
			bind(property, as: signature.unavailableDependencyOverrideNames[override.receivedProperty] ?? override.name, from: .overrideOfOnlyIfAvailable)
		}
		let propertiesPassedNil = MockLowering.rootUnavailableProperties(of: instantiable, signature: signature, nodeProperties: MockLowering.nodeProperties(of: root.rootLevelNodes), receivesPassedNil: root.worldRoot.receivesPassedNil)
		let overrides = Set(signature.onlyIfAvailableOverrides.map { Property(label: $0.receivedProperty.label, typeDescription: $0.typeDescription).instanceOrValue })
		bindings.overridesReceived = Set(instantiable.dependencies.lazy.filter { $0.source == .received(onlyIfAvailable: true) && !propertiesPassedNil.contains($0.property) }.map(\.property.instanceOrValue)).intersection(overrides)
		let valuesOfOverrides = Set(bindings.values.indices.lazy.filter { bindings.origins[$0].isOverride }.map { bindings.values[$0] })
		let labelsOfWrappersTaken = Set(signature.instancesReadThroughWrapperParameters.map(\.label))
		for (label, namesByType) in signature.lazilyInstantiatedBindingNamesByLabelAndType.sorted(by: { $0.key < $1.key }) {
			for (type, name) in namesByType.sorted(by: { $0.key < $1.key }) {
				let wrapper = Property(label: label, typeDescription: type)
				// A public mock takes the wrapper itself where its tree reads the instance through one, bound above.
				guard !labelsOfWrappersTaken.contains(label) || positionByValue[wrapper] == nil else { continue }
				// A wrapper around an override is that override in the form a type reads it lazily in.
				if forwarded.contains(wrapper), let position = positionByValue[wrapper] {
					// The mocked type itself is constructed with the override too, as on 2.4.6.
					bindings.namesOfValues[position] = name
					bindings.namesOfValuesHandedOn[position] = name
					bindings.origins[position] = .declaredByTypeBehindOverride
					continue
				}
				let isAroundOverride = valuesOfOverrides.contains(wrapper.asValidatedForDependencyCycles)
				bind(wrapper, as: name, from: isAroundOverride ? .overrideOfOnlyIfAvailable : .takenForTypesBeneath)
			}
		}
		for (position, (property, place)) in zip(root.childrenInBuildOrder, zip(root.loopsOfChildren, root.inlinePositionsOfChildren)).enumerated() {
			bindings.placesOfChildren[property] = TypeBody.ChildPlace(position: position, loop: place.0, inlinePosition: place.1)
		}
		let levelNames = MockLowering.rootLevelDeclarations(of: instantiable, signature: signature, rootLevelNodes: root.rootLevelNodes).names
		for (label, namesByType) in levelNames.namesApart {
			for (type, name) in namesByType where positionByValue[Property(label: label, typeDescription: type)] == nil {
				bindings.namesApart[Property(label: label, typeDescription: type)] = name
			}
		}
		if instantiable.generateMock == .public {
			let promotedNodes = ScopeGenerator.publicMockPromotedNodes(of: instantiable, root: root)
			for (property, name) in ScopeGenerator.publicMockPromotedParameterNames(of: promotedNodes, besideParametersNamed: Set(signature.parameters.map(\.name))) {
				let parameter = ScopeGenerator.publicMockParameterProperty(of: property)
				bind(parameter, as: name, from: originOfTaken(property))
				bindings.parametersOfItems.insert(parameter)
			}
		}
		if let builders = root.inputs.mockBuilders, !builders.builders.isEmpty {
			var positionByBuilder = [SeamSignature.ScopeEnum.Key: Int32]()
			for builder in builders.builders {
				positionByBuilder[builder.enumKey] = Int32(bindings.values.count)
				bindings.append(Property(label: builder.internalName, typeDescription: builder.parameterType), as: builder.internalName, from: .takenForTypesBeneath)
			}
			bindings.library = TypeBody.Library(ofPublicMockOf: instantiable.concreteInstantiable, builders: builders, positionByBuilder: positionByBuilder)
		}
		return bindings
	}
}
