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

extension DependencyTreeGenerator {
	/// The records some mock root's cycle walk can reach (`recordsMockRootCycleWalksReach`), with the labels of the
	/// properties a mock root may build each of them as: its own instantiated children's, and those of the dependencies
	/// promotion may build, each counted by label alone.
	struct MockRootCycleReach {
		var reachedRecords = Set<ObjectIdentifier>()
		var rootChildLabels = [ObjectIdentifier: Set<String>]()
	}

	/// The records of `reachedRecords`, in `ScopeID` order, whose subtree holds a record at which a mock root's cycle walk
	/// (`firstCycleError`) can find an error beneath some stack: a record of a cycle of constant instantiations, or a
	/// receiver with a path up to an entry it would close a cycle on. A subtree without one holds no error beneath any
	/// stack, so the walk skips it, and a mock root none of whose children reaches one walks nothing. Found once per frozen
	/// map, over every record a mock root's walk can reach, so a record that several mock roots reach is read once.
	///
	/// The answer may name more records than hold an error, never fewer: every path the walk takes is a path of the graph
	/// read here, which ignores the entries a walk leaves out where they repeat one above.
	/// - Instantiations: the walk reports an instantiation that closes on an entry of the same property and concrete type
	///   with every property from that entry to it constant, a cycle of constant child edges through records of that type.
	///   The graph has an edge from each record to the concrete type of each child it builds of a constant property, as
	///   cycle validation sees it, and from each type to every reached record of it, since two records of one type (built
	///   for different mock information) close on one entry. Each record in a strongly connected component of more than one
	///   node, a record and its own type among them, lies on such a cycle.
	/// - Receives: a receive of a property `P` that is no builder errs where the innermost entry of `P` or its optional
	///   form above the receiver is no builder and the nearest declaration of `P`'s label above the receiver does not fulfill
	///   it: it is that entry's record's or farther, or it declares no form (`isFulfilledByNearerDeclaration`). One search
	///   per such property goes up from its receivers over the parents of each record: on each path the first declaration
	///   of the label settles it, so each record is met with one bit, whether a declaration of the label that is no form was
	///   passed; an entry of a form then errs unless it is a builder, and a mock root's child whose label is the label may
	///   be one (by label alone, which only names more).
	///
	/// Cost: each reached record, child edge and type once for instantiations; for each received property that is no
	/// builder, each record its search meets in each of the two states, with each parent edge and declaration read, counted
	/// in `GenerationWork.Step.findingMockRootCycleErrorSites`. Memory: the graph and one search's states at a time, until
	/// the records are found.
	static func recordsReachingCycleErrorSites(
		in reachedRecords: [ScopeRecord],
		table: ScopeTable,
		rootChildLabels: [ObjectIdentifier: Set<String>],
	) -> Set<ObjectIdentifier> {
		var work = 0
		let recordCount = reachedRecords.count
		var indexByRecord = [ObjectIdentifier: Int]()
		var typeIndexByType = [TypeDescription: Int]()
		var recordsOfType = [[Int]]()
		for (index, record) in reachedRecords.enumerated() {
			indexByRecord[ObjectIdentifier(record)] = index
			let type = record.instantiable.concreteInstantiable
			if let typeIndex = typeIndexByType[type] {
				recordsOfType[typeIndex].append(index)
			} else {
				typeIndexByType[type] = recordsOfType.count
				recordsOfType.append([index])
			}
		}
		// Nodes: each record by its index, then each type by `recordCount` and its index.
		var arrows = [Set<Int>](repeating: [], count: recordCount + recordsOfType.count)
		var parentEdges = [[(parent: Int, property: Property)]](repeating: [], count: recordCount)
		for (index, record) in reachedRecords.enumerated() {
			for case let .instantiated(declaredProperty, childID, _, _) in record.propertiesToGenerate {
				work += 1
				let child = table[childID]
				let property = declaredProperty.asValidatedForDependencyCycles
				// A reached record's children are reached (`recordsMockRootCycleWalksReach`), so each has an index and a type.
				if let childIndex = indexByRecord[ObjectIdentifier(child)] {
					parentEdges[childIndex].append((index, property))
				}
				if property.propertyType.isConstant, let typeIndex = typeIndexByType[child.instantiable.concreteInstantiable] {
					arrows[index].insert(recordCount + typeIndex)
				}
			}
		}
		for (typeIndex, records) in recordsOfType.enumerated() {
			work += 1
			arrows[recordCount + typeIndex] = Set(records)
		}
		let componentByNode = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		var nodeCountByComponent = [Int: Int]()
		for component in componentByNode {
			nodeCountByComponent[component, default: 0] += 1
		}
		var isSite = [Bool](repeating: false, count: recordCount)
		for index in 0..<recordCount where nodeCountByComponent[componentByNode[index], default: 0] > 1 {
			isSite[index] = true
		}

		// The receivers of each property that is no builder, as the walk checks a record's dependencies.
		var receiversByProperty = [Property: [Int]]()
		for (index, record) in reachedRecords.enumerated() {
			for dependency in record.instantiable.dependencies where !dependency.isForwarded && dependency.canCloseDependencyCycle {
				let property = (dependency.source.fulfillingProperty ?? dependency.property).asValidatedForDependencyCycles
				if closingReceive(of: dependency, declaredBy: record.instantiable) != nil, !ScopeGenerator.isBuilder(property) {
					receiversByProperty[property, default: []].append(index)
				}
			}
		}
		// A state is a record's index twice over, plus one where a declaration of the label that is no form was passed.
		var visitedSearch = [Int](repeating: -1, count: recordCount * 2)
		for (search, (property, receivers)) in receiversByProperty.enumerated() {
			let receivedForms = [property, Property(label: property.label, typeDescription: .optional(property.typeDescription))]
			let receiverSet = Set(receivers)
			var statesToVisit = [Int]()
			for receiver in receivers where visitedSearch[receiver * 2] != search {
				visitedSearch[receiver * 2] = search
				statesToVisit.append(receiver * 2)
			}
			// The states each state is reached from, and those from which an entry the walk errs on is one step up.
			var statesReachedFrom = [Int: [Int]]()
			var erringStates = [Int]()
			while let state = statesToVisit.popLast() {
				work += 1
				let index = state / 2
				let passedOtherDeclaration = state % 2 == 1
				if rootChildLabels[ObjectIdentifier(reachedRecords[index])]?.contains(property.label) == true {
					erringStates.append(state)
				}
				for (parent, entry) in parentEdges[index] {
					work += 1
					if receivedForms.contains(entry) {
						// The innermost entry of a form settles the path: a builder is passed again, anything else errs.
						if !ScopeGenerator.isBuilder(entry) {
							erringStates.append(state)
						}
					} else {
						let parentState: Int?
						if passedOtherDeclaration {
							parentState = parent * 2 + 1
						} else {
							let parentRecord = reachedRecords[parent]
							let declarations = declarations(of: property.label, by: parentRecord.instantiable, generating: parentRecord.propertiesToGenerate.map(\.property))
							// The nearest declaration settles the path: one of a form fulfills every entry above it.
							parentState = if declarations.isEmpty {
								parent * 2
							} else if declarations.contains(where: receivedForms.contains) {
								nil
							} else {
								parent * 2 + 1
							}
						}
						if let parentState {
							statesReachedFrom[parentState, default: []].append(state)
							if visitedSearch[parentState] != search {
								visitedSearch[parentState] = search
								statesToVisit.append(parentState)
							}
						}
					}
				}
			}
			// Back down from each erring state to the receivers whose searches reached it.
			var erringStatesSeen = Set(erringStates)
			while let state = erringStates.popLast() {
				work += 1
				if state % 2 == 0 {
					isSite[state / 2] = isSite[state / 2] || receiverSet.contains(state / 2)
				}
				for reachingState in statesReachedFrom[state, default: []] where erringStatesSeen.insert(reachingState).inserted {
					erringStates.append(reachingState)
				}
			}
		}

		// Each record whose subtree holds a site: the sites and every record above one.
		var recordsReachingSites = Set<ObjectIdentifier>()
		var recordsToVisit = [Int]()
		for index in 0..<recordCount where isSite[index] {
			recordsReachingSites.insert(ObjectIdentifier(reachedRecords[index]))
			recordsToVisit.append(index)
		}
		while let index = recordsToVisit.popLast() {
			for (parent, _) in parentEdges[index] where recordsReachingSites.insert(ObjectIdentifier(reachedRecords[parent])).inserted {
				work += 1
				recordsToVisit.append(parent)
			}
		}
		GenerationWork.record(work, by: .findingMockRootCycleErrorSites)
		return recordsReachingSites
	}
}
