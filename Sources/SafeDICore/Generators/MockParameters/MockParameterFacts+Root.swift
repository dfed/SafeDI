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
		for item in reach.items(from: states) {
			switch item {
			case let .creation(creation):
				let dependency = reach.dependencyByProperty[Int(creation.property)]
				if isListed.insert(dependency.property).inserted {
					dependencies.append(dependency)
				}
			case let .unavailable(property):
				if !unavailable.contains(reach.propertyValues[Int(property)]) {
					unavailable.append(reach.propertyValues[Int(property)])
				}
			}
		}
		var creatingTypes = [Property: [TypeDescription]]()
		for dependency in mockedTypeUncoveredDependencies {
			creatingTypes[dependency.property, default: []].append(instantiable.concreteInstantiable)
		}
		var positionByLabel = [String: Int]()
		for (position, dependency) in instantiable.dependencies.enumerated() where positionByLabel[dependency.property.label] == nil {
			positionByLabel[dependency.property.label] = position
		}
		let asDeclared = rootChildren.built.indices.sorted {
			(positionByLabel[rootChildren.built[$0].property.label] ?? Int.max, $0) < (positionByLabel[rootChildren.built[$1].property.label] ?? Int.max, $1)
		}
		for case let .creation(creation) in reach.items(from: asDeclared.map { states[$0] }, asDeclared: true) {
			let property = reach.propertyValues[Int(creation.property)]
			if creatingTypes[property]?.contains(creation.creatingType) != true {
				creatingTypes[property, default: []].append(creation.creatingType)
			}
		}
		let inside = Set(reach.instantiatedInsideSendableFunctions(from: states).map { reach.propertyValues[Int($0)] })
		let hidden = reach.hidden(from: states)
		let hiddenProperties = Set(hidden.instantiated.map { reach.propertyValues[Int($0)] })
		let reservedNames = reach.reservedNames(from: states)
		var names = ScopeGenerator.MockTreeNames(
			rootProperties: rootChildren.built.map(\.property),
			mockedTypeUncoveredDependencies: mockedTypeUncoveredDependencies,
			uncoveredDependencies: dependencies.map { dependency in
				ScopeGenerator.MockTreeNames.UncoveredDependency(
					dependency: dependency,
					isHiddenWhereReferenced: hiddenProperties.contains(dependency.property),
					isInstantiatedInSendableFunction: inside.contains(dependency.property),
					creatingTypes: creatingTypes[dependency.property] ?? [],
				)
			},
			namesDeclaredInBuilderFunctions: reservedNames.declared,
			builderFunctionNames: reservedNames.builderFunctions,
		)
		names.unavailableDependencyProperties = unavailable
		names.unavailableDependencyPropertiesHiddenBeneath = Set(hidden.unavailable.map { reach.propertyValues[Int($0)] })
		names.unavailableDependencyPropertiesOutsideSendableWrappers = reach.unavailableOutsideSendableWrappers(beneath: rootChildren.built).subtracting(unavailable)
		names.rootHoleSiteProperties = rootChildren.sites
		return RootNames(
			treeNames: ScopeGenerator.TreeNames(names: names, mockedTypeUncoveredProperties: Set(mockedTypeUncoveredDependencies.map(\.property))),
			inputs: inputs(at: root, instantiable: instantiable, spelledAs: bound, surfacedByPublicMockCalls: surfacedByPublicMockCalls),
		)
	}

	/// What the tree of the root at `node` receives from above it.
	private func inputs(at node: Int, instantiable: Instantiable, spelledAs bound: Set<Property>, surfacedByPublicMockCalls: Set<Property>) -> MockRootParameterInputs {
		func values(_ rows: BitRows) -> Set<Property> {
			var values = Set<Property>()
			values.formUnionKeepingMostExplicitSpelling(rows.columns(inRow: node).map { properties[Int($0)] })
			return values
		}
		// A type the promotion spells more explicitly is taken in that spelling.
		var received = Set<Property>()
		var omittedByEveryPublicMockCall = Set<Property>()
		let forwarded = Set(instantiable.dependencies.compactMap { $0.source == .forwarded ? $0.property : nil })
		let required = values(receives.required)
		let allReceived = values(receives.received)
		// What the mock passes `nil` wherever it is received leaves nothing to `mock()`.
		let offeredUnread = pins.rootLevels[node]?.offeredUnread ?? []
		let receivedAsNil = (pins.rootLevels[node]?.passedNil ?? []).subtracting(offeredUnread)
		for property in allReceived.filter({ required.contains($0) || !receivedAsNil.contains($0.asUnwrappedProperty) }) {
			if let index = bound.firstIndex(of: property) {
				received.insert(bound[index])
			} else {
				received.insert(property)
				if !forwarded.contains(property), !forwarded.contains(property.asUnwrappedProperty) {
					omittedByEveryPublicMockCall.insert(property)
				}
			}
		}
		return MockRootParameterInputs(
			receivedProperties: received,
			requiredReceivedProperties: required,
			onlyIfAvailableUnwrappedReceivedProperties: values(receives.onlyIfAvailableUnwrapped)
				.subtracting(receivedAsNil)
				.subtracting(required.map(\.asUnwrappedProperty)),
			typesDeclaredEscaping: typesDeclaredEscaping(beneath: node),
			propertiesToDeclare: graph.nodes[node].scope.propertiesToDeclare,
			receivedOnlyByPublicMockCalls: surfacedByPublicMockCalls.union(omittedByEveryPublicMockCall),
			passedByPublicMockCalls: surfacedByPublicMockCalls,
			passedByPublicMockCallLabelsReadInsideSendableFunctions: [],
			mockBuilders: nil,
			offeredUnread: offeredUnread,
		)
	}
}
