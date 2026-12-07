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

/// What promotion decides of one mock root before any check of it runs (sections A and B of `promoteMockRootScope`): the
/// dependencies it promotes, in order, with their spellings, and what its tree receives. Computed from the rows of one
/// frozen map (`PromotionRows`) by `DependencyTreeGenerator.promoteMockRoot(_:rootRecord:rows:)`, which reads the root's own row,
/// the rows of what it promotes and their facts, folded once for the map (`PromotionRecordFacts`).
///
/// Generation reads it: the mock root's children, their spellings and their order are the plan's, and the checks of the
/// root take their inputs from it. A test compares it with the Scope path's promotion, which runs only there
/// (`MockRootPromotionObservation.comparesRecords`).
struct MockRootPromotionPlan: Sendable {
	/// A dependency the mock root promotes: built at the mock root, beside its own children.
	struct PromotedChild: Sendable {
		/// The property as the mock spells it (`ScopeGenerator.MockedTypeSpellings`).
		let property: Property
		/// The record the mock builds it from.
		let record: ScopeRecord
		/// The position of `record` in the map's table, which the mock root's frozen record names it by.
		let id: ScopeID
		/// Whether the property's type is erased from the record's concrete type.
		let erasedToConcreteExistential: Bool
	}

	/// The mocked type.
	let instantiable: Instantiable
	/// The record of the mocked type's scope.
	let rootRecord: ScopeRecord
	/// The property of each of the mock root's own children, in order, as the mock builds it: an instantiated property
	/// the tree receives a `LazilyInstantiated` of is built as that wrapper.
	let ownChildProperties: [Property]
	/// The promoted children, in the order the mock's tree first receives them.
	let promoted: [PromotedChild]
	/// Every property the mock's tree and its promoted trees receive, each in its receivers' most explicit spelling.
	let allReceived: Set<Property>
	/// Those of `allReceived` every receiver receives only if available.
	let allOnlyIfAvailable: Set<Property>
	/// Those of `allReceived` some receiver requires.
	let allRequired: Set<Property>
	/// What the calls of other modules' public mocks in the tree pass that nothing else in it receives.
	let surfacedByPublicMockCalls: Set<Property>
	/// The record the mock builds for each required property it can build, whose trees the order walks.
	let recordsBuiltForRequiredProperties: [Property: ScopeRecord]

	/// Each child the mock root builds, as it builds it, with the record that builds it, in order: the mocked type's own
	/// instantiated children, each as `ownChildProperties` spells it, then the promoted children.
	func rootChildren(rows: some PromotionRows) -> [(property: Property, record: ScopeRecord)] {
		var builtProperties = [Property]()
		for (propertyToGenerate, builtProperty) in zip(rootRecord.propertiesToGenerate, ownChildProperties) {
			switch propertyToGenerate {
			case .instantiated:
				builtProperties.append(builtProperty)
			case .hole, .aliased:
				break
			}
		}
		var children = [(property: Property, record: ScopeRecord)]()
		for (builtProperty, child) in zip(builtProperties, rows.instantiatedChildren(of: rootRecord)) {
			children.append((builtProperty, child.record))
		}
		for promotedChild in promoted {
			children.append((promotedChild.property, promotedChild.record))
		}
		return children
	}

	/// The properties of `label` the mock root declares for the children it builds, as cycle validation sees them, in the
	/// order it declares them (`DependencyTreeGenerator.declarations(of:by:generating:)`): what the mocked type creates,
	/// then each property it builds besides, its own children as `ownChildProperties` spells them, then the promoted ones.
	func rootDeclarations(of label: String) -> [Property] {
		var generatedProperties = ownChildProperties
		for promotedChild in promoted {
			generatedProperties.append(promotedChild.property)
		}
		return DependencyTreeGenerator.declarations(of: label, by: instantiable, generating: generatedProperties)
	}
}

extension DependencyTreeGenerator {
	/// The promotion plan of the mock root of `instantiable`, whose scope's record is `rootRecord`, from `rows`: what
	/// promotion decides before the root's first check, computed from records.
	static func promoteMockRoot(_ instantiable: Instantiable, rootRecord: ScopeRecord, rows: some PromotionRows) -> MockRootPromotionPlan {
		// Section A: what the mock root's tree, and the trees of the dependencies it promotes, receive.
		let initialReceivedProperties = rows.receivedProperties(of: rootRecord)
		var passedByPublicMockCalls = initialReceivedProperties.passedByPublicMockCalls
		var builtWhenNilByPublicMockCalls = initialReceivedProperties.builtWhenNilByPublicMockCalls
		let mockRootDeclarations = rows.declarations(of: rootRecord)
		var allReceived = initialReceivedProperties.received
		var allOnlyIfAvailable = initialReceivedProperties.onlyIfAvailable
		var allRequired = initialReceivedProperties.received.subtracting(initialReceivedProperties.onlyIfAvailable)
		var visitedRecords = Set<ObjectIdentifier>()
		var worklist = Array(allRequired)

		let forwardedProperties = instantiable.forwardedReceivableProperties
		func isForwarded(_ property: Property) -> Bool {
			forwardedProperties.contains(property) || forwardedProperties.contains(property.asUnwrappedProperty)
		}
		var mockedTypeAliasProperties = Set<Property>()
		for case let .aliased(aliasProperty, _, _, _, _) in rows.propertiesToGenerate(of: rootRecord) {
			mockedTypeAliasProperties.insert(aliasProperty)
		}
		func isProvidedByMockedTypeAlias(_ property: Property) -> Bool {
			!mockedTypeAliasProperties.isEmpty
				&& ScopeGenerator.provides(property, declaredProperties: mockedTypeAliasProperties, forwardedProperties: [])
		}
		func recordToPromote(for receivedProperty: Property) -> (record: ScopeRecord, id: ScopeID, erasedToConcreteExistential: Bool)? {
			let recordOfReceivedProperty: (record: ScopeRecord, id: ScopeID, erasedToConcreteExistential: Bool)? = if let received = rows.record(forType: receivedProperty.typeDescription.asInstantiatedType) {
				(received.record, received.id, false)
			} else if let concreteType = rows.concreteTypeErased(to: receivedProperty), let received = rows.record(forType: concreteType) {
				(received.record, received.id, true)
			} else {
				nil
			}
			guard let recordOfReceivedProperty, rows.mockCanBuild(receivedProperty, from: recordOfReceivedProperty.record) else { return nil }
			return recordOfReceivedProperty
		}

		var recordsBuiltForRequiredProperties = [Property: ScopeRecord]()
		repeat {
			while let property = worklist.popLast() {
				guard !isForwarded(property),
				      !isProvidedByMockedTypeAlias(property),
				      let promotedRecord = recordToPromote(for: property)?.record
				else { continue }
				recordsBuiltForRequiredProperties[property] = promotedRecord
				guard visitedRecords.insert(ObjectIdentifier(promotedRecord)).inserted else { continue }
				let recordReceivedProperties = rows.receivedProperties(of: promotedRecord)
				allReceived.formUnionKeepingMostExplicitSpelling(recordReceivedProperties.received)
				allOnlyIfAvailable.formUnion(recordReceivedProperties.onlyIfAvailable)
				for newProperty in recordReceivedProperties.received.subtracting(recordReceivedProperties.onlyIfAvailable) where allRequired.insert(newProperty).inserted {
					worklist.append(newProperty)
				}
				passedByPublicMockCalls.formUnion(recordReceivedProperties.passedByPublicMockCalls.filter { !mockRootDeclarations.providesWhatPublicMockCallPasses($0) })
				builtWhenNilByPublicMockCalls.formUnion(recordReceivedProperties.builtWhenNilByPublicMockCalls.filter { !mockRootDeclarations.providesWhatPublicMockCallBuildsWhenNil($0) })
			}
			for property in builtWhenNilByPublicMockCalls.sorted() where !allRequired.contains(property) {
				guard !isForwarded(property),
				      let promotedRecord = recordToPromote(for: property)?.record,
				      rows.constructsAccessibly(promotedRecord, builtAs: property)
				else { continue }
				allReceived.insertKeepingMostExplicitSpelling(property)
				allRequired.insert(property)
				worklist.append(property)
			}
		} while !worklist.isEmpty
		let surfacedByPublicMockCalls = passedByPublicMockCalls.subtracting(allReceived).subtracting(allReceived.compactMap(\.asLazilyInstantiatedInstanceProperty))
		allReceived.formUnion(surfacedByPublicMockCalls)
		allOnlyIfAvailable.formUnion(surfacedByPublicMockCalls)
		allOnlyIfAvailable.subtract(allRequired)

		// Section B: the mock root's own children as it builds them, and the dependencies it promotes beside them.
		let lazilyInstantiatedPropertiesReceived = allReceived.lazy
			.map(\.asUnwrappedProperty)
			.filter { $0.typeDescription.lazilyInstantiatedInstanceType != nil }
		var ownChildProperties = [Property]()
		var instancePropertiesOfLazilyInstantiatedProperties = Set<Property>()
		for propertyToGenerate in rows.propertiesToGenerate(of: rootRecord) {
			let instanceProperty: Property?
			switch propertyToGenerate {
			case let .instantiated(property, _, _, _):
				let builtProperty = lazilyInstantiatedPropertiesReceived
					.filter { $0.asLazilyInstantiatedInstanceProperty == property }
					.min { $0.precedesInMockOrder($1) } ?? property
				ownChildProperties.append(builtProperty)
				instanceProperty = builtProperty.asLazilyInstantiatedInstanceProperty
			case let .hole(property, _):
				ownChildProperties.append(property)
				instanceProperty = property.asLazilyInstantiatedInstanceProperty
			case let .aliased(property, _, _, _, _):
				ownChildProperties.append(property)
				instanceProperty = property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
			}
			if let instanceProperty {
				instancePropertiesOfLazilyInstantiatedProperties.insert(instanceProperty)
			}
		}

		var requiredWrappersByInstanceProperty = [Property: Set<Property>]()
		for requiredProperty in allRequired where !requiredProperty.typeDescription.isOptional {
			guard let instanceProperty = requiredProperty.asLazilyInstantiatedInstanceProperty else { continue }
			requiredWrappersByInstanceProperty[instanceProperty, default: []].insert(requiredProperty)
		}
		var lazilyInstantiatedPropertiesToPromote = Set<Property>()
		for receivedProperty in allReceived {
			guard let instanceProperty = receivedProperty.asLazilyInstantiatedInstanceProperty else { continue }
			let lazilyInstantiatedProperty = receivedProperty.asUnwrappedProperty
			let optionalInstanceProperty = Property(label: instanceProperty.label, typeDescription: .optional(instanceProperty.typeDescription))
			let otherKindIsRequired = requiredWrappersByInstanceProperty[instanceProperty]?.contains { $0 != lazilyInstantiatedProperty } == true
			guard allRequired.contains(lazilyInstantiatedProperty)
				|| (!otherKindIsRequired && allRequired.contains(instanceProperty) && !isForwarded(instanceProperty))
				|| (!otherKindIsRequired && allRequired.contains(optionalInstanceProperty) && !isForwarded(optionalInstanceProperty)),
				recordToPromote(for: lazilyInstantiatedProperty) != nil
			else { continue }
			lazilyInstantiatedPropertiesToPromote.insert(lazilyInstantiatedProperty)
			instancePropertiesOfLazilyInstantiatedProperties.insert(instanceProperty)
		}

		let propertiesToPromote = allReceived.union(lazilyInstantiatedPropertiesToPromote).filter { receivedProperty in
			(lazilyInstantiatedPropertiesToPromote.contains(receivedProperty) || !allOnlyIfAvailable.contains(receivedProperty))
				&& !isForwarded(receivedProperty)
				&& !isProvidedByMockedTypeAlias(receivedProperty)
				&& !instancePropertiesOfLazilyInstantiatedProperties.contains(receivedProperty.asUnwrappedProperty)
		}
		let mockedTypeSpellings = ScopeGenerator.MockedTypeSpellings(of: instantiable, treeReceivedProperties: allReceived)
		var promoted = [MockRootPromotionPlan.PromotedChild]()
		for receivedProperty in propertiesToPromote.sorted()
			where receivedProperty.asUnwrappedProperty == receivedProperty || !propertiesToPromote.contains(receivedProperty.asUnwrappedProperty)
		{
			guard let (receivedRecord, receivedID, erasedToConcreteExistential) = recordToPromote(for: receivedProperty) else { continue }
			promoted.append(MockRootPromotionPlan.PromotedChild(
				property: mockedTypeSpellings.spelling(of: receivedProperty),
				record: receivedRecord,
				id: receivedID,
				erasedToConcreteExistential: erasedToConcreteExistential,
			))
		}
		return MockRootPromotionPlan(
			instantiable: instantiable,
			rootRecord: rootRecord,
			ownChildProperties: ownChildProperties,
			promoted: inOrderTheMockTreeFirstReceives(promoted, walkingFrom: rootRecord, recordsBuiltForRequiredProperties: recordsBuiltForRequiredProperties, rows: rows),
			allReceived: allReceived,
			allOnlyIfAvailable: allOnlyIfAvailable,
			allRequired: allRequired,
			surfacedByPublicMockCalls: surfacedByPublicMockCalls,
			recordsBuiltForRequiredProperties: recordsBuiltForRequiredProperties,
		)
	}

	/// `promoted` in the order the mock's tree first receives them, as `inOrderTheMockTreeFirstReceives(_:walkingFrom:scopesBuiltForRequiredProperties:)`
	/// orders the Scope path's promoted children: that walk visits the root's tree, then the tree of the record built for
	/// each required property its walks meet, in the order met, and last the tree of each fill they meet, skipping a record
	/// a walk already visited. Each walk's properties and fills are the list the rows folded of the record it starts from
	/// (`PromotionRows.treeOrder(of:)`): a record a walk would skip was visited by an earlier walk, with every
	/// record it reaches, so what its list repeats was met before and changes no order. So the order reads the lists of
	/// the root and of the records it builds, never their trees.
	private static func inOrderTheMockTreeFirstReceives(
		_ promoted: [MockRootPromotionPlan.PromotedChild],
		walkingFrom rootRecord: ScopeRecord,
		recordsBuiltForRequiredProperties: [Property: ScopeRecord],
		rows: some PromotionRows,
	) -> [MockRootPromotionPlan.PromotedChild] {
		var promotedChildIndexByReceivedProperty = [Property: Int]()
		for (index, promotedChild) in promoted.enumerated() {
			promotedChildIndexByReceivedProperty[promotedChild.property.asUnwrappedProperty] = index
			if let instanceProperty = promotedChild.property.asLazilyInstantiatedInstanceProperty {
				promotedChildIndexByReceivedProperty[instanceProperty.asUnwrappedProperty] = index
			}
		}
		var orderedIndices = [Int]()
		var orderedIndexSet = Set<Int>()
		var walkedRecords = Set<ObjectIdentifier>()
		var receivedProperties = [Property]()
		var fillRecords = [ScopeRecord]()
		var readCount = 0
		defer { GenerationWork.record(readCount, by: .orderingPromotedChildren) }
		func walk(_ record: ScopeRecord) {
			guard orderedIndices.count < promoted.count, walkedRecords.insert(ObjectIdentifier(record)).inserted else { return }
			let order = rows.treeOrder(of: record)
			let receives = order.receives
			let fills = order.fills
			readCount += receives.count + fills.count + order.walked
			for receivedProperty in receives {
				receivedProperties.append(receivedProperty)
				if let index = promotedChildIndexByReceivedProperty[receivedProperty.asUnwrappedProperty], orderedIndexSet.insert(index).inserted {
					orderedIndices.append(index)
				}
			}
			fillRecords.append(contentsOf: fills)
		}
		walk(rootRecord)
		var receivedPropertyIndex = 0
		var fillRecordIndex = 0
		while orderedIndices.count < promoted.count,
		      receivedPropertyIndex < receivedProperties.count || fillRecordIndex < fillRecords.count
		{
			if receivedPropertyIndex < receivedProperties.count {
				if let builtRecord = recordsBuiltForRequiredProperties[receivedProperties[receivedPropertyIndex]] {
					walk(builtRecord)
				}
				receivedPropertyIndex += 1
			} else {
				walk(fillRecords[fillRecordIndex])
				fillRecordIndex += 1
			}
		}
		return orderedIndices.map { promoted[$0] }
	}
}
