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

/// The erased instantiator of a root's world whose first generic argument is not the `@Forwarded` properties of the type
/// it builds (`ErasedInstantiatorForwardedPropertiesMismatchError`), found from the declarations its world holds.
enum TypeFactsErasedInstantiatorMismatch {
	/// The error for the first place of the world `root` roots, in the order its tree is built, that is an erased
	/// instantiator whose first generic argument is not the `@Forwarded` properties of the type it builds, or `nil` where
	/// it holds none.
	///
	/// The walk takes the world's declarations as its graph numbers them (`TypeFactsWalk`): depth first from the root,
	/// along each declaration's edges in order (`TypeFactsDeclaration.edges`), the order the tree builds its places in,
	/// checking each before it builds beneath it. Whether a place mismatches depends only on its property, the type it
	/// builds and, for a fill, its hole, which every place of one declaration shares, so the first declaration that
	/// mismatches, checked from the edge that first reaches it, holds the first place that does. The error names that
	/// edge's parent's type and its declaration of the property, or, for a fill, the hole's owner and declaration, seeing
	/// through the hole's modules as the tree does. It builds no facts: it reads each declaration's edges alone, once.
	static func firstError(fromRoot root: ConstructionScope, declaredTypeNames: DeclaredTypeNames) -> ErasedInstantiatorForwardedPropertiesMismatchError? {
		let rootDeclaration = TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false)
		var reached: Set<TypeFactsDeclaration> = [rootDeclaration]
		var frames = [(parent: rootDeclaration, edges: rootDeclaration.edges[...])]
		var error: ErasedInstantiatorForwardedPropertiesMismatchError?
		while error == nil, let index = frames.indices.last {
			if let edge = frames[index].edges.popFirst() {
				if reached.insert(edge.target).inserted {
					error = edge.target.key.leaf == .none ? mismatch(of: edge, from: frames[index].parent, declaredTypeNames: declaredTypeNames) : nil
					frames.append((parent: edge.target, edges: edge.target.edges[...]))
				}
			} else {
				frames.removeLast()
			}
		}
		return error
	}

	/// Whether a place some scope of `scopes`, or a scope beneath one, builds may be an erased instantiator whose first
	/// generic argument is not the `@Forwarded` properties of the type it builds: each instantiated child and each fill,
	/// checked once per scope, through no other module's names, which sees through no more than a fill's check does. A
	/// module where none may answers `false` without walking any root's world (`firstError(fromRoot:declaredTypeNames:)`).
	static func mayHoldMismatch(inScopes scopes: some Sequence<Scope>, declaredTypeNames: DeclaredTypeNames) -> Bool {
		var visited = Set<ObjectIdentifier>()
		var pending = Array(scopes)
		while let scope = pending.popLast() {
			guard visited.insert(ObjectIdentifier(scope)).inserted else { continue }
			for case let .instantiated(property, child, _) in scope.propertiesToGenerate {
				guard property.firstGenericMatchesForwardedProperties(of: child.instantiable, declaringModuleNames: [], declaredTypeNames: declaredTypeNames) else { return true }
				pending.append(child)
			}
			for case let .fill(hole, fill) in scope.holeArguments {
				guard hole.property.firstGenericMatchesForwardedProperties(of: fill.instantiable, declaringModuleNames: [], declaredTypeNames: declaredTypeNames) else { return true }
				pending.append(fill)
			}
		}
		return false
	}

	/// The error for the place `edge` leads to from `parent`, where it is an erased instantiator whose first generic
	/// argument is not the `@Forwarded` properties of the type it builds.
	private static func mismatch(of edge: TypeFactsDeclaration.Edge, from parent: TypeFactsDeclaration, declaredTypeNames: DeclaredTypeNames) -> ErasedInstantiatorForwardedPropertiesMismatchError? {
		let builtInstantiable = edge.target.scope.instantiable
		if let hole = edge.filledHole {
			return ErasedInstantiatorForwardedPropertiesMismatchError(
				property: hole.property,
				declarationLocation: hole.declarationLocation,
				parent: hole.ownerType,
				builtInstantiable: builtInstantiable,
				declaringModuleNames: hole.declaringModuleNames,
				declaredTypeNames: declaredTypeNames,
			)
		} else {
			return edge.target.property.flatMap { property in
				let parentInstantiable = parent.scope.instantiable
				return ErasedInstantiatorForwardedPropertiesMismatchError(
					property: property,
					declarationLocation: parentInstantiable.dependencies.first(where: { $0.property == property })?.declarationLocation,
					parent: parentInstantiable.concreteInstantiable,
					builtInstantiable: builtInstantiable,
					declaringModuleNames: [],
					declaredTypeNames: declaredTypeNames,
				)
			}
		}
	}
}
