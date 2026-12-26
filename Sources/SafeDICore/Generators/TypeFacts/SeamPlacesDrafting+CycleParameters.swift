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

// The parameters of the functions lazy cycles close on, as a seam's place graph lists them at each level of a function's
// declaration: read from the one cycle fold of the per-type facts (`TypeFactsGraph.variantCycleParameters(of:)`), which
// gives each variant's parameters with the receive of each label a walk of the function's body meets first.

/// The cycle parameters each variant's function takes, as the declarations its levels list.
struct SeamPlacesCycleParameters {
	/// - Parameters:
	///   - solvesCycleFunctionParameters: Whether to solve the parameters at all; where not, no variant takes any.
	init(world: TypeFactsGraph, solvesCycleFunctionParameters: Bool) {
		variantParameters = if solvesCycleFunctionParameters, let cycleFacts = world.cycleFacts {
			world.variantCycleParameters(of: world.cycleFunctionParameters(in: cycleFacts))
		} else {
			nil
		}
	}

	/// The cycle parameters a fold of the same world already solved (`SeamAssembledPlaces.variantCycleParameters`), so a
	/// seam's world is folded once.
	init(solved: TypeFactsVariantCycleParameters?) {
		variantParameters = solved
	}

	/// What the one cycle fold gives each variant; `nil` for a world without a cycle, or where the parameters are not
	/// solved, where no variant takes any.
	private let variantParameters: TypeFactsVariantCycleParameters?

	/// What the one cycle fold gives each variant and each place, for a route to read what each of its places takes: a
	/// variant's levels list what it takes at any place, and a place of it can take fewer, none included. `nil` for a world
	/// without a cycle, or where the parameters are not solved.
	var solved: TypeFactsVariantCycleParameters? {
		variantParameters
	}

	/// The declarations of the cycle parameters `variant`'s function takes, in the order the function takes them, each
	/// declared where the body first receives its label and noting the label's declaration it passes on; empty for a
	/// variant whose function takes none.
	func declarations(atVariant variant: VariantID, drafter: SeamPlacesDeclarationDrafter) -> [SeamSignature.Places.Declaration] {
		guard let parameters = variantParameters?.parameters(of: variant) else { return [] }
		let world = drafter.world
		let takingType = world.graph.nodes[Int(world.declaration(of: variant))].scope.instantiable.concreteInstantiable
		return parameters.map { variantParameter in
			let parameter = variantParameter.parameter
			let receiver = variantParameter.receiver
			let fieldAccess = drafter.access?.access(of: parameter.property, declaredBy: receiver.type)
			return SeamSignature.Places.Declaration(
				field: SeamSignature.Hole.Field(
					property: parameter.property,
					access: fieldAccess?.level ?? .internal,
					accessCause: fieldAccess?.cause,
					declaringType: receiver.type,
					declarationLocation: receiver.declarationLocation,
					isReceivedOnlyIfAvailable: false,
					parameterTakingType: takingType,
					isSeamParameter: false,
				),
				isBoundBeforeNextProperty: true,
				builtAfter: nil,
				reason: .other,
				isForwarded: false,
				cycleParameterOrigin: SeamSignature.Hole.UncarriedDeclaration.CycleParameterOrigin(
					takingType: takingType,
					property: parameter.redeclaration.property,
					declaringType: parameter.redeclaration.declaringType,
					declarationLocation: parameter.redeclaration.declarationLocation,
					isForwarded: parameter.isForwarded,
				),
				alias: nil,
				isBoundFromCallersArgument: false,
				isCycleParameter: true,
				isReboundByBuilderFunction: false,
				isFieldOfSeamParameter: false,
				fillFieldHiding: nil,
				buildability: nil,
			)
		}
	}

	/// The declarations of the members of loops of builders `variant`'s function makes again at its top, in the order its
	/// body rebinds them (`TypeFactsWorld.madeAgain(from:)`), each declared by the loop's parent where it declares the
	/// member, but for a label the function takes as a parameter or its type forwards, which its body reads instead. Empty
	/// for the seam's root and for a declaration that makes nothing again.
	func reboundDeclarations(atVariant variant: VariantID, drafter: SeamPlacesDeclarationDrafter) -> [SeamSignature.Places.Declaration] {
		let world = drafter.world
		let rebound = reboundProperties(atVariant: variant, rootVariant: drafter.rootVariant, takingCycleParameters: variantParameters?.parameters(of: variant) ?? [], in: world)
		guard !rebound.isEmpty else { return [] }
		// Where every receiver in the tree receives it only if available, the level carries the optional form (`reboundPropertiesOfAnyBuild`).
		let receivedOnlyIfAvailable = world.receives.onlyIfAvailableUnwrappedIncludingFills(inRow: Int(world.declaration(of: variant)), properties: world.propertyTable)
		return rebound.map { reboundProperty, parentEdge in
			let property = receivedOnlyIfAvailable.contains(reboundProperty.asUnwrappedProperty) ? reboundProperty.asOptionalProperty : reboundProperty
			let parent = world.graph.nodes[TypeFactsGraph.source(ofEdge: Int(parentEdge), in: world.graph)].scope.instantiable
			let declaringType = parent.concreteInstantiable
			let fieldAccess = drafter.access?.access(of: property, declaredBy: declaringType)
			return SeamSignature.Places.Declaration(
				field: SeamSignature.Hole.Field(
					property: property,
					access: fieldAccess?.level ?? .internal,
					accessCause: fieldAccess?.cause,
					declaringType: declaringType,
					declarationLocation: parent.dependencies.first { $0.property == reboundProperty }?.declarationLocation,
					isReceivedOnlyIfAvailable: false,
					parameterTakingType: nil,
					isSeamParameter: false,
				),
				isBoundBeforeNextProperty: true,
				builtAfter: nil,
				reason: .other,
				isForwarded: false,
				cycleParameterOrigin: nil,
				alias: nil,
				isBoundFromCallersArgument: false,
				isCycleParameter: false,
				isReboundByBuilderFunction: true,
				isFieldOfSeamParameter: false,
				fillFieldHiding: nil,
				buildability: nil,
			)
		}
	}

	/// The members of loops of builders `variant`'s function makes again at its top, in the order its body rebinds them
	/// (`TypeFactsWorld.madeAgain(from:)`), each with the edge its loop's parent declares it along, but for a label the
	/// function takes as a parameter (`cycleParameters`) or its type forwards, which its body reads instead
	/// (`ScopeGenerator.reboundProperties`). Empty for the seam's root `rootVariant` and for a declaration that makes nothing
	/// again.
	func reboundProperties(atVariant variant: VariantID, rootVariant: VariantID, takingCycleParameters cycleParameters: [TypeFactsVariantCycleParameters.Parameter], in world: TypeFactsGraph) -> [(property: Property, parentEdge: Int32)] {
		guard variant != rootVariant, let madeAgain = world.madeAgain else { return [] }
		let declaration = Int(world.declaration(of: variant))
		let node = world.graph.nodes[declaration]
		var parameterLabels = Set(node.scope.instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property.label))
		for variantParameter in cycleParameters {
			parameterLabels.insert(variantParameter.parameter.property.label)
		}
		// What the variant makes again is the set of the edge that first called it (`TypeFactsWorld.madeAgain(of:)`).
		let madeAgainSet = world.variants.madeAgainSet(of: Int(variant))
		return zip(madeAgain.targets(ofSet: madeAgainSet), madeAgain.parentEdges(ofSet: madeAgainSet)).compactMap { target, parentEdge in
			guard let property = world.graph.nodes[Int(target)].property, !parameterLabels.contains(property.label) else { return nil }
			return (property, parentEdge)
		}
	}
}
