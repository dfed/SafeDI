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

/// The places of other modules' public mocks that a mock root's world builds inline, each with the builder `mock()` takes
/// for the places of its hole type and family that the root's calls fill, read from the world's declarations whatever label
/// the place has, so a place labeled apart from the called mock's place reads the builder as one that shares its label does.
extension MockLowering {
	/// What one walk of a world finds above each declaration: the nearest public mock of another module the world builds
	/// inline above it, and whether a `@Sendable` function above it builds it.
	private struct Above: Hashable {
		let publicMockType: TypeDescription?
		let isInsideSendableFunction: Bool
	}

	/// The builder each place of `world` reads, by declaration, from `filledCallBuilders`, the builders `mock()` takes for
	/// the places its calls fill: a declaration whose nearest public mock of another module built inline above it, among
	/// `foreignPublicMocks`, is declared in a module that sees no instantiable of the type it instantiates, as
	/// `ScopeGenerator.holeBuildersByInlinePlace(in:buildersByFamily:foreignPublicMocks:)` finds such a place on a tree.
	/// `nil` where the world does not say which builder a place reads: a declaration reached beneath two public mocks, or
	/// inside and outside a `@Sendable` function, or a place on a cycle or held in a wrapper, where the root keeps its tree
	/// (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:ownHomeCallWorld:prelaidRows:refused:)`). One walk
	/// of the world's edges, each declaration visited once, then one pass over the declarations it reached
	/// (`GenerationWork.Step.findingInlinePlaceBuildersOfMockRoot`).
	static func inlinePlaceBuilders(
		in world: some NodeRecordVariantFacts,
		filledCallBuilders: [MockFilledCallBuilder.Family: MockFilledCallBuilder],
		foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock],
	) throws -> [DeclarationID: MockFilledCallBuilder]? {
		guard !filledCallBuilders.isEmpty, !foreignPublicMocks.isEmpty else { return [:] }
		let root = world.rootDeclaration
		var aboveByDeclaration = [DeclarationID: Above]()
		var instantiatedTypeByDeclaration = [DeclarationID: TypeDescription]()
		aboveByDeclaration[root] = Above(publicMockType: nil, isInsideSendableFunction: false)
		var pending = [root]
		var visits = 0
		defer {
			GenerationWork.record(visits, by: .findingInlinePlaceBuildersOfMockRoot)
		}
		while let declaration = pending.popLast() {
			guard let above = aboveByDeclaration[declaration] else { continue }
			let scope = world.scope(of: declaration)
			// A call's places are the call's.
			guard scope.publicMockCall == nil else { continue }
			let instantiable = scope.instantiable
			let publicMockAboveChildren = declaration == root ? nil : (foreignPublicMocks[instantiable.concreteInstantiable] != nil ? instantiable.concreteInstantiable : above.publicMockType)
			let childAbove = Above(
				publicMockType: publicMockAboveChildren,
				isInsideSendableFunction: above.isInsideSendableFunction || (declaration != root && NodeRecords.isBuiltInSendableFunction(declaration, in: world)),
			)
			for child in world.edges(from: declaration) {
				visits += 1
				guard let property = world.property(of: child) else { continue }
				let instantiatedType = instantiable.dependencies.first { $0.property == property }?.asInstantiatedType ?? property.typeDescription.asInstantiatedType
				if let known = instantiatedTypeByDeclaration[child] {
					guard known == instantiatedType else { return nil }
				} else {
					instantiatedTypeByDeclaration[child] = instantiatedType
				}
				if let known = aboveByDeclaration[child] {
					guard known == childAbove else {
						// Two routes answer apart: only a declaration no public mock is above on either route is laid out.
						guard known.publicMockType == nil, childAbove.publicMockType == nil else { return nil }
						continue
					}
				} else {
					aboveByDeclaration[child] = childAbove
					pending.append(child)
				}
			}
		}
		var sight = ScopeGenerator.DeclaringModulesSight()
		var builders = [DeclarationID: MockFilledCallBuilder]()
		for (declaration, above) in aboveByDeclaration.sorted(by: { $0.key < $1.key }) {
			visits += 1
			guard let publicMockType = above.publicMockType,
			      let publicMock = foreignPublicMocks[publicMockType],
			      let property = world.property(of: declaration),
			      let instantiatedType = instantiatedTypeByDeclaration[declaration],
			      try !sight.sees(instantiatedType, declaredBesides: publicMock)
			else { continue }
			let family = MockFilledCallBuilder.Family(
				holeType: SeamSignature.HoleType(instantiatedType: instantiatedType.spelledCanonically, builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically),
				isSendable: above.isInsideSendableFunction || NodeRecords.isBuiltInSendableFunction(declaration, in: world) || property.propertyType.isSendable,
			)
			guard let builder = filledCallBuilders[family] else { continue }
			guard world.kind(of: declaration) == .constant, !world.isOnCycle(declaration) else { return nil }
			builders[declaration] = builder
		}
		return builders
	}
}
