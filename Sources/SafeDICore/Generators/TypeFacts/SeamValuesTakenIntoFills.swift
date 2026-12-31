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
/// the called type then opens around its place captures that level, so the value arrives. An `Instantiator`, an
/// `ErasedInstantiator` or a `LazilyInstantiated` can’t be captured there, so none of them is ever taken along.
struct SeamValuesTakenIntoFills {
	/// - Parameters:
	///   - holes: The places of the library type’s tree. Only the labels that they miss for a `@Sendable` function, or that a
	///     call which opens the library type again is said to hide, are looked for.
	///   - root: The declaration of the library type.
	///   - world: The facts of its tree.
	init(intoFillsAbove holes: [SeamSignature.Hole], from root: DeclarationID, in world: TypeFactsGraph) {
		var labelsByOwner = [TypeDescription: Set<String>]()
		for hole in holes where Self.canTakeValues(hole) {
			for declarations in [hole.uncarriedDeclarations] + hole.factsOfOtherWays.map(\.uncarriedDeclarations) {
				for declaration in declarations where declaration.reason.isBoundOutsideSendableFunction {
					labelsByOwner[hole.ownerType, default: []].insert(declaration.property.label)
				}
			}
			for fields in [hole.reenteringPlaceFields] + hole.factsOfOtherWays.map(\.reenteringPlaceFields) {
				for field in fields {
					labelsByOwner[hole.ownerType, default: []].insert(field.carried.field.property.label)
				}
			}
		}
		typesReachedByLabel = [:]
		let labels = labelsByOwner.values.reduce(into: Set<String>()) { $0.formUnion($1) }
		guard !labels.isEmpty, let ways = WaysToOwnersOfPlaces(of: Set(labelsByOwner.keys), from: root, in: world) else { return }
		let bindings = LabelBindings(of: labels, on: ways, in: world)
		// A label that nothing in a loop binds is taken along nowhere, so a type’s own properties cost no walk each.
		for label in labels where bindings.starts(of: label).contains(where: { $0.value == .inFunction && ways.declarationsInLoops.contains($0.declaration) }) {
			typesReachedByLabel[label] = Self.typesReached(with: label, on: ways, bindings: bindings)
		}
	}

	/// Takes from `holes` the declarations outside a `@Sendable` function whose label every way to the type that declares the
	/// place takes along, and what calls that open the library type again are said to hide of such a label: the function that
	/// builds the place is handed the value of its own round. Where the place has no field of the label, only its level can hold
	/// the value, so what is taken out is added to `findingsSetAside`.
	func leaveOutLabelsTakenAlong(ofPlaces holes: inout [SeamSignature.Hole], settingAside findingsSetAside: inout [SeamSignature.Hole.Site: SeamFindingsSetAside]) {
		guard !typesReachedByLabel.isEmpty else { return }
		for position in holes.indices where Self.canTakeValues(holes[position]) {
			let hole = holes[position]
			func isTakenAlong(_ label: String) -> Bool {
				typesReachedByLabel[label]?.contains(hole.ownerType) == true
			}
			let labelsOfFields = Set(hole.fieldsOfEveryWay.map(\.property.label))
			let found = hole.reenteringCallDeclarationsBeneathFill.map(SeamFindingSetAside.call)
				+ hole.reenteringPlaceFieldsBeneathFill.map(SeamFindingSetAside.placeField)
				+ hole.uncarriedDeclarationsOfEveryWay.filter(\.reason.isBoundOutsideSendableFunction).map(SeamFindingSetAside.declaration)
			for finding in found where isTakenAlong(finding.property.label) && !labelsOfFields.contains(finding.property.label) {
				findingsSetAside[hole.site, default: .init()].findings.append(finding)
			}
			holes[position].leaveOutReenterings(ofLabels: isTakenAlong)
			func declarationsLeft(of declarations: [SeamSignature.Hole.UncarriedDeclaration]) -> [SeamSignature.Hole.UncarriedDeclaration] {
				declarations.filter { declaration in
					!declaration.reason.isBoundOutsideSendableFunction || !isTakenAlong(declaration.property.label)
				}
			}
			let declarations = declarationsLeft(of: hole.uncarriedDeclarations)
			if declarations.count < hole.uncarriedDeclarations.count {
				holes[position].uncarriedDeclarations = declarations
			}
			let factsOfOtherWays = holes[position].factsOfOtherWays.map { facts in
				var facts = facts
				facts.uncarriedDeclarations = declarationsLeft(of: facts.uncarriedDeclarations)
				return facts
			}
			if zip(factsOfOtherWays, hole.factsOfOtherWays).contains(where: { $0.uncarriedDeclarations.count < $1.uncarriedDeclarations.count }) {
				holes[position].factsOfOtherWays = factsOfOtherWays
			}
		}
	}

	// MARK: Fileprivate

	/// Where the nearest value of a label stands, as a way from the root sees it, where one is bound above.
	fileprivate enum Value {
		/// No `@Sendable` function stands between the value and the way's end.
		case inFunction
		/// The same, for an `Instantiator`, an `ErasedInstantiator` or a `LazilyInstantiated`, which no `@Sendable` function captures.
		case inFunctionUncapturable
		/// A call that closes a loop took the value into a `@Sendable` function of the called type.
		case takenAlong
		/// The value stands outside a `@Sendable` function that nothing hands it, or is bound only after what the way leads to.
		case lost
	}

	// MARK: Private

	private struct State: Hashable {
		let declaration: DeclarationID
		/// Whether the declaration is a library type’s call that closes a loop: on every way to it, the type stands above.
		let closesLoop: Bool
		let value: Value
	}

	private var typesReachedByLabel: [String: Set<TypeDescription>]

	private static func canTakeValues(_ hole: SeamSignature.Hole) -> Bool {
		hole.innerSeamType == nil && !hole.property.propertyType.isSendable
	}

	/// The types that some way reaches with a value of `label` taken along, and none with one lost. The walk starts at what binds
	/// the label and keeps to `ways`, and reads each of their edges at most once for each `State` of the declaration it leaves,
	/// eight at most.
	private static func typesReached(with label: String, on ways: WaysToOwnersOfPlaces, bindings: LabelBindings) -> Set<TypeDescription> {
		var toVisit = [State]()
		var met = Set<State>()
		func meet(_ value: Value, at declaration: DeclarationID, closesLoop: Bool) {
			let state = State(declaration: declaration, closesLoop: closesLoop, value: bindings.value(of: label, boundBy: declaration) ?? value)
			if met.insert(state).inserted {
				toVisit.append(state)
			}
		}
		for start in bindings.starts(of: label) {
			meet(start.value, at: start.declaration, closesLoop: start.closesLoop)
		}
		var typesReached = Set<TypeDescription>()
		var typesLosing = Set<TypeDescription>()
		var edgesRead = 0
		while let state = toVisit.popLast() {
			switch state.value {
			case .inFunction, .inFunctionUncapturable:
				break
			case .takenAlong:
				typesReached.insert(ways.type(of: state.declaration))
			case .lost:
				typesLosing.insert(ways.type(of: state.declaration))
			}
			let child = bindings.child(under: label, of: state.declaration)
			let edges = ways.edges(from: state.declaration)
			edgesRead += edges.count
			for edge in edges {
				if edge.hole == nil {
					// A function that the type makes before the value, or in one loop of builders with it, can’t capture it.
					let isBoundLater = child.map { edge.buildPosition <= $0.buildPosition || edge.loop >= 0 && edge.loop == $0.loop } ?? false
					meet(edge.opensSendableFunction || isBoundLater ? .lost : state.value, at: edge.target, closesLoop: edge.closesLoop)
				} else if bindings.isPassedOn(label, by: edge) {
					// On a way of the called type’s tree that has no value of its own, the place is handed the call’s.
					let value: Value = switch state.value {
					case .lost:
						.lost
					case .inFunctionUncapturable:
						edge.opensSendableFunction ? .lost : .inFunctionUncapturable
					case .inFunction, .takenAlong:
						if edge.opensSendableFunction {
							state.closesLoop && edge.fillCapturesLevelOfCall ? .takenAlong : .lost
						} else {
							state.value
						}
					}
					meet(value, at: edge.target, closesLoop: edge.closesLoop)
				}
			}
		}
		GenerationWork.record(edgesRead, by: .findingValuesTakenIntoFills)
		return typesReached.subtracting(typesLosing)
	}
}

/// The part of a library type’s tree that leads to the types whose places miss a value.
private struct WaysToOwnersOfPlaces {
	struct Edge {
		let position: Int
		let target: DeclarationID
		/// The place that the edge fills, `nil` for what the type builds itself.
		let hole: SeamSignature.Hole?
		let opensSendableFunction: Bool
		/// Whether the `@Sendable` function around the place that the edge fills captures the level that a call hands the place. It
		/// doesn’t where the place is itself in no such function and the same function fills another place of the call, which is: that
		/// one is handed the `Sendable` level. Nor does it where the place is a `Sendable` builder: the level is made inside that builder’s function,
		/// which reads nothing bound outside it.
		let fillCapturesLevelOfCall: Bool
		/// Whether the edge is a call of a library type that stands above its caller on every way from the root.
		let closesLoop: Bool
		let buildPosition: Int32
		let loop: Int32
	}

	/// Reads each edge of the tree of `root` at most twice, and once more where it leads to a type of `owners`.
	///
	/// - Returns: `nil` where nothing fills a place in a `@Sendable` function, so that no value is taken into one.
	init?(of owners: Set<TypeDescription>, from root: DeclarationID, in world: TypeFactsGraph) {
		func type(of declaration: DeclarationID) -> TypeDescription {
			world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable
		}
		var indexByType = [type(of: root): 0]
		var typeIndices = [root: 0]
		var successors: [[Int]] = [[]]
		var parents = [DeclarationID: [DeclarationID]]()
		var toVisit = [root]
		var positionsOfSendableFills = Set<Int>()
		/// The places in no `@Sendable` function whose call fills another place by the same function, one that is in such a function.
		var positionsOfPlainPlaces = Set<Int>()
		var edgesRead = 0
		while let declaration = toVisit.popLast() {
			let targets = world.edges(from: declaration)
			let edgeOffset = world.graph.edgeOffset(of: Int(declaration))
			edgesRead += targets.count
			let typeIndex = typeIndices[declaration, default: 0]
			var plainPlaces = [(position: Int, target: DeclarationID)]()
			var targetsOfSendablePlaces = Set<DeclarationID>()
			for (index, target) in targets.enumerated() {
				let node = world.graph.nodes[Int(target)]
				if node.key.isFill, let fill = Self.fill(ofEdge: edgeOffset + index, among: world.fills), fill.buildsInSendableFunction {
					positionsOfSendableFills.insert(edgeOffset + index)
					if fill.holeIsSendable {
						targetsOfSendablePlaces.insert(target)
					} else {
						plainPlaces.append((edgeOffset + index, target))
					}
				}
				let targetType = type(of: target)
				let targetIndex = indexByType[targetType, default: successors.count]
				if targetIndex == successors.count {
					indexByType[targetType] = targetIndex
					successors.append([])
				}
				successors[typeIndex].append(targetIndex)
				if typeIndices.updateValue(targetIndex, forKey: target) == nil {
					toVisit.append(target)
				}
				if node.key.leaf == .none {
					parents[target, default: []].append(declaration)
				}
			}
			for place in plainPlaces where targetsOfSendablePlaces.contains(place.target) {
				positionsOfPlainPlaces.insert(place.position)
			}
		}
		guard !positionsOfSendableFills.isEmpty else {
			GenerationWork.record(edgesRead, by: .findingValuesTakenIntoFills)
			return nil
		}

		// From the types that declare the places back to the root.
		var leading = Set(typeIndices.keys.filter { owners.contains(type(of: $0)) })
		var toLeadBack = Array(leading)
		while let declaration = toLeadBack.popLast() {
			for parent in parents[declaration, default: []] where leading.insert(parent).inserted {
				toLeadBack.append(parent)
			}
		}

		let tree = DominatorTree(immediateDominators: ImmediateDominators.find(from: 0, successors: successors, target: \.self), root: 0)
		var edgesByDeclaration = [DeclarationID: [Edge]]()
		for declaration in leading {
			let scope = world.graph.nodes[Int(declaration)].scope
			let targets = world.edges(from: declaration)
			let edgeOffset = world.graph.edgeOffset(of: Int(declaration))
			edgesRead += targets.count
			edgesByDeclaration[declaration] = zip(targets, world.edgeFacts(from: declaration)).enumerated().compactMap { index, edge in
				let (target, facts) = edge
				let node = world.graph.nodes[Int(target)]
				guard node.key.leaf == .none, leading.contains(target), let typeIndex = typeIndices[declaration], let targetIndex = typeIndices[target] else { return nil }
				// The scope’s fill edges follow its property edges (`SeamSiteWalk.filledHole(ofEdge:)`).
				let hole = node.key.isFill ? scope.hole(ofFillBeforeLast: targets.count - 1 - index) : nil
				return Edge(
					position: edgeOffset + index,
					target: target,
					hole: hole,
					opensSendableFunction: facts.opens.opensSendableFunction || positionsOfSendableFills.contains(edgeOffset + index),
					fillCapturesLevelOfCall: hole.map { !$0.property.propertyType.isSendable && !positionsOfPlainPlaces.contains(edgeOffset + index) } ?? false,
					closesLoop: node.scope.seamCall != nil && tree.dominates(targetIndex, typeIndex),
					buildPosition: facts.buildPosition,
					loop: facts.loop,
				)
			}
		}
		// The library types of which a call closes a loop and fills a place in a `@Sendable` function, then the types that some way
		// from the root reaches past none of them.
		let typesTakingValues = Set(edgesByDeclaration.values.joined().compactMap { edge in
			edge.closesLoop && edgesByDeclaration[edge.target, default: []].contains { $0.hole != nil && $0.opensSendableFunction } ? typeIndices[edge.target] : nil
		})
		var typesReachedOutsideLoops = Set([0]).subtracting(typesTakingValues)
		var typesToVisit = Array(typesReachedOutsideLoops)
		while let type = typesToVisit.popLast() {
			edgesRead += successors[type].count
			for successor in successors[type] where !typesTakingValues.contains(successor) && typesReachedOutsideLoops.insert(successor).inserted {
				typesToVisit.append(successor)
			}
		}
		declarationsInLoops = Set(leading.filter { !typesReachedOutsideLoops.contains(typeIndices[$0, default: 0]) })
		GenerationWork.record(edgesRead, by: .findingValuesTakenIntoFills)
		self.root = root
		self.world = world
		self.edgesByDeclaration = edgesByDeclaration
	}

	func type(of declaration: DeclarationID) -> TypeDescription {
		world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable
	}

	/// The edges that lead from `declaration` to a place, in the order of the tree.
	func edges(from declaration: DeclarationID) -> [Edge] {
		edgesByDeclaration[declaration, default: []]
	}

	/// The declarations that lead to a place, each with whether an edge to it closes a loop, and whether another doesn’t.
	func forEachDeclaration(_ body: (_ declaration: DeclarationID, _ closesLoop: Set<Bool>) -> Void) {
		var closesLoop = [root: Set([false])]
		for edges in edgesByDeclaration.values {
			for edge in edges {
				closesLoop[edge.target, default: []].insert(edge.closesLoop)
			}
		}
		for declaration in edgesByDeclaration.keys {
			body(declaration, closesLoop[declaration, default: []])
		}
	}

	let root: DeclarationID

	/// The declarations that every way from the root reaches through a library type whose call, further on, closes a loop and fills
	/// a place in a `@Sendable` function. A value bound anywhere else meets that place first through a call that closes no loop,
	/// and is lost there.
	let declarationsInLoops: Set<DeclarationID>

	private let world: TypeFactsGraph
	private let edgesByDeclaration: [DeclarationID: [Edge]]

	/// `fills` stand in the order of their edges.
	private static func fill(ofEdge edge: Int, among fills: [TypeFactsFill]) -> TypeFactsFill? {
		var searched = fills.indices
		while !searched.isEmpty {
			let middle = searched.lowerBound + searched.count / 2
			if fills[middle].edge < edge {
				searched = middle + 1..<searched.upperBound
			} else {
				searched = searched.lowerBound..<middle
			}
		}
		guard searched.lowerBound < fills.endIndex, fills[searched.lowerBound].edge == edge else { return nil }
		return fills[searched.lowerBound]
	}
}

/// What binds each of some labels in the part of a library type’s tree that leads to places, read once for all the labels.
private struct LabelBindings {
	struct Start {
		let declaration: DeclarationID
		let closesLoop: Bool
		let value: SeamValuesTakenIntoFills.Value
	}

	/// Reads each dependency of the declarations of `ways` once, each of their edges once more, and each label in the lists of the
	/// places that their calls fill.
	init(of labels: Set<String>, on ways: WaysToOwnersOfPlaces, in world: TypeFactsGraph) {
		var entriesRead = 0
		ways.forEachDeclaration { declaration, closesLoop in
			let scope = world.graph.nodes[Int(declaration)].scope
			let isCall = declaration != ways.root && (scope.seamCall != nil || scope.publicMockCall != nil)
			let dependencies = scope.instantiable.dependencies
			entriesRead += dependencies.count
			for dependency in dependencies where labels.contains(dependency.property.label) && (isCall ? dependency.source == .forwarded : SeamAssembledPlaces.isBoundByItsScope(dependency)) {
				let label = dependency.property.label
				let value: SeamValuesTakenIntoFills.Value = dependency.property.propertyType.isNonSendableWrapper ? .inFunctionUncapturable : .inFunction
				valuesByDeclaration[label, default: [:]][declaration] = value
				for closesLoop in closesLoop {
					startsByLabel[label, default: []].append(Start(declaration: declaration, closesLoop: closesLoop, value: value))
				}
			}
			let targets = world.edges(from: declaration)
			entriesRead += targets.count
			for (target, edge) in zip(targets, world.edgeFacts(from: declaration)) where !edge.isFill {
				if let label = world.graph.nodes[Int(target)].property?.label, labels.contains(label), childrenByLabel[label]?[declaration] == nil {
					childrenByLabel[label, default: [:]][declaration] = edge
				}
			}
			for edge in ways.edges(from: declaration) {
				guard let hole = edge.hole else { continue }
				var waysMentioning = [String: Int]()
				readWay(fields: hole.fields, uncarried: hole.uncarriedDeclarations, boundAnew: hole.cycleReentryDeclarations)
				for facts in hole.factsOfOtherWays {
					readWay(fields: facts.fields, uncarried: facts.uncarriedDeclarations, boundAnew: facts.cycleReentryDeclarations)
				}
				for (label, count) in waysMentioning where count > hole.factsOfOtherWays.count {
					edgesThatHandNothingOn[label, default: []].insert(edge.position)
				}

				/// What one way through the called type’s tree to the place binds itself, or leaves out.
				func readWay(fields: [SeamSignature.Hole.Field], uncarried: [SeamSignature.Hole.UncarriedDeclaration], boundAnew: [SeamSignature.Hole.CycleReentryDeclaration]) {
					entriesRead += fields.count + uncarried.count + boundAnew.count
					let labelsLost = Set((uncarried.map(\.property.label) + boundAnew.map(\.property.label)).filter(labels.contains))
					let fieldsOfLabels = fields.filter { !$0.isSeamParameter && labels.contains($0.property.label) }
					let labelsOfFields = Set(fieldsOfLabels.map(\.property.label)).subtracting(labelsLost)
					let labelsUncapturable = Set(fieldsOfLabels.filter(\.property.propertyType.isNonSendableWrapper).map(\.property.label)).subtracting(labelsLost)
					for (labels, value) in [(labelsLost, SeamValuesTakenIntoFills.Value.lost), (labelsOfFields.subtracting(labelsUncapturable), .inFunction), (labelsUncapturable, .inFunctionUncapturable)] {
						for label in labels {
							waysMentioning[label, default: 0] += 1
							startsByLabel[label, default: []].append(Start(declaration: edge.target, closesLoop: edge.closesLoop, value: value))
						}
					}
				}
			}
		}
		GenerationWork.record(entriesRead, by: .findingValuesTakenIntoFills)
	}

	/// Where the walk for `label` starts: at each declaration that binds it, and at each fill of a place that has a value of it, or
	/// misses one, whatever stands above the call.
	func starts(of label: String) -> [Start] {
		startsByLabel[label, default: []]
	}

	func value(of label: String, boundBy declaration: DeclarationID) -> SeamValuesTakenIntoFills.Value? {
		valuesByDeclaration[label]?[declaration]
	}

	/// The child that `declaration` builds under `label`: none for a label that it is forwarded or only receives.
	func child(under label: String, of declaration: DeclarationID) -> TypeFactsEdge? {
		childrenByLabel[label]?[declaration]
	}

	/// Whether some way through the called type’s tree to the place that `edge` fills hands on what stands above the call.
	func isPassedOn(_ label: String, by edge: WaysToOwnersOfPlaces.Edge) -> Bool {
		edgesThatHandNothingOn[label]?.contains(edge.position) != true
	}

	private var startsByLabel = [String: [Start]]()
	private var valuesByDeclaration = [String: [DeclarationID: SeamValuesTakenIntoFills.Value]]()
	private var childrenByLabel = [String: [DeclarationID: TypeFactsEdge]]()
	private var edgesThatHandNothingOn = [String: Set<Int>]()
}
