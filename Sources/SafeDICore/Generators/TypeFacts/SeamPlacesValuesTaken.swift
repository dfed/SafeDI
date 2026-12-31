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

// What the function of a library's type takes from above, as a seam's place graph lists it at the levels of a function
// that a closing call makes `@Sendable`.

/// The values each function takes, for the levels opened anew inside a `@Sendable` function. A call inside such a function that
/// closes a loop on a plain builder function builds the type in a `@Sendable` function too, which can't capture the level of
/// the function around it. It opens a level that holds what the function binds, and the function takes as a parameter what its
/// type or anything it builds receives from above: the nearest declaration of each, whatever declares it farther up.
///
/// Holds one entry per value that the types of one tree declare, for as long as the tree's levels are listed.
struct SeamPlacesValuesTaken {
	init(world: TypeFactsGraph, tree: TypeFactsTree) {
		self.world = world
		self.tree = tree
		guard tree.variants.contains(where: { tree.isMadeSendableByClosingCall($0, in: world) }) else {
			declarationByProperty = [:]
			return
		}
		var declarationByProperty = [Property: Declaration]()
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
					let instanceProperty = dependency.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
					for property in [dependency.property, instanceProperty].compactMap(\.self) where declarationByProperty[property] == nil {
						declarationByProperty[property] = Declaration(type: node.scope.instantiable.concreteInstantiable, location: dependency.declarationLocation)
					}
				case .received:
					break
				}
			}
		}
		self.declarationByProperty = declarationByProperty
	}

	/// What the function of `variant` takes from above and some type of the tree declares, one value per label, in label order;
	/// empty for a function that no closing call makes `@Sendable`. The function takes what its own type receives and what
	/// anything it builds receives, so it has each value in hand where it fills a place.
	///
	/// A value that no type of the tree declares is the seam's own parameter. The seam's caller holds it, and what fills a
	/// place reads it there, so a level that listed it would hide it from every place beneath. Where the types receive one label
	/// in several forms, the function takes the form that gives them all: a lazy wrapper rather than its instance, and a value
	/// something requires rather than one received only if available. A value that every type receives only if available is
	/// `nil` where nothing above declares it, and so is a read of the level's value beneath it, as in one module.
	func values(atVariant variant: VariantID) -> [Value] {
		guard variant != tree.rootVariant, tree.isMadeSendableByClosingCall(variant, in: world) else { return [] }
		let row = Int(world.declaration(of: variant))
		let columns = world.receives.receivedIncludingFills(inRow: row)
		GenerationWork.record(columns.count, by: .collectingValuesDeclaredInLibrary)
		let required = Set(world.receives.requiredIncludingFills.columns(inRow: row))
		let instantiable = world.graph.nodes[row].scope.instantiable
		var valueByLabel = [String: Value]()
		for column in columns {
			let property = world.propertyTable[Int(column)]
			guard let declaration = declarationByProperty[property] ?? declarationByProperty[property.asUnwrappedProperty] else { continue }
			let value = Value(
				property: property,
				isOnlyIfAvailable: !required.contains(column),
				declaration: instantiable.dependencies.first { $0.source.isReceived && $0.property.label == property.label }.map { ownReceive in
					Declaration(type: instantiable.concreteInstantiable, location: ownReceive.declarationLocation)
				} ?? declaration,
			)
			if valueByLabel[property.label].map({ value.givesMoreForms(than: $0) }) ?? true {
				valueByLabel[property.label] = value
			}
		}
		return valueByLabel.values.sorted { $0.property.label < $1.property.label }
	}

	/// `values(atVariant:)` as the declarations a level lists, but for a label in `labelsBound`, which the function binds
	/// otherwise.
	func declarations(atVariant variant: VariantID, labelsBound: Set<String>, drafter: SeamPlacesDeclarationDrafter) -> [SeamSignature.Places.Declaration] {
		values(atVariant: variant).filter { !labelsBound.contains($0.property.label) }.map { value in
			let fieldAccess = drafter.access?.access(of: value.property, declaredBy: value.declaration.type)
			return SeamSignature.Places.Declaration(
				field: SeamSignature.Hole.Field(
					property: value.property,
					access: fieldAccess?.level ?? .internal,
					accessCause: fieldAccess?.cause,
					declaringType: value.declaration.type,
					declarationLocation: value.declaration.location,
					isReceivedOnlyIfAvailable: value.isOnlyIfAvailable,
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
	/// What the types of the tree declare, but for what the seam's caller forwards, each with the first type that does.
	private let declarationByProperty: [Property: Declaration]

	/// Where a type of the tree declares a value.
	struct Declaration {
		let type: TypeDescription
		let location: Dependency.DeclarationLocation?
	}

	/// A value the function of a scope takes from above it.
	struct Value {
		let property: Property
		/// Whether nothing the function builds requires it.
		let isOnlyIfAvailable: Bool
		/// The receive of the function's own type, or, where only something beneath receives the value, where the library
		/// declares it.
		let declaration: Declaration

		/// Whether reads of other forms of the label find more in this value than in `other`.
		func givesMoreForms(than other: Value) -> Bool {
			if isOnlyIfAvailable == other.isOnlyIfAvailable {
				property.propertyType.isLazilyInstantiated && !other.property.propertyType.isLazilyInstantiated
			} else {
				!isOnlyIfAvailable
			}
		}
	}
}
