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
/// Read only on the failure path. Each scope is walked at most twice for each root with such a receive, and at most twice for
/// all roots together, and each declaration and read of a label once for all receives of one property, so the work grows with
/// the types, declarations and reads of the failing roots' trees.
struct InstancesBesideChain {
	/// - Parameter productionRootScopes: The scopes of the module's production roots.
	init(productionRootScopes: [Scope]) {
		self.productionRootScopes = productionRootScopes
	}

	/// What a declaration of `property` in the chain of a receive in the tree of `rootScope` meets, or `nil` where no type of
	/// that tree instantiates it, or where each read makes an instance of its own anyway, as an instantiator does.
	/// - Parameters:
	///   - sharedProperty: `property` in the form in which a declaration on the root reaches the receiver, or `nil` where it
	///     has none.
	///   - receive: The receive that nothing in the chain fulfills.
	///   - labelsReadFromAbove: The labels that the tree of the type `property` builds reads from above it.
	mutating func otherInstances(
		of property: Property,
		sharedAs sharedProperty: Property?,
		for receive: Receive,
		inTreeOf rootScope: Scope,
		labelsReadFromAbove: () -> Set<String>,
	) -> OtherInstances? {
		guard property.propertyType.isConstant || property.propertyType.isLazilyInstantiated else { return nil }
		let instances = instances(of: property, sharedAs: sharedProperty, inTreeOf: rootScope, labelsReadFromAbove: labelsReadFromAbove)
		guard !instances.declaringTypes.isEmpty else { return nil }
		// The receiver is advised of its own form, and may itself be where only a `Sendable` value is allowed.
		let isReceiverReached = (instances.receivesOfOtherForms.isEmpty || instances.receivesOfOtherForms == [receive])
			&& (sharedProperty?.propertyType.isSendable == true || !tree(of: rootScope).typesTakingOnlySendableValues.contains(receive.receiver))
		return OtherInstances(
			declaringTypes: instances.declaringTypes,
			sharedDeclaration: isReceiverReached ? instances.sharedDeclaration : nil,
		)
	}

	/// A property that a type reads from above it.
	struct Receive: Hashable {
		let property: Property
		let receiver: TypeDescription
	}

	/// The declaration that gives the receiver and the types beside its chain one instance.
	struct SharedDeclaration: Hashable {
		/// The root that declares it.
		let root: TypeDescription
		/// What it declares.
		let property: Property
	}

	/// The types beside a receive's chain that instantiate the property received.
	struct OtherInstances: Hashable {
		/// Each once, in the order a walk of the root's tree in declaration order meets them.
		let declaringTypes: [TypeDescription]
		/// The declaration that reaches the receiver and each of `declaringTypes`, or `nil` where none is known to.
		let sharedDeclaration: SharedDeclaration?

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

	/// A read of a label from above a type of a root's tree.
	private struct Read {
		let receive: Receive
		let onlyIfAvailable: Bool

		/// Whether a declaration of `declaredProperty` above the type is what this reads.
		func reads(_ declaredProperty: Property) -> Bool {
			receive.property == declaredProperty || (onlyIfAvailable && receive.property == declaredProperty.asOptionalProperty)
		}
	}

	/// What the types of a root's tree declare and read.
	private struct Tree {
		/// What they instantiate, rename or are forwarded, by its label.
		var declarationsByLabel = [String: [Declaration]]()
		/// What they receive or rename, by its label above them.
		var readsByLabel = [String: [Read]]()
		/// The types that some way from the root builds in a `@Sendable` function or hands to an actor.
		var typesTakingOnlySendableValues = Set<TypeDescription>()
	}

	/// What a root's tree holds of a property, whichever of its receives asks.
	private struct Instances {
		/// The types that instantiate it, each once, in the order a walk of the tree in declaration order meets them.
		let declaringTypes: [TypeDescription]
		/// The declaration on the root that reaches each of `declaringTypes`, or `nil` where none is known to.
		let sharedDeclaration: SharedDeclaration?
		/// The reads of its label that the shared declaration isn't the form of.
		let receivesOfOtherForms: Set<Receive>
	}

	private struct InstancesKey: Hashable {
		let property: Property
		let sharedProperty: Property?
		let rootScope: Scope
	}

	private let productionRootScopes: [Scope]
	private var instancesByKey = [InstancesKey: Instances]()
	private var treeByRootScope = [Scope: Tree]()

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
				scopesToVisit.append(contentsOf: Self.instantiations(by: scope).map(\.scope))
			}
		}
		return sharedScopes
	}()

	/// The declarations and reads of the label of `property` in the tree of `rootScope`, read once for all receives of it.
	private mutating func instances(
		of property: Property,
		sharedAs sharedProperty: Property?,
		inTreeOf rootScope: Scope,
		labelsReadFromAbove: () -> Set<String>,
	) -> Instances {
		let key = InstancesKey(property: property, sharedProperty: sharedProperty, rootScope: rootScope)
		if let remembered = instancesByKey[key] {
			return remembered
		}
		let tree = tree(of: rootScope)
		let declarations = tree.declarationsByLabel[property.label] ?? []
		let reads = tree.readsByLabel[property.label] ?? []
		GenerationWork.record(declarations.count + reads.count, by: .findingInstancesBesideChains)
		let instantiatingScopes = declarations.filter { $0.instantiatesOneInstance(ofTypeOf: property) }.map(\.declaringScope)
		let declaringTypes = instantiatingScopes.map(\.instantiable.concreteInstantiable)
		// Moved to the root, the declaration must reach every type that made its own, and be built from the values it was:
		// so no other declaration of its label hides it, the root alone declares what its tree reads, and no other
		// root reaches a type that would then receive it from nothing. Every type that read one of those declarations now
		// reads the root’s, so each has to read its form. And only a `SendableLazilyInstantiated`, whose value is `Sendable`
		// by its own constraint, is known to be allowed in a `@Sendable` function or an actor: of another value, Swift 6.2
		// says "capture of 'lamp' with non-Sendable type 'Lamp' in a '@Sendable' local function" or "sending 'lamp' risks
		// causing data races" where it isn’t `Sendable`, which SafeDI can’t tell.
		let instances = Instances(
			declaringTypes: declaringTypes,
			sharedDeclaration: sharedProperty.flatMap { sharedProperty in
				instantiatingScopes.count == declarations.count
					&& (sharedProperty.propertyType.isSendable || tree.typesTakingOnlySendableValues.isDisjoint(with: declaringTypes))
					&& labelsReadFromAbove().allSatisfy { label in
						tree.declarationsByLabel[label]?.allSatisfy { $0.declaringScope == rootScope } ?? false
					}
					&& scopesSharedByRoots.isDisjoint(with: instantiatingScopes)
					? SharedDeclaration(root: rootScope.instantiable.concreteInstantiable, property: sharedProperty)
					: nil
			},
			receivesOfOtherForms: Set(sharedProperty.map { sharedProperty in
				reads.filter { !$0.reads(sharedProperty) }.map(\.receive)
			} ?? []),
		)
		instancesByKey[key] = instances
		return instances
	}

	/// What the types of the tree of `rootScope` declare and read.
	private mutating func tree(of rootScope: Scope) -> Tree {
		if let remembered = treeByRootScope[rootScope] {
			return remembered
		}
		var tree = Tree()
		var reachedScopes: Set<Scope> = [rootScope]
		var scopesToVisit = [rootScope]
		var scopesTakingOnlySendableValues = [Scope]()
		while let scope = scopesToVisit.popLast() {
			GenerationWork.record(1, by: .findingInstancesBesideChains)
			func record(readOf property: Property, onlyIfAvailable: Bool) {
				let receive = Receive(property: property, receiver: scope.instantiable.concreteInstantiable)
				tree.readsByLabel[property.label, default: []].append(Read(receive: receive, onlyIfAvailable: onlyIfAvailable))
			}
			for dependency in scope.instantiable.dependencies {
				switch dependency.source {
				case .instantiated, .forwarded:
					tree.declarationsByLabel[dependency.property.label, default: []].append(Declaration(dependency: dependency, declaringScope: scope))
				case let .aliased(fulfillingProperty, _, onlyIfAvailable):
					tree.declarationsByLabel[dependency.property.label, default: []].append(Declaration(dependency: dependency, declaringScope: scope))
					record(readOf: fulfillingProperty, onlyIfAvailable: onlyIfAvailable)
				case let .received(onlyIfAvailable):
					record(readOf: dependency.property, onlyIfAvailable: onlyIfAvailable)
				}
			}
			for (property, instantiatedScope) in Self.instantiations(by: scope).reversed() {
				if property.propertyType.isSendable || instantiatedScope.instantiable.declarationType == .actorType {
					scopesTakingOnlySendableValues.append(instantiatedScope)
				}
				if reachedScopes.insert(instantiatedScope).inserted {
					scopesToVisit.append(instantiatedScope)
				}
			}
		}
		while let scope = scopesTakingOnlySendableValues.popLast() {
			guard tree.typesTakingOnlySendableValues.insert(scope.instantiable.concreteInstantiable).inserted else { continue }
			GenerationWork.record(1, by: .findingInstancesBesideChains)
			scopesTakingOnlySendableValues.append(contentsOf: Self.instantiations(by: scope).map(\.scope))
		}
		treeByRootScope[rootScope] = tree
		return tree
	}

	private static func instantiations(by scope: Scope) -> [(property: Property, scope: Scope)] {
		var instantiations = [(property: Property, scope: Scope)]()
		for case let .instantiated(property, instantiatedScope, _) in scope.propertiesToGenerate {
			instantiations.append((property: property, scope: instantiatedScope))
		}
		return instantiations
	}
}
