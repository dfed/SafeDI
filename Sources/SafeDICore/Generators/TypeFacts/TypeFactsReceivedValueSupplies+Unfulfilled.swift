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

extension TypeFactsReceivedValueSupplies {
	/// The value each receive of a label `unfulfilledReceives` receive is handed, in a tree built around them, as the walk
	/// of the tree's scopes finds it (`ScopeGenerator.receivedValueSupplies(ofTreeRootedAt:unfulfilledReceives:)`), and
	/// whether every one is judged.
	///
	/// Where nothing provides one of them, it is handed nothing, and an absent declaration of its property is in scope
	/// beneath it, after every declaration of its label; and validation finds it unfulfillable exactly where its property
	/// is not receivable: declared, or received and handed something, above it. Both differ from path to path, so each
	/// label is walked over states: a declaration of the graph beneath the members of its cycle group the path builds
	/// above it (`TypeFactsCycleFunctionParameters.Place`), with what the path leaves in scope of the label (`LabelState`)
	/// and the builder functions above it that take the label as a parameter a lazy cycle needs, each state once. The
	/// states differ only where the label's declarations above differ, as the fold's edges do, or where its receives
	/// nothing provides do, so the walk is linear in the edges times the states, never in the paths.
	///
	/// A parameter of a builder function a lazy cycle closes on hands a receive what each call of the function passes. A
	/// tree in which such a parameter is read by a receive nothing provides, or beside an absent declaration, or in which
	/// a call of the function passes an absent declaration, is not judged, as the walk judges none of it.
	static func unfulfilledReceiveSupplies(
		of unfulfilledReceives: ScopeGenerator.UnfulfilledReceives,
		in facts: TypeFactsGraph,
		bindings: Bindings,
		work: inout Int,
	) -> (supplies: [ReceivedValueSupply], isJudged: Bool) {
		let nodes = facts.graph.nodes
		// The properties validation judges receivable, of each label: those a receive nothing provides requires.
		var judgedPropertiesByLabel = [String: Set<Property>]()
		for node in nodes where node.key.leaf == .none {
			for dependency in node.scope.instantiable.dependencies where unfulfilledReceives.contains(dependency) {
				let property = dependency.source.fulfillingProperty ?? dependency.property
				judgedPropertiesByLabel[property.label, default: []].insert(property)
			}
		}
		let cycleParameters = facts.cycleFacts.map { facts.variantCycleParameters(of: facts.cycleFunctionParameters(in: $0)) }
		var supplies = [ReceivedValueSupply]()
		var isJudged = true
		for label in unfulfilledReceives.labels.sorted() {
			var walk = UnfulfilledLabelWalk(
				label: label,
				labelID: facts.labelIDs.first { facts.labelTexts[Int($0)] == label } ?? -1,
				judgedProperties: judgedPropertiesByLabel[label, default: []],
				unfulfilledReceives: unfulfilledReceives,
				facts: facts,
				bindings: bindings,
				cycleParameters: cycleParameters,
			)
			walk.run()
			work += walk.work
			supplies.append(contentsOf: walk.supplies)
			isJudged = isJudged && walk.isJudged
		}
		return (supplies, isJudged)
	}
}

/// The walk of one label's states (`TypeFactsReceivedValueSupplies.unfulfilledReceiveSupplies`).
private struct UnfulfilledLabelWalk {
	/// The absent declaration of a receive nothing provides, which its type's scopes see.
	struct Absent: Hashable {
		let declaringType: TypeDescription
		let property: Property

		/// As every declaration that provides a lazily instantiated property does, the absent one provides its instance.
		var instanceProperty: Property? {
			property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
		}

		func provides(_ unwrappedProperty: Property) -> Bool {
			property.asUnwrappedProperty == unwrappedProperty || instanceProperty?.asUnwrappedProperty == unwrappedProperty
		}

		func declares(_ property: Property) -> Bool {
			self.property == property || instanceProperty == property
		}
	}

	/// The nearest declaration of the label above a scope.
	enum Nearest: Hashable {
		/// None: no scope above declares the label.
		case none
		/// The declarations of the label that the source of `edge` makes, the edge that builds the scope beneath it on the
		/// path.
		case bindings(edge: Int32)
		/// The parameter of the label that the builder function `function`, a state of the walk, takes.
		case parameter(function: Int32, property: Property)
	}

	/// What a path leaves in scope of the label where a scope's type is constructed.
	struct LabelState: Hashable {
		var nearest: Nearest
		/// The absent declarations of the label beneath `nearest`, shallowest first.
		var absents: [Absent]
		/// Of the properties `judgedProperties` holds, those receivable here.
		var receivable: Set<Property>
	}

	/// A declaration built beneath the members of its group `membersAbove`, with `state` and the functions above it that
	/// take the label as a parameter, by the declaration each builds.
	struct Visit: Hashable {
		let declaration: Int32
		let membersAbove: [Int32]
		let state: LabelState
		let functions: [Int32: Int32]
	}

	/// The declaration a receive reads.
	enum Provider {
		case none
		case binding(TypeFactsReceivedValueSupplies.Bindings.Binding, edge: Int32)
		case parameter(function: Int32)
		case absent(Absent)
	}

	/// What a receive is handed, as `judge` finds it.
	enum Outcome {
		/// A declaration's value, an absent one's included.
		case handedValue
		/// `nil`, which generation passes it.
		case passedNil
		/// Nothing: nothing provides it.
		case unfulfilled
	}

	/// A receive that reads a parameter of the builder function `function`, judged at the function's calls.
	struct ParameterRead {
		let function: Int32
		let property: Property
		let receivingType: TypeDescription
		let labelText: String
	}

	init(label: String, labelID: Int32, judgedProperties: Set<Property>, unfulfilledReceives: ScopeGenerator.UnfulfilledReceives, facts: TypeFactsGraph, bindings: TypeFactsReceivedValueSupplies.Bindings, cycleParameters: TypeFactsVariantCycleParameters?) {
		self.label = label
		self.labelID = labelID
		self.judgedProperties = judgedProperties
		self.unfulfilledReceives = unfulfilledReceives
		self.facts = facts
		self.bindings = bindings
		self.cycleParameters = cycleParameters
	}

	let label: String
	let labelID: Int32
	let judgedProperties: Set<Property>
	let unfulfilledReceives: ScopeGenerator.UnfulfilledReceives
	let facts: TypeFactsGraph
	let bindings: TypeFactsReceivedValueSupplies.Bindings
	let cycleParameters: TypeFactsVariantCycleParameters?

	private(set) var supplies = [ReceivedValueSupply]()
	private(set) var isJudged = true
	private(set) var work = 0
	private var visitIDs = [Visit: Int32]()
	private var parameterReads = [ParameterRead]()
	/// What each call of each function that takes the label passes, each once, in the order the walk meets them.
	private var callsByFunction = [Int32: [LabelState]]()
	private var seenCalls = Set<Call>()

	/// A call of `function` that passes the label's declarations in `state`.
	private struct Call: Hashable {
		let function: Int32
		let state: LabelState
	}

	/// The declaration of the label `state` leaves in scope that a receive of `property` reads: the first that provides
	/// any form of it, or, with `exactly`, first the first that declares it.
	func provider(in state: LabelState, reading property: Property, exactly: Bool) -> Provider {
		let unwrappedProperty = property.asUnwrappedProperty
		if exactly {
			switch state.nearest {
			case .none:
				break
			case let .bindings(edge):
				if let binding = bindings.first(ofLabel: labelID, boundBy: edge, where: { $0.declares(property) }) {
					return .binding(binding, edge: edge)
				}
			case let .parameter(function, parameterProperty):
				if parameterProperty == property || parameterProperty.asLazilyInstantiatedInstancePropertyOfDeclaredBinding == property {
					return .parameter(function: function)
				}
			}
			if let absent = state.absents.first(where: { $0.declares(property) }) {
				return .absent(absent)
			}
		}
		switch state.nearest {
		case .none:
			break
		case let .bindings(edge):
			if let binding = bindings.first(ofLabel: labelID, boundBy: edge, where: { $0.provides(unwrappedProperty) }) {
				return .binding(binding, edge: edge)
			}
		case let .parameter(function, parameterProperty):
			if parameterProperty.asUnwrappedProperty == unwrappedProperty || parameterProperty.asLazilyInstantiatedInstancePropertyOfDeclaredBinding?.asUnwrappedProperty == unwrappedProperty {
				return .parameter(function: function)
			}
		}
		if let absent = state.absents.first(where: { $0.provides(unwrappedProperty) }) {
			return .absent(absent)
		}
		return .none
	}

	/// Records what `receivingType`'s receive of `property` under `labelText`, which reads `state`, is handed.
	mutating func judge(receiving property: Property, isRequired: Bool, isReportedUnfulfilled: Bool, receivingType: TypeDescription, labelText: String, in state: LabelState) -> Outcome {
		work += 1
		func record(_ value: ReceivedValueSupply.Value) {
			supplies.append(ReceivedValueSupply(receivingType: receivingType, label: labelText, value: value))
		}
		// Beneath a receive nothing provides, a required receive reads the declaration of exactly the property it requires,
		// the absent one included, as validation judges it.
		let provider = provider(in: state, reading: property, exactly: isRequired && !state.absents.isEmpty)
		if case .parameter = provider, isReportedUnfulfilled || !state.absents.isEmpty {
			isJudged = false
			return .unfulfilled
		}
		guard !isReportedUnfulfilled || state.receivable.contains(property) else {
			record(.unfulfilled(nil))
			return .unfulfilled
		}
		switch provider {
		case .none:
			record(.passedNil(.noProvidingDeclaration))
			return .passedNil
		case let .binding(binding, edge):
			let value = bindings.value(of: binding, handedBy: edge)
			record(value)
			if case .passedNil = value {
				return .passedNil
			} else {
				return .handedValue
			}
		case let .parameter(function):
			parameterReads.append(ParameterRead(function: function, property: property, receivingType: receivingType, labelText: labelText))
			return .handedValue
		case let .absent(absent):
			record(.unfulfilled(ReceivedValueSupply.Supplier(declaringType: absent.declaringType, label: absent.property.label)))
			return .handedValue
		}
	}

	/// Records a call of `function` that passes the label's declarations in `state`; a call that passes an absent one is
	/// not judged.
	mutating func recordCall(of function: Int32, passing state: LabelState) {
		isJudged = isJudged && state.absents.isEmpty
		if seenCalls.insert(Call(function: function, state: state)).inserted {
			callsByFunction[function, default: []].append(state)
		}
	}

	/// A visit of a declaration: its state as its body sees it, the state its children are built in, and the functions
	/// their bodies are declared in.
	struct Frame {
		let declaration: Int32
		let body: LabelState
		let beneath: LabelState
		let bindsLabel: Bool
		let functions: [Int32: Int32]
		var edges: Range<Int>

		/// The state a child that `edge` builds is built in.
		func state(beneath edge: Int) -> LabelState {
			guard bindsLabel else { return beneath }
			var state = beneath
			state.nearest = .bindings(edge: Int32(edge))
			return state
		}
	}

	mutating func run() {
		let graph = facts.graph
		let nodes = graph.nodes
		var frames = [Frame]()
		// The declaration of each cycle identity on the path, and the members of each cycle group on it, outermost first.
		var declarationsOnPathByCycle = [CycleID: Int32]()
		var membersOnPathByGroup = [Int32: [Int32]]()

		/// Enters `declaration`'s visit beneath the members of its group `membersAbove`, in `incoming`, beneath the functions
		/// `functions`; returns its ID, and whether it takes the label as a parameter.
		func enter(_ declaration: Int32, membersAbove: [Int32], incoming: LabelState, functions: [Int32: Int32]) -> (id: Int32, takesLabel: Bool) {
			let visit = Visit(declaration: declaration, membersAbove: membersAbove, state: incoming, functions: functions)
			let node = nodes[Int(declaration)]
			let parameter = cycleParameters?.parameters(atPlace: TypeFactsCycleFunctionParameters.Place(declaration: declaration, componentMembersAbove: membersAbove))
				.first { $0.parameter.property.label == label }
			if let id = visitIDs[visit] {
				return (id, parameter != nil)
			}
			let id = Int32(visitIDs.count)
			visitIDs[visit] = id
			work += 1
			// The function's body reads its parameter, which hides every declaration of the label where it is called.
			var body = incoming
			var bodyFunctions = functions
			if let parameter {
				body = LabelState(nearest: .parameter(function: id, property: parameter.parameter.property), absents: [], receivable: incoming.receivable)
				bodyFunctions[declaration] = id
			}
			let receivingType = facts.typeTable[Int(facts.builtTypes[Int(declaration)])]
			var ownAbsents = [Absent]()
			var receivable = body.receivable
			for dependency in node.scope.instantiable.dependencies where dependency.source.isReceived && dependency.property.label == label {
				let outcome = judge(
					receiving: dependency.property,
					isRequired: dependency.source == .received(onlyIfAvailable: false),
					isReportedUnfulfilled: unfulfilledReceives.contains(dependency),
					receivingType: receivingType,
					labelText: label,
					in: body,
				)
				switch outcome {
				case .unfulfilled:
					ownAbsents.append(Absent(declaringType: receivingType, property: dependency.property))
					if judgedProperties.contains(dependency.property) {
						receivable.insert(dependency.property)
					}
				case .handedValue:
					if judgedProperties.contains(dependency.property) {
						receivable.insert(dependency.property)
					}
				case .passedNil:
					break
				}
			}
			// A scope that declares the label hides every declaration of it above, absent ones included; an absent declaration
			// follows every declaration of its label.
			let bindsLabel = facts.worldBindings(of: Int(declaration)).contains { $0.label == labelID }
			let beneath: LabelState
			if bindsLabel {
				receivable.formUnion(bindings.boundProperties(ofLabel: labelID, madeBy: Int(declaration)).filter(judgedProperties.contains))
				beneath = LabelState(nearest: .none, absents: ownAbsents, receivable: receivable)
			} else {
				beneath = LabelState(nearest: body.nearest, absents: body.absents + ownAbsents, receivable: receivable)
			}
			frames.append(Frame(declaration: declaration, body: body, beneath: beneath, bindsLabel: bindsLabel, functions: bodyFunctions, edges: graph.edgeIndices(from: Int(declaration))))
			declarationsOnPathByCycle[facts.cycle(of: declaration)] = declaration
			if let group = cycleParameters?.cycleGroups[Int(declaration)], group >= 0 {
				membersOnPathByGroup[group, default: []].append(declaration)
			}
			return (id, parameter != nil)
		}

		_ = enter(0, membersAbove: [], incoming: LabelState(nearest: .none, absents: [], receivable: []), functions: [:])
		while let frame = frames.last {
			guard let edge = frame.edges.first else {
				frames.removeLast()
				declarationsOnPathByCycle[facts.cycle(of: frame.declaration)] = nil
				if let group = cycleParameters?.cycleGroups[Int(frame.declaration)], group >= 0 {
					membersOnPathByGroup[group]?.removeLast()
				}
				continue
			}
			frames[frames.count - 1].edges = frame.edges.dropFirst()
			work += 1
			guard !facts.edgeFacts[edge].isFill else { continue }
			let child = graph.edgeTargets[edge]
			let node = nodes[Int(child)]
			switch node.key.leaf {
			case .alias, .hole:
				// The alias is bound in this scope's code, where its fulfilling property is read. An alias that keeps its
				// fulfilling property's label is not in scope where that property is read. A hole has no alias, and no tree
				// this walk reads holds one: `QueryGraph` builds its trees with no seam (`generatedSeamTypes` is empty).
				guard let alias = node.alias, alias.fulfillingProperty.label == label else { continue }
				let declaringScope = nodes[Int(frame.declaration)].scope.instantiable
				var state = alias.property.label == label ? frame.body : frame.state(beneath: edge)
				state.receivable = frame.body.receivable
				_ = judge(
					receiving: alias.fulfillingProperty,
					isRequired: !node.isOnlyIfAvailableAlias,
					isReportedUnfulfilled: declaringScope.dependencies.contains { unfulfilledReceives.contains($0) && $0.property == alias.property },
					receivingType: declaringScope.concreteInstantiable,
					labelText: alias.property.label,
					in: state,
				)
			case .none:
				if let closedOn = declarationsOnPathByCycle[facts.cycle(of: child)] {
					// A scope that closes a cycle constructs nothing: it calls the builder function of the declaration it repeats.
					if let function = frame.functions[closedOn] {
						recordCall(of: function, passing: frame.state(beneath: edge))
					}
				} else {
					let membersAbove = cycleParameters.map { $0.placeMembers(of: child, in: membersOnPathByGroup[$0.cycleGroups[Int(child)], default: []], in: facts) } ?? []
					let (function, takesLabel) = enter(child, membersAbove: membersAbove, incoming: frame.state(beneath: edge), functions: frame.functions)
					if takesLabel {
						recordCall(of: function, passing: frame.state(beneath: edge))
					}
				}
			}
		}

		// Each read of a parameter is handed what each call of its function passes, or, where a call passes a parameter of an
		// enclosing function, what that function's calls pass in turn.
		for read in parameterReads {
			var judgedFunctions: Set = [read.function]
			var functionsToJudge = [read.function]
			while let function = functionsToJudge.popLast() {
				for state in callsByFunction[function, default: []] {
					work += 1
					func record(_ value: ReceivedValueSupply.Value) {
						supplies.append(ReceivedValueSupply(receivingType: read.receivingType, label: read.labelText, value: value))
					}
					switch provider(in: state, reading: read.property, exactly: false) {
					case .none:
						record(.passedNil(.noProvidingDeclaration))
					case let .binding(binding, edge):
						record(bindings.value(of: binding, handedBy: edge))
					case let .parameter(enclosingFunction):
						if judgedFunctions.insert(enclosingFunction).inserted {
							functionsToJudge.append(enclosingFunction)
						}
					case let .absent(absent):
						record(.unfulfilled(ReceivedValueSupply.Supplier(declaringType: absent.declaringType, label: absent.property.label)))
					}
				}
			}
		}
	}
}
