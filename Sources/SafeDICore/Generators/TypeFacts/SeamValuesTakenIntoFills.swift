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

/// Which values of a library type’s tree its calls of other library types take along into what fills their places.
///
/// `SeamPlacesRouteAnswers` asks a way to a place alone: a value bound outside the innermost `@Sendable` function on it is none
/// that the place can be handed. That is so for a call that opens a library type. Where the same library type stands above the
/// call on every way, the call closes a loop, and is handed a level with the values bound at it. The `@Sendable` function that
/// the called type then opens around its place captures that level, so the value arrives.
struct SeamValuesTakenIntoFills {
	/// - Parameters:
	///   - root: The declaration of the library type whose places are asked about.
	///   - world: The facts of its tree.
	init(from root: DeclarationID, in world: TypeFactsGraph) {
		self.root = root
		self.world = world
		edgesOfSendableFills = Set(world.fills.filter(\.buildsInSendableFunction).map { Int($0.edge) })
	}

	/// Takes from `holes`, the places of the tree's type, the declarations outside a `@Sendable` function whose label every way
	/// to the type that declares the place takes along.
	mutating func leaveOutLabelsTakenAlong(ofPlaces holes: inout [SeamSignature.Hole]) {
		guard !edgesOfSendableFills.isEmpty else { return }
		for position in holes.indices where holes[position].innerSeamType == nil && !holes[position].property.propertyType.isSendable {
			let hole = holes[position]
			func declarationsLeft(of declarations: [SeamSignature.Hole.UncarriedDeclaration]) -> [SeamSignature.Hole.UncarriedDeclaration] {
				declarations.filter { declaration in
					guard case .boundOutsideSendableFunction = declaration.reason else { return true }
					return !typesReached(with: declaration.property.label).contains(hole.ownerType)
				}
			}
			let declarations = declarationsLeft(of: hole.uncarriedDeclarations)
			if declarations.count < hole.uncarriedDeclarations.count {
				holes[position].uncarriedDeclarations = declarations
			}
			let factsOfOtherWays = hole.factsOfOtherWays.map { facts in
				var facts = facts
				facts.uncarriedDeclarations = declarationsLeft(of: facts.uncarriedDeclarations)
				return facts
			}
			if zip(factsOfOtherWays, hole.factsOfOtherWays).contains(where: { $0.uncarriedDeclarations.count < $1.uncarriedDeclarations.count }) {
				holes[position].factsOfOtherWays = factsOfOtherWays
			}
		}
	}

	// MARK: Private

	/// Where the nearest value of a label stands, as a way from the root sees it.
	private enum Value {
		/// Nothing above binds the label.
		case none
		/// No `@Sendable` function stands between the value and the way's end.
		case inFunction
		/// A call that closes a loop took the value into a `@Sendable` function of the called type.
		case takenAlong
		/// The value stands outside a `@Sendable` function that nothing hands it, or is bound only after what the way leads to.
		case lost
	}

	private struct State: Hashable {
		let declaration: DeclarationID
		/// Whether the declaration is a library type’s call that closes a loop: on every way to it, the type stands above.
		let closesLoop: Bool
		let value: Value
	}

	private let root: DeclarationID
	private let world: TypeFactsGraph
	private let edgesOfSendableFills: Set<Int>
	private lazy var typesAbove = TypesAbove(from: root, in: world)
	private var typesReachedByLabel = [String: Set<TypeDescription>]()

	/// The types that some way reaches with a value of `label` taken along, and none with one lost. The tree is walked once for
	/// each label, and each of its edges at most once for each `State` of the declaration it leaves, eight at most.
	private mutating func typesReached(with label: String) -> Set<TypeDescription> {
		if let known = typesReachedByLabel[label] {
			return known
		} else {
			let typesAbove = typesAbove
			let start = State(declaration: root, closesLoop: false, value: isBound(label, by: root) ? .inFunction : .none)
			var met: Set = [start]
			var toVisit = [start]
			var typesReached = Set<TypeDescription>()
			var typesLosing = Set<TypeDescription>()
			var edgesRead = 0
			while let state = toVisit.popLast() {
				let scope = world.graph.nodes[Int(state.declaration)].scope
				switch state.value {
				case .none, .inFunction:
					break
				case .takenAlong:
					typesReached.insert(scope.instantiable.concreteInstantiable)
				case .lost:
					typesLosing.insert(scope.instantiable.concreteInstantiable)
				}
				let targets = world.edges(from: state.declaration)
				let edgeOffset = world.graph.edgeOffset(of: Int(state.declaration))
				let edgeFacts = world.edgeFacts(from: state.declaration)
				// The child that the type builds under the label. It has none for a label that it is forwarded or only receives.
				let childOfLabel = zip(targets, edgeFacts).first { target, edge in
					!edge.isFill && world.graph.nodes[Int(target)].property?.label == label
				}?.1
				edgesRead += targets.count
				for (index, (target, edge)) in zip(targets, edgeFacts).enumerated() {
					let node = world.graph.nodes[Int(target)]
					guard node.key.leaf == .none else { continue }
					let opensSendableFunction = edge.opens.opensSendableFunction || edgesOfSendableFills.contains(edgeOffset + index)
					let values: Set<Value>
					// The scope’s fill edges follow its property edges (`SeamSiteWalk.filledHole(ofEdge:)`).
					if node.key.isFill, let hole = scope.hole(ofFillBeforeLast: targets.count - 1 - index) {
						values = Self.values(of: label, at: hole, whereCallHas: state.value, closesLoop: state.closesLoop, opensSendableFunction: opensSendableFunction)
					} else {
						// A function that the type makes before the value, or in one loop of builders with it, can’t capture it.
						let isBoundLater = childOfLabel.map { edge.buildPosition <= $0.buildPosition || edge.loop >= 0 && edge.loop == $0.loop } ?? false
						values = [state.value == .none ? .none : opensSendableFunction || isBoundLater ? .lost : state.value]
					}
					let closesLoop = node.scope.seamCall != nil && typesAbove.isAlwaysAbove(node.scope.instantiable.concreteInstantiable, scope.instantiable.concreteInstantiable)
					for value in values {
						let next = State(declaration: target, closesLoop: closesLoop, value: isBound(label, by: target) ? .inFunction : value)
						if met.insert(next).inserted {
							toVisit.append(next)
						}
					}
				}
			}
			GenerationWork.record(edgesRead, by: .findingValuesTakenIntoFills)
			typesReached.subtract(typesLosing)
			typesReachedByLabel[label] = typesReached
			return typesReached
		}
	}

	/// What the ways through the called type’s tree to its place `hole` have of `label`, where its call has `value`: the called
	/// type's own value, or the call’s.
	private static func values(of label: String, at hole: SeamSignature.Hole, whereCallHas value: Value, closesLoop: Bool, opensSendableFunction: Bool) -> Set<Value> {
		func valueOnWay(fields: [SeamSignature.Hole.Field], uncarried: [SeamSignature.Hole.UncarriedDeclaration], boundAnew: [SeamSignature.Hole.CycleReentryDeclaration]) -> Value {
			if uncarried.contains(where: { $0.property.label == label }) || boundAnew.contains(where: { $0.property.label == label }) {
				.lost
			} else if fields.contains(where: { $0.property.label == label && !$0.isSeamParameter }) {
				.inFunction
			} else if opensSendableFunction {
				switch value {
				case .none, .lost:
					value
				case .inFunction, .takenAlong:
					closesLoop ? .takenAlong : .lost
				}
			} else {
				value
			}
		}
		return Set([valueOnWay(fields: hole.fields, uncarried: hole.uncarriedDeclarations, boundAnew: hole.cycleReentryDeclarations)]
			+ hole.factsOfOtherWays.map { valueOnWay(fields: $0.fields, uncarried: $0.uncarriedDeclarations, boundAnew: $0.cycleReentryDeclarations) })
	}

	private func isBound(_ label: String, by declaration: DeclarationID) -> Bool {
		let scope = world.graph.nodes[Int(declaration)].scope
		let isCall = declaration != root && (scope.seamCall != nil || scope.publicMockCall != nil)
		return scope.instantiable.dependencies.contains { dependency in
			dependency.property.label == label && (isCall ? dependency.source == .forwarded : SeamAssembledPlaces.isBoundByItsScope(dependency))
		}
	}
}

/// Which types of a tree stand above another on every way from its root.
private struct TypesAbove {
	/// Reads each edge of the tree of `root` once.
	init(from root: DeclarationID, in world: TypeFactsGraph) {
		func type(of declaration: DeclarationID) -> TypeDescription {
			world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable
		}
		var indexByType = [type(of: root): 0]
		var successors: [[Int]] = [[]]
		var met: Set = [root]
		var toVisit = [(declaration: root, type: 0)]
		var edgesRead = 0
		while let (declaration, typeIndex) = toVisit.popLast() {
			let targets = world.edges(from: declaration)
			edgesRead += targets.count
			for target in targets {
				let targetIndex = indexByType[type(of: target), default: successors.count]
				if targetIndex == successors.count {
					indexByType[type(of: target)] = targetIndex
					successors.append([])
				}
				successors[typeIndex].append(targetIndex)
				if met.insert(target).inserted {
					toVisit.append((target, targetIndex))
				}
			}
		}
		GenerationWork.record(edgesRead, by: .findingValuesTakenIntoFills)
		self.indexByType = indexByType
		tree = DominatorTree(immediateDominators: ImmediateDominators.find(from: 0, successors: successors, target: \.self), root: 0)
	}

	/// Whether every way from the root to `type` goes through `upper`.
	func isAlwaysAbove(_ upper: TypeDescription, _ type: TypeDescription) -> Bool {
		if let upperIndex = indexByType[upper], let index = indexByType[type] {
			tree.dominates(upperIndex, index)
		} else {
			false
		}
	}

	private let indexByType: [TypeDescription: Int]
	private let tree: DominatorTree
}
