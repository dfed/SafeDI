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
	/// (`mockNamesReadApart(in:)`), or binds at the top of its function, from a builder `mock()` takes for a place of a
	/// seam's own mock or from the local `mock()` reads a `@Sendable` autoclosure parameter into
	/// (`mockBindingsAtTopOfFunction(of:in:)`), or `mock()` binds before its nodes where the node is the mocked type's.
	static func mockUncoveredDependencyDischarges(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Set<NodeRecordRefusal> {
		let uncoveredDependencies = world.scope(of: declaration).instantiatedDependenciesNotGenerated
		guard !uncoveredDependencies.isEmpty else { return [] }
		// A world that takes rows keeps refusing a dependency `mock()` takes as a `@Sendable` autoclosure, a deliberate gap:
		// its node is built in a `@Sendable` function a row answers no parents of, so a row would hand that function's other
		// children overrides it marks as staying outside `@Sendable` functions, where the world built whole does not
		// (`NodeRecords.isBeneathSendableNodeHandedItsConfiguration(_:in:)`). It keeps refusing a place of a seam's own mock
		// too: a row's emission writes no binding at the top of a node's function, so a build of the place's owner in a row
		// would hand its construction a binding nothing declared. Its world is laid out built whole.
		let bindings = world.takesRows ? [] : mockBindingsAtTopOfFunction(of: declaration, in: world)
		guard uncoveredDependencies.allSatisfy({ dependency in
			world.mockRootNames.uncoveredParameterName(of: dependency.property) != nil
				|| bindings.contains { $0.dependency == dependency.property }
				|| isBoundByMockBeforeItsNodes(dependency, of: declaration, in: world)
		}) else { return [] }
		return [.uncoveredDependency]
	}

	/// The bindings `declaration`'s function makes at its top, after the receives it binds again, of the dependencies its
	/// type instantiates that the mock cannot build, in the order the type declares them, as the walk writes them
	/// (as 2.4.6's tree walk did): each place of a seam's own mock from its builder
	/// (`mockPlaceBuilderBindings(of:in:)`), and each dependency `mock()` takes as a `@Sendable` autoclosure from the local
	/// `mock()` reads it into. That local is itself `@Sendable`, so a node built in a `@Sendable` function binds it too.
	/// None for the mocked type itself, whose dependencies `mock()` binds before its nodes.
	static func mockBindingsAtTopOfFunction(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [MockPlaceBuilderBinding] {
		guard world.isMockWorld, declaration != world.rootDeclaration else { return [] }
		let placeBindings = mockPlaceBuilderBindings(of: declaration, in: world)
		return world.scope(of: declaration).instantiatedDependenciesNotGenerated.compactMap { dependency in
			placeBindings.first { $0.dependency == dependency.property } ?? world.mockRootNames.uncoveredAutoclosureBinding(of: dependency.property)
		}
	}

	/// The binding of each place of a seam's own mock `declaration`'s type instantiates, from the builder `mock()` takes
	/// for it, in the order the type declares them: the first statements of the node's function, after the receives it
	/// binds again, as 2.4.6's tree walk wrote them. None for the
	/// mocked type itself, whose places `mock()` binds before its nodes. A node built in a `@Sendable` function, or
	/// beneath one, binds them there too, from the builder of the place's family, which the walk binds them from (a
	/// `@Sendable` builder, which the function may capture).
	static func mockPlaceBuilderBindings(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> [MockPlaceBuilderBinding] {
		guard world.isMockWorld, declaration != world.rootDeclaration else { return [] }
		return world.scope(of: declaration).instantiatedDependenciesNotGenerated.compactMap { placeBuilderBinding(of: $0.property, at: declaration, in: world) }
	}

	/// The binding of `property`, a place of a seam's own mock `declaration`'s type instantiates, from its builder: where
	/// `mock()` also takes a flat parameter for `property` outside its fills, only a fill binds it from the builder
	/// (`MockRootNames.fillPlaceBuilderBinding(of:)`), as the walk does. It is read of the world's own names, which no row
	/// logs, a deliberate gap: a row's names answer `nil` (`MockWorldsRows`), so a world that takes rows keeps refusing
	/// such a fill, and its world is laid out built whole.
	static func placeBuilderBinding(of property: Property, at declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> MockPlaceBuilderBinding? {
		world.mockRootNames.placeBuilderBinding(of: property) ?? (world.construction(of: declaration) == .fill ? world.rootLevelNames.fillPlaceBuilderBinding(of: property) : nil)
	}

	/// Whether `dependency` is one the mocked type itself instantiates that `mock()` binds before its nodes, as a
	/// declaration the nodes read: a place of a seam's own mock, from its builder, or a dependency `mock()` takes as a
	/// `@Sendable` autoclosure, from the local it reads it into, whatever wrapper holds it: a node that receives the
	/// value of one held lazily reads the wrapper's instance, as it reads any lazily instantiated declaration's.
	private static func isBoundByMockBeforeItsNodes(_ dependency: Dependency, of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Bool {
		declaration == world.rootDeclaration
			&& (world.mockRootNames.placeBuilderBinding(of: dependency.property) ?? world.mockRootNames.uncoveredAutoclosureBinding(of: dependency.property)) != nil
	}

	/// The name of the parameter of `mock()` each dependency `declaration`'s type instantiates that its scope does not build
	/// is read by, by the dependency's property, where it is named apart from its label.
	static func uncoveredArgumentNames(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> [Property: String] {
		var names = [Property: String]()
		for dependency in world.scope(of: declaration).instantiatedDependenciesNotGenerated {
			let name = world.mockRootNames.uncoveredParameterName(of: dependency.property)
				?? (world.mockRootNames.placeBuilderBinding(of: dependency.property) ?? world.mockRootNames.uncoveredAutoclosureBinding(of: dependency.property))?.property.label
			guard let name, name != dependency.property.label else { continue }
			names[dependency.property] = name
		}
		return names
	}
}
