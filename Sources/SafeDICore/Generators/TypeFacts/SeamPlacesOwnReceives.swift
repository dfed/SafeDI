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

// What the function of a library's type receives from above, as a seam's place graph lists it at the levels of a function
// that a closing call makes `@Sendable`.

/// The values each function receives itself, for the levels opened anew inside a `@Sendable` function. A call inside such a
/// function that closes a loop on a plain builder function builds the type in a `@Sendable` function too, which can't capture
/// the level of the function around it. It opens a level that holds what the function binds, and the function binds what its
/// type receives: the nearest declaration of each, whatever declares it farther up.
///
/// Holds one entry per value that the types of one tree declare, for as long as the tree's levels are listed.
struct SeamPlacesOwnReceives {
	init(world: TypeFactsGraph, tree: TypeFactsTree) {
		self.world = world
		self.tree = tree
		guard tree.variants.contains(where: { tree.isMadeSendableByClosingCall($0, in: world) }) else {
			declaredProperties = []
			return
		}
		var declaredProperties = Set<Property>()
		let root = world.declaration(of: tree.rootVariant)
		for declaration in tree.declarations {
			let node = world.graph.nodes[Int(declaration)]
			guard node.key.leaf == .none else { continue }
			GenerationWork.record(1 + node.scope.instantiable.dependencies.count, by: .collectingValuesDeclaredInLibrary)
			for dependency in node.scope.instantiable.dependencies {
				switch dependency.source {
				case .forwarded where declaration == root:
					// The seam's caller forwards it, and so holds it too.
					break
				case .instantiated, .forwarded, .aliased:
					declaredProperties.insert(dependency.property)
					if let instanceProperty = dependency.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding {
						declaredProperties.insert(instanceProperty)
					}
				case .received:
					break
				}
			}
		}
		self.declaredProperties = declaredProperties
	}

	/// What the type of `variant` requires from above and some type of the tree declares, in the type's declaration order,
	/// each with its receive; empty for a function that no closing call makes `@Sendable`.
	///
	/// A value that no type of the tree declares is the seam's own parameter. The seam's caller holds it, and what fills a
	/// place reads it there, so a level that listed it would hide it from every place beneath. A receive only if available can
	/// find nothing, which a level can't tell apart from a value, so it isn't listed. Nor is a plain wrapper, which no `@Sendable`
	/// function captures, or a label in `parameters`, which the function takes.
	func receives(atVariant variant: VariantID, takingCycleParameters parameters: [TypeFactsVariantCycleParameters.Parameter]) -> [Dependency] {
		guard variant != tree.rootVariant, tree.isMadeSendableByClosingCall(variant, in: world) else { return [] }
		let node = world.graph.nodes[Int(world.declaration(of: variant))]
		guard node.key.leaf == .none else { return [] }
		let labelsTaken = Set(parameters.map(\.parameter.property.label))
		return node.scope.instantiable.dependencies.filter { dependency in
			switch dependency.source {
			case .received(onlyIfAvailable: false):
				!dependency.property.typeDescription.isOptional
					&& (dependency.property.propertyType == .constant || dependency.property.propertyType.isSendable)
					&& declaredProperties.contains(dependency.property)
					&& !labelsTaken.contains(dependency.property.label)
			case .received(onlyIfAvailable: true), .instantiated, .forwarded, .aliased:
				false
			}
		}
	}

	/// `receives(atVariant:takingCycleParameters:)` as the declarations a level lists, each declared by the type that receives it.
	func declarations(atVariant variant: VariantID, drafter: SeamPlacesDeclarationDrafter) -> [SeamSignature.Places.Declaration] {
		let declaringType = world.graph.nodes[Int(world.declaration(of: variant))].scope.instantiable.concreteInstantiable
		return receives(atVariant: variant, takingCycleParameters: drafter.cycleParameters?.parameters(of: variant) ?? []).map { dependency in
			let fieldAccess = drafter.access?.access(of: dependency.property, declaredBy: declaringType)
			return SeamSignature.Places.Declaration(
				field: SeamSignature.Hole.Field(
					property: dependency.property,
					access: fieldAccess?.level ?? .internal,
					accessCause: fieldAccess?.cause,
					declaringType: declaringType,
					declarationLocation: dependency.declarationLocation,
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
				isReboundByBuilderFunction: false,
				isFieldOfSeamParameter: false,
				fillFieldHiding: nil,
				buildability: nil,
			)
		}
	}

	private let world: TypeFactsGraph
	private let tree: TypeFactsTree
	/// What the types of the tree declare, but for what the seam's caller forwards.
	private let declaredProperties: Set<Property>
}
