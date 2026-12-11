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

		/// The parameter's label with its receiver, which tell two places' parameters apart.
		var identity: Identity {
			Identity(label: parameter.property.label, receiver: receiver)
		}

		struct Identity: Hashable {
			let label: String
			let receiver: Receiver
		}
	}

	/// The parameters `variant`'s function takes, in the order it takes them; empty for a variant whose function takes none.
	func parameters(of variant: VariantID) -> [Parameter] {
		parametersByVariant[variant] ?? []
	}

	/// The calls that close a cycle on `variant`'s function at any of its places, each once with what it passes
	/// (`TypeFactsCycleFunctionParameters.ClosingCall`), in the order the walk meets the places, then the calls.
	func closingCalls(of variant: VariantID) -> [TypeFactsCycleFunctionParameters.ClosingCall] {
		closingCallsByVariant[variant] ?? []
	}

	/// For each declaration of `route`, a route of declarations down the seam's tree from its root, the labels its function
	/// takes as parameters, in the order it takes them; empty for a `nil` entry and for a declaration whose function takes
	/// none. One pass along the route.
	func parameterLabelsAtEachPlace(along route: [DeclarationID?]) -> [[String]] {
		route.map { declaration in
			guard let declaration else { return [] }
			return parameters(atPlace: TypeFactsCycleFunctionParameters.Place(declaration: declaration)).map(\.parameter.property.label)
		}
	}

	/// The members of `declaration`'s group on `path`, outermost first, a call beneath it can close on
	/// (`TypeFactsGraph.componentMembers(of:in:cycleGroups:closableCycles:)`), which a seam's walk of the cycle's re-entries
	/// keeps on its path; none for a declaration in no group. `path` may hold the members of the group alone. `world` is
	/// the world whose cycle fold this is.
	func placeMembers(of declaration: DeclarationID, in path: [DeclarationID], in world: TypeFactsGraph) -> [DeclarationID] {
		world.componentMembers(of: declaration, in: path, cycleGroups: cycleGroups, closableCycles: closableCycles)
	}

	/// The parameters the function of `place` takes, with their receivers, in the order it takes them; empty for a
	/// function that takes none, or that is built by no variant.
	func parameters(atPlace place: TypeFactsCycleFunctionParameters.Place) -> [Parameter] {
		parametersByPlace[place] ?? []
	}

	let parametersByVariant: [VariantID: [Parameter]]
	let closingCallsByVariant: [VariantID: [TypeFactsCycleFunctionParameters.ClosingCall]]
	/// The parameters each function takes, for the functions a variant builds that take one.
	let parametersByPlace: [TypeFactsCycleFunctionParameters.Place: [Parameter]]
	/// Each declaration's group (`TypeFactsCycleFunctionParameters.cycleGroups`).
	let cycleGroups: [Int32]
	/// The cycles a call beneath each declaration can close on (`TypeFactsCycleFunctionParameters.closableCycles`).
	let closableCycles: [Set<CycleID>]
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
		var receiversByPlace = [CyclePlace: [String: Receiver]]()
		var parametersByPlace = [CyclePlace: [TypeFactsCycleFunctionParameters.Parameter]]()
		for (place, parameters) in solved.places where !parameters.isEmpty {
			parametersByPlace[place] = parameters
		}
		// A call that closes a cycle closes on a function whose declaration dominates it, so taking the functions by the
		// number of members of their group that dominate them, each in the order the fold met it, finds every closed-on
		// function's receivers before a call reads them.
		let placesInOrderOfDepth = solved.places.enumerated().filter { !$0.element.parameters.isEmpty }.map { ($0.offset, $0.element.place, $0.element.parameters, solved.membersAbove(of: $0.element.place.declaration)) }.sorted {
			($0.3.count, $0.0) < ($1.3.count, $1.0)
		}
		for (_, place, parameters, membersAbove) in placesInOrderOfDepth {
			var unmetLabels = Set(parameters.map(\.property.label))
			var receivers = [String: Receiver]()
			var visited = Set<DeclarationID>()
			// Each entry is a declaration to visit, or a call that closes a cycle on a function above this one, which receives,
			// where it stands among its siblings, what that function's parameters receive.
			var declarationsToVisit: [(declaration: DeclarationID, path: [DeclarationID], closedOn: CyclePlace?)] = [(place.declaration, membersAbove, nil)]
			while !unmetLabels.isEmpty, let (declaration, path, closedOn) = declarationsToVisit.popLast() {
				if let closedOn {
					// In the order the function takes its parameters, as the call meets them.
					let closedOnReceivers = receiversByPlace[closedOn, default: [:]]
					for parameter in parametersByPlace[closedOn, default: []] {
						let label = parameter.property.label
						if let receiver = closedOnReceivers[label], unmetLabels.remove(label) != nil {
							receivers[label] = receiver
						}
					}
					continue
				}
				guard visited.insert(declaration).inserted else { continue }
				let node = graph.nodes[Int(declaration)]
				if node.key.leaf == .none {
					let instantiable = node.scope.instantiable
					for (property, dependency) in ScopeGenerator.receivesFromAbove(ofOwnDependencies: instantiable.dependencies) where unmetLabels.remove(property.label) != nil {
						receivers[property.label] = Receiver(type: instantiable.concreteInstantiable, declarationLocation: dependency.declarationLocation)
					}
				}
				let pathBeneath = path + [declaration]
				var children = [(declaration: DeclarationID, path: [DeclarationID], closedOn: CyclePlace?)]()
				for child in edges(from: declaration) where !reentersFill(child, in: pathBeneath, closesOn: { closesCycle(child, on: $0) }) {
					if let position = pathBeneath.firstIndex(where: { closesCycle(child, on: $0) }) {
						// This function's own closing calls receive what its body meets elsewhere.
						guard position < membersAbove.count else { continue }
						children.append((child, pathBeneath, CyclePlace(declaration: pathBeneath[position])))
					} else {
						children.append((child, pathBeneath, nil))
					}
				}
				// The entry visited next is the last one on the stack, so the first child goes last.
				declarationsToVisit.append(contentsOf: children.reversed())
			}
			receiversByPlace[place] = receivers
		}

		var parametersByVariant = [VariantID: [TypeFactsVariantCycleParameters.Parameter]]()
		var closingCallsByVariant = [VariantID: [TypeFactsCycleFunctionParameters.ClosingCall]]()
		var placeParametersByPlace = [CyclePlace: [TypeFactsVariantCycleParameters.Parameter]]()
		for (place, parameters) in parametersByPlace {
			guard let receivers = receiversByPlace[place] else { continue }
			placeParametersByPlace[place] = parameters.compactMap { parameter in
				receivers[parameter.property.label].map { TypeFactsVariantCycleParameters.Parameter(parameter: parameter, receiver: $0) }
			}
		}
		if !parametersByPlace.isEmpty {
			// Each variant takes what its declaration's function takes: every variant the root reaches, each once.
			var isVisited: Set<VariantID> = [rootVariant(0)]
			var variantsToVisit = [rootVariant(0)]
			while let variant = variantsToVisit.popLast() {
				let place = CyclePlace(declaration: declaration(of: variant))
				if let parameters = placeParametersByPlace[place] {
					parametersByVariant[variant] = parameters
					closingCallsByVariant[variant] = solved.closingCallsByPlace[place, default: []]
				}
				for callee in calls(of: variant) where isVisited.insert(callee).inserted {
					variantsToVisit.append(callee)
				}
			}
		}
		return TypeFactsVariantCycleParameters(parametersByVariant: parametersByVariant, closingCallsByVariant: closingCallsByVariant, parametersByPlace: placeParametersByPlace, cycleGroups: solved.cycleGroups, closableCycles: solved.closableCycles)
	}
}
