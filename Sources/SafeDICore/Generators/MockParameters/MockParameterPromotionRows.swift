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

/// What the tree of each record of one frozen map receives from above it, and in which order a walk of the tree first meets
/// it, worked out once for the map as rows: what the promotion of a mock root reads of the root's record and of those it
/// promotes (`DependencyTreeGenerator.promoteMockRoot(_:rootRecord:rows:)`).
///
/// Each row is keyed by a record, never by a root, and holds a value once per way it is received and per spelling of its
/// type. So the work and the memory here grow with the map's records times the values a record's tree reads from above it,
/// and with no number of roots.
struct MockParameterReceives: Sendable {
	/// How a tree receives a value.
	private enum Way: Hashable {
		/// Some receiver requires it.
		case required
		/// A receiver takes it only if available.
		case onlyIfAvailable
		/// A call of another module's public mock passes it where the tree provides it.
		case passedByPublicMockCall
		/// The public mock a call calls builds it when passed `nil`.
		case builtWhenNilByPublicMockCall
	}

	/// A value as one receiver spells its type.
	private struct Received: Hashable {
		init(_ property: Property, _ way: Way) {
			self.property = property
			self.way = way
			spelling = property.typeDescription.asSource
		}

		let property: Property
		let way: Way
		let spelling: String
	}

	/// What a walk of a record's tree meets, in the order a mock promotes what its tree receives.
	private enum Met: Hashable, Sendable {
		case receive(Property)
		/// A fill a call of another module's public mock passes, by its record's position.
		case fill(Int32)
	}

	init(records: [ScopeRecord], table: ScopeTable) {
		var indexByRecord = [ObjectIdentifier: Int32](minimumCapacity: records.count)
		for (index, record) in records.enumerated() {
			indexByRecord[ObjectIdentifier(record)] = Int32(index)
		}
		var received = TypeFactsInterner<Received>()
		var met = TypeFactsInterner<Met>()
		var ownReceived = [[Int32]]()
		var ownMet = [[Int32]]()
		var children = [[Int32]]()
		var declarations = [DependencyTreeGenerator.ScopeDeclarations]()
		// What a call's fill reads passes only what the fill binds, not what the call's record declares, so each fill is a
		// node of its own above its tree, and the call's children stand beneath another.
		var fills = [(call: Int, record: Int32, bound: Set<Property>)]()
		for (index, record) in records.enumerated() {
			let recordDeclarations = DependencyTreeGenerator.ScopeDeclarations(record: record)
			var own = [Received]()
			var ownMetInOrder = [Met]()
			if let publicMockCall = record.publicMockCall {
				for parameter in publicMockCall.passedParameters where parameter.dependency.source == .received(onlyIfAvailable: true) {
					own.append(Received(parameter.dependency.property, .passedByPublicMockCall))
					if parameter.isBuiltWhenNil {
						own.append(Received(parameter.builtWrapper ?? parameter.dependency.property, .builtWhenNilByPublicMockCall))
					}
				}
			}
			for dependency in record.instantiable.dependencies {
				switch dependency.source {
				case let .received(isOnlyIfAvailable):
					ownMetInOrder.append(.receive(dependency.property))
					// A call passes what it receives only if available where the tree provides it, and `nil` elsewhere.
					if !isOnlyIfAvailable {
						own.append(Received(dependency.property, .required))
					} else if record.publicMockCall == nil {
						own.append(Received(dependency.property, .onlyIfAvailable))
					}
				case let .aliased(fulfillingProperty, _, isOnlyIfAvailable):
					ownMetInOrder.append(.receive(fulfillingProperty))
					let isProvidedHere = if isOnlyIfAvailable {
						recordDeclarations.providesAFormReadByOnlyIfAvailableReceive(of: fulfillingProperty)
					} else {
						recordDeclarations.propertiesToDeclare.contains(fulfillingProperty) || recordDeclarations.forwardedProperties.contains(fulfillingProperty)
					}
					if !isProvidedHere {
						own.append(Received(ValueSpellings.fulfillingProperty(fulfillingProperty, spelledAsAlias: dependency.property), isOnlyIfAvailable ? .onlyIfAvailable : .required))
					}
				case .instantiated, .forwarded:
					break
				}
			}
			var builtChildren = [Int32]()
			for case let .instantiated(_, childID, _, _) in record.propertiesToGenerate {
				if let child = indexByRecord[ObjectIdentifier(table[childID])] {
					builtChildren.append(child)
				}
			}
			if record.publicMockCall != nil {
				for case let .fill(hole, fillID, _) in record.holeArguments {
					guard let fill = indexByRecord[ObjectIdentifier(table[fillID])] else { continue }
					let bindings = ScopeGenerator.structBindings(ofFillOf: hole, passedByPublicMockCall: true, labelsSomeInnerRouteLacks: record.labelsSomeInnerRouteLacksBySite[hole.site, default: []])
					fills.append((index, fill, bindings.hiddenFromCaller))
					ownMetInOrder.append(.fill(fill))
				}
			}
			ownReceived.append(own.map { received.id(of: $0) })
			ownMet.append(ownMetInOrder.map { met.id(of: $0) })
			children.append(builtChildren)
			declarations.append(recordDeclarations)
		}

		// The columns each value a declaration provides hides, which every node looks its own declarations up in.
		var hiddenByDeclaration = [Property: [Int32]]()
		var hiddenByFill = [Property: [Int32]]()
		for (column, value) in received.values.enumerated() {
			let property = value.property
			let unwrapped = property.asUnwrappedProperty
			let hiddenBy: [Property]
			let hiddenByBound: [Property]
			switch value.way {
			case .required:
				hiddenBy = property.typeDescription.isOptional ? [property, unwrapped] : [property]
				hiddenByBound = [property, unwrapped]
			case .onlyIfAvailable:
				hiddenBy = property.formsReadByOnlyIfAvailableReceive
				hiddenByBound = [property, unwrapped]
			case .passedByPublicMockCall:
				hiddenBy = [unwrapped]
				hiddenByBound = [property, unwrapped]
			case .builtWhenNilByPublicMockCall:
				// A wrapper a called mock builds is passed by the instance it holds.
				let passed = property.asLazilyInstantiatedInstanceProperty ?? property
				hiddenBy = [passed.asUnwrappedProperty]
				hiddenByBound = [passed, passed.asUnwrappedProperty]
			}
			for declared in Set(hiddenBy) {
				hiddenByDeclaration[declared, default: []].append(Int32(column))
			}
			for bound in Set(hiddenByBound) {
				hiddenByFill[bound, default: []].append(Int32(column))
			}
		}

		// The nodes: the records; for each call with fills, its children's; and one for each fill.
		var targets = children
		var hiding = [[Int32]]()
		for recordDeclarations in declarations {
			var hidden = [Int32]()
			for declared in recordDeclarations.propertiesToDeclare.union(recordDeclarations.forwardedProperties) {
				hidden += hiddenByDeclaration[declared] ?? []
			}
			hiding.append(hidden)
		}
		for fill in fills {
			if !targets[fill.call].isEmpty, hiding[fill.call].isEmpty == false {
				let childrenNode = Int32(targets.count)
				targets.append(targets[fill.call])
				hiding.append(hiding[fill.call])
				targets[fill.call] = [childrenNode]
			}
			hiding[fill.call] = []
			targets[fill.call].append(Int32(targets.count))
			targets.append([fill.record])
			hiding.append(fill.bound.flatMap { hiddenByFill[$0] ?? [] })
		}
		let graph = OrderedGraph<Int32>(roots: (0..<Int32(targets.count)).map(\.self)) { targets[Int($0)] }
		let columnCount = received.values.count
		rows = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: targets.count, columnCount: columnCount) { node, insert in
				let index = Int(graph.nodes[node])
				if index < records.count {
					ownReceived[index].forEach(insert)
				}
			},
			hidden: BitRows(rowCount: targets.count, columnCount: columnCount) { node, insert in hiding[Int(graph.nodes[node])].forEach(insert) },
		).rowsCountedForMockParameters
		var rowByIndex = [Int32](repeating: 0, count: records.count)
		for (row, index) in graph.nodes.enumerated() where Int(index) < records.count {
			rowByIndex[Int(index)] = Int32(row)
		}
		self.rowByIndex = rowByIndex
		self.received = received.values
		self.records = records
		self.indexByRecord = indexByRecord
		let states = MockParameterStates(targets: children)
		order = MockParameterLists(states: states, items: met.values, ownItems: ownMet, rows: states.folded(columnCount: met.values.count, ownMet), children: children)
	}

	/// What the tree of `record` receives from above it, each value in its receivers' most explicit spelling.
	func receivedProperties(of record: ScopeRecord) -> DependencyTreeGenerator.ReceivedProperties {
		var all = Set<Property>()
		var onlyIfAvailable = Set<Property>()
		var required = Set<Property>()
		var passedByPublicMockCalls = Set<Property>()
		var builtWhenNilByPublicMockCalls = Set<Property>()
		if let index = indexByRecord[ObjectIdentifier(record)] {
			for column in rows.columns(inRow: Int(rowByIndex[Int(index)])) {
				let value = received[Int(column)]
				switch value.way {
				case .required:
					all.insertKeepingMostExplicitSpelling(value.property)
					required.insert(value.property)
				case .onlyIfAvailable:
					all.insertKeepingMostExplicitSpelling(value.property)
					onlyIfAvailable.insert(value.property)
				case .passedByPublicMockCall:
					passedByPublicMockCalls.insert(value.property)
				case .builtWhenNilByPublicMockCall:
					builtWhenNilByPublicMockCalls.insert(value.property)
				}
			}
		}
		return DependencyTreeGenerator.ReceivedProperties(
			received: all,
			onlyIfAvailable: onlyIfAvailable.subtracting(required),
			requiredAliasFulfillingProperties: [],
			passedByPublicMockCalls: passedByPublicMockCalls,
			builtWhenNilByPublicMockCalls: builtWhenNilByPublicMockCalls,
		)
	}

	/// The values the tree of `record` receives or renames from above, and the fills its calls of other modules' public
	/// mocks pass, each in the order a walk of the tree first meets it.
	func treeOrder(of record: ScopeRecord) -> PromotionRecordFacts.TreeOrder {
		var treeOrder = PromotionRecordFacts.TreeOrder(receives: [], fills: [])
		guard let index = indexByRecord[ObjectIdentifier(record)] else { return treeOrder }
		for item in order.items(from: [index]) {
			switch item {
			case let .receive(property):
				treeOrder.receives.append(property)
			case let .fill(fill):
				treeOrder.fills.append(records[Int(fill)])
			}
		}
		return treeOrder
	}

	private let records: [ScopeRecord]
	private let indexByRecord: [ObjectIdentifier: Int32]
	private let received: [Received]
	private let rows: BitRows
	/// The row of each record.
	private let rowByIndex: [Int32]
	private let order: MockParameterLists<Met>
}
