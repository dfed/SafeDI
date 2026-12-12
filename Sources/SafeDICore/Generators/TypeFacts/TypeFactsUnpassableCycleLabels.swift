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

/// The parameters of the functions lazy cycles close on, read from the per-type facts alone: for each declaration on a
/// cycle that a call beneath it builds again, the labels its function takes in the order its body first receives them
/// (`CycleParameter`), and the labels no one parameter can pass (`UnpassableCycleLabel`).
///
/// Every fact is one per declaration, whatever is above it: what a declaration's subtree receives from above it, merged
/// where routes meet, and the labels declared between a function and the calls that close a cycle on it, read from the
/// loops the dominators of the world's graph find. Where the tree builds a declaration's function at several places,
/// each place's parameters are a subset of these, which is what a variant met at several places takes.
struct TypeFactsCycleFunctionParameters {
	/// A declaration whose function a cycle closes on.
	struct Place: Hashable {
		let declaration: DeclarationID
	}

	/// One parameter of a function.
	struct Parameter: Hashable {
		/// The property the parameter binds (`CycleParameter.property`).
		let property: Property
		/// The declaration of the label between the function and a call that closes a cycle on it that precedes the
		/// others in source order (`CycleParameter.redeclaration`).
		let redeclaration: CycleParameter.Redeclaration
		/// Whether that declaration is a property its type forwards.
		let isForwarded: Bool
	}

	/// A label no one parameter can pass at a function: the forms the function's body receives of it, in property order,
	/// and the declaration of it between the function and a call that closes a cycle on it that precedes the others in
	/// source order (`CycleParameter.Redeclaration.preceding(_:)`).
	struct UnpassableLabel {
		let place: Place
		let label: String
		let forms: [Property]
		let redeclaration: CycleParameter.Redeclaration
	}

	/// Every declaration on a cycle that has a function, in the order a walk from the root first meets each, with its
	/// function's parameters.
	let places: [(place: Place, parameters: [Parameter])]
	/// The labels no one parameter can pass, each at a function, in the order a walk from the root first meets the
	/// functions, then in label order.
	let unpassableLabels: [UnpassableLabel]
	/// For each function that takes a parameter, each call that closes a cycle on it, in the order of the declarations
	/// that make them, each once with what it passes.
	let closingCallsByPlace: [Place: [ClosingCall]]
	/// Every call that closes a lazy cycle on a declaration, whatever parameters its function takes: the call's caller, the
	/// declaration it builds again and the declaration it closes on, in the order of the callers' edges, then the calls that
	/// close on a declaration only on some paths (`ClosingEdge`). The per-caller table joins them to its worklist
	/// (`TypeFactsGraph.callerTable(over:closingEdges:)`); nothing else reads them.
	let closingEdges: [ClosingEdge]

	/// A call that closes a lazy cycle on `function`: `source`'s edge to `closer`, which builds `function`'s declaration
	/// again, or its twin.
	struct ClosingEdge: Hashable {
		let function: DeclarationID
		let source: DeclarationID
		let closer: DeclarationID
	}

	/// A call that closes a cycle on a function, with what it passes each of the function's parameters.
	struct ClosingCall: Hashable {
		/// The declaration the call builds again.
		let closer: DeclarationID
		/// For each parameter, in the function's order, the declaration of its label nearest the call between the function
		/// and the call, which the call passes, or `nil` where none is, and the call passes the function's own parameter.
		let passed: [PassedDeclaration]
	}

	/// What a closing call passes one parameter.
	struct PassedDeclaration: Hashable {
		let label: String
		let declaration: CycleParameter.Redeclaration?
	}

	/// For each declaration, the group of declarations whose functions can close on one another: its strongly connected
	/// component joined with those of the other declarations of its cycle identity (`TypeFactsWorld.cycle(of:)`), or -1
	/// for a declaration on no cycle that has no such twin.
	let cycleGroups: [Int32]
	/// For each declaration of a group, the cycle identities of the declarations a call beneath it can build
	/// (`TypeFactsGraph.closableCycles(cycleGroups:dominators:)`).
	let closableCycles: [Set<CycleID>]
	/// For each declaration, the nearest declaration of its group that dominates it, -1 for none: one above it on every
	/// path from the root, so every call beneath it that builds that declaration again closes a cycle on it.
	let nearestMemberAbove: [Int32]

	/// The declarations of `declaration`'s group that dominate it, outermost first (`nearestMemberAbove`).
	func membersAbove(of declaration: DeclarationID) -> [DeclarationID] {
		var members = [DeclarationID]()
		var member = nearestMemberAbove[Int(declaration)]
		while member >= 0 {
			members.append(member)
			member = nearestMemberAbove[Int(member)]
		}
		return members.reversed()
	}
}

extension TypeFactsGraph {
	typealias CyclePlace = TypeFactsCycleFunctionParameters.Place

	/// What each edge of the world's graph is to the walks of the functions' bodies.
	private enum CycleEdgeKind {
		/// The child is built in line: its subtree is part of the body.
		case inline
		/// The child builds again the declaration that dominates the edge's source, or is the source, nearest it of the
		/// child's cycle identity: on every path, the call closes a cycle on that declaration's function.
		case closes(Int32)
		/// The call closes a cycle on a declaration above a fill on every path to it, and re-enters the fill instead
		/// (`reentersFill(_:in:closesOn:)`): it reaches nothing.
		case reenters
	}

	/// What a function's body receives of the labels its component declares.
	private struct BodyReceives {
		var formsByLabel = [String: Set<Property>]()
		var requiredForms = Set<Property>()

		/// Receives `property` beneath the forms `hidden` declares, unless they hide it (`hides`).
		mutating func receive(_ property: Property, isRequired: Bool, beneath hidden: Set<Property>, hides: (Set<Property>, Property, Bool) -> Bool) {
			guard !hides(hidden, property, isRequired) else { return }
			formsByLabel[property.label, default: []].insert(property)
			if isRequired {
				requiredForms.insert(property)
			}
		}
	}

	/// The parameters of each function a cycle closes on, and the labels no one parameter can pass: the one fold both the
	/// parameters and the unpassable labels' diagnostics (`unpassableCycleLabelValues(of:)`) read.
	///
	/// A function's body is its declaration's subtree down to each call that closes a cycle. Such a call hands the
	/// closed-on function its parameters, so it receives, of a label, the one parameter that function takes for it: what
	/// each declaration receives and the functions' parameters are solved together, to a fixed point, as the tree's are.
	/// Each fact is one per declaration and label, so the work grows with the edges times the labels received, never with
	/// the paths to a declaration.
	func cycleFunctionParameters(in cycleFacts: TypeFactsCycleFacts) -> TypeFactsCycleFunctionParameters {
		var ownReceives = [[(property: Property, isRequired: Bool)]]()
		var declaredLabels = [[String: CycleParameter.Redeclaration]]()
		// The forms each declaration provides to the scopes beneath it, as `ScopeGenerator.providedProperties` lists them.
		var declaredForms = [Set<Property>]()
		/// Whether a scope that provides `forms` hides a receive of `property` from the scopes above it, as the tree decides
		/// it (`ScopeGenerator.receives(children:…)`): it provides the property, the unwrapped form of an optional one, or,
		/// for a receive only if available, a form such a receive reads.
		func hides(_ forms: Set<Property>, _ property: Property, isRequired: Bool) -> Bool {
			forms.contains(property)
				|| (property.typeDescription.isOptional && forms.contains(property.asUnwrappedProperty))
				|| (!isRequired && property.formsReadByOnlyIfAvailableReceive.contains { forms.contains($0) })
		}
		var forwardedRedeclarations = Set<CycleParameter.Redeclaration>()
		for index in 0..<declarationCount {
			var declared = [String: CycleParameter.Redeclaration]()
			var forms = Set<Property>()
			let instantiable = graph.nodes[index].scope.instantiable
			let dependencies = graph.nodes[index].key.leaf == .none ? instantiable.dependencies : []
			// A declaration is noted at the dependency that declares its label, as the tree notes it.
			func declare(_ property: Property) {
				let dependency = dependencies.first { !$0.source.isReceived && $0.property.label == property.label }
				let redeclaration = CycleParameter.Redeclaration(
					property: dependency?.property ?? property,
					declaringType: instantiable.concreteInstantiable,
					declarationLocation: dependency?.declarationLocation,
				)
				declared[property.label] = declared[property.label].map { $0.preceding(redeclaration) } ?? redeclaration
				for declaredProperty in [property, redeclaration.property] {
					forms.insert(declaredProperty)
					if let instanceProperty = declaredProperty.asLazilyInstantiatedInstancePropertyOfDeclaredBinding {
						forms.insert(instanceProperty)
					}
				}
				if dependency?.source == .forwarded {
					forwardedRedeclarations.insert(redeclaration)
				}
			}
			for child in edges(from: Int32(index)) {
				if let property = graph.nodes[Int(child)].property {
					declare(property)
				}
			}
			for dependency in dependencies {
				switch dependency.source {
				case .instantiated, .forwarded:
					declare(dependency.property)
				case .received, .aliased:
					break
				}
			}
			var receives = [(property: Property, isRequired: Bool)]()
			var aliasProperties = [Property]()
			for dependency in dependencies {
				switch dependency.source {
				case let .received(onlyIfAvailable):
					receives.append((dependency.property, !onlyIfAvailable))
				case let .aliased(fulfillingProperty, _, onlyIfAvailable):
					// An alias of a property its own type declares reads that declaration: it receives nothing.
					if !(onlyIfAvailable ? fulfillingProperty.formsReadByOnlyIfAvailableReceive : [fulfillingProperty]).contains(where: forms.contains) {
						receives.append((fulfillingProperty, !onlyIfAvailable))
					}
					// The alias declares its own label to the scopes beneath it.
					aliasProperties.append(dependency.property)
				case .instantiated, .forwarded:
					break
				}
			}
			for aliasProperty in aliasProperties {
				declare(aliasProperty)
			}
			ownReceives.append(receives)
			declaredLabels.append(declared)
			declaredForms.append(forms)
		}
		// The forms some receive reads, the only ones whose declaration above a receive can hide it (`hides`): a walk keeps
		// no other apart.
		var receivedForms = Set<Property>()
		for receives in ownReceives {
			for receive in receives {
				receivedForms.insert(receive.property)
				receivedForms.insert(receive.property.asUnwrappedProperty)
				receivedForms.formUnion(receive.property.formsReadByOnlyIfAvailableReceive)
			}
		}
		let cycleGroups = cycleFacts.cycleGroups
		let dominators = Self.immediateDominators(of: graph, followsEdge: { _ in true })
		let closableCycles = closableCycles(cycleGroups: cycleGroups, dominators: dominators)
		var work = 0
		defer { GenerationWork.record(work, by: .walkingCycleFunctionBodies) }

		// The dominator tree's preorder interval and depth of each declaration, so whether one dominates another is two
		// comparisons. A declaration the root does not reach has none.
		var dominatedChildren = [[Int32]](repeating: [], count: declarationCount)
		for node in 1..<max(declarationCount, 1) where dominators[node] >= 0 {
			dominatedChildren[dominators[node]].append(Int32(node))
		}
		var entry = [Int](repeating: -1, count: declarationCount)
		var exit = [Int](repeating: -1, count: declarationCount)
		var depth = [Int](repeating: 0, count: declarationCount)
		// The depth of the nearest fill among each declaration and its dominators, -1 for none.
		var fillDepth = [Int](repeating: -1, count: declarationCount)
		var nearestMemberAbove = [Int32](repeating: -1, count: declarationCount)
		// The declarations of each group on the walk's path down the dominator tree, innermost last.
		var membersOnPathByGroup = [Int32: [Int32]]()
		if declarationCount > 0 {
			var counter = 0
			var frames = [(node: Int32(0), next: 0)]
			entry[0] = counter
			counter += 1
			fillDepth[0] = graph.nodes[0].key.isFill ? 0 : -1
			if cycleGroups[0] >= 0 {
				membersOnPathByGroup[cycleGroups[0], default: []].append(0)
			}
			while let frame = frames.last {
				let node = Int(frame.node)
				guard frame.next < dominatedChildren[node].count else {
					exit[node] = counter
					if cycleGroups[node] >= 0 {
						membersOnPathByGroup[cycleGroups[node]]?.removeLast()
					}
					frames.removeLast()
					continue
				}
				frames[frames.count - 1].next += 1
				let child = Int(dominatedChildren[node][frame.next])
				work += 1
				entry[child] = counter
				counter += 1
				depth[child] = depth[node] + 1
				fillDepth[child] = graph.nodes[child].key.isFill ? depth[child] : fillDepth[node]
				if cycleGroups[child] >= 0 {
					nearestMemberAbove[child] = membersOnPathByGroup[cycleGroups[child]]?.last ?? -1
					membersOnPathByGroup[cycleGroups[child], default: []].append(Int32(child))
				}
				frames.append((Int32(child), 0))
			}
		}
		/// Whether `dominator` is above `node` on every path from the root, or is `node`.
		func dominates(_ dominator: Int, _ node: Int) -> Bool {
			entry[dominator] >= 0 && entry[node] >= 0 && entry[dominator] <= entry[node] && exit[node] <= exit[dominator]
		}

		// The declarations of each cycle identity in a group.
		var declarationsByCycle = [CycleID: [Int32]]()
		for node in 0..<declarationCount where cycleGroups[node] >= 0 {
			declarationsByCycle[cycle(of: Int32(node)), default: []].append(Int32(node))
		}
		// Each edge's kind, by the edge's position among every declaration's edges in order.
		var kinds = [CycleEdgeKind]()
		var edgeStart = [Int](repeating: 0, count: declarationCount + 1)
		var inlineParents = [[Int32]](repeating: [], count: declarationCount)
		var closingSources = [[Int32]](repeating: [], count: declarationCount)
		var predecessors = [[Int32]](repeating: [], count: declarationCount)
		var closingEdges = [TypeFactsCycleFunctionParameters.ClosingEdge]()
		for node in 0..<declarationCount {
			edgeStart[node] = kinds.count
			for child in edges(from: Int32(node)) {
				work += 1
				var closedOn: Int32?
				if cycleGroups[Int(child)] >= 0 {
					for candidate in declarationsByCycle[cycle(of: child), default: []] where dominates(Int(candidate), node) {
						if closedOn.map({ depth[Int(candidate)] > depth[Int($0)] }) ?? true {
							closedOn = candidate
						}
					}
				}
				if let closedOn {
					if graph.nodes[Int(child)].key.isFill || fillDepth[node] > depth[Int(closedOn)] {
						kinds.append(.reenters)
					} else {
						kinds.append(.closes(closedOn))
						closingEdges.append(.init(function: closedOn, source: Int32(node), closer: child))
						closingSources[Int(closedOn)].append(Int32(node))
						predecessors[Int(child)].append(Int32(node))
					}
				} else {
					kinds.append(.inline)
					inlineParents[Int(child)].append(Int32(node))
					predecessors[Int(child)].append(Int32(node))
				}
			}
		}
		edgeStart[declarationCount] = kinds.count

		// The declarations that have a function, in the order a walk from the root first meets each, each once: a walk
		// that does not enter a call that closes a cycle on a declaration on its path. A declaration no call beneath it can
		// build again has no function a cycle closes on.
		var functions = [Int32]()
		// Each declaration's position in that walk's order, `Int.max` for one it does not enter.
		var walkOrder = [Int](repeating: .max, count: declarationCount)
		if declarationCount > 0 {
			var isVisited = [Bool](repeating: false, count: declarationCount)
			walkOrder[0] = 0
			var visitedCount = 1
			var cyclesOnPath = [CycleID: Int]()
			var frames = [(node: Int32(0), children: edges(from: 0))]
			isVisited[0] = true
			cyclesOnPath[cycle(of: 0), default: 0] += 1
			func isFunction(_ node: Int32) -> Bool {
				cycleGroups[Int(node)] >= 0 && closableCycles[Int(node)].contains(cycle(of: node))
			}
			if isFunction(0) {
				functions.append(0)
			}
			while let frame = frames.last {
				guard let child = frame.children.first else {
					cyclesOnPath[cycle(of: frame.node), default: 0] -= 1
					frames.removeLast()
					continue
				}
				frames[frames.count - 1].children = frame.children.dropFirst()
				work += 1
				guard !isVisited[Int(child)], cyclesOnPath[cycle(of: child), default: 0] == 0 else { continue }
				isVisited[Int(child)] = true
				walkOrder[Int(child)] = visitedCount
				visitedCount += 1
				if isFunction(child) {
					functions.append(child)
				}
				cyclesOnPath[cycle(of: child), default: 0] += 1
				frames.append((child, edges(from: child)))
			}
		}
		let isFunction = Set(functions)

		// The labels declared between each function and the calls that close a cycle on it: those of the loop each
		// declaration that dominates such a call heads (the declarations that reach the call without passing the head),
		// each inner loop's own declarations and labels with them, since where an inner function is called beneath a
		// declaration, so is every call in its body. Loops are found innermost first, each declaration joined to the head
		// of the loop it was found in, so each declaration is visited once per loop that holds it as a member.
		let receivedLabels = Set(receivedForms.map(\.label))
		func receivedOnly(_ labels: [String: CycleParameter.Redeclaration]) -> [String: CycleParameter.Redeclaration] {
			labels.filter { receivedLabels.contains($0.key) }
		}
		var loopLabels = [Int32: [String: CycleParameter.Redeclaration]]()
		var representative = (0..<Int32(declarationCount)).map(\.self)
		func representativeOf(_ node: Int32) -> Int32 {
			var root = node
			while representative[Int(root)] != root {
				root = representative[Int(root)]
			}
			var current = node
			while representative[Int(current)] != root {
				let next = representative[Int(current)]
				representative[Int(current)] = root
				current = next
			}
			return root
		}
		let heads = (0..<Int32(declarationCount)).filter { !closingSources[Int($0)].isEmpty }.sorted { (depth[Int($1)], $0) < (depth[Int($0)], $1) }
		var foundByHead = [Int32](repeating: -1, count: declarationCount)
		for head in heads {
			var labels = [String: CycleParameter.Redeclaration]()
			var pending = [Int32]()
			for source in closingSources[Int(head)] {
				let found = representativeOf(source)
				if found != head, foundByHead[Int(found)] != head {
					foundByHead[Int(found)] = head
					pending.append(found)
				}
			}
			while let member = pending.popLast() {
				work += 1
				labels = merging(labels, receivedOnly(declaredLabels[Int(member)]))
				if let inner = loopLabels[member] {
					labels = merging(labels, inner)
				}
				representative[Int(member)] = head
				for predecessor in predecessors[Int(member)] {
					let found = representativeOf(predecessor)
					if found != head, foundByHead[Int(found)] != head {
						foundByHead[Int(found)] = head
						pending.append(found)
					}
				}
			}
			loopLabels[head] = labels
		}
		// A call that closes a cycle on a function only on some paths, where its declaration is above the call though it
		// dominates it not: such a call and the function are in one component of the edges built in line, and the labels
		// declared in that component, with those of the loops its declarations head, are between them.
		let inlineComponents = inlineComponents(edgeStart: edgeStart, kinds: kinds, work: &work)
		var componentLabels = [Int32: [String: CycleParameter.Redeclaration]]()
		for node in 0..<declarationCount where cycleGroups[node] >= 0 {
			var labels = componentLabels[inlineComponents[node], default: [:]]
			labels = merging(labels, receivedOnly(declaredLabels[node]))
			if let inner = loopLabels[Int32(node)] {
				labels = merging(labels, inner)
			}
			componentLabels[inlineComponents[node]] = labels
		}
		var uncertainClosers = [Int32: [(source: Int32, closer: Int32)]]()
		for node in 0..<declarationCount where cycleGroups[node] >= 0 {
			for (offset, child) in edges(from: Int32(node)).enumerated() where cycleGroups[Int(child)] >= 0 {
				guard case .inline = kinds[edgeStart[node] + offset] else { continue }
				for function in declarationsByCycle[cycle(of: child), default: []] where isFunction.contains(function) && inlineComponents[Int(function)] == inlineComponents[node] {
					work += 1
					uncertainClosers[function, default: []].append((Int32(node), child))
					closingEdges.append(.init(function: function, source: Int32(node), closer: child))
				}
			}
		}
		var labelsDeclaredBeforeACloser = [Int32: [String: CycleParameter.Redeclaration]]()
		for function in functions {
			var labels = loopLabels[function, default: [:]]
			if uncertainClosers[function] != nil {
				labels = merging(labels, componentLabels[inlineComponents[Int(function)], default: [:]])
			}
			labelsDeclaredBeforeACloser[function] = labels
		}

		// What each declaration's subtree receives from above it, beneath each body's own declarations, and the parameters
		// of each function, solved together: a call that closes a cycle receives the parameters of the function it closes
		// on. Both only grow, so a worklist reaches the fixed point.
		var receivedByNode = [Set<Property>](repeating: [], count: declarationCount)
		var requiredByNode = [Set<Property>](repeating: [], count: declarationCount)
		var parameters = [Int32: [String: (property: Property, passedForms: Set<Property>, requiredForms: Set<Property>)]]()
		var unpassableByDeclaration = [Int32: Set<String>]()
		var unpassableLabels = [TypeFactsCycleFunctionParameters.UnpassableLabel]()
		// Each declaration's index follows its parents' in the walk's order, so taking the last first meets most children
		// before their parents.
		var pendingNodes = Array(0..<Int32(declarationCount))
		var isPending = [Bool](repeating: true, count: declarationCount)
		while true {
			while let node = pendingNodes.popLast() {
				isPending[Int(node)] = false
				work += 1
				var body = BodyReceives()
				for ownReceive in ownReceives[Int(node)] {
					body.receive(ownReceive.property, isRequired: ownReceive.isRequired, beneath: [], hides: hides)
				}
				let hidden = declaredForms[Int(node)].intersection(receivedForms)
				for (offset, child) in edges(from: node).enumerated() {
					switch kinds[edgeStart[Int(node)] + offset] {
					case .inline:
						for form in receivedByNode[Int(child)] {
							body.receive(form, isRequired: requiredByNode[Int(child)].contains(form), beneath: hidden, hides: hides)
						}
					case let .closes(closedOn):
						for parameter in parameters[closedOn, default: [:]].values {
							for form in parameter.passedForms.union(parameter.requiredForms) {
								body.receive(form, isRequired: parameter.requiredForms.contains(form), beneath: hidden, hides: hides)
							}
						}
					case .reenters:
						break
					}
				}
				let received = body.formsByLabel.values.reduce(into: Set<Property>()) { $0.formUnion($1) }
				guard received != receivedByNode[Int(node)] || body.requiredForms != requiredByNode[Int(node)] else { continue }
				receivedByNode[Int(node)] = received
				requiredByNode[Int(node)] = body.requiredForms
				for parent in inlineParents[Int(node)] where !isPending[Int(parent)] {
					isPending[Int(parent)] = true
					pendingNodes.append(parent)
				}
			}
			var changed = false
			unpassableByDeclaration = [:]
			unpassableLabels = []
			for function in functions {
				work += 1
				// The function's own label is no parameter, nor is a label its type declares or forwards itself, as in the tree.
				let ownLabels = Set(declaredLabels[Int(function)].keys).union([graph.nodes[Int(function)].property?.label].compactMap(\.self))
				for (label, redeclaration) in labelsDeclaredBeforeACloser[function, default: [:]].sorted(by: { $0.key < $1.key }) where !ownLabels.contains(label) {
					let forms = receivedByNode[Int(function)].filter { $0.label == label }
					guard !forms.isEmpty else { continue }
					let requiredForms = requiredByNode[Int(function)].intersection(forms)
					if let (property, passedForms) = CycleParameter.property(passing: forms, requiredForms: requiredForms) {
						let previous = parameters[function, default: [:]][label]
						if previous?.property != property || previous?.passedForms != passedForms || previous?.requiredForms != requiredForms {
							parameters[function, default: [:]][label] = (property, passedForms, requiredForms)
							changed = true
							for source in closingSources[Int(function)] where !isPending[Int(source)] {
								isPending[Int(source)] = true
								pendingNodes.append(source)
							}
						}
					} else {
						unpassableByDeclaration[function, default: []].insert(label)
						unpassableLabels.append(.init(place: CyclePlace(declaration: function), label: label, forms: forms.sorted(), redeclaration: redeclaration))
					}
				}
			}
			guard changed else { break }
		}
		let placesWithParameters: [(place: CyclePlace, parameters: [TypeFactsCycleFunctionParameters.Parameter])] = functions.map { function in
			let taken = parameters[function, default: [:]].filter { !unpassableByDeclaration[function, default: []].contains($0.key) }
			// Only the labels the function takes are ordered, so the walk stops once each is met.
			let labelIDs = GenerationWork.taking(labelIDsByText, by: .orderingCycleParameters)
			let order = taken.isEmpty ? [] : parameterOrder(of: function, among: Set(taken.keys.compactMap { labelIDs.existingID(of: $0) }), in: cycleFacts)
			var orderedLabels = order.map { labelTexts[Int($0)] }
			orderedLabels.append(contentsOf: Set(taken.keys).subtracting(orderedLabels).sorted())
			return (CyclePlace(declaration: function), orderedLabels.compactMap { label in
				guard let property = taken[label]?.property, let redeclaration = labelsDeclaredBeforeACloser[function]?[label] else { return nil }
				return TypeFactsCycleFunctionParameters.Parameter(property: property, redeclaration: redeclaration, isForwarded: forwardedRedeclarations.contains(redeclaration))
			})
		}
		// What each closing call passes: the declaration of each label nearest it between the function and the call, the
		// function's own declarations being no parameter's, read up the call's dominators.
		var closingCallsByPlace = [CyclePlace: [TypeFactsCycleFunctionParameters.ClosingCall]]()
		for (place, parameters) in placesWithParameters where !parameters.isEmpty {
			let function = place.declaration
			let labels = parameters.map(\.property.label)
			var closers = [(source: Int32, closer: Int32)]()
			for source in closingSources[Int(function)] {
				for (offset, child) in edges(from: source).enumerated() {
					if case let .closes(closedOn) = kinds[edgeStart[Int(source)] + offset], closedOn == function {
						closers.append((source, child))
					}
				}
			}
			closers += uncertainClosers[function, default: []]
			// In the order a walk from the root meets the calls.
			closers.sort { (walkOrder[Int($0.source)], $0.source) < (walkOrder[Int($1.source)], $1.source) }
			var closingCalls = [TypeFactsCycleFunctionParameters.ClosingCall]()
			for (source, closer) in closers {
				let passed = labels.map { label in
					var declaration: CycleParameter.Redeclaration?
					var node = Int(source)
					while declaration == nil, !dominates(node, Int(function)) {
						work += 1
						declaration = declaredLabels[node][label]
						guard dominators[node] >= 0, dominators[node] != node else { break }
						node = dominators[node]
					}
					return TypeFactsCycleFunctionParameters.PassedDeclaration(label: label, declaration: declaration)
				}
				let closingCall = TypeFactsCycleFunctionParameters.ClosingCall(closer: closer, passed: passed)
				if !closingCalls.contains(closingCall) {
					closingCalls.append(closingCall)
				}
			}
			closingCallsByPlace[place] = closingCalls
		}
		return TypeFactsCycleFunctionParameters(
			places: placesWithParameters,
			unpassableLabels: unpassableLabels,
			closingCallsByPlace: closingCallsByPlace,
			closingEdges: closingEdges,
			cycleGroups: cycleGroups,
			closableCycles: closableCycles,
			nearestMemberAbove: nearestMemberAbove,
		)
	}

	/// Each declaration's strongly connected component of the edges built in line (`CycleEdgeKind.inline`), by Tarjan's
	/// walk with its own stack, each edge once.
	private func inlineComponents(edgeStart: [Int], kinds: [CycleEdgeKind], work: inout Int) -> [Int32] {
		let count = edgeStart.count - 1
		var index = [Int](repeating: -1, count: count)
		var lowLink = [Int](repeating: 0, count: count)
		var isOnStack = [Bool](repeating: false, count: count)
		var stack = [Int]()
		var components = [Int32](repeating: -1, count: count)
		var nextIndex = 0
		var componentCount: Int32 = 0
		for start in 0..<count where index[start] < 0 {
			var frames = [(node: start, next: 0)]
			index[start] = nextIndex
			lowLink[start] = nextIndex
			nextIndex += 1
			stack.append(start)
			isOnStack[start] = true
			while let frame = frames.last {
				let node = frame.node
				let children = edges(from: Int32(node))
				if frame.next < children.count {
					frames[frames.count - 1].next += 1
					work += 1
					guard case .inline = kinds[edgeStart[node] + frame.next] else { continue }
					let child = Int(children[children.startIndex + frame.next])
					if index[child] < 0 {
						index[child] = nextIndex
						lowLink[child] = nextIndex
						nextIndex += 1
						stack.append(child)
						isOnStack[child] = true
						frames.append((child, 0))
					} else if isOnStack[child] {
						lowLink[node] = min(lowLink[node], index[child])
					}
				} else {
					frames.removeLast()
					if let parent = frames.last {
						lowLink[parent.node] = min(lowLink[parent.node], lowLink[node])
					}
					if lowLink[node] == index[node] {
						while let member = stack.popLast() {
							isOnStack[member] = false
							components[member] = componentCount
							if member == node {
								break
							}
						}
						componentCount += 1
					}
				}
			}
		}
		return components
	}

	/// `redeclarations` with those of `others`, each label keeping the declaration that comes first in source order.
	private func merging(_ redeclarations: [String: CycleParameter.Redeclaration], _ others: [String: CycleParameter.Redeclaration]) -> [String: CycleParameter.Redeclaration] {
		redeclarations.merging(others) { $0.preceding($1) }
	}

	/// For each declaration of a group, the cycle identities of the declarations a call beneath it can build, and empty for
	/// every other declaration. A walk beneath a declaration stops at each call that builds again one of the declarations
	/// that dominate it, which are above it on every path, so a search that stops there reaches every call a walk beneath
	/// it on any path reaches. One search per group member, each within what that member reaches: it grows with a group's
	/// members times the edges beneath them, never with the paths to them.
	private func closableCycles(cycleGroups: [Int32], dominators: [Int]) -> [Set<CycleID>] {
		var closableCycles = [Set<CycleID>](repeating: [], count: declarationCount)
		for declaration in 0..<declarationCount where cycleGroups[declaration] >= 0 {
			var dominatingCycles = Set<CycleID>()
			var dominator = declaration
			while dominator >= 0 {
				dominatingCycles.insert(cycle(of: Int32(dominator)))
				dominator = dominators[dominator] == dominator ? -1 : dominators[dominator]
			}
			var isReached: Set<Int32> = [Int32(declaration)]
			var declarationsToVisit = [Int32(declaration)]
			while let node = declarationsToVisit.popLast() {
				for child in edges(from: node) {
					closableCycles[declaration].insert(cycle(of: child))
					if !dominatingCycles.contains(cycle(of: child)), isReached.insert(child).inserted {
						declarationsToVisit.append(child)
					}
				}
			}
		}
		return closableCycles
	}

	/// Whether a call of `declaration` closes a cycle on `other`, a declaration of its cycle identity being built above it:
	/// itself, or its twin, a value and a lazily instantiated wrapper of one label and type.
	func closesCycle(_ declaration: Int32, on other: Int32) -> Bool {
		declaration == other || cycle(of: declaration) == cycle(of: other)
	}

	/// The members of `declaration`'s group (`TypeFactsCycleFunctionParameters.cycleGroups`) on `path`, outermost first;
	/// none for a declaration in no group.
	/// A member a call beneath `declaration` can close on (`closableCycles`) is part of the place, as is each member the
	/// place of such a member keeps, since a call that closes on it names that member's place, and a fill, which such a
	/// call reenters (`reentersFill(_:in:closesOn:)`). Keeping the others would make a place for every path through a
	/// group. The members are read innermost first, so each kept member adds what its own place keeps above it.
	func componentMembers(of declaration: Int32, in path: some BidirectionalCollection<Int32>, cycleGroups: [Int32], closableCycles: [Set<CycleID>]) -> [Int32] {
		let group = cycleGroups[Int(declaration)]
		guard group >= 0 else { return [] }
		var closable = closableCycles[Int(declaration)]
		var kept = [Int32]()
		for member in path.reversed() where cycleGroups[Int(member)] == group {
			if closable.contains(cycle(of: member)) {
				kept.append(member)
				closable.formUnion(closableCycles[Int(member)])
			} else if graph.nodes[Int(member)].key.isFill {
				kept.append(member)
			}
		}
		return kept.reversed()
	}
}
