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

/// What the tree of each declaration the mock roots of a module reach leaves to `mock()`, as rows folded once for the
/// module, and the walks that list it for one root in the order the root's tree first meets it.
///
/// A walk for a root is bounded by what it lists (`MockParameterLists`), which `mock()` declares, never by the root's tree.
struct MockParameterReach {
	/// A type that instantiates a value nothing fulfills.
	struct Creation: Sendable {
		let property: Int32
		let creatingType: TypeDescription
	}

	/// What a state adds to a list.
	enum Item: Sendable {
		/// A value a type instantiates and nothing fulfills.
		case creation(Creation)
		/// A value a type instantiates only if available and nothing fulfills, outside every `@Sendable` function.
		case unavailable(Int32)
		/// A call of another module's public mock that fills or passes up builders, by its state.
		case call(Int32)
	}

	init(graph: OrderedGraph<TypeFactsDeclaration>, children: [MockParameterFacts.Children]) {
		let nodeCount = graph.nodes.count
		var propertyIDs = TypeFactsInterner<Property>()
		var labelIDs = TypeFactsInterner<String>()
		var dependencyByProperty = [Dependency]()

		// A build that enters a loop holding a `Sendable` wrapper builds the member it enters by in a `@Sendable` function,
		// and so every member: some way round from it passes the wrapper and closes, inside the wrapper's function, on it or
		// on a member met before, whose function that makes `@Sendable`, and which reaches the member entered by in turn.
		// A loop that closes only through what a call's fill builds is none of these: a fill's tree is a function of its own.
		let builtGraph = OrderedGraph<Int32>(roots: (0..<Int32(nodeCount)).map(\.self)) { node in children[Int(node)].built.map { Int32($0.node) } }
		var componentByNode = [Int32](repeating: 0, count: nodeCount)
		for (position, node) in builtGraph.nodes.enumerated() {
			componentByNode[Int(node)] = builtGraph.componentByNode[position]
		}
		var holdsSendableEdge = [Bool](repeating: false, count: builtGraph.componentCount)
		for node in 0..<nodeCount {
			for child in children[node].built where child.property.propertyType.isSendable && componentByNode[child.node] == componentByNode[node] {
				holdsSendableEdge[Int(componentByNode[node])] = true
			}
		}
		let isBuiltInside = (0..<nodeCount).map { holdsSendableEdge[Int(componentByNode[$0])] }
		func state(of child: (node: Int, property: Property), beneathInside isInside: Bool) -> Int32 {
			Int32(2 * child.node + (isInside || child.property.propertyType.isSendable || isBuiltInside[child.node] ? 1 : 0))
		}

		var uncovered = [[(property: Int32, label: String)]]()
		var declaredLabels = [Set<MockParameterHiding.Label>]()
		for node in 0..<nodeCount {
			let declaration = graph.nodes[node]
			guard declaration.key.leaf == .none, declaration.property != nil else {
				uncovered.append([])
				declaredLabels.append([])
				continue
			}
			var ownUncovered = [(property: Int32, label: String)]()
			var labels = Set<MockParameterHiding.Label>()
			// A type that takes an override of `mock()` itself declares its label for a parameter beneath it, and not for
			// another override: both read the one override there.
			let labelsOfOverrides = Set(children[node].unavailable.map(\.label))
			for dependency in declaration.scope.instantiable.dependencies {
				if dependency.source.isInstantiated, !children[node].labels.contains(dependency.property.label) {
					let id = propertyIDs.id(of: dependency.property)
					if Int(id) == dependencyByProperty.count {
						dependencyByProperty.append(dependency)
					}
					ownUncovered.append((id, dependency.property.label))
				} else {
					let label = dependency.property.label
					labels.insert(MockParameterHiding.label(labelIDs.id(of: label), isOfOverride: false))
					if !labelsOfOverrides.contains(label) {
						labels.insert(MockParameterHiding.label(labelIDs.id(of: label), isOfOverride: true))
					}
				}
			}
			uncovered.append(ownUncovered)
			declaredLabels.append(labels)
		}

		// Each item once: a value's ID, and above it one more than the ID of the type that instantiates it, or zero for a value
		// instantiated only if available. A call has the state it is made in, below zero.
		var itemKeys = TypeFactsInterner<Int64>()
		var items = [Item]()
		var typeIDs = TypeFactsInterner<TypeDescription>()
		func id(of item: Item) -> Int32 {
			let key = switch item {
			case let .creation(creation):
				(Int64(typeIDs.id(of: creation.creatingType)) + 1) << 32 | Int64(creation.property)
			case let .unavailable(property):
				Int64(property)
			case let .call(state):
				-1 - Int64(state)
			}
			let (id, isNew) = itemKeys.insertingID(of: key)
			if isNew {
				items.append(item)
			}
			return id
		}
		var ownItems = [[Int32]](repeating: [], count: 2 * nodeCount)
		var ownInside = [[Int32]](repeating: [], count: 2 * nodeCount)
		for node in 0..<nodeCount where graph.nodes[node].key.leaf == .none && graph.nodes[node].property != nil {
			let scope = graph.nodes[node].scope
			let type = scope.instantiable.concreteInstantiable
			for isInside in [false, true] {
				let state = 2 * node + (isInside ? 1 : 0)
				if !isInside {
					ownItems[state] += children[node].unavailable.map { id(of: .unavailable(propertyIDs.id(of: $0))) }
				}
				if let call = scope.publicMockCall, !scope.holeArguments.isEmpty || !call.passedUpBuilders.isEmpty {
					ownItems[state].append(id(of: .call(Int32(state))))
				}
				for dependency in uncovered[node] {
					ownItems[state].append(id(of: .creation(Creation(property: dependency.property, creatingType: type))))
					if isInside {
						ownInside[state].append(dependency.property)
					}
				}
			}
		}
		while dependencyByProperty.count < propertyIDs.values.count {
			dependencyByProperty.append(Dependency(property: propertyIDs.values[dependencyByProperty.count], source: .instantiated(fulfillingTypeDescription: nil, erasedToConcreteExistential: false)))
		}

		var targets = [[Int32]]()
		var targetsAsDeclared = [[Int32]]()
		for node in 0..<nodeCount {
			let dependencies = graph.nodes[node].scope.instantiable.dependencies
			var positionByLabel = [String: Int]()
			for (position, dependency) in dependencies.enumerated() where positionByLabel[dependency.property.label] == nil {
				positionByLabel[dependency.property.label] = position
			}
			let built = children[node].built
			let asDeclared = built.indices.sorted { (positionByLabel[built[$0].property.label] ?? Int.max, $0) < (positionByLabel[built[$1].property.label] ?? Int.max, $1) }.map { built[$0] }
			for isInside in [false, true] {
				targets.append(built.map { state(of: $0, beneathInside: isInside) })
				targetsAsDeclared.append(asDeclared.map { state(of: $0, beneathInside: isInside) })
			}
		}
		let states = MockParameterStates(targets: targets)

		// A loop is left out here only where a `Sendable` wrapper is on every way round it. In any other, 2.4.6 builds a type
		// inside a `@Sendable` function or not by the order the types declare in, and the types' bodies outside.
		let plainGraph = OrderedGraph<Int32>(roots: (0..<Int32(nodeCount)).map(\.self)) { node in
			children[Int(node)].built.filter { !$0.property.propertyType.isSendable }.map { Int32($0.node) }
		}
		var holdsPlainLoop = [Bool](repeating: false, count: builtGraph.componentCount)
		for (position, node) in plainGraph.nodes.enumerated() where plainGraph.isOnCycle(position) {
			holdsPlainLoop[Int(componentByNode[Int(node)])] = true
		}
		let isInSendableLoop = (0..<nodeCount).map { isBuiltInside[$0] && !holdsPlainLoop[Int(componentByNode[$0])] }
		self.isInSendableLoop = isInSendableLoop
		unavailableOutsideWrappers = (0..<nodeCount).contains { isBuiltInside[$0] && !isInSendableLoop[$0] } ? MockParameterStates(
			targets: children.map { $0.built.filter { !$0.property.propertyType.isSendable && !isInSendableLoop[$0.node] }.map { Int32($0.node) } },
		).folded(columnCount: propertyIDs.values.count, (0..<nodeCount).map { node in
			guard graph.nodes[node].key.leaf == .none, graph.nodes[node].property != nil else { return [] }
			return children[node].unavailable.map { propertyIDs.id(of: $0) }
		}) : nil
		let itemRows = states.folded(columnCount: items.count, ownItems)
		let propertyCount = propertyIDs.values.count
		let insideRows = states.folded(columnCount: propertyCount, ownInside)

		// The labels a name `mock()` gives apart from them can equal: a name apart joins a label and a type's name with an
		// underscore, and a builder's label ends as a builder does.
		var reservedLabels = TypeFactsInterner<String>()
		var ownReservedLabels = [[Int32]]()
		var ownReservedBuilders = [[Int32]]()
		for state in 0..<2 * nodeCount {
			let declaration = graph.nodes[state / 2]
			guard declaration.key.leaf == .none, let property = declaration.property else {
				ownReservedLabels.append([])
				ownReservedBuilders.append([])
				continue
			}
			ownReservedLabels.append(declaration.scope.instantiable.dependencies.map(\.property.label).filter(Self.canBeGenerated).map { reservedLabels.id(of: $0) })
			ownReservedBuilders.append(Self.canBeGenerated(property.label) ? [reservedLabels.id(of: property.label)] : [])
		}
		reservedLabelRows = states.folded(columnCount: reservedLabels.values.count, ownReservedLabels)
		reservedBuilderRows = states.folded(columnCount: reservedLabels.values.count, ownReservedBuilders)
		self.reservedLabels = reservedLabels.values

		// A value is hidden where it is instantiated if a declaration between the root and there declares its label. Beneath
		// a declaration on no cycle, every path to a creator beneath it is one.
		var itemProperty = [Int32](repeating: -1, count: items.count)
		var itemIsUnavailable = [Bool](repeating: false, count: items.count)
		for (index, item) in items.enumerated() {
			switch item {
			case let .creation(creation):
				itemProperty[index] = creation.property
			case let .unavailable(property):
				itemProperty[index] = property
				itemIsUnavailable[index] = true
			case .call:
				break
			}
		}
		// The first `propertyCount` columns are the values instantiated, the next the values instantiated only if available.
		func hiddenColumn(ofItem item: Int32) -> Int32? {
			guard itemProperty[Int(item)] >= 0 else { return nil }
			return itemProperty[Int(item)] + (itemIsUnavailable[Int(item)] ? Int32(propertyCount) : 0)
		}
		var instantiated = ownItems.map { $0.compactMap(hiddenColumn(ofItem:)) }
		// In a loop that also has a way round without a `Sendable` wrapper, the types' bodies read an override wherever they
		// are built outside one, which the state inside stands for too.
		for node in 0..<nodeCount where isBuiltInside[node] && !isInSendableLoop[node] && graph.nodes[node].key.leaf == .none && graph.nodes[node].property != nil {
			instantiated[2 * node + 1] += children[node].unavailable.map { propertyIDs.id(of: $0) + Int32(propertyCount) }
		}
		hiding = MockParameterHiding(
			states: states,
			instantiated: instantiated,
			reached: states.folded(columnCount: 2 * propertyCount, instantiated),
			labelByColumn: [false, true].flatMap { isOfOverride in propertyIDs.values.map { MockParameterHiding.label(labelIDs.id(of: $0.label), isOfOverride: isOfOverride) } },
			declaredLabels: (0..<2 * nodeCount).map { declaredLabels[$0 / 2] },
		)

		self.insideRows = insideRows
		propertyValues = propertyIDs.values
		self.dependencyByProperty = dependencyByProperty
		self.isBuiltInside = isBuiltInside
		inBuildOrder = MockParameterLists(states: states, items: items, ownItems: ownItems, rows: itemRows, children: targets)
		asDeclared = MockParameterLists(states: states, items: items, ownItems: ownItems, rows: itemRows, children: targetsAsDeclared)
	}

	/// Whether a name `mock()` gives can equal `label`: a name apart joins a label and a type's name with an underscore,
	/// and a builder's label ends as a builder does.
	static func canBeGenerated(_ label: String) -> Bool {
		// safedi-source-rule: allow stringScan — once per label a declaration of the module’s facts declares, over that label.
		label.utf8.contains(UInt8(ascii: "_")) || label.contains("Builder")
	}

	/// The states of `root`'s children, in the order it builds them.
	func states(of children: [(node: Int, property: Property)]) -> [Int32] {
		children.map { Int32(2 * $0.node + ($0.property.propertyType.isSendable || isBuiltInside[$0.node] ? 1 : 0)) }
	}

	/// What the trees of `states` leave to `mock()`, in the order a walk of them first meets it.
	func items(from states: [Int32], asDeclared: Bool = false) -> [Item] {
		(asDeclared ? self.asDeclared : inBuildOrder).items(from: states)
	}

	/// Each value the trees of `states` hold that some type built inside a `@Sendable` function instantiates.
	func instantiatedInsideSendableFunctions(from states: [Int32]) -> Set<Int32> {
		insideRows.union(of: states)
	}

	/// The values some type built inside no `Sendable` wrapper instantiates only if available and nothing fulfills, in the
	/// trees of `children`; none where no loop has both a way round with such a wrapper and one without.
	func unavailableOutsideSendableWrappers(beneath children: [(node: Int, property: Property)]) -> Set<Property> {
		guard let unavailableOutsideWrappers else { return [] }
		let outside = children.filter { !$0.property.propertyType.isSendable && !isInSendableLoop[$0.node] }.map { Int32($0.node) }
		return Set(unavailableOutsideWrappers.union(of: outside).map { propertyValues[Int($0)] })
	}

	/// Of the values the trees of `states` instantiate, those a declaration above hides where they are, and of those they
	/// instantiate only if available, the same.
	func hidden(from states: [Int32]) -> (instantiated: Set<Int32>, unavailable: Set<Int32>) {
		var instantiated = Set<Int32>()
		var unavailable = Set<Int32>()
		let propertyCount = Int32(propertyValues.count)
		for column in hiding.hidden(from: states) {
			if column < propertyCount {
				instantiated.insert(column)
			} else {
				unavailable.insert(column - propertyCount)
			}
		}
		return (instantiated, unavailable)
	}

	/// The names the trees of `states` bind that a name `mock()` gives can equal: those their types declare, and those
	/// their builder functions are named for.
	func reservedNames(from states: [Int32]) -> (declared: Set<String>, builderFunctions: Set<String>) {
		(
			Set(reservedLabelRows.union(of: states).map { reservedLabels[Int($0)] }),
			Set(reservedBuilderRows.union(of: states).map { ScopeGenerator.functionName(toBuildPropertyNamed: reservedLabels[Int($0)]) }),
		)
	}

	/// Each value `mock()` may take, by the ID items name it by.
	let propertyValues: [Property]
	/// The dependency that instantiates each.
	let dependencyByProperty: [Dependency]
	private let insideRows: MockParameterStates.Rows
	private let hiding: MockParameterHiding
	private let reservedLabels: [String]
	private let reservedLabelRows: MockParameterStates.Rows
	private let reservedBuilderRows: MockParameterStates.Rows
	private let isBuiltInside: [Bool]
	private let isInSendableLoop: [Bool]
	private let unavailableOutsideWrappers: MockParameterStates.Rows?
	private let inBuildOrder: MockParameterLists<Item>
	private let asDeclared: MockParameterLists<Item>
}
