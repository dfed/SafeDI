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

/// The names a mock's level binds its nodes under, which the walk reads off its generators and node records off the
/// declarations of the mock's world, so both name the mock root's level from one rule.
extension MockLowering {
	/// A node of one level, as its binding name depends on it.
	enum LevelNode: Equatable {
		/// A property node: one built, or one instantiated only if available that nothing fulfills.
		case property(Property, isUnavailableDependency: Bool)
		/// A rename of a property.
		case alias(Property)
		/// A node that binds no property.
		case other
	}

	/// The names the mock root's level binds into it, which name its nodes apart.
	struct RootLevelNamesTaken: Equatable {
		/// The parameters of `mock()` that keep their labels, which the level's property nodes are named apart from.
		let parametersKeepingTheirLabels: [Property]
		/// The labels of the flat received parameters of `mock()`.
		let flatReceivedLabels: Set<String>
		/// The names of the overrides `mock()` binds before its nodes.
		let overrideNames: Set<String>
		/// The labels `mock()` takes and the names of the wrappers it binds.
		let rootLabels: Set<String>
		/// The names the builder functions `mock()` takes declare.
		let namesDeclaredInBuilderFunctions: Set<String>
	}

	/// The names the mock root's level binds: what its nodes read, and what the root's own bindings are named apart from.
	struct RootLevelNames: Equatable {
		/// The names the root binds apart from their labels, by label and then type: what `mock()`'s signature names apart,
		/// with each node of the level the level names apart.
		var namesApart: [String: [TypeDescription: String]]
		/// The names the level's property nodes are bound under, which a rebinding of the mocked type's own receive would
		/// redeclare.
		var propertyNodeBindingNames: Set<String>
		/// The names apart the level's aliases are bound under.
		var aliasBindingNamesApart: Set<String>
	}

	/// What the mock root binds beside its nodes and passes the mocked type, from the names its level binds.
	struct RootBindings {
		/// The name the mocked type is passed each of its dependencies under where it is not the dependency's label.
		let renames: [String: [TypeDescription: String]]
		/// The bindings again, under their labels, of the mocked type's own receives `mock()` takes named apart.
		let receiverBindingLines: [String]
		/// The properties `receiverBindingLines` bind.
		let receivesBoundAgain: [Property]
		/// Whether each name in `renames` is one a node, an alias, a parameter, an override or a wrapper binds.
		let namesAreBindings: Bool
	}

	/// The name each node of one level, `nodes` in generation order, is bound under, `nil` for a node that is no property
	/// node: its label, or, where property nodes of the level, or `parametersKeepingTheirLabels`, share it, a name apart,
	/// as `ScopeGenerator.disambiguatePropertyLabels(forProperties:)` names it.
	static func levelBindingNames(of nodes: [LevelNode], besideParametersKeepingTheirLabels parametersKeepingTheirLabels: [Property]) -> [String?] {
		let propertyNodes: [Property?] = nodes.map { node in
			guard case let .property(property, _) = node else { return nil }
			return property
		}
		var seenLabels = Set<String>()
		var collidingLabels = Set<String>()
		for case let property? in propertyNodes where !seenLabels.insert(property.label).inserted {
			collidingLabels.insert(property.label)
		}
		let parameterLabels = Set(parametersKeepingTheirLabels.map(\.label))
		collidingLabels.formUnion(parameterLabels.intersection(seenLabels))
		guard !collidingLabels.isEmpty else { return propertyNodes.map { $0?.label } }
		let collidingProperties = propertyNodes.compactMap { property in property.flatMap { collidingLabels.contains($0.label) ? $0 : nil } }
		let names = ScopeGenerator.identifierSafeNames(
			for: collidingProperties.map { property in
				let instantiatedType = property.typeDescription.asInstantiatedType
				return (label: property.label, suffixTypes: [instantiatedType.simplified, instantiatedType, property.typeDescription])
			},
			besideEntriesKeepingTheirNames: parametersKeepingTheirLabels.compactMap { parameter in
				guard collidingLabels.contains(parameter.label) else { return nil }
				let instantiatedType = parameter.typeDescription.asInstantiatedType
				return (label: parameter.label, suffixTypes: [instantiatedType.simplified, instantiatedType, parameter.typeDescription])
			},
			reservedNames: seenLabels.subtracting(collidingLabels).union(parameterLabels),
		)
		let nameByProperty = Dictionary(zip(collidingProperties, names), uniquingKeysWith: { first, _ in first })
		return propertyNodes.map { property in property.map { nameByProperty[$0] ?? $0.label } }
	}

	/// The name each node of the mock root's level, `nodes` in generation order, is bound under: its property nodes'
	/// names (`levelBindingNames(of:besideParametersKeepingTheirLabels:)`), and each alias whose label a property node of
	/// the level, a flat received parameter or an override binds named apart, as `ScopeGenerator.renamingAliases` does:
	/// `<label>_<simplified type>`, `_` appended while the name is taken.
	static func rootLevelBindingNames(of nodes: [LevelNode], besideNamesTaken namesTaken: RootLevelNamesTaken) -> [String?] {
		var bindingNames = levelBindingNames(of: nodes, besideParametersKeepingTheirLabels: namesTaken.parametersKeepingTheirLabels)
		let propertyNodeNames = Set(zip(nodes, bindingNames).compactMap { node, bindingName -> String? in
			guard case .property(_, isUnavailableDependency: false) = node else { return nil }
			return bindingName
		})
		let aliases: [(index: Int, property: Property)] = nodes.enumerated().compactMap { index, node in
			guard case let .alias(property) = node else { return nil }
			return (index, property)
		}
		// The root binds each override of what its tree receives only if available under its name before the tree, as it
		// binds its property nodes (`MockRootTopLevelNames.rootBindingNames`).
		let redeclaredNames = propertyNodeNames.union(namesTaken.flatReceivedLabels).union(namesTaken.overrideNames)
		var takenNames = propertyNodeNames.union(namesTaken.rootLabels).union(aliases.map(\.property.label)).union(namesTaken.namesDeclaredInBuilderFunctions)
		for alias in aliases where redeclaredNames.contains(alias.property.label) {
			var name = "\(alias.property.label)_\(alias.property.typeDescription.simplified.asIdentifier)".spelledAsJoinedIdentifier
			while !takenNames.insert(name).inserted {
				name = "\(name)_".spelledAsJoinedIdentifier
			}
			bindingNames[alias.index] = name
		}
		return bindingNames
	}
}

/// The one rule of what a mock root binds beside its nodes and passes the mocked type, and of whether it binds nothing
/// node records do not read, which the walk calls with the nodes of its generator tree and a root left unbuilt
/// (`UnbuiltMockRoot`) and the tree names comparison (`MockTreeNamesObservation`) with those of its world, each beside the
/// signature of `mock()` it lowered.
extension MockLowering {
	/// The mocked type's `@Instantiated` dependencies the mock cannot build, each a parameter of `mock()`.
	static func mockedTypeUncoveredProperties(of instantiable: Instantiable, signature: RootSignature) -> [Property] {
		instantiable.dependencies.compactMap { dependency -> Property? in
			guard case .instantiated = dependency.source, signature.uncoveredProperties.contains(dependency.property) else { return nil }
			return dependency.property
		}
	}

	/// The names the mock root's level starts from: the flat parameters and overrides of `mock()` named apart, less those the
	/// mocked type's own uncovered dependencies hide, which route to their parameters instead.
	static func rootRenamesAbove(of instantiable: Instantiable, signature: RootSignature) -> [String: [TypeDescription: String]] {
		let mockedTypeUncoveredProperties = mockedTypeUncoveredProperties(of: instantiable, signature: signature)
		var renames = removingRenames(hiddenBy: mockedTypeUncoveredProperties, from: signature.renamesByLabelAndType)
		// No wrapper `mock()` binds is hidden by the mocked type's own uncovered dependencies, which
		// the emitter routes through the flat renames alone: a promoted sibling's receive of the other wrapper kind around
		// such a dependency's instance is passed the wrapper `mock()` makes of the instance it takes.
		routeReceives(of: mockedTypeUncoveredProperties, toParametersNamed: signature.uncoveredParameterNamesByLabelAndType, in: &renames)
		return renames
	}

	/// The nodes of the mock root's level in `world`, the mock root's world, in the order the mock's body builds them, as the
	/// walk reads them off the root's generator's children (`ScopeGenerator.mockLevelNode`): each of the root's
	/// declarations by its edge's build position. A dependency promoted to the root again, from a tree that receives it, is
	/// an edge to a property the root already lists: the walk builds it once, under the first
	/// (`orderedPropertiesToGenerate`). A fill is no child of the root's level.
	/// `declaration` is the root's declaration in `world`, its root where `nil`: in the mock worlds' rows graph, a declaration
	/// of the root's type that builds the root's children (`MockWorldsCandidacies.rowsDeclaration(of:)`).
	static func rootLevelNodes(ofWorld world: some NodeRecordVariantFacts, at declaration: DeclarationID? = nil) -> [LevelNode] {
		let root = declaration ?? world.rootDeclaration
		let edges = world.edges(from: root)
		let edgeFacts = world.edgeFacts(from: root)
		let edgeIndices = edges.indices.sorted { (edgeFacts[$0].buildPosition, $0) < (edgeFacts[$1].buildPosition, $1) }
		var listedProperties = Set<Property>()
		return edgeIndices.map { edgeIndex -> LevelNode in
			let child = edges[edgeIndex]
			guard !edgeFacts[edgeIndex].isFill, let property = world.property(of: child), listedProperties.insert(property).inserted else { return .other }
			// No node of the level is a hole: only a public mock's tree is built with holes
			// (`createMockTypeDescriptionToScopeMapping(publicMockCalls:buildsHoles:)`), whose root is lowered without node
			// records (`lowerPublicMockRoot(of:publicMockContext:context:)`), and no test's public mock builds a hole at its
			// root's level, which the tree names comparison would read as a property node.
			if case .alias = world.kind(of: child) {
				return .alias(property)
			} else {
				return .property(property, isUnavailableDependency: world.scope(of: child).isUnavailableDependency)
			}
		}
	}

	/// The properties the nodes of one level build or rename, as the walk's nodes hold them: no node instantiated only if
	/// available that nothing fulfills builds one.
	static func nodeProperties(of nodes: [LevelNode]) -> Set<Property> {
		Set(nodes.compactMap { node -> Property? in
			switch node {
			case let .property(property, isUnavailableDependency): isUnavailableDependency ? nil : property
			case let .alias(property): property
			case .other: nil
			}
		})
	}

	/// The names the mock root's level binds: `renamesAbove`, what `mock()`'s signature names apart
	/// (`rootRenamesAbove(of:signature:)`), with each node of `nodes`, the level in the order the root builds them, the level
	/// names apart (`rootLevelBindingNames(of:besideNamesTaken:)`), as the walk names the level when it reaches it.
	static func rootLevelNames(of nodes: [LevelNode], besideNamesTaken namesTaken: RootLevelNamesTaken, renamesAbove: [String: [TypeDescription: String]]) -> RootLevelNames {
		var names = RootLevelNames(namesApart: renamesAbove, propertyNodeBindingNames: [], aliasBindingNamesApart: [])
		for (node, bindingName) in zip(nodes, rootLevelBindingNames(of: nodes, besideNamesTaken: namesTaken)) {
			switch (node, bindingName) {
			case let (.property(property, _), bindingName?):
				names.propertyNodeBindingNames.insert(bindingName)
				if bindingName != property.label {
					names.namesApart[property.label, default: [:]][property.typeDescription] = bindingName
				}
			case let (.alias(property), bindingName?) where bindingName != property.label:
				names.namesApart[property.label, default: [:]][property.typeDescription] = bindingName
				names.aliasBindingNamesApart.insert(bindingName)
			case (.property, nil), (.alias, _), (.other, _):
				// An alias that keeps its label and a node that binds no property name nothing apart.
				break
			}
		}
		return names
	}

	/// What the mock root of `instantiable`, whose `mock()` takes `signature`, binds beside its nodes and passes the mocked
	/// type, from `levelNames`, the names its level binds, and `nodeProperties`, the properties its level's nodes build or
	/// rename; each line it binds is indented by `bodyIndent`.
	static func rootBindings(of levelNames: RootLevelNames, instantiable: Instantiable, signature: RootSignature, nodeProperties: Set<Property>, bodyIndent: String) -> RootBindings {
		// The mocked type's own receive of a flat received parameter or override named apart is bound
		// again under its label before the tree, unless the root's level binds that label (`generateMockRootCode`'s
		// `rootDependenciesToRebind`), when the mocked type is passed the name.
		let rootLevelBindingNames = levelNames.propertyNodeBindingNames.union(signature.onlyIfAvailableOverrides.map(\.name))
		var rootRenames = levelNames.namesApart
		// The mocked type's own receive of a wrapper `mock()` binds is passed its binding by name.
		for (label, names) in signature.lazilyInstantiatedBindingNamesByLabelAndType {
			rootRenames[label, default: [:]].merge(names) { _, wrapperName in wrapperName }
		}
		var rootReceiverBindingLines = [String]()
		var rootReceivesBoundAgain = [Property]()
		for dependency in instantiable.dependencies where dependency.source.isReceived {
			guard let names = signature.renamesByLabelAndType[dependency.property.label],
			      let name = names[dependency.property.typeDescription] ?? names[dependency.property.asUnwrappedProperty.typeDescription],
			      !rootLevelBindingNames.contains(dependency.property.label)
			else { continue }
			rootReceiverBindingLines.append("\(bodyIndent)let \(dependency.property.label): \(dependency.property.typeDescription.asSource) = \(name)")
			rootReceivesBoundAgain.append(dependency.property)
			rootRenames[dependency.property.label]?[dependency.property.typeDescription] = nil
		}
		// The mocked type's own receive or instantiation of a lazy wrapper's instance is passed the
		// wrapper's instance, and a receive only if available of the optional form of a node or a parameter of `mock()` is passed
		// that binding, as `generateReturnArgumentList` passes them.
		// A public mock's root passes them alike, as `generateReturnArgumentList` does for every root.
		let rootOptionalForms = rootOptionalFormsProvidedByNodes(of: instantiable, nodeProperties: nodeProperties.union(signature.properties), renames: rootRenames)
		// Each such receive of a node named apart is passed the node's name.
		for (label, names) in rootOptionalFormRenames(of: rootOptionalForms, renames: rootRenames) {
			rootRenames[label, default: [:]].merge(names) { renamed, _ in renamed }
		}
		// A node or an alias the root's level names apart is bound under that name by its record, and a parameter or override
		// under the name `mock()` gives it, an uncovered dependency's included; any other name is neither's.
		let namesAreBindings = rootRenames.allSatisfy { label, names in
			names.allSatisfy { type, name in
				levelNames.propertyNodeBindingNames.contains(name)
					|| levelNames.aliasBindingNamesApart.contains(name)
					|| signature.renamesByLabelAndType[label]?[type] == name
					|| signature.uncoveredParameterNamesByLabelAndType[label]?[type] == name
					|| signature.lazilyInstantiatedBindingNamesByLabelAndType[label]?[type] == name
			}
		}
		return RootBindings(renames: rootRenames, receiverBindingLines: rootReceiverBindingLines, receivesBoundAgain: rootReceivesBoundAgain, namesAreBindings: namesAreBindings)
	}

	/// Whether the mock root of `instantiable`, whose `mock()` takes `signature`, binds nothing before its nodes but what node
	/// records bind there too, whatever names its level binds: beside the builders its calls pass up, their adapters, the
	/// builders of its calls' fills it binds apart from their labels and the mocked type's receives of passed-up builders
	/// bound again under their labels, which the walk keeps before the laid-out nodes and the records read as declarations
	/// around them, only the places of a seam's own mock and the overrides of what its tree receives only if available.
	/// `inlinePlacesReadNoBuilder` says no place of another module's public mock its tree builds inline reads a builder
	/// `mock()` takes (`FilledCallBuilders.holeBuildersByInlinePlace`), which no record reads; a root in a module that calls
	/// no other module's public mock reads none (`filledCallBuilders(of:context:seamMockBuilders:optionalBuilderNames:)`).
	/// `bindsSendableFilledCallBuilderApart` says `mock()` binds apart a builder of a call's fills of the `@Sendable` family
	/// (`FilledCallBuilders.bindsSendableBuilderApart`): a deliberate gap, since the record of a call built inside a
	/// `@Sendable` function reads the builder of the call's own family (`NodeRecords.publicMockFilledCallRecord`), so such a
	/// root keeps the walk, as it did before the builders bound apart were read.
	static func bindsOnlyNodesBesideNames(of instantiable: Instantiable, signature: RootSignature, inlinePlacesReadNoBuilder: Bool, bindsSendableFilledCallBuilderApart: Bool) -> Bool {
		bindingsBeforeNodes(of: instantiable, signature: signature, inlinePlacesReadNoBuilder: inlinePlacesReadNoBuilder, bindsSendableFilledCallBuilderApart: bindsSendableFilledCallBuilderApart).bindsOnlyNodes
	}

	/// The sites at which node records refuse the mock root of `instantiable` for what `mock()` binds before its nodes beside
	/// names, by the terms of `bindsOnlyNodesBesideNames(of:signature:inlinePlacesReadNoBuilder:bindsSendableFilledCallBuilderApart:)`, which holds exactly where there
	/// are none. Only a test that observes the sites asks (`NodeRecordRefusalSiteObservation`).
	static func sitesOfBindingsBeforeNodes(of instantiable: Instantiable, signature: RootSignature, inlinePlacesReadNoBuilder: Bool, bindsSendableFilledCallBuilderApart: Bool) -> [NodeRecordRefusalSite] {
		bindingsBeforeNodes(of: instantiable, signature: signature, inlinePlacesReadNoBuilder: inlinePlacesReadNoBuilder, bindsSendableFilledCallBuilderApart: bindsSendableFilledCallBuilderApart).sites
	}

	/// What `mock()` binds before its nodes beyond what node records bind there, term by term.
	private struct BindingsBeforeNodes {
		/// The values bound before the nodes are another count than the records bind there.
		let countsDiffer: Bool
		/// The root is a public mock's that takes an override of a receive only if available, which its records bind before
		/// its nodes and its walk does not.
		let publicMockBindsOverrides: Bool
		/// `mock()` takes a dependency it cannot build as a `@Sendable` autoclosure.
		let takesSendableAutoclosure: Bool
		/// No place of another module's public mock the tree builds inline reads a builder `mock()` takes.
		let inlinePlacesReadNoBuilder: Bool
		/// `mock()` binds apart from its label a builder of a call's fills of the `@Sendable` family, the family of a call
		/// built inside a `@Sendable` function, whose record reads the builder of the call's own family instead.
		let bindsSendableFilledCallBuilderApart: Bool

		var bindsOnlyNodes: Bool {
			!countsDiffer && !takesSendableAutoclosure && inlinePlacesReadNoBuilder && !bindsSendableFilledCallBuilderApart
		}

		var sites: [NodeRecordRefusalSite] {
			let terms: [(holds: Bool, site: NodeRecordRefusalSite)] = [
				(countsDiffer && publicMockBindsOverrides, .publicMockBindsOverrideBeforeNodes),
				(takesSendableAutoclosure, .uncoveredSendableAutoclosureParameter),
				(!inlinePlacesReadNoBuilder, .inlinePlaceReadsBuilderMockTakes),
				(bindsSendableFilledCallBuilderApart, .sendableFilledCallBuilderBoundApart),
				(countsDiffer && !publicMockBindsOverrides, .bindingsBeforeNodesDifferFromRecords),
			]
			return terms.compactMap { $0.holds ? $0.site : nil }
		}
	}

	/// What the mock root of `instantiable` binds before its nodes, term by term, as both questions above read it.
	private static func bindingsBeforeNodes(of instantiable: Instantiable, signature: RootSignature, inlinePlacesReadNoBuilder: Bool, bindsSendableFilledCallBuilderApart: Bool) -> BindingsBeforeNodes {
		let mockedTypeUncoveredProperties = mockedTypeUncoveredProperties(of: instantiable, signature: signature)
		// What `mock()` binds before its nodes beyond the builders its calls pass up and the mocked type's receives of such a
		// builder bound again under their labels, as the walk binds it: each `@Sendable` autoclosure read into a local, each
		// value of one the mocked type instantiates, and each override of an internal mock that its tree receives only if
		// available.
		var bindingsBeforeNodes = signature.uncoveredRootParameters.count { $0.isSendableAutoclosure }
		let sendableAutoclosureBindings = signature.sendableAutoclosureBindings
		bindingsBeforeNodes += mockedTypeUncoveredProperties.count { sendableAutoclosureBindings[$0] != nil }
		let overridesBoundBeforeNodes = signature.onlyIfAvailableOverrides.count { signature.unavailableDependencyOverrideNames[$0.receivedProperty] == nil }
		if instantiable.generateMock != .public {
			bindingsBeforeNodes += overridesBoundBeforeNodes
		}
		// What node records bind there: the mocked type's own places of a seam's own mock, each bound from its builder, and
		// those overrides.
		let rootPlaceCount = mockedTypeUncoveredProperties.count { property in signature.passedUpBuilders.contains { $0.places.contains { $0.property == property } } }
		// A parameter or override named apart is a declaration under its name, which the nodes that receive it bind again
		// under its label (`NodeRecords.mockNamesReadApart(in:)`), and the mocked type's own receive of it is bound
		// again before the nodes, as the walk binds it.
		// A dependency the mock cannot build is a parameter of `mock()`, which the type that instantiates it reads by its
		// name; one taken as a `@Sendable` autoclosure is read into a local before the nodes and bound again by that type.
		// A lazy wrapper `mock()` makes of an instance it takes is bound before the nodes, which are passed it by name
		// (`NodeRecords.mockNamesReadApart(in:)`).
		// A builder a call passes up is a parameter of `mock()`, bound again under the name the calls read it by, which the
		// call's node binds again under its label (`NodeRecords.mockNamesReadApart(in:)`), and an adapter of one is bound
		// under the name the call of the other form reads.
		return BindingsBeforeNodes(
			countsDiffer: bindingsBeforeNodes != rootPlaceCount + overridesBoundBeforeNodes,
			publicMockBindsOverrides: instantiable.generateMock == .public && overridesBoundBeforeNodes > 0,
			takesSendableAutoclosure: signature.uncoveredRootParameters.contains(where: \.isSendableAutoclosure),
			inlinePlacesReadNoBuilder: inlinePlacesReadNoBuilder,
			bindsSendableFilledCallBuilderApart: bindsSendableFilledCallBuilderApart,
		)
	}

	/// Whether `mock()` binds nothing but its nodes, so that its nodes can be laid out from the node records of its world:
	/// it binds nothing else before them (`bindsOnlyNodesBesideNames`), and every name the mocked type is passed apart from
	/// its label is one the records bind too (`bindings`, `RootBindings.namesAreBindings`).
	static func bindsOnlyNodes(besideNames bindsOnlyNodesBesideNames: Bool, bindings: RootBindings) -> Bool {
		bindsOnlyNodesBesideNames && bindings.namesAreBindings
	}
}

extension MockLowering.RootLevelNamesTaken {
	/// What the mock root's level names its nodes apart from, read from `signature`, the signature of `mock()`.
	init(of signature: MockLowering.RootSignature) {
		self.init(
			parametersKeepingTheirLabels: (signature.forwardedParameters + signature.rootDefaultParameters).map(\.property),
			flatReceivedLabels: Set(signature.flatReceivedParameters.map(\.property.label)),
			overrideNames: Set(signature.onlyIfAvailableOverrides.map(\.name)),
			rootLabels: signature.labels.union(signature.lazilyInstantiatedBindings.map(\.name)),
			namesDeclaredInBuilderFunctions: signature.namesDeclaredInBuilderFunctions,
		)
	}
}
