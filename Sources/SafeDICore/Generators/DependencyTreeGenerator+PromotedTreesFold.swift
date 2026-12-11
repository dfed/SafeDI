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
	/// A read of a label from above the reading record: the label, with the forms that answer it (`FulfillmentFold.Receive`).
	struct ReadFromAbove: Hashable, CustomStringConvertible {
		let label: String
		let acceptedProperties: Set<Property>

		var description: String {
			"\(label): \(acceptedProperties.map(\.asSource).sorted().joined(separator: ", "))"
		}
	}

	/// What the tree of each record of a mock scope map reads from above it, folded once per record for the module's mock
	/// roots: each read of the tree that some route from the record reaches with no declaration of its label between.
	///
	/// The records of a cycle read, together, what any of them reads: within a strongly connected component no declaration
	/// cuts a read, so the set is complete for every member of the component however a walk enters it, and holds more
	/// reads than an exact walk only on a cycle, which costs a walk and never misses a read. Debt row 32's `ReadsFromAbove`
	/// rows of the facts core answer the same question; `readsFromAbove(of:rows:)` is the one place that swaps to them.
	struct ReadsFromAboveFold {
		private var readsByRecord = [ObjectIdentifier: Set<ReadFromAbove>]()

		/// What the tree of `record` reads from above it, folding each record of the tree not folded yet. Each record
		/// folded counts as a step of folding promoted trees' hidden receives.
		mutating func readsFromAbove(of record: ScopeRecord, rows: some PromotionRows) -> Set<ReadFromAbove> {
			if let reads = readsByRecord[ObjectIdentifier(record)] {
				return reads
			} else {
				fold(from: record, rows: rows)
				return readsByRecord[ObjectIdentifier(record), default: []]
			}
		}

		/// Folds the records `record` reaches that are not folded yet, a component of a cycle at a time, children's
		/// components first.
		private mutating func fold(from record: ScopeRecord, rows: some PromotionRows) {
			var records = [ScopeRecord]()
			var indexByRecord = [ObjectIdentifier: Int]()
			var children = [[(record: ScopeRecord, index: Int?)]]()
			func index(of record: ScopeRecord) -> Int {
				if let index = indexByRecord[ObjectIdentifier(record)] {
					return index
				} else {
					indexByRecord[ObjectIdentifier(record)] = records.count
					records.append(record)
					children.append([])
					return records.count - 1
				}
			}
			_ = index(of: record)
			var nextIndex = 0
			while nextIndex < records.count {
				GenerationWork.record(1, by: .foldingPromotedTreesHiddenReceives)
				for child in rows.instantiatedChildren(of: records[nextIndex]) {
					let childIndex: Int? = readsByRecord[ObjectIdentifier(child.record)] == nil ? index(of: child.record) : nil
					children[nextIndex].append((record: child.record, index: childIndex))
				}
				nextIndex += 1
			}
			let componentByRecord = ScopeGenerator.stronglyConnectedComponents(of: children.map { Set($0.compactMap(\.index)) })
			var membersByComponent = [[Int]](repeating: [], count: (componentByRecord.max() ?? -1) + 1)
			for (recordIndex, component) in componentByRecord.enumerated() {
				membersByComponent[component].append(recordIndex)
			}
			// Tarjan's algorithm finishes a component after every component it reaches, so children's components come first.
			for members in membersByComponent {
				let memberSet = Set(members)
				var reads = Set<ReadFromAbove>()
				for member in members {
					let instantiable = records[member].instantiable
					let createdProperties = DependencyTreeGenerator.createdProperties(of: instantiable)
					let declaredLabels = Set(createdProperties.map(\.label))
					for receive in FulfillmentFold.receives(of: instantiable) where receive.acceptedProperties.isDisjoint(with: createdProperties) {
						reads.insert(ReadFromAbove(label: receive.property.label, acceptedProperties: receive.acceptedProperties))
					}
					for child in children[member] where !(child.index.map(memberSet.contains) ?? false) {
						// A child's read reaches the member's own declaration of its label first, which judges it.
						for read in readsByRecord[ObjectIdentifier(child.record), default: []] where !declaredLabels.contains(read.label) {
							reads.insert(read)
						}
					}
				}
				for member in members {
					readsByRecord[ObjectIdentifier(records[member])] = reads
				}
			}
		}
	}

	/// The records whose trees the validation of promoted trees passed, and what each tree reads from above, shared across
	/// a module's mock roots.
	struct PromotedTreesValidation {
		var validatedRecords = Set<ObjectIdentifier>()
		var readsFromAboveFold = ReadsFromAboveFold()
	}

	/// The name of the judgement `promotedTreesMayHideReceive(roots:rows:validatedRecords:readsFromAboveFold:)` finds may
	/// fail, as `ValidationWalkObservation.foldComparison` reports it.
	static let promotedTreeMayHideReceive = "promotedTreeMayHideReceive"

	/// What the tree of `record` reads from above it, found by walking each read of each record the tree reaches up through
	/// the records that do not declare its label, as the fold of hidden receives walks them, to `record`: the walk
	/// `ReadsFromAboveFold` is compared with.
	static func walkedReadsFromAbove(of record: ScopeRecord, rows: some PromotionRows) -> Set<ReadFromAbove> {
		var records = [record]
		var indexByRecord = [ObjectIdentifier(record): 0]
		var parentsByRecord = [[Int]]([[]])
		var nextIndex = 0
		while nextIndex < records.count {
			for child in rows.instantiatedChildren(of: records[nextIndex]) {
				let childIndex: Int
				if let index = indexByRecord[ObjectIdentifier(child.record)] {
					childIndex = index
				} else {
					childIndex = records.count
					indexByRecord[ObjectIdentifier(child.record)] = childIndex
					records.append(child.record)
					parentsByRecord.append([])
				}
				parentsByRecord[childIndex].append(nextIndex)
			}
			nextIndex += 1
		}
		var reads = Set<ReadFromAbove>()
		for (recordIndex, reachedRecord) in records.enumerated() {
			let createdProperties = Self.createdProperties(of: reachedRecord.instantiable)
			for receive in FulfillmentFold.receives(of: reachedRecord.instantiable) where receive.acceptedProperties.isDisjoint(with: createdProperties) {
				let read = ReadFromAbove(label: receive.property.label, acceptedProperties: receive.acceptedProperties)
				var visited: Set<Int> = [recordIndex]
				var pending = [recordIndex]
				while let reached = pending.popLast() {
					if reached == 0 {
						reads.insert(read)
						break
					}
					for parent in parentsByRecord[reached] where visited.insert(parent).inserted {
						// A record that declares the label is the read's nearest declaration, which judges it within the tree.
						if !Self.createdProperties(of: records[parent].instantiable).contains(where: { $0.label == read.label }) {
							pending.append(parent)
						}
					}
				}
			}
		}
		return reads
	}

	/// What a record's own type creates (`Scope.createdProperties`): every form of what it instantiates, forwards or renames.
	static func createdProperties(of instantiable: Instantiable) -> Set<Property> {
		var createdProperties = Set<Property>()
		for dependency in instantiable.dependencies {
			switch dependency.source {
			case .instantiated, .forwarded, .aliased:
				createdProperties.formUnion(dependency.receivableProperties)
			case .received:
				continue
			}
		}
		return createdProperties
	}

	/// Whether some receive in the trees of `roots`, the promoted records of a mock root not validated yet, may have a nearest
	/// declaration of its label above it that it does not accept, or some rename in them may name another type than its own
	/// type's property of its label: the only judgements the validation of those trees makes (`validatePropertiesAreFulfillable(onRootScopes:additionalMockRootScopes:…)`
	/// walks them for hidden receives alone). It errs one way, as `FulfillmentFold` does.
	///
	/// The fold stops at each record of `validatedRecords`, whose tree a validation passed: a judgement within that tree
	/// depends on the declarations from the read's nearest declaration down, which that validation saw, so only what the
	/// tree reads from above (`ReadsFromAboveFold`) is left to judge, against the declarations above it. A cycle among the
	/// records left answers "may", for the walk to judge its laps. Each record left, and each record of `validatedRecords`
	/// it reaches, counts as a step of folding promoted trees' hidden receives, so the fold grows with what the mock root adds, not with
	/// the trees it shares.
	/// - Returns: Whether some judgement may fail, and every record the fold reached that `validatedRecords` does not hold.
	///   Where a test compares them (`ValidationWalkObservation.readsFromAboveComparison`), what the fold says each record of
	///   `validatedRecords` it reaches reads from above is handed on beside what a walk of the record's tree finds.
	static func promotedTreesMayHideReceive(
		roots: [ScopeRecord],
		rows: some PromotionRows,
		validatedRecords: Set<ObjectIdentifier>,
		readsFromAboveFold: inout ReadsFromAboveFold,
	) -> (mayFail: Bool, reachedRecords: [ScopeRecord]) {
		var records = [ScopeRecord]()
		var indexByRecord = [ObjectIdentifier: Int]()
		var parentsByRecord = [[Int]]()
		var frontierReadsByRecord = [Int: Set<ReadFromAbove>]()
		var arrows = [Set<Int>]()
		func index(of record: ScopeRecord) -> Int {
			if let index = indexByRecord[ObjectIdentifier(record)] {
				return index
			} else {
				indexByRecord[ObjectIdentifier(record)] = records.count
				records.append(record)
				parentsByRecord.append([])
				arrows.append([])
				return records.count - 1
			}
		}
		for root in roots {
			_ = index(of: root)
		}
		var nextIndex = 0
		while nextIndex < records.count {
			GenerationWork.record(1, by: .foldingPromotedTreesHiddenReceives)
			let record = records[nextIndex]
			if validatedRecords.contains(ObjectIdentifier(record)) {
				let reads = readsFromAboveFold.readsFromAbove(of: record, rows: rows)
				frontierReadsByRecord[nextIndex] = reads
				if let comparison = ValidationWalkObservation.readsFromAboveComparison {
					let walked = GenerationWork.$observer.withValueInItsOwnFrame(nil) { walkedReadsFromAbove(of: record, rows: rows) }
					comparison(ReadsFromAboveComparison(
						type: record.instantiable.concreteInstantiable.asSource,
						folded: reads.map(\.description).sorted(),
						walked: walked.map(\.description).sorted(),
					))
				}
			} else {
				for child in rows.instantiatedChildren(of: record) {
					let childIndex = index(of: child.record)
					parentsByRecord[childIndex].append(nextIndex)
					arrows[nextIndex].insert(childIndex)
				}
			}
			nextIndex += 1
		}
		let reachedRecords = records.filter { !validatedRecords.contains(ObjectIdentifier($0)) }
		// A rename that names another type than its own type's property of its label.
		for record in reachedRecords where !renamesContradictingOwnProperties(of: record.instantiable).isEmpty {
			return (true, reachedRecords)
		}
		// A cycle among the records left, whose laps the walk judges.
		let componentByRecord = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		var recordCountByComponent = [Int: Int]()
		for component in componentByRecord {
			recordCountByComponent[component, default: 0] += 1
		}
		for (recordIndex, children) in arrows.enumerated() where children.contains(recordIndex) || recordCountByComponent[componentByRecord[recordIndex], default: 0] > 1 {
			return (true, reachedRecords)
		}
		// The declaration each record left enters as the closest of each label for the records it builds.
		var declarationsByLabelByRecord = [Int: [String: FulfillmentForms]]()
		func declarationsByLabel(of recordIndex: Int) -> [String: FulfillmentForms] {
			if let declarationsByLabel = declarationsByLabelByRecord[recordIndex] {
				return declarationsByLabel
			} else {
				let instantiable = records[recordIndex].instantiable
				let createdProperties = Self.createdProperties(of: instantiable)
				var declarationsByLabel = [String: FulfillmentForms]()
				for dependency in instantiable.dependencies where createdProperties.contains(dependency.property) {
					declarationsByLabel[dependency.property.label] = FulfillmentForms(
						property: dependency.property,
						lazilyInstantiatedInstanceProperty: dependency.lazilyInstantiatedInstanceProperty,
					)
				}
				declarationsByLabelByRecord[recordIndex] = declarationsByLabel
				return declarationsByLabel
			}
		}
		// Each read, of a record left or from above a validated record, walked up through the records left that do not
		// declare its label, each record once per read.
		var verifiedRecordsByRead = [ReadFromAbove: Set<Int>]()
		for recordIndex in records.indices {
			var reads: Set<ReadFromAbove>
			if let frontierReads = frontierReadsByRecord[recordIndex] {
				reads = frontierReads
			} else {
				reads = []
				let instantiable = records[recordIndex].instantiable
				let createdProperties = Self.createdProperties(of: instantiable)
				for receive in FulfillmentFold.receives(of: instantiable) where receive.acceptedProperties.isDisjoint(with: createdProperties) {
					reads.insert(ReadFromAbove(label: receive.property.label, acceptedProperties: receive.acceptedProperties))
				}
			}
			for read in reads where verifiedRecordsByRead[read, default: []].insert(recordIndex).inserted {
				var pending = [recordIndex]
				while let reached = pending.popLast() {
					for parent in parentsByRecord[reached] {
						if let declaration = declarationsByLabel(of: parent)[read.label] {
							guard declaration.answers(acceptedProperties: read.acceptedProperties) else { return (true, reachedRecords) }
						} else if verifiedRecordsByRead[read, default: []].insert(parent).inserted {
							pending.append(parent)
						}
					}
				}
			}
		}
		return (false, reachedRecords)
	}
}
