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

extension MockParameterFacts {
	/// The names and receives of one mock root's tree, as `ScopeGenerator.mockRootParameters(instantiable:mockDefaults:treeNames:inputs:)`
	/// reads them.
	struct RootNames {
		let treeNames: ScopeGenerator.TreeNames
		let inputs: MockRootParameterInputs
	}

	/// The names of the root at `index` of `roots`, whose promotion binds `bound`.
	///
	/// Its work grows with what the root builds itself and what `mock()` declares: it reads the rows of the root's children,
	/// and enters a tree only where the tree leaves something to `mock()`.
	func names(ofRoot index: Int, instantiable: Instantiable, spelledAs bound: Set<Property>, surfacedByPublicMockCalls: Set<Property>) -> RootNames {
		let root = roots[index]
		let rootChildren = children[root]
		var builtAtRoot = Set(rootChildren.sites)
		for child in rootChildren.built {
			builtAtRoot.insert(child.property)
			if let instanceProperty = child.property.asLazilyInstantiatedInstanceProperty {
				builtAtRoot.insert(instanceProperty)
			}
		}
		let mockedTypeUncoveredDependencies = instantiable.dependencies.filter { $0.source.isInstantiated && !builtAtRoot.contains($0.property) }
		let states = reach.states(of: rootChildren.built)

		var dependencies = [Dependency]()
		var isListed = Set<Property>()
		for dependency in mockedTypeUncoveredDependencies where isListed.insert(dependency.property).inserted {
			dependencies.append(dependency)
		}
		var unavailable = rootChildren.unavailable
		var isListedUnavailable = Set(unavailable)
		var filledCalls = [MockParameterFills.FilledCall]()
		var buildersOfFirstCall: SharedFilledCallBuilders?
		var fillPlaces = [ScopeGenerator.FillPlace]()
		var nodesOfCallsFillingBuilders = [Int]()
		var passedUpBuilderFamilies = [Property: MockLowering.PassedUpBuilderFamily]()
		func addBuildersPassedUp(byCallAt node: Int, isInside: Bool, isInsideFill: Bool) {
			let scope = graph.nodes[node].scope
			if let call = scope.publicMockCall {
				MockLowering.PassedUpBuilderFamily.add(passedUpBy: call, receivedBy: scope.instantiable.dependencies, capturesSendably: isInside, isInsideFill: isInsideFill, to: &passedUpBuilderFamilies)
			}
		}
		for item in reach.items(from: states) {
			switch item {
			case let .creation(creation):
				if isListed.insert(creation.dependency.property).inserted {
					dependencies.append(creation.dependency)
				}
			case let .unavailable(property):
				if isListedUnavailable.insert(reach.propertyValues[Int(property)]).inserted {
					unavailable.append(reach.propertyValues[Int(property)])
				}
			case let .call(state):
				let node = Int(state / 2)
				let isInside = state % 2 == 1
				if fills.fillsBuilders(atCall: node), let filledCall = fills.filledCall(at: node, isInsideSendableFunction: isInside) {
					let contents = fills.contents(ofCallAt: node, isInsideSendableFunction: isInside, numberedFrom: fillPlaces.count)
					if filledCalls.isEmpty {
						buildersOfFirstCall = fills.sharedBuilders(ofCallAt: node, isInsideSendableFunction: isInside)
					}
					filledCalls.append(filledCall)
					filledCalls += contents.filledCalls
					fillPlaces += contents.places
					nodesOfCallsFillingBuilders.append(node)
					for call in contents.callsPassingUpBuilders {
						addBuildersPassedUp(byCallAt: call.node, isInside: call.isInsideSendableFunction, isInsideFill: true)
					}
				}
				addBuildersPassedUp(byCallAt: node, isInside: isInside, isInsideFill: false)
			}
		}
		var creatingTypes = [Property: [TypeDescription]]()
		var listedCreatingTypes = [Property: Set<TypeDescription>]()
		func addCreatingType(_ type: TypeDescription, of property: Property) {
			if listedCreatingTypes[property, default: []].insert(type).inserted {
				creatingTypes[property, default: []].append(type)
			}
		}
		for dependency in mockedTypeUncoveredDependencies {
			addCreatingType(instantiable.concreteInstantiable, of: dependency.property)
		}
		var positionByLabel = [String: Int]()
		for (position, dependency) in instantiable.dependencies.enumerated() where positionByLabel[dependency.property.label] == nil {
			positionByLabel[dependency.property.label] = position
		}
		let asDeclared = rootChildren.built.indices.sorted {
			(positionByLabel[rootChildren.built[$0].property.label] ?? Int.max, $0) < (positionByLabel[rootChildren.built[$1].property.label] ?? Int.max, $1)
		}
		for case let .creation(creation) in reach.items(from: asDeclared.map { states[$0] }, asDeclared: true) {
			addCreatingType(creation.creatingType, of: reach.propertyValues[Int(creation.property)])
		}
		let inside = Set(reach.instantiatedInsideSendableFunctions(from: states).map { reach.propertyValues[Int($0)] })
		let hidden = reach.hidden(from: states)
		let hiddenProperties = Set(hidden.instantiated.map { reach.propertyValues[Int($0)] })
		let unsettledProperties = Set(hidden.unsettled.map { reach.propertyValues[Int($0)] })
		let reservedNames = reach.reservedNames(from: states)
		var names = ScopeGenerator.MockTreeNames(
			rootProperties: rootChildren.built.map(\.property),
			mockedTypeUncoveredDependencies: mockedTypeUncoveredDependencies,
			uncoveredDependencies: dependencies.map { dependency in
				ScopeGenerator.MockTreeNames.UncoveredDependency(
					dependency: dependency,
					isHiddenWhereReferenced: hiddenProperties.contains(dependency.property),
					mayBeReadUnderItsLabel: unsettledProperties.contains(dependency.property),
					isInstantiatedInSendableFunction: inside.contains(dependency.property),
					creatingTypes: creatingTypes[dependency.property] ?? [],
				)
			},
			namesDeclaredInBuilderFunctions: reservedNames.declared,
			builderFunctionNames: reservedNames.builderFunctions,
		)
		names.unavailableDependencyProperties = unavailable
		names.unavailableDependencyPropertiesHiddenBeneath = Set(hidden.unavailable.map { reach.propertyValues[Int($0)] })
		names.rootHoleSiteProperties = rootChildren.sites
		names.passedUpBuilderFamilies = passedUpBuilderFamilies
		if !filledCalls.isEmpty {
			names.namesDeclaredInFills = fills.names(ofCallsAt: nodesOfCallsFillingBuilders)
			names.fillPlaces = fillPlaces
			if filledCalls.count == 1, let buildersOfFirstCall {
				names.filledFamiliesOfWorld = buildersOfFirstCall.families
				names.sharedFilledCallBuilders = buildersOfFirstCall
			} else {
				names.filledFamiliesOfWorld = FilledFamily.families(ofCallsFillingEveryBuilder: filledCalls)
			}
		}
		return RootNames(
			treeNames: ScopeGenerator.TreeNames(names: names, mockedTypeUncoveredProperties: Set(mockedTypeUncoveredDependencies.map(\.property))),
			inputs: inputs(ofRoot: index, instantiable: instantiable, spelledAs: bound, surfacedByPublicMockCalls: surfacedByPublicMockCalls).readingUnbuiltDependencies(of: names),
		)
	}

	/// What the tree of the root at `index` of `roots` receives from above it.
	private func inputs(ofRoot index: Int, instantiable: Instantiable, spelledAs bound: Set<Property>, surfacedByPublicMockCalls: Set<Property>) -> MockRootParameterInputs {
		let node = roots[index]
		func values(_ rows: BitRows) -> Set<Property> {
			var values = Set<Property>()
			values.formUnionKeepingMostExplicitSpelling(rows.columns(inRow: node).map { properties[Int($0)] })
			return values
		}
		// A type the promotion spells more explicitly is taken in that spelling.
		var received = Set<Property>()
		var omittedByEveryPublicMockCall = Set<Property>()
		let forwarded = Set(instantiable.dependencies.compactMap { $0.source == .forwarded ? $0.property : nil })
		// What the fills of the calls beneath the root read from above it that nothing else does.
		let readOnlyByFills = readFromAboveOnlyByFills(at: node)
		let readByFills = Set(readOnlyByFills.required).union(readOnlyByFills.onlyIfAvailable)
		let omittedInFills = readByFills.isEmpty ? [] : propertiesOmittedByEveryPublicMockCall(beneath: node)
		// What a fill requires is required, though a type beneath the root receives it only if available.
		let required = values(receives.required).union(values(receives.requiredIncludingFills))
		let allReceived = values(receives.received)
		// What the mock passes `nil` wherever it is received leaves nothing to `mock()`.
		var offeredUnread = pins.rootLevels[node]?.offeredUnread ?? []
		let receivedAsNil = (pins.rootLevels[node]?.passedNil ?? []).subtracting(offeredUnread)
		let receivedOnlyByCalls = receives.publicMockCallRows?.receivedOnlyByCalls(inRow: node) ?? []
		// An alias received only if available reads the optional form that the mocked type forwards, so promotion binds nothing
		// for the property it names. The mock still offers an override of it, unless only such calls receive it.
		let propertiesReceivedOnlyByCalls = forwarded.isEmpty ? [] : Set(receivedOnlyByCalls.map { properties[Int($0)] })
		func isReadAsForwardedOptional(_ property: Property) -> Bool {
			forwarded.contains(property.asOptionalProperty) && !propertiesReceivedOnlyByCalls.contains(property)
		}
		for property in allReceived.filter({ required.contains($0) || !receivedAsNil.contains($0.asUnwrappedProperty) }).union(readByFills) {
			if let index = bound.firstIndex(of: property) {
				received.insert(bound[index])
			} else {
				received.insert(property)
				if !readByFills.contains(property) || omittedInFills.contains(property.asUnwrappedProperty), !forwarded.contains(property), !forwarded.contains(property.asUnwrappedProperty), !isReadAsForwardedOptional(property) {
					omittedByEveryPublicMockCall.insert(property)
				}
			}
		}
		offeredUnread.subtract(required.map(\.asUnwrappedProperty))
		let neitherReadNorOffered = MockTreeNamesFromWorld.unreadAndNotOffered(
			offeredUnread.subtracting(pins.rootLevels[node]?.offeredUnreadBesideLoop ?? []),
			by: instantiable,
			receivedProperties: received,
			childProperties: rootChildren[index].map(\.property),
		)
		offeredUnread.subtract(neitherReadNorOffered)
		received = received.filter { !neitherReadNorOffered.contains($0.asUnwrappedProperty) }
		// A public mock takes such a value as a parameter, which a function captures; only an internal mock leaves it out.
		let passedInside = instantiable.generateMock == .public ? [] : receives.publicMockCallRows?.passedInsideSendableFunctions(inRow: node) { surfacedByPublicMockCalls.contains(properties[Int($0)]) } ?? []
		return MockRootParameterInputs(
			receivedProperties: received,
			requiredReceivedProperties: required,
			onlyIfAvailableUnwrappedReceivedProperties: values(receives.onlyIfAvailableUnwrapped)
				.subtracting(receivedAsNil)
				.union(readOnlyByFills.onlyIfAvailable.map(\.asUnwrappedProperty))
				// What anything requires is required, though a fill reads it only if available.
				.subtracting(required.map(\.asUnwrappedProperty))
				.subtracting(neitherReadNorOffered),
			typesDeclaredEscaping: typesDeclaredEscaping(beneath: node),
			propertiesToDeclare: graph.nodes[node].scope.propertiesToDeclare,
			receivedOnlyByPublicMockCalls: surfacedByPublicMockCalls.union(omittedByEveryPublicMockCall),
			passedByPublicMockCalls: surfacedByPublicMockCalls,
			passedByPublicMockCallLabelsReadInsideSendableFunctions: Set(passedInside.map { properties[Int($0)].label }),
			mockBuilders: nil,
			offeredUnread: offeredUnread,
		)
	}

	/// What the fills of the calls beneath `node` read from above it that nothing else beneath it reads: each value
	/// required, and each only received if available.
	private func readFromAboveOnlyByFills(at node: Int) -> (required: [Property], onlyIfAvailable: [Property]) {
		guard let fillRows = receives.fillRows else { return ([], []) }
		let received = Set(receives.received.columns(inRow: node))
		let required = receives.requiredIncludingFills.columns(inRow: node).filter { !received.contains($0) }
		let requiredSet = Set(required)
		let onlyIfAvailable = fillRows.onlyIfAvailableIncludingFills.columns(inRow: node).filter { !received.contains($0) && !requiredSet.contains($0) }
		return (required.map { properties[Int($0)] }, onlyIfAvailable.map { properties[Int($0)] })
	}
}
