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
extension NodeRecords {
	/// The refusals of stage 1 a node of a mock root's world discharges where its type instantiates dependencies its scope
	/// does not build (`Scope.instantiatedDependenciesNotGenerated`): `uncoveredDependency` where `mock()` takes each as a
	/// plain value (`MockRootNames.uncoveredParameterName(of:)`), which the node's construction reads by the parameter's
	/// name (`uncoveredArgumentNames(of:in:)`) and every receive beneath reads as the walk routes it
	/// (`mockNamesReadApart(in:)`). A dependency `mock()` takes as a `@Sendable` autoclosure, which the node binds
	/// from it at the top of its function, keeps the refusal, as does a place a seam's own mock builds from its builder.
	static func mockUncoveredDependencyDischarges(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Set<NodeRecordRefusal> {
		let uncoveredDependencies = world.scope(of: declaration).instantiatedDependenciesNotGenerated
		guard !uncoveredDependencies.isEmpty else { return [] }
		let placeBindings = mockPlaceBuilderBindings(of: declaration, in: world)
		guard uncoveredDependencies.allSatisfy({ dependency in
			world.mockRootNames.uncoveredParameterName(of: dependency.property) != nil
				|| placeBindings.contains { $0.dependency == dependency.property }
				|| isPlaceMockBindsBeforeItsNodes(dependency, of: declaration, in: world)
		}) else { return [] }
		return [.uncoveredDependency]
	}

	/// The binding of each place of a seam's own mock `declaration`'s type instantiates, from the builder `mock()` takes
	/// for it, in the order the type declares them: the first statements of the node's function, after the receives it
	/// binds again, as the walk writes them (`MockLowering.ConstantNode.receiverBindingLines(indent:)`). None for the
	/// mocked type itself, whose places `mock()` binds before its nodes, and none for a node built in a `@Sendable`
	/// function or beneath one, where the builder is `@Sendable` and a record would have to keep its call inside the
	/// function. A node beside such a function, as every node is in a world whose other branches build one, binds its
	/// places from the plain builders `mock()` takes, as the walk does. A node built inside a fill of a call of another
	/// module's public mock binds each place from the builder of the place's family instead, inside a `@Sendable`
	/// function too (`placeBuilderBinding(of:instantiatedBy:in:)`).
	static func mockPlaceBuilderBindings(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [MockPlaceBuilderBinding] {
		guard world.isMockWorld, declaration != world.rootDeclaration else { return [] }
		let dependencies = world.scope(of: declaration).instantiatedDependenciesNotGenerated
		guard !dependencies.isEmpty else { return [] }
		if isBuiltInsideFill(declaration, in: world) {
			return dependencies.compactMap { fillPlaceBuilderBinding(of: $0.property, in: world) }
		} else {
			let bindings = dependencies.compactMap { world.mockRootNames.placeBuilderBinding(of: $0.property) }
			guard !bindings.isEmpty, !isBuiltInOrBeneathSendableFunction(declaration, in: world) else { return [] }
			return bindings
		}
	}

	/// The binding of `property`, a dependency `declaration`'s type instantiates and does not build, from the builder `mock()`
	/// takes for it, as `mockPlaceBuilderBindings(of:in:)` reads it: from the builder of a place inside fills where
	/// `declaration` is built inside a fill (`isBuiltInsideFill(_:in:)`), and from the builder of a seam's own place where
	/// it is not.
	static func placeBuilderBinding(of property: Property, instantiatedBy declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> MockPlaceBuilderBinding? {
		isBuiltInsideFill(declaration, in: world)
			? fillPlaceBuilderBinding(of: property, in: world)
			: world.mockRootNames.placeBuilderBinding(of: property)
	}

	/// The binding of `property`, a place inside a fill, from the builder of its family (`MockRootNames.fillPlaceBuilderBinding(of:)`),
	/// read only of a world's own names. A row of the mock worlds' shared graph, whose names log every answer they give
	/// (`LoggedMockRootNames`), holds no node inside a fill, since the shared pass refuses a call whose fills hold a place
	/// (`fillHoldsPlace`): a row's world answers none, and such a node would keep the tree.
	private static func fillPlaceBuilderBinding(of property: Property, in world: some NodeRecordVariantFacts) -> MockPlaceBuilderBinding? {
		(world.mockRootNames as? MockRootNames)?.fillPlaceBuilderBinding(of: property)
	}

	/// Whether `declaration` is a fill (`DeclarationConstruction.fill`) or a node of a fill's tree. The world keeps a fill's
	/// tree apart from what the mock builds outside its fills, so a type built in both is two declarations
	/// (`generate_makesOnlyTreesLevelFunctionsFromRecords_whenTypeBindingFillsPlaceIsAlsoBuiltOutsideFills`).
	private static func isBuiltInsideFill(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		var visited = Set<DeclarationID>()
		var pending = [declaration]
		var isInside = false
		while !isInside, let next = pending.popLast() {
			if visited.insert(next).inserted {
				isInside = world.construction(of: next) == .fill
				pending.append(contentsOf: world.parents(of: next).map(\.parent))
			}
		}
		return isInside
	}

	/// Whether `dependency` is a place of a seam's own mock that the mocked type itself instantiates, which `mock()` binds
	/// from its builder before its nodes, as a declaration the nodes read. One held in a wrapper is served only where the
	/// mock builds no node, since a node's read of the wrapper's instance is no read of a declaration the records hold.
	private static func isPlaceMockBindsBeforeItsNodes(_ dependency: Dependency, of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Bool {
		declaration == world.rootDeclaration
			&& world.mockRootNames.placeBuilderBinding(of: dependency.property) != nil
			&& (dependency.property.propertyType.isConstant || world.declarationCount == 1)
	}

	/// Whether `declaration`, a node of a mock root's world, or a node on any path above it, is built in a `@Sendable`
	/// function of its own (`isBuiltInSendableFunction(_:in:)`): every function a `@Sendable` one calls is `@Sendable`.
	private static func isBuiltInOrBeneathSendableFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		var visited = Set<DeclarationID>()
		var pending = [declaration]
		var isBeneath = false
		while !isBeneath, let next = pending.popLast() {
			if visited.insert(next).inserted {
				isBeneath = isBuiltInSendableFunction(next, in: world)
				pending.append(contentsOf: world.parents(of: next).map(\.parent))
			}
		}
		return isBeneath
	}

	/// The name of the parameter of `mock()` each dependency `declaration`'s type instantiates that its scope does not build
	/// is read by, by the dependency's property, where it is named apart from its label, as the walk passes it
	/// (`MockLowering.argumentValues(of:given:lazilyInstantiatedInstanceProperties:unavailableProperties:bindingNamesPassedByName:uncoveredParameterNames:)`).
	static func uncoveredArgumentNames(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> [Property: String] {
		var names = [Property: String]()
		for dependency in world.scope(of: declaration).instantiatedDependenciesNotGenerated {
			let name = world.mockRootNames.uncoveredParameterName(of: dependency.property) ?? world.mockRootNames.placeBuilderBinding(of: dependency.property)?.property.label
			guard let name, name != dependency.property.label else { continue }
			names[dependency.property] = name
		}
		return names
	}
}
