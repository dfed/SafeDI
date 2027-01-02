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

	/// The labels a function takes as cycle parameters at a place of a route, in the order it takes them.
	struct ParametersAtPlace {
		var labels = [String]()
		/// Whether the route builds the declaration above already, so that the place is a later round's.
		var isOfLaterRound = false
	}

	/// For each declaration of `route`, a route of declarations down the seam's tree from its root, the labels its function
	/// takes as parameters at the place the route builds it (beneath the declarations of its group,
	/// `TypeFactsCycleFunctionParameters.cycleGroups`, the route builds above it), in the order it takes them, and whether that
	/// place is a later round's; no labels for a `nil` entry and at a place whose function takes none. One pass along the route.
	/// `world` is the world whose cycle fold this is.
	func parametersAtEachPlace(along route: [DeclarationID?], in world: TypeFactsGraph) -> [ParametersAtPlace] {
		var membersAboveByGroup = [Int32: [DeclarationID]]()
		return route.map { declaration in
			guard let declaration else { return ParametersAtPlace() }
			var isOfLaterRound = false
			let group = cycleGroups[Int(declaration)]
			// A later round of a loop builds a declaration that the route builds above already. Its call closes the cycle on that
			// function, so its place is the one above, and the route goes on from there.
			if group >= 0, let earlier = membersAboveByGroup[group]?.firstIndex(of: declaration) {
				membersAboveByGroup[group]?.removeSubrange(earlier...)
				isOfLaterRound = true
			}
			let membersAbove = group < 0 ? [] : placeMembers(of: declaration, in: membersAboveByGroup[group, default: []], in: world)
			if group >= 0 {
				membersAboveByGroup[group, default: []].append(declaration)
			}
			return ParametersAtPlace(
				labels: parameters(atPlace: TypeFactsCycleFunctionParameters.Place(declaration: declaration, componentMembersAbove: membersAbove)).map(\.parameter.property.label),
				isOfLaterRound: isOfLaterRound,
			)
		}
	}

	/// The labels that the function of the last declaration of `route`, a route down the seam's tree from its root, takes as
	/// parameters at the place the route builds it, in the order it takes them (`parametersAtEachPlace(along:in:)`). A later
	/// round of a loop goes on from the place of the round before here too.
	func parameterLabels(atEndOf route: [DeclarationID], in world: TypeFactsGraph) -> [String] {
		guard let declaration = route.last, cycleGroups[Int(declaration)] >= 0 else { return [] }
		var membersAbove = [DeclarationID]()
		for member in route where cycleGroups[Int(member)] == cycleGroups[Int(declaration)] {
			if let earlier = membersAbove.firstIndex(of: member) {
				membersAbove.removeSubrange(earlier...)
			}
			membersAbove.append(member)
		}
		let place = TypeFactsCycleFunctionParameters.Place(declaration: declaration, componentMembersAbove: placeMembers(of: declaration, in: Array(membersAbove.dropLast()), in: world))
		return parameters(atPlace: place).map(\.parameter.property.label)
	}

	/// The members of `declaration`'s group on `path`, outermost first, that the place of its function keeps
	/// (`TypeFactsCycleFunctionParameters.Place.componentMembersAbove`); none for a declaration in no group, or in a world whose
	/// functions take no parameters. `path` may hold the members of the group alone. `world` is the world whose cycle fold this is.
	func placeMembers(of declaration: DeclarationID, in path: [DeclarationID], in world: TypeFactsGraph) -> [DeclarationID] {
		guard !parametersByPlace.isEmpty else { return [] }
		var membersAbove = membersAbove
		return membersAbove.members(above: declaration, on: path, in: world)
	}

	/// The members of `declaration`'s group on `path`, outermost first, that a call beneath it on any path can close on, with
	/// those such a member can close on in turn (`TypeFactsGraph.componentMembers(of:in:cycleGroups:closableCycles:)`).
	func closableMembers(of declaration: DeclarationID, in path: [DeclarationID], in world: TypeFactsGraph) -> [DeclarationID] {
		world.componentMembers(of: declaration, in: path, cycleGroups: cycleGroups, closableCycles: closableCycles)
	}

	/// The parameters the function of `place` takes, with their receivers, in the order it takes them; empty at a place
	/// whose function takes none, or that is no place of a variant.
	func parameters(atPlace place: TypeFactsCycleFunctionParameters.Place) -> [Parameter] {
		parametersByPlace[place] ?? []
	}

	let parametersByVariant: [VariantID: [Parameter]]
	let closingCallsByVariant: [VariantID: [TypeFactsCycleFunctionParameters.ClosingCall]]
	/// The parameters each place's function takes, for the places a variant is met at whose function takes one.
	let parametersByPlace: [TypeFactsCycleFunctionParameters.Place: [Parameter]]
	/// The properties that each declaration's function takes as parameters at any of its places, in every form a place takes one.
	/// `parametersByVariant` keeps the first form of a label alone.
	let parameterPropertiesByDeclaration: [DeclarationID: Set<Property>]
	/// Each declaration's group (`TypeFactsCycleFunctionParameters.cycleGroups`).
	let cycleGroups: [Int32]
	/// The cycles a call beneath each declaration can close on (`TypeFactsCycleFunctionParameters.closableCycles`).
	let closableCycles: TypeFactsCycleFunctionParameters.ClosableCycles
	/// Which members above it each place keeps (`TypeFactsCycleFunctionParameters.placeMembers`).
	let membersAbove: TypeFactsCyclePlaceMembers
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
		var placeMembers = solved.placeMembers
		var receiversByPlace = [CyclePlace: [String: Receiver]]()
		var parametersByPlace = [CyclePlace: [TypeFactsCycleFunctionParameters.Parameter]]()
		for (place, parameters) in solved.places where !parameters.isEmpty {
			parametersByPlace[place] = parameters
		}
		// A call that closes a cycle closes on a place with fewer members of its group above it, so taking the places by
		// that count, each in the order the fold met it, finds every closed-on place's receivers before a call reads them.
		let placesInOrderOfDepth = solved.places.enumerated().filter { !$0.element.parameters.isEmpty }.sorted {
			($0.element.place.componentMembersAbove.count, $0.offset) < ($1.element.place.componentMembersAbove.count, $1.offset)
		}
		for (_, (place, parameters)) in placesInOrderOfDepth {
			var unmetLabels = Set(parameters.map(\.property.label))
			var receivers = [String: Receiver]()
			var visited = Set<DeclarationID>()
			// Each entry is a declaration to visit, or a call that closes a cycle on a function above this one, which receives,
			// where it stands among its siblings, what that function's parameters receive.
			var declarationsToVisit: [(declaration: DeclarationID, path: [DeclarationID], closedOn: CyclePlace?)] = [(place.declaration, place.componentMembersAbove, nil)]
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
						guard position < place.componentMembersAbove.count else { continue }
						children.append((child, pathBeneath, CyclePlace(declaration: pathBeneath[position], componentMembersAbove: placeMembers.members(above: pathBeneath[position], on: pathBeneath[..<position], in: self))))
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
		if !parametersByPlace.isEmpty {
			// A variant met at several places takes what any of them takes (the definition's section 2), each label once, in
			// the order the walk meets them; each place of a variant is visited once.
			var visitedPlaces = Set<[Int]>()
			var variantsToVisit = (0..<rootCount).reversed().map { (variant: rootVariant($0), path: [DeclarationID](), membersAbove: placeMembers.list(of: declaration(of: rootVariant($0)), on: [], in: self)) }
			while let (variant, path, membersAbove) = variantsToVisit.popLast() {
				let declaration = declaration(of: variant)
				let place = CyclePlace(declaration: declaration, componentMembersAbove: placeMembers.members(of: membersAbove))
				guard visitedPlaces.insert([Int(variant), membersAbove]).inserted else { continue }
				if let parameters = parametersByPlace[place], let receivers = receiversByPlace[place] {
					var variantParameters = parametersByVariant[variant, default: []]
					for parameter in parameters where !variantParameters.contains(where: { $0.parameter.property.label == parameter.property.label }) {
						if let receiver = receivers[parameter.property.label] {
							variantParameters.append(TypeFactsVariantCycleParameters.Parameter(parameter: parameter, receiver: receiver))
						}
					}
					parametersByVariant[variant] = variantParameters
					var placeParameters = [TypeFactsVariantCycleParameters.Parameter]()
					for parameter in parameters {
						if let receiver = receivers[parameter.property.label] {
							placeParameters.append(TypeFactsVariantCycleParameters.Parameter(parameter: parameter, receiver: receiver))
						}
					}
					placeParametersByPlace[place] = placeParameters
					var closingCalls = closingCallsByVariant[variant, default: []]
					for closingCall in solved.closingCallsByPlace[place, default: []] where !closingCalls.contains(closingCall) {
						closingCalls.append(closingCall)
					}
					closingCallsByVariant[variant] = closingCalls
				}
				let pathBeneath = path + [declaration]
				var callees = [(variant: VariantID, path: [DeclarationID], membersAbove: TypeFactsCyclePlaceMembers.ListID)]()
				for (child, callee) in zip(edges(from: declaration), calls(of: variant)) where !isBuiltAbove(child, on: pathBeneath, cycleGroups: solved.cycleGroups) {
					callees.append((callee, pathBeneath, placeMembers.list(of: child, calledBy: declaration, keeping: membersAbove, on: pathBeneath, in: self)))
				}
				variantsToVisit.append(contentsOf: callees.reversed())
			}
		}
		var parameterPropertiesByDeclaration = [DeclarationID: Set<Property>]()
		for (place, parameters) in placeParametersByPlace {
			parameterPropertiesByDeclaration[place.declaration, default: []].formUnion(parameters.lazy.map(\.parameter.property))
		}
		return TypeFactsVariantCycleParameters(parametersByVariant: parametersByVariant, closingCallsByVariant: closingCallsByVariant, parametersByPlace: placeParametersByPlace, parameterPropertiesByDeclaration: parameterPropertiesByDeclaration, cycleGroups: solved.cycleGroups, closableCycles: solved.closableCycles, membersAbove: placeMembers)
	}
}
