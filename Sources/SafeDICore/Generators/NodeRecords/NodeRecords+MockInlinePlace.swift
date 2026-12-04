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
	/// The builder each place of another module's public mock that `world`, an internal mock root's world built whole,
	/// builds inline reads, by the place's declaration (`MockRootNames.inlinePlaceBuilders`): the builder of `mock()` among
	/// `buildersByFamily` for the place's hole type and family, where the module that declares the public mock nearest above
	/// the place, among `foreignPublicMocks`, sees no instantiable of the type the place instantiates, as
	/// `declaringModulesSight`, what the walk resolved, answers, and as the walk finds them
	/// by node (`ScopeGenerator.holeBuildersByInlinePlace(in:buildersByFamily:foreignPublicMocks:)`). A call's places are
	/// the call's, and a rename or a hole builds nothing.
	///
	/// `nil` where the records cannot read the builder as the walk does: a place reached beneath two public mocks built
	/// inline, or none and one, or reading a builder along two routes, which the walk judges per path; and a place held in a
	/// wrapper that reads a builder, which the walk binds around its builder function
	/// (`MockLowering.InlinePlace.wrapperBindingLines`). The walk visits each declaration once, so its work is linear in the
	/// world.
	static func mockInlinePlaceBuilders(
		in world: TypeFactsGraph,
		buildersByFamily: [MockFilledCallBuilder.Family: MockFilledCallBuilder],
		foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock],
		declaringModulesSight: ScopeGenerator.DeclaringModulesSight,
	) throws -> [DeclarationID: MockFilledCallBuilder]? {
		var builders = [DeclarationID: MockFilledCallBuilder]()
		var declaringModulesSight = declaringModulesSight
		// The public mock built inline nearest above each declaration visited, `.some(nil)` where none is.
		var enclosingByDeclaration = [TypeDescription??](repeating: nil, count: world.declarationCount)
		// Each declaration with the public mock built inline nearest above it, and the type it instantiates, which a
		// `fulfilledByType:` its parent declares names.
		var toVisit: [(declaration: DeclarationID, enclosing: TypeDescription?, instantiatedType: TypeDescription?)] = [(world.rootDeclaration, nil, nil)]
		while let (declaration, enclosing, declaredInstantiatedType) = toVisit.popLast() {
			if let visited = enclosingByDeclaration[Int(declaration)] {
				guard visited == enclosing else { return nil }
				continue
			}
			enclosingByDeclaration[Int(declaration)] = .some(enclosing)
			GenerationWork.record(1, by: .findingMockInlinePlaceBuilders)
			let scope = world.scope(of: declaration)
			guard scope.publicMockCall == nil else { continue }
			let kind = world.kind(of: declaration)
			switch kind {
			case .alias, .hole:
				continue
			case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
				break
			}
			if let property = world.property(of: declaration), let enclosing, let publicMock = foreignPublicMocks[enclosing] {
				let instantiatedType = declaredInstantiatedType ?? property.typeDescription.asInstantiatedType
				if try !declaringModulesSight.sees(instantiatedType, declaredBesides: publicMock) {
					let family = MockFilledCallBuilder.Family(
						holeType: SeamSignature.HoleType(instantiatedType: instantiatedType.spelledCanonically, builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically),
						isSendable: world.isBuiltInsideSendableFunction(declaration) || property.propertyType.isSendable,
					)
					if let builder = buildersByFamily[family] {
						// A place reached along two routes may be inside a `@Sendable` function along one alone, whose family differs.
						guard kind == .constant, world.parents(of: Int(declaration)).count == 1 else { return nil }
						builders[declaration] = builder
					}
				}
			}
			let instantiable = scope.instantiable
			let enclosingBelow = foreignPublicMocks[instantiable.concreteInstantiable] == nil ? enclosing : instantiable.concreteInstantiable
			for child in world.edges(from: declaration).reversed() {
				let instantiatedType = world.property(of: child).flatMap { property in instantiable.dependencies.first { $0.property == property }?.asInstantiatedType }
				toVisit.append((child, enclosingBelow, instantiatedType))
			}
		}
		return builders
	}
}
