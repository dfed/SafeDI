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

/// The erased instantiator of a world whose first generic argument is not the `@Forwarded` properties of the type it
/// builds (`ErasedInstantiatorForwardedPropertiesMismatchError`), found from the world's facts.
enum TypeFactsErasedInstantiatorMismatch {
	/// The error for the first place of `world`, in the order its tree is built, that is an erased instantiator whose first
	/// generic argument is not the `@Forwarded` properties of the type it builds, or `nil` where it holds none.
	///
	/// The world's declarations are numbered in the order a walk of the root's edges, depth first, first reaches each, the
	/// order the tree builds its places in, checking each before it builds beneath it. Whether a place mismatches depends
	/// only on its property, the type it builds and, for a fill, its hole, which every place of one declaration shares, so
	/// the first declaration that mismatches holds the first place that does. Its first parent is the one the walk first
	/// reaches it from: the error names that parent's type and its declaration of the property, or, for a fill, the hole's
	/// owner and declaration, seeing through the hole's modules as the tree does.
	static func firstError(in world: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames) -> ErasedInstantiatorForwardedPropertiesMismatchError? {
		let nodes = world.graph.nodes
		for declaration in nodes.indices.dropFirst() where nodes[declaration].key.leaf == .none {
			for parent in world.parents(of: DeclarationID(declaration)).prefix(1).map({ Int($0.parent) }) {
				let builtInstantiable = nodes[declaration].scope.instantiable
				let error = if nodes[declaration].key.isFill {
					filledHoles(of: declaration, from: parent, in: world).prefix(1).lazy.compactMap { hole in
						ErasedInstantiatorForwardedPropertiesMismatchError(
							property: hole.property,
							declarationLocation: hole.declarationLocation,
							parent: hole.ownerType,
							builtInstantiable: builtInstantiable,
							declaringModuleNames: hole.declaringModuleNames,
							declaredTypeNames: declaredTypeNames,
						)
					}.first
				} else {
					nodes[declaration].property.flatMap { property in
						let parentInstantiable = nodes[parent].scope.instantiable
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
				if let error {
					return error
				}
			}
		}
		return nil
	}

	/// Whether a place some scope of `scopes`, or a scope beneath one, builds may be an erased instantiator whose first
	/// generic argument is not the `@Forwarded` properties of the type it builds: each instantiated child and each fill,
	/// checked once per scope, through no other module's names, which sees through no more than a fill's check does. A
	/// module where none may answers `false` without building any world (`firstError(in:declaredTypeNames:)`).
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

	/// The hole of the fill `declaration` that `parent`, a call of a seam, passes by each of its edges to it, in edge order:
	/// a call's edges are its scope's properties to generate, then its fills in the order of its hole arguments.
	private static func filledHoles(of declaration: Int, from parent: Int, in world: TypeFactsGraph) -> [SeamSignature.Hole] {
		let scope = world.graph.nodes[parent].scope
		let fills = scope.holeArguments.compactMap { argument -> SeamSignature.Hole? in
			switch argument {
			case let .fill(hole, _, _):
				hole
			case .passUp:
				nil
			}
		}
		return zip(fills, world.graph.edges(from: parent).dropFirst(scope.propertiesToGenerate.count)).compactMap { hole, target in
			target == Int32(declaration) ? hole : nil
		}
	}
}
