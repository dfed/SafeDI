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

/// What a mock root left unbuilt is laid out from: the root of the mock root's world, and the
/// receives only if available its promotion found production passes `nil`
/// (`DependencyTreeGenerator.receivesPassedNilInMockTree`), which the mock root's bindings hold for the tree and no fact
/// of the world holds.
struct MockWorldRoot: Sendable {
	let scope: ConstructionScope
	let receivesPassedNil: MockReceivesPassedNil
}

/// A mock root, named from the facts of the module's mock roots (`MockParameterFacts`): what its lowering reads beside the
/// module's bodies (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:at:context:)`).
struct UnbuiltMockRoot: Sendable {
	/// The root of the mock root's world, with the receives only if available its promotion passes `nil`.
	let worldRoot: MockWorldRoot
	/// The names of the root's tree and the inputs of its parameters, both read from its world.
	private(set) var treeNames: ScopeGenerator.TreeNames
	private(set) var inputs: MockRootParameterInputs
	/// The children the root's level builds, in build order, read off the world.
	let childrenInBuildOrder: [Property]
	/// The loop of builders each of `childrenInBuildOrder` is a member of, in their order, -1 for none.
	let loopsOfChildren: [Int32]
	/// The position of each of `childrenInBuildOrder` among them in a tree without places (`TypeFactsEdge.inlinePosition`).
	let inlinePositionsOfChildren: [Int32]
	/// The parameters of `mock()` other than its overrides, lowered from the world's names and inputs.
	private(set) var signature: MockLowering.RootSignature
	/// The nodes of the root's level, in build order, read off the world.
	let rootLevelNodes: [MockLowering.LevelNode]
	/// The modules of the types that receive each label in a public mock's tree, read from the facts of the module's
	/// mock roots (`MockParameterFacts`); empty for an internal mock, which asks for none.
	let receiverModulesByLabel: ScopeGenerator.ReceiverModules
	/// The name of a public mock's guard, once the plan that its module stores has worked it out (`PublicMockPlan.guardTypeName`).
	var publicMockGuardTypeName: String?

	/// This root, a public mock's, with `builders` in its inputs: the builders its facts shape for its own hole sites
	/// (`DependencyTreeGenerator.publicMockBuilders(of:names:childrenInBuildOrder:tree:in:mockDefaults:publicMockContext:planParameters:)`), which its
	/// signature is lowered again with, so that `mock()` takes them and its records bind each site from its builder, as the
	/// tree's build carries the builders it shapes (`buildMockRootTree`).
	func takingBuilders(_ builders: DependencyTreeGenerator.ShapedBuilders, of instantiable: Instantiable, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]) -> UnbuiltMockRoot {
		var root = self
		root.inputs.mockBuilders = builders
		root.signature = ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults, tree: treeNames, inputs: root.inputs)
		return root
	}

	/// The world of the mock root whose world's root is `worldRoot`, built whole: the one place a mock root left unbuilt
	/// builds it, for its names where its world is not decided clean, for its lowering where its clean records refuse it,
	/// and for the oracles that compare a clean root with its world built whole.
	/// Its records' facts are read from, and made into, `recordFacts`: the driver's store for the module's mock graphs, or
	/// one that reads it frozen (`TypeFactsRecordFacts.ByRecord`).
	static func worldBuiltWhole(of worldRoot: ConstructionScope, recordFacts: inout TypeFactsRecordFacts.ByRecord) -> TypeFactsGraph {
		TypeFactsGraph(root: worldRoot, forMockGeneration: true, recordFacts: &recordFacts)
	}
}

extension UnbuiltMockRoot {
	/// The imports the mock of `instantiable` takes outside its tree (`ScopeGenerator.fulfillersOfMockOutsideTree(mockDefaults:)`),
	/// its parameters classified from its world's names.
	func fulfillersOfMockOutsideTree(of instantiable: Instantiable, mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]) -> Set<FulfillerImports.Fulfiller> {
		ScopeGenerator.fulfillersOfMockOutsideTree(of: instantiable, mockDefaults: mockDefaults) { mockDefaults in
			ScopeGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: mockDefaults, treeNames: treeNames.names, inputs: inputs)
		}
	}
}

extension MockLowering {
	/// The names the level of the mock root of `instantiable`, whose `mock()` takes `signature`, binds, and what the root's
	/// body is declared inside (`outerDeclarations(of:)` around the receives the level binds again), read from the nodes of
	/// the level alone (`rootLevelNodes(ofWorld:)`), in the order the root builds them.
	static func rootLevelDeclarations(of instantiable: Instantiable, signature: RootSignature, rootLevelNodes: [LevelNode]) -> (names: RootLevelNames, outerDeclarations: [Property]) {
		let levelNames = rootLevelNames(of: rootLevelNodes, besideNamesTaken: RootLevelNamesTaken(of: signature), renamesAbove: rootRenamesAbove(of: instantiable, signature: signature))
		let receivesBoundAgain = rootBindings(of: levelNames, instantiable: instantiable, signature: signature, nodeProperties: nodeProperties(of: rootLevelNodes), bodyIndent: "").receivesBoundAgain
		return (levelNames, outerDeclarations(around: receivesBoundAgain, outerDeclarations(of: instantiable, signature: signature)))
	}

	/// What `mock()` binds of its `@Sendable` autoclosure parameters before its nodes, in the order the walk binds them
	/// (`lowerMockRootWithTree(of:context:worldRoot:)`): each parameter read into its local
	/// (`RootSignature.autoclosureLocals`), then the value of each the mocked type instantiates, bound from its local, or, for
	/// a place of a seam's own mock, from its builder, in the order the type declares them. Each with the declaration it makes, which node records read.
	static func rootAutoclosureBindings(of instantiable: Instantiable, signature: RootSignature) -> [(line: String, declaration: Property)] {
		let bindings = signature.uncoveredAutoclosureBindings
		// The mocked type's own places of a seam's own mock are bound from their builders there too, as the walk binds them
		// (`ScopeGenerator.SendableAutoclosureParameter.binding`).
		let placeBuilderBindings = signature.builderDeclarationsAndPlaceBindings.placeBuilderBindings
		let rootPlaces = Set(signature.passedUpBuilders.flatMap { $0.places.map(\.property) })
		return signature.autoclosureLocals + mockedTypeUncoveredProperties(of: instantiable, signature: signature).compactMap { property in
			((rootPlaces.contains(property) ? placeBuilderBindings[property] : nil) ?? bindings[property]).map { (line: $0.text, declaration: $0.property) }
		}
	}

	/// What the body of the mock of a root left unbuilt is declared inside, around the mocked type's own receives bound
	/// again: the parameters of `mock()`, the names it binds its place builders under and the builders a call passes up
	/// (`RootSignature.builderDeclarationsAndPlaceBindings`), the local each `@Sendable` autoclosure parameter is read into
	/// and the value of each the mocked type instantiates (`rootAutoclosureBindings(of:signature:)`), each override of what its tree
	/// receives only if available that something fulfills, then each override of a dependency nothing fulfills, and after
	/// the receives bound again, the wrappers it makes of the instances it takes.
	static func outerDeclarations(of instantiable: Instantiable, signature: RootSignature) -> (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property]) {
		let overridesBoundBeforeNodes = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] == nil }
		let unavailableDependencyOverrides = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] != nil }
		var before = signature.parameters.map(\.declaration)
		before += signature.builderDeclarationsAndPlaceBindings.declarations
		before += passedUpBuilderReceivesBoundAgain(of: instantiable, signature: signature).map(\.declaration)
		before += rootAutoclosureBindings(of: instantiable, signature: signature).map(\.declaration)
		before += overridesBoundBeforeNodes.map { Property(label: $0.name, typeDescription: $0.typeDescription) }
		before += unavailableDependencyOverrides.map { Property(label: signature.unavailableDependencyOverrideNames[$0.receivedProperty] ?? $0.name, typeDescription: $0.typeDescription) }
		return (before, signature.lazilyInstantiatedBindings.map { Property(label: $0.name, typeDescription: $0.boundType) })
	}

	/// What the body of a mock root's records is declared inside: `declarations`, around `receivesBoundAgain`, the mocked
	/// type's own receives bound again (`RootBindings.receivesBoundAgain`). The root's names
	/// and its lowering read it alike.
	static func outerDeclarations(around receivesBoundAgain: [Property], _ declarations: (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property])) -> [Property] {
		var outerDeclarations = declarations.beforeReceivesBoundAgain
		outerDeclarations += receivesBoundAgain
		outerDeclarations += declarations.afterReceivesBoundAgain
		return outerDeclarations
	}

	/// The mocked type's receives only if available its construction is passed `nil`, as the walk of its tree reads them
	/// off its root's generator (`Scope`'s `unavailableOptionalProperties`): each a required receive of its label pins
	/// wherever the type is built, which production passes `nil` though the root binds a form of it (nothing is above the
	/// mocked type to pin it from above), and each that neither the type's own created properties nor the root's level bind
	/// a form of: the parameters of `mock()`, the bindings of its overrides, the wrappers it makes of the instances it takes,
	/// and the level's nodes.
	static func rootUnavailableProperties(of instantiable: Instantiable, signature: RootSignature, nodeProperties: Set<Property>, receivesPassedNil: MockReceivesPassedNil) -> Set<Property> {
		let declaredProperties = nodeProperties
			.union(signature.properties)
			.union(signature.onlyIfAvailableOverrides.map(\.receivedProperty))
			// The wrappers `mock()` makes of the instances it takes, under the labels they wrap.
			.union(signature.lazilyInstantiatedBindingNamesByLabelAndType.flatMap { label, names in names.keys.map { Property(label: label, typeDescription: $0) } })
			.union(instantiable.dependencies.filter { !$0.source.isReceived }.map(\.property))
		let boundForms = Set(declaredProperties.flatMap { CycleParameter.forms(providedBy: $0) })
		let concreteType = instantiable.concreteInstantiable
		return Set(instantiable.dependencies.compactMap { dependency -> Property? in
			guard dependency.source == .received(onlyIfAvailable: true),
			      receivesPassedNil.pinnedWhereverBuilt[dependency.property.label]?[concreteType]?.contains(dependency.property) == true
			      || !boundForms.contains(dependency.property)
			else { return nil }
			return dependency.property
		})
	}
}

extension ScopeGenerator {
	/// The mock of `instantiable`: `mock()`'s bindings from the signature of `root`, and its body from the module's bodies
	/// (`context.typeBodies`), whose root at `position` it is.
	static func lowerUnbuiltMockRoot(_ root: UnbuiltMockRoot, of instantiable: Instantiable, at position: Int, context: MockContext) throws -> MockLowering.Result {
		// A type with no dependencies and no default-valued parameter is one call of its construction (`lowerMockRoot(context:worldRoot:promotion:)`),
		// but for a public mock, whose tiers and guard its plan writes.
		if instantiable.generateMock != .public, instantiable.dependencies.isEmpty, (instantiable.mockInitializer ?? instantiable.initializer)?.arguments.contains(where: \.hasDefaultValue) == false {
			return MockLowering.Result(code: mockWithoutTree(of: instantiable, context: context))
		}
		if instantiable.generateMock == .public, let publicMockContext = context.publicMockContext, let lowered = publicMockWithoutTree(ifBuildingNothingButTypeOf: instantiable, publicMockContext: publicMockContext, context: context) {
			return lowered
		}
		let signature = root.signature.bindingOverridesAsTypeBodiesReadThem(of: instantiable)
		let bodyIndent = "\(standardIndent)\(standardIndent)"
		// `mock()` binds what it takes before its nodes as the walk does, with no builder a call passes up: each override of
		// what its tree receives only if available that something fulfills, then the wrappers it makes of the instances it
		// takes and the mocked type's own receives bound again under their labels, which the one rule the walk reads gives
		// (`MockLowering.rootBindings(of:instantiable:signature:nodeProperties:bodyIndent:)`) from the names the world's
		// level binds.
		let overridesBoundBeforeNodes = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] == nil }
		let unavailableDependencyOverrides = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] != nil }
		let nodeProperties = MockLowering.nodeProperties(of: root.rootLevelNodes)
		let unavailableProperties = MockLowering.rootUnavailableProperties(of: instantiable, signature: signature, nodeProperties: nodeProperties, receivesPassedNil: root.worldRoot.receivesPassedNil)
			.union(signature.propertiesWithoutOverride(amongUnavailable: root.rootLevelNodes))
		// A public mock's plan, from the names its level binds its children under, as the walk of a tree plans it
		// (`lowerMockRootWithTree(of:context:worldRoot:)`), and the names its body reads of it.
		let publicMockRoot = publicMockRoot(of: instantiable, root: root, context: context)
		let builders = (signature.filledCallBuilderDeclarations + signature.placeOnlyBuilderDeclarations).sorted { $0.label < $1.label }
		// The names the root's level binds, which its body reads.
		let levelNames = MockLowering.rootLevelDeclarations(of: instantiable, signature: signature, rootLevelNodes: root.rootLevelNodes).names
		let rootBindings = { (levelNames: MockLowering.RootLevelNames) in
			MockLowering.rootBindings(of: levelNames, instantiable: instantiable, signature: signature, nodeProperties: nodeProperties, bodyIndent: bodyIndent)
		}
		let laidOut = try MockLowering.typeBodyStatements(of: instantiable, at: position, from: context.typeBodies, bindings: rootBindings(levelNames), publicMock: publicMockRoot?.names, builders: publicMockRoot?.plan.filledCallBuildersByFamily ?? signature.inlinePlaceBuildersByFamily)
		return loweredUnbuiltMockRoot(of: instantiable, root: root, signature: signature, layout: laidOut.statements, publicMockRoot: publicMockRoot, overridesBoundBeforeNodes: overridesBoundBeforeNodes, unavailableDependencyOverrides: unavailableDependencyOverrides, unavailableProperties: unavailableProperties, builders: builders, bodyIndent: bodyIndent, fulfillersOfWorld: laidOut.fulfillers, context: context)
	}

	/// The lowering of `root`, a root of `instantiable` its records laid out as `layout`: `mock()`'s bindings before its
	/// nodes, then a public mock's tiers or an internal mock's body. Kept out of `lowerUnbuiltMockRoot`'s frame
	/// (`@inline(never)`), which its ceiling in `Scripts/async-frame-ceilings.txt` holds: it runs after the layout returns,
	/// so its frame is never on the stack beneath the layout's.
	@inline(never)
	private static func loweredUnbuiltMockRoot(of instantiable: Instantiable, root: UnbuiltMockRoot, signature: MockLowering.RootSignature, layout: MockLowering.RootStatements, publicMockRoot: (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)?, overridesBoundBeforeNodes: [OnlyIfAvailableOverride], unavailableDependencyOverrides: [OnlyIfAvailableOverride], unavailableProperties: Set<Property>, builders: [(label: String, declaration: String)], bodyIndent: String, fulfillersOfWorld: Set<FulfillerImports.Fulfiller>, context: MockContext) -> MockLowering.Result {
		// `mock()` first binds each builder it takes apart from its label, in label order, then binds the mocked
		// type's own receive of one again under its label, as the walk does. Each adapter of a builder to a call that passes it
		// up in a form that takes a value is bound after the builders, which it calls. Each `@Sendable`
		// autoclosure parameter is then read into its local, and the value of each the mocked type instantiates bound from it,
		// as the walk binds them before the overrides. A public mock takes each override as a `T? = nil` parameter of `mock()`
		// under its name, which declares it, as the walk reads it
		// (`MockLowering.rootBindings(of:instantiable:signature:nodeProperties:bodyIndent:)`): only an internal mock binds it,
		// but for one a forwarded value stands in for, which a public mock binds again under the parameter's own name.
		// A builder only for the places its calls fill, or for places inside their fills, is bound apart so too, as the walk
		// binds it before the root's nodes.
		let passedUpBuilderLabels = Set(signature.passedUpBuilders.map(\.label))
		let builderNamesApart = signature.passedUpBuilders.map { (label: $0.label, internalName: $0.internalName) }
			+ signature.seamMockBuilders.filter { !passedUpBuilderLabels.contains($0.label) }.map { (label: $0.label, internalName: $0.internalName) }
		var bindingLines = builderNamesApart
			.filter { $0.internalName != $0.label }
			.enumerated()
			.sorted { ($0.element.label, $0.offset) < ($1.element.label, $1.offset) }
			.map { "\(bodyIndent)let \($0.element.internalName) = \($0.element.label)" }
		bindingLines += MockLowering.passedUpBuilderAdapterLines(of: signature, bodyIndent: bodyIndent)
		bindingLines += MockLowering.passedUpBuilderReceivesBoundAgain(of: instantiable, signature: signature, bodyIndent: bodyIndent).map(\.line)
		bindingLines += MockLowering.rootAutoclosureBindings(of: instantiable, signature: signature).map { "\(bodyIndent)\($0.line)" }
		let overridesSource = publicMockRoot == nil ? "\(ReservedName.mockOverridesParameterName)." : ""
		// A public mock binds only parameters again, which it takes whether something reads them or not.
		let unreadNames = publicMockRoot == nil ? layout.bindings.namesOfValuesUnread : []
		// Each comes before the binding under the override’s own name, which hides a public mock’s parameter.
		bindingLines += overridesBoundBeforeNodes.compactMap { override in
			guard override.forwardedParameterName != nil, let name = override.nameBesideForwardedValue, !layout.bindings.namesOfValuesUnread.contains(name) else { return nil }
			return "\(bodyIndent)let \(name): \(override.typeDescription.asSource) = \(overridesSource)\(override.name)"
		}
		// Only a type beneath the mocked one reads the forwarded value here, so nothing may read it in a public mock either.
		bindingLines += signature.overridesBound(among: overridesBoundBeforeNodes, leavingOut: layout.bindings.namesOfValuesUnread).filter { publicMockRoot == nil || $0.forwardedParameterName != nil }.map { override in
			"\(bodyIndent)let \(override.name): \(override.typeDescription.asSource) = \(overridesSource)\(override.name)\(override.forwardedParameterName.map { " ?? \($0)" } ?? "")"
		}
		// An override that a type receives from above is `nil` there in an app while nothing sets it. One that only stands in for
		// what types instantiate gives what the mock makes of the same for a type that requires it.
		let expressionsOfValuesMade = unavailableDependencyOverrides.isEmpty ? [:] : signature.expressionsOfValuesMadeWhereInstantiated
		bindingLines += unavailableDependencyOverrides.map { override in
			let name = signature.unavailableDependencyOverrideNames[override.receivedProperty] ?? override.name
			let valueMade = layout.bindings.namesOfOverridesReceived.contains(name) ? nil : expressionsOfValuesMade[override.receivedProperty.asUnwrappedProperty]
			return "\(bodyIndent)let \(name): \(override.typeDescription.asSource) = \(ReservedName.mockOverridesParameterName).\(override.name)\(valueMade.map { " ?? \($0)" } ?? "")"
		}
		let wrapperNamesUnread = layout.bindings.namesOfValuesUnread.intersection(signature.wrapperNamesBesideForwardedValues.values)
		bindingLines += signature.lazilyInstantiatedBindingLines(leavingOut: unreadNames.union(wrapperNamesUnread), indent: bodyIndent)
		bindingLines += layout.bindings.receiverBindingLines
		if !layout.statements.isEmpty {
			bindingLines.append(layout.statements)
		}
		// The mocked type is passed the instance of each lazy wrapper at the root's level it reads by value, and of each wrapper
		// a public mock takes in place of what it receives by value, as the walk passes the instances its root's generators
		// declare (`rootInstancesReadByValue(of:among:)`).
		let instancesReadByValue = MockLowering.rootInstancesReadByValue(of: instantiable, among: Set(root.rootLevelNodes.compactMap { node -> Property? in
			switch node {
			case let .property(property, _): property.asLazilyInstantiatedInstanceProperty
			case let .alias(property): property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
			case .other: nil
			}
		}).union(signature.instancesReadThroughWrapperParameters))
		// The bodies know who beneath the mocked type gets `nil` in place of an override. The mocked type’s own receives are
		// passed `nil` here.
		var readersPassedNilByName = layout.bindings.readersPassedNilByName
		let valuesPassedNil = Set(unavailableProperties.map(\.asUnwrappedProperty))
		let mockedTypeName = instantiable.concreteInstantiable.asSource
		for override in signature.onlyIfAvailableOverrides where valuesPassedNil.contains(override.receivedProperty.asUnwrappedProperty) && readersPassedNilByName[override.name]?.first != mockedTypeName {
			readersPassedNilByName[override.name, default: []].insert(mockedTypeName, at: 0)
		}
		if let publicMockRoot {
			// A public mock's tiers, overrides and guard, as the walk of a tree writes them (`MockLowering+PublicMocks.swift`).
			let lowered = publicMock(of: instantiable, plan: publicMockRoot.plan, publicMockContext: publicMockRoot.context, signature: signature, surface: layout.surface, bindingLines: bindingLines, rootRenames: layout.bindings.renames, readersPassedNilByName: readersPassedNilByName, unavailableProperties: unavailableProperties, instancesReadByValue: instancesReadByValue, context: context)
			return MockLowering.Result(code: lowered.code, configurations: lowered.configurations, calledHomeRows: layout.calledHomeRows, moduleEnteredPlacesUse: layout.moduleEnteredPlacesUse, fulfillersOfWorld: fulfillersOfWorld)
		}
		return MockLowering.Result(
			code: mockWithTree(of: instantiable, signature: signature, surface: layout.surface, bindingLines: bindingLines, builders: builders, rootRenames: layout.bindings.renames, readersPassedNilByName: readersPassedNilByName, unavailableProperties: unavailableProperties, instancesReadByValue: instancesReadByValue, context: context),
			configurations: layout.surface.configurations,
			calledHomeRows: layout.calledHomeRows,
			moduleEnteredPlacesUse: layout.moduleEnteredPlacesUse,
			fulfillersOfWorld: fulfillersOfWorld,
			laidOutStatements: layout.statements,
		)
	}

	/// The nodes of the level of `root` that the public mock of `instantiable` takes parameters for
	/// (`publicMockPromotedProperties(of:amongRootLevelProperties:)`), in generation order, each with the name its level
	/// binds it under.
	static func publicMockPromotedNodes(of instantiable: Instantiable, root: UnbuiltMockRoot) -> [(property: Property, name: String)] {
		let builtProperties: [Property?] = root.rootLevelNodes.map { node in
			guard case let .property(property, isUnavailableDependency: false) = node else { return nil }
			return property
		}
		let promotedProperties = Set(publicMockPromotedProperties(of: instantiable, amongRootLevelProperties: builtProperties.compactMap(\.self)))
		let bindingNames = MockLowering.levelBindingNames(of: root.rootLevelNodes, besideParametersKeepingTheirLabels: MockLowering.RootLevelNamesTaken(of: root.signature).parametersKeepingTheirLabels)
		return zip(builtProperties, bindingNames).compactMap { property, bindingName in
			guard let property, let bindingName, promotedProperties.contains(property) else { return nil }
			return (property: property, name: bindingName)
		}
	}

	/// The plan of the public mock of `instantiable`, a root left unbuilt as `root`, and the names its records read of it
	/// (`PublicMockRootNames`), or `nil` for a root that is no public mock. Its world holds no call but one that fills every
	/// builder it takes (`MockTreeNamesFromWorld`), whose families the plan takes optional builders of, named as a tree's
	/// plan names them (`publicMockFilledFamilies(ofWorldNames:)`); it takes the builders its facts shape for its own hole sites,
	/// which its inputs hold (`UnbuiltMockRoot.takingBuilders(_:of:flatParameterMockDefaults:)`); its children are its
	/// level's nodes, bound under the names its level binds them by, as the walk binds a tree's children. Kept out of
	/// `lowerUnbuiltMockRoot`'s frame (`@inline(never)`), which its ceiling in `Scripts/async-frame-ceilings.txt` holds.
	@inline(never)
	private static func publicMockRoot(of instantiable: Instantiable, root: UnbuiltMockRoot, context: MockContext) -> (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)? {
		guard instantiable.generateMock == .public, let publicMockContext = context.publicMockContext else { return nil }
		let signature = root.signature
		let promotedNodes = publicMockPromotedNodes(of: instantiable, root: root)
		let plan = publicMockPlan(
			of: instantiable,
			signature: signature,
			promotedNodes: promotedNodes,
			builders: root.inputs.mockBuilders,
			receiverModulesByLabel: root.receiverModulesByLabel,
			filledFamilies: publicMockFilledFamilies(ofWorldNames: root.treeNames.names),
			hasOverrides: root.rootLevelNodes.contains { node in
				if case .property(_, isUnavailableDependency: false) = node {
					true
				} else {
					false
				}
			},
			context: context,
			publicMockContext: publicMockContext,
		).namingItsGuard(root.publicMockGuardTypeName)
		return (
			plan,
			publicMockContext,
			PublicMockRootNames(configurationTypeNameByType: publicMockContext.configurationTypeNameByType, promotedProperties: Set(promotedNodes.map(\.property)), promotedParameterNames: plan.promotedParameterNames),
		)
	}
}
