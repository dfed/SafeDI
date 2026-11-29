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

/// What the one cycle fold (`TypeFactsGraph.cycleFunctionParameters(in:)`) gives each variant: the parameters its
/// function takes, each with the receive of its label a walk of the function's body meets first, as the tree finds it
/// (`ScopeGenerator.inOrderTheBodyFirstReceives`). A seam's place graph reads it at each level of a function's
/// declaration, so it walks no body and no variant itself.
/// Holds one entry per variant whose function takes a parameter, for as long as its reader keeps it.
struct TypeFactsVariantCycleParameters {
	/// The type whose own receive of a parameter's label a function's body meets first, and where it is received.
	struct Receiver: Hashable {
		let type: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
	}

	/// One parameter of a variant's function, with its receiver.
	struct Parameter {
		let parameter: TypeFactsCycleFunctionParameters.Parameter
		let receiver: Receiver
	}

	/// The parameters `variant`'s function takes, in the order it takes them; empty for a variant whose function takes none.
	func parameters(of variant: VariantID) -> [Parameter] {
		parametersByVariant[variant] ?? []
	}

	let parametersByVariant: [VariantID: [Parameter]]
}

extension TypeFactsGraph {
	/// What `solved`, this world's one cycle fold, gives each variant (`TypeFactsVariantCycleParameters`).
	///
	/// Each parameter's receiver is the type whose own receive of its label the body's walk meets first, depth first in
	/// edge order, each declaration once; a call that closes a cycle on a function above this one receives what that
	/// function's parameter receives. Each variant's place is its declaration beneath the declarations of its group built
	/// above it on the first route that reaches it, as the fold's walk from the root meets each place.
	func variantCycleParameters(of solved: TypeFactsCycleFunctionParameters) -> TypeFactsVariantCycleParameters {
		typealias Receiver = TypeFactsVariantCycleParameters.Receiver
		func componentMembers(of declaration: DeclarationID, in path: [DeclarationID]) -> [DeclarationID] {
			Self.componentMembers(of: declaration, in: path, cycleGroups: solved.cycleGroups)
		}
		var receiversByPlace = [CyclePlace: [String: Receiver]]()
		var parametersByPlace = [CyclePlace: [TypeFactsCycleFunctionParameters.Parameter]]()
		for (place, parameters) in solved.places where !parameters.isEmpty {
			parametersByPlace[place] = parameters
			var unmetLabels = Set(parameters.map(\.property.label))
			var receivers = [String: Receiver]()
			var visited = Set<DeclarationID>()
			var declarationsToVisit = [(declaration: place.declaration, path: place.componentMembersAbove)]
			while !unmetLabels.isEmpty, let (declaration, path) = declarationsToVisit.popLast() {
				guard visited.insert(declaration).inserted else { continue }
				let node = graph.nodes[Int(declaration)]
				if node.key.leaf == .none {
					let instantiable = node.scope.instantiable
					for (property, dependency) in ScopeGenerator.receivesFromAbove(ofOwnDependencies: instantiable.dependencies) where unmetLabels.remove(property.label) != nil {
						receivers[property.label] = Receiver(type: instantiable.concreteInstantiable, declarationLocation: dependency.declarationLocation)
					}
				}
				let pathBeneath = path + [declaration]
				var children = [(declaration: DeclarationID, path: [DeclarationID])]()
				for child in edges(from: declaration) where !reentersFill(child, in: pathBeneath, closesOn: { closesCycle(child, on: $0) }) {
					if let position = pathBeneath.firstIndex(where: { closesCycle(child, on: $0) }) {
						// This function's own closing calls receive what its body meets elsewhere.
						guard position < place.componentMembersAbove.count else { continue }
						let closedOn = CyclePlace(declaration: pathBeneath[position], componentMembersAbove: componentMembers(of: pathBeneath[position], in: Array(pathBeneath[..<position])))
						for (label, receiver) in receiversByPlace[closedOn, default: [:]].sorted(by: { $0.key < $1.key }) where unmetLabels.remove(label) != nil {
							receivers[label] = receiver
						}
					} else {
						children.append((child, pathBeneath))
					}
				}
				// The declaration visited next is the last one on the stack, so the first child goes last.
				declarationsToVisit.append(contentsOf: children.reversed())
			}
			receiversByPlace[place] = receivers
		}

		var parametersByVariant = [VariantID: [TypeFactsVariantCycleParameters.Parameter]]()
		if !parametersByPlace.isEmpty {
			// A variant met at several places takes what any of them takes (the definition's section 2), each label once, in
			// the order the walk meets them; each place of a variant is visited once.
			var visitedPlaces = Set<[Int32]>()
			var variantsToVisit = [(variant: rootVariant(0), path: [DeclarationID]())]
			while let (variant, path) = variantsToVisit.popLast() {
				let declaration = declaration(of: variant)
				let place = CyclePlace(declaration: declaration, componentMembersAbove: componentMembers(of: declaration, in: path))
				guard visitedPlaces.insert([Int32(variant)] + place.componentMembersAbove).inserted else { continue }
				if let parameters = parametersByPlace[place], let receivers = receiversByPlace[place] {
					var variantParameters = parametersByVariant[variant, default: []]
					for parameter in parameters where !variantParameters.contains(where: { $0.parameter.property.label == parameter.property.label }) {
						if let receiver = receivers[parameter.property.label] {
							variantParameters.append(TypeFactsVariantCycleParameters.Parameter(parameter: parameter, receiver: receiver))
						}
					}
					parametersByVariant[variant] = variantParameters
				}
				let pathBeneath = path + [declaration]
				var callees = [(variant: VariantID, path: [DeclarationID])]()
				for (child, callee) in zip(edges(from: declaration), calls(of: variant)) where !pathBeneath.contains(where: { closesCycle(child, on: $0) }) {
					callees.append((callee, pathBeneath))
				}
				variantsToVisit.append(contentsOf: callees.reversed())
			}
		}
		return TypeFactsVariantCycleParameters(parametersByVariant: parametersByVariant)
	}
}
