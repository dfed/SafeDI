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
	/// (`mockNamesReadApart(in:)`), or as a `@Sendable` autoclosure or a place a seam's own mock builds from its builder,
	/// which the node binds at the top of its function (`mockPlaceBuilderBindings(of:in:)`).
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

	/// The binding of each place of a seam's own mock, and each value of a `@Sendable` autoclosure parameter,
	/// `declaration`'s type instantiates, from the builder `mock()` takes for it, in the order the type declares them: the
	/// first statements of the node's function, after the receives it
	/// binds again, as the walk writes them (`MockLowering.ConstantNode.receiverBindingLines(indent:)`): from the builder,
	/// `@Sendable` for a node built in a `@Sendable` function or beneath one, and from the local `mock()` reads a
	/// `@Sendable` autoclosure parameter into. None for the mocked type itself, whose places `mock()` binds before its
	/// nodes.
	static func mockPlaceBuilderBindings(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [MockPlaceBuilderBinding] {
		guard world.isMockWorld, declaration != world.rootDeclaration else { return [] }
		let bindings = world.scope(of: declaration).instantiatedDependenciesNotGenerated.compactMap { world.mockRootNames.placeBuilderBinding(of: $0.property) }
		guard !bindings.isEmpty else { return [] }
		return bindings
	}

	/// Whether `dependency` is a place of a seam's own mock, or a value of a `@Sendable` autoclosure parameter, that the
	/// mocked type itself instantiates, which `mock()` binds from its builder or local before its nodes, as a declaration
	/// the nodes read: a wrapper's instance included, which the nodes read as they read a wrapper the mocked type builds.
	private static func isPlaceMockBindsBeforeItsNodes(_ dependency: Dependency, of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Bool {
		declaration == world.rootDeclaration
			&& world.mockRootNames.placeBuilderBinding(of: dependency.property) != nil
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
