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
	/// the places of each hole type and family its calls fill or pass up: a declaration whose nearest public mock of another module built inline above it, among
	/// `foreignPublicMocks`, is declared in a module that sees no instantiable of the type it instantiates, as
	/// `ScopeGenerator.holeBuildersByInlinePlace(in:buildersByFamily:foreignPublicMocks:)` finds such a place on a tree.
	/// `nil` where the world does not say which builder a place reads: a declaration of a hole type `mock()` takes a builder
	/// of, reached on two routes (or beneath one so reached) that differ in the public mock above it or in whether a
	/// `@Sendable` function builds it, a place on a cycle, or a wrapper whose type takes more than the one value it forwards, where the root is refused
	/// (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:ownHomeCallWorld:prelaidRows:refused:)`). One walk
	/// of the world's edges, each declaration visited once, then one pass over the declarations it reached
	/// (`GenerationWork.Step.findingInlinePlaceBuildersOfMockRoot`).
	static func inlinePlaceBuilders(
		in world: some NodeRecordVariantFacts,
		builders filledCallBuilders: [MockFilledCallBuilder.Family: MockFilledCallBuilder],
		foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock],
	) throws -> [DeclarationID: MockFilledCallBuilder]? {
		guard !filledCallBuilders.isEmpty, !foreignPublicMocks.isEmpty else { return [:] }
		let root = world.rootDeclaration
		var aboveByDeclaration = [DeclarationID: Above]()
		var instantiatedTypeByDeclaration = [DeclarationID: TypeDescription]()
		aboveByDeclaration[root] = Above(publicMockType: nil, isInsideSendableFunction: false)
		var pending = [root]
		var answeredApart = [DeclarationID]()
		var visits = 0
		defer {
			GenerationWork.record(visits, by: .findingInlinePlaceBuildersOfMockRoot)
		}
		while let declaration = pending.popLast() {
			guard let above = aboveByDeclaration[declaration] else { continue }
			let scope = world.scope(of: declaration)
			let instantiable = scope.instantiable
			// A call's places are the call's, and its children are its fills, which the caller's module builds where the call
			// is: a fill is beneath the public mock above the call, not the called one.
			let isCall = scope.publicMockCall != nil
			let publicMockAboveChildren = declaration == root ? nil : (!isCall && foreignPublicMocks[instantiable.concreteInstantiable] != nil ? instantiable.concreteInstantiable : above.publicMockType)
			let childAbove = Above(
				publicMockType: publicMockAboveChildren,
				isInsideSendableFunction: above.isInsideSendableFunction || (declaration != root && NodeRecords.isBuiltInSendableFunction(declaration, in: world)),
			)
			for child in world.edges(from: declaration) {
				visits += 1
				guard let property = world.property(of: child) else { continue }
				if let known = aboveByDeclaration[child] {
					// Two routes answer apart: the world does not say which builder the place, or a place beneath it, reads,
					// which matters only where a builder of its hole type exists (checked once the walk is done).
					if known != childAbove {
						answeredApart.append(child)
					}
				} else {
					// A declaration is a property of one type, so every route reads one instantiated type of it.
					instantiatedTypeByDeclaration[child] = instantiable.dependencies.first { $0.property == property }?.asInstantiatedType ?? property.typeDescription.asInstantiatedType
					aboveByDeclaration[child] = childAbove
					pending.append(child)
				}
			}
		}
		// A declaration reached on two routes that answer apart, and every declaration beneath it, has no one builder; it is
		// refused only where `mock()` takes a builder of its hole type, of either family.
		var apart = Set<DeclarationID>()
		while let declaration = answeredApart.popLast() {
			guard apart.insert(declaration).inserted else { continue }
			answeredApart.append(contentsOf: world.edges(from: declaration))
		}
		let holeTypesOfBuilders = Set(filledCallBuilders.keys.map(\.holeType))
		var sight = ScopeGenerator.DeclaringModulesSight()
		var builders = [DeclarationID: MockFilledCallBuilder]()
		for (declaration, above) in aboveByDeclaration.sorted(by: { $0.key < $1.key }) {
			visits += 1
			guard let property = world.property(of: declaration), let instantiatedType = instantiatedTypeByDeclaration[declaration] else { continue }
			guard !apart.contains(declaration) else {
				guard !holeTypesOfBuilders.contains(Self.holeType(of: property, instantiating: instantiatedType)) else { return nil }
				continue
			}
			guard let publicMockType = above.publicMockType,
			      let publicMock = foreignPublicMocks[publicMockType],
			      try !sight.sees(instantiatedType, declaredBesides: publicMock)
			else { continue }
			let family = MockFilledCallBuilder.Family(
				holeType: Self.holeType(of: property, instantiating: instantiatedType),
				isSendable: above.isInsideSendableFunction || NodeRecords.isBuiltInSendableFunction(declaration, in: world) || property.propertyType.isSendable,
			)
			guard let builder = filledCallBuilders[family], Self.buildsItsValue(world.kind(of: declaration)) else { continue }
			// A wrapper that forwards a value hands it to the builder, which takes the forwarded value alone, so its function calls
			// the builder with its construction's argument of that value, whatever else the construction receives
			// (`NodeRecords.readingInlinePlaceBuilder(_:of:in:)`): only where it forwards at most one value.
			let forwardedCount = world.scope(of: declaration).instantiable.dependencies.count { $0.source == .forwarded }
			guard !world.isOnCycle(declaration), forwardedCount <= 1 else { return nil }
			builders[declaration] = builder
		}
		return builders
	}

	/// The hole type of a place, `property`, that instantiates `instantiatedType`, as `mock()`'s builders are keyed.
	private static func holeType(of property: Property, instantiating instantiatedType: TypeDescription) -> SeamSignature.HoleType {
		SeamSignature.HoleType(instantiatedType: instantiatedType.spelledCanonically, builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically)
	}

	/// Whether a place of `kind` builds its value, and so reads the builder in its own function's construction
	/// (`NodeRecords.readingInlinePlaceBuilder(_:of:in:)`): a constant, and a wrapper, whose function its wrapper calls
	/// each time it builds the value, so the wrapper built around that function hands out what the builder returns, as
	/// the wrapper made of the builder itself would; a `Sendable` wrapper's function is `@Sendable`, and so is the builder
	/// it reads, of the `@Sendable` family. An alias or a hole builds nothing: it reads the value of the place it names,
	/// which reads the builder.
	private static func buildsItsValue(_ kind: TypeFactsKind) -> Bool {
		switch kind {
		case .constant,
		     .instantiator,
		     .erasedInstantiator,
		     .lazy,
		     .sendableInstantiator,
		     .sendableErasedInstantiator,
		     .sendableLazy:
			true
		case .alias,
		     .hole:
			false
		}
	}
}
