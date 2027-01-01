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

/// The types of a root's tree that instantiate, beside the chain of a receive that nothing in the chain fulfills, the very
/// property received. Declaring the property in the chain gives the receiver a second instance, which nothing would show:
/// the error's advice says so, or names the declarations to change so that all of them share one.
///
/// Read only on the failure path. Each scope is walked at most once for each root with such a receive, and at most twice for
/// all roots together, so the work grows with the types and declarations of the failing roots' trees.
struct InstancesBesideChain {
	/// - Parameter productionRootScopes: The scopes of the module's production roots.
	init(productionRootScopes: [Scope]) {
		self.productionRootScopes = productionRootScopes
	}

	/// What a declaration of `property` in the chain of a receive in the tree of `rootScope` meets, or `nil` where no type of
	/// that tree instantiates it, or where each read makes an instance of its own anyway, as an instantiator does.
	/// - Parameter labelsReadFromAbove: The labels that the tree of the type `property` builds reads from above it.
	mutating func otherInstances(of property: Property, inTreeOf rootScope: Scope, labelsReadFromAbove: @autoclosure () -> Set<String>) -> OtherInstances? {
		guard property.propertyType.isConstant || property.propertyType.isLazilyInstantiated else { return nil }
		let declarationsByLabel = declarationsByLabel(inTreeOf: rootScope)
		let declarations = declarationsByLabel[property.label] ?? []
		let instantiatingDeclarations = declarations.filter { $0.instantiatesOneInstance(ofTypeOf: property) }
		guard !instantiatingDeclarations.isEmpty else { return nil }
		// Moved to the root, the declaration must reach every type that made its own, and be built from the values it was:
		// so no other declaration of its label hides it, the root alone declares what its tree reads, and no other
		// root reaches a type that would then receive it from nothing.
		let rootType = rootScope.instantiable.concreteInstantiable
		let canShareInstanceOfRoot = instantiatingDeclarations.count == declarations.count
			&& labelsReadFromAbove().allSatisfy { label in
				declarationsByLabel[label]?.allSatisfy { $0.declaringScope == rootScope } ?? false
			}
			&& instantiatingDeclarations.allSatisfy { !scopesSharedByRoots.contains($0.declaringScope) }
		return OtherInstances(
			declaringTypes: instantiatingDeclarations.map(\.declaringScope.instantiable.concreteInstantiable),
			root: canShareInstanceOfRoot ? rootType : nil,
		)
	}

	/// The types beside a receive's chain that instantiate the property received.
	struct OtherInstances: Hashable {
		/// Each once, in the order a walk of the root's tree in declaration order meets them.
		let declaringTypes: [TypeDescription]
		/// The root on which one declaration reaches the receiver and each of `declaringTypes`, or `nil` where it isn't known to.
		let root: TypeDescription?

		/// The declaring types as a sentence lists them: the first five, and then "others" where there are more.
		var typeList: String {
			let namedTypes = declaringTypes.prefix(5).map { "`\($0.asSource)`" }
			return (declaringTypes.count > namedTypes.count ? namedTypes + ["others"] : namedTypes).joinedAsList
		}

		/// "`A` instantiates its own `label`", of one type or several.
		func clause(label: String) -> String {
			"\(typeList) \(declaringTypes.count == 1 ? "instantiates its" : "each instantiate their") own `\(label)`"
		}
	}

	/// A declaration of a label in a type of a root's tree.
	private struct Declaration {
		let dependency: Dependency
		let declaringScope: Scope

		/// Whether this makes, once for each instance of the declaring type, the type that `property` holds or makes once.
		func instantiatesOneInstance(ofTypeOf property: Property) -> Bool {
			switch dependency.source {
			case let .instantiated(fulfillingTypeDescription, erasedToConcreteExistential):
				fulfillingTypeDescription == nil
					&& !erasedToConcreteExistential
					&& (dependency.property.propertyType.isConstant || dependency.property.propertyType.isLazilyInstantiated)
					&& dependency.property.typeDescription.asInstantiatedType == property.typeDescription.asInstantiatedType
			case .received, .aliased, .forwarded:
				false
			}
		}
	}

	private let productionRootScopes: [Scope]
	private var declarationsByLabelByRootScope = [Scope: [String: [Declaration]]]()

	/// The scopes that the trees of two or more production roots hold.
	private lazy var scopesSharedByRoots: Set<Scope> = {
		var firstRootByScope = [Scope: Scope]()
		var sharedScopes = Set<Scope>()
		for rootScope in productionRootScopes {
			var scopesToVisit = [rootScope]
			while let scope = scopesToVisit.popLast() {
				GenerationWork.record(1, by: .findingInstancesBesideChains)
				if let firstRootScope = firstRootByScope[scope] {
					guard firstRootScope != rootScope, sharedScopes.insert(scope).inserted else { continue }
				} else {
					firstRootByScope[scope] = rootScope
				}
				scopesToVisit.append(contentsOf: Self.instantiatedScopes(of: scope))
			}
		}
		return sharedScopes
	}()

	/// What the types of the tree of `rootScope` declare – instantiate, rename or are forwarded – by its label.
	private mutating func declarationsByLabel(inTreeOf rootScope: Scope) -> [String: [Declaration]] {
		if let remembered = declarationsByLabelByRootScope[rootScope] {
			return remembered
		}
		var declarationsByLabel = [String: [Declaration]]()
		var reachedScopes: Set<Scope> = [rootScope]
		var scopesToVisit = [rootScope]
		while let scope = scopesToVisit.popLast() {
			GenerationWork.record(1, by: .findingInstancesBesideChains)
			for dependency in scope.instantiable.dependencies {
				switch dependency.source {
				case .instantiated, .aliased, .forwarded:
					declarationsByLabel[dependency.property.label, default: []].append(Declaration(dependency: dependency, declaringScope: scope))
				case .received:
					continue
				}
			}
			for instantiatedScope in Self.instantiatedScopes(of: scope).reversed() where reachedScopes.insert(instantiatedScope).inserted {
				scopesToVisit.append(instantiatedScope)
			}
		}
		declarationsByLabelByRootScope[rootScope] = declarationsByLabel
		return declarationsByLabel
	}

	private static func instantiatedScopes(of scope: Scope) -> [Scope] {
		var scopes = [Scope]()
		for case let .instantiated(_, instantiatedScope, _) in scope.propertiesToGenerate {
			scopes.append(instantiatedScope)
		}
		return scopes
	}
}
