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
extension NodeRecords {
	/// The configuration records of a mock root's world, as the walk records them (`MockLowering.Walk.configurationRecords`):
	/// in the order its tree finishes its configured nodes, one per configured node of a type that repeats no configured
	/// node around it and is beneath none that does, and one per such node beneath a node that does, which the module's
	/// choice among those reads. A variant two parents build is visited under each, as the tree builds it twice. `nil`
	/// where the world holds a node no record says the configuration of yet.
	/// - Parameter handWrittenMockDefaultParameters: The defaults of each type's hand-written mock, which a configuration's
	///   default-valued fields default to.
	func mockConfigurationRecords(
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordRootBody,
		handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]],
	) -> [MockLowering.ConfigurationRecord]? {
		mockConfigurationItems(in: world, frontier: nil, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters).map { walk in
			var records = [MockLowering.ConfigurationRecord]()
			// Without a frontier the walk finishes records alone (`MockConfigurationItem.frontier` is made at a frontier's variant).
			for case let .record(record) in walk.items {
				records.append(record)
			}
			return records
		}
	}

	/// The variants of a clean mock world's top graph where its walk takes a row's configuration records rather than
	/// descending (`mockConfigurationItems(in:frontier:handWrittenMockDefaultParameters:)`): the row each frontier variant
	/// takes, and how many places each row's subtree enters, the row's own included, which the walk's order counts.
	struct MockConfigurationFrontier: Sendable {
		/// The row each variant of the top graph takes, `nil` for a variant of the world's own (`FrontierRowRecords.rowByVariant`).
		let rowByVariant: [Int32?]
		/// The places each row's subtree enters, by row ID (`MockWorldsConfigurationRecords.enteredCountByRow`).
		let enteredCountByRow: [Int]
		/// Whether each row's node is overridden by its configuration, by row ID, as the shared graph answers it.
		let isOverriddenByConfigurationByRow: [Bool]
	}

	/// What the walk of a world's configured nodes finishes, in order: a configuration record, or, at a variant of a clean
	/// world's frontier, the row it takes there, with the pair its frame carries, the concrete type of the node that places
	/// it (`nil` beneath the root) and the walk order it is entered at.
	enum MockConfigurationItem: Sendable {
		case record(MockLowering.ConfigurationRecord)
		case frontier(row: Int32, pair: MockWorldsConfigurationRecords.Pair, parentConcreteType: String?, walkOrder: Int)
	}

	/// The walk of `mockConfigurationRecords(in:handWrittenMockDefaultParameters:)`, which, at a variant `frontier` gives a
	/// row, records the row (`MockConfigurationItem.frontier`) rather than descending, and counts the places its subtree
	/// enters in the walk's order, so the records beneath are given the order the walk gives them; with the pairs each
	/// frontier variant is reached with, in walk order. A frontier variant is never beneath a repeated ancestor nor a
	/// nested child of one, since the table shares nothing a cycle reaches, so no record's index names one.
	func mockConfigurationItems(
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordRootBody,
		frontier: MockConfigurationFrontier?,
		handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]],
	) -> (items: [MockConfigurationItem], pairsByFrontierVariant: [VariantID: [MockWorldsConfigurationRecords.Pair]])? {
		let edgesLeftOut = world.mockRootNames.edgesConfigurationsLeaveOut
		func isLeftOut(_ child: DeclarationID, beneath parentConcreteType: String?) -> Bool {
			guard !edgesLeftOut.isEmpty, let parentConcreteType else { return false }
			return edgesLeftOut.contains(ScopeGenerator.CycleEdge(parent: parentConcreteType, child: world.scope(of: child).instantiable.concreteInstantiable.asSource))
		}
		var items = [MockConfigurationItem]()
		var pairsByFrontierVariant = [VariantID: [MockWorldsConfigurationRecords.Pair]]()
		var configuredAncestorTypes = Set<String>()
		var isBeneathRepeatedAncestor = false
		var walkOrder = 0
		// The walk enters a place again only where the place's entry differs: its declaration, the pair
		// it is built with, whether a cycle edge left out lies above it, and whether it lies beneath a repeated ancestor, at
		// most sixteen entries per declaration where it entered one per path to each place. The entry leaves out the
		// configured types above the place, so a place skipped on a second path could make records its first entry did not,
		// but only beneath a type t configured above the first entry and not above the second: t's place on the first path
		// is not an ancestor of the second, so its subtree, which holds a record of each type beneath t, finishes earlier in
		// the walk's order, and no record the skipped place would make is the first of its type. A type's construction
		// beneath t is the same on both paths, since `TypeFactsGraph.construction(of:forMockGeneration:)` reads only the
		// node's own scope, its key and the property its parent's type declares, all of which t fixes. Every reader of the records takes the first record of a
		// type, or of a type and its construction, in the walk's order (`MockLowering.configurationCode`,
		// `recordsReadingConfiguration`, `configurationsBuiltTwoWays`, `configurationsBeneathRepeatedAncestors`), so the
		// code is unchanged. Beside a frontier the walk keys its places the same way, which is exact for three reasons. A
		// frontier variant is recorded before the key is read, so each path still records its row and pair, and a place
		// skipped is never above a frontier variant whose pair its first entry did not record, since the entry fixes the
		// pair the place is built with. A row's records are made by the module's walk of the rows
		// (`MockWorldsConfigurationRecords.entry(ofRow:reachedWith:handWrittenMockDefaultParameters:)`), once for every world
		// that reaches the row, which never reads this walk's entries. And the walk records a row without descending into
		// it, so no place of a row enters this walk's entries, and no place outside the rows is skipped as one a row
		// entered. A
		// row's walk order advances by every place its subtree enters (`MockWorldsConfigurationRecords.enteredCountByRow`)
		// while the walk's own advances only by the places it enters, so walk order still rises in the walk's order, which
		// is all its readers compare.
		var enteredEntries = Set<MockConfigurationEntry>()
		var stack = [MockConfigurationFrame(variant: world.rootVariant, parentConcreteType: nil, requiresSendable: false, childrenAreBuiltForActorArgument: Self.childrenAreBuiltForActorArgument(of: world.rootDeclaration, isBuiltForActorArgument: false, in: world), isReachable: true, insertedType: nil, wasBeneathRepeatedAncestor: false, recordsConfiguration: false, walkOrder: -1)]
		while let top = stack.last {
			let entries = bodyEntries[Int(top.variant)]
			if top.next < entries.count {
				stack[stack.count - 1].next += 1
				guard case let .place(child) = entries[top.next] else { continue }
				// A call of another module's public mock builds its tree in the called mock, which records its configurations.
				guard let record = mockBuiltRecord(of: child), !record.target.isPublicMockCall else { continue }
				let childDeclaration = declarationByVariant[Int(child)]
				// The type the node's declaration builds, as the walk enters it: a record's concrete type is the property's where
				// a declaration names the type that fulfills it.
				let concreteType = world.scope(of: childDeclaration).instantiable.concreteInstantiable.asSource
				let ownConcreteType = top.variant == world.rootVariant ? nil : world.scope(of: declarationByVariant[Int(top.variant)]).instantiable.concreteInstantiable.asSource
				let requiresSendable = top.requiresSendable || record.isSendable || top.childrenAreBuiltForActorArgument
				let childrenAreBuiltForActorArgument = Self.childrenAreBuiltForActorArgument(of: childDeclaration, isBuiltForActorArgument: top.childrenAreBuiltForActorArgument, in: world)
				if let frontier, let row = frontier.rowByVariant[Int(child)] {
					let pair = MockWorldsConfigurationRecords.Pair(requiresSendable: requiresSendable, childrenAreBuiltForActorArgument: childrenAreBuiltForActorArgument)
					items.append(.frontier(row: row, pair: pair, parentConcreteType: ownConcreteType, walkOrder: walkOrder))
					pairsByFrontierVariant[child, default: []].append(pair)
					walkOrder += frontier.enteredCountByRow[Int(row)]
					continue
				}
				let isReachable = top.isReachable && !isLeftOut(childDeclaration, beneath: ownConcreteType)
				let repeatsAncestor = configuredAncestorTypes.contains(concreteType)
				guard enteredEntries.insert(MockConfigurationEntry(declaration: childDeclaration, requiresSendable: requiresSendable, childrenAreBuiltForActorArgument: childrenAreBuiltForActorArgument, isReachable: isReachable, isBeneathRepeatedAncestor: isBeneathRepeatedAncestor || repeatsAncestor)).inserted else { continue }
				GenerationWork.record(1, by: .enteringMockConfigurationPlaces)
				configuredAncestorTypes.insert(concreteType)
				stack.append(MockConfigurationFrame(
					variant: child,
					parentConcreteType: ownConcreteType,
					requiresSendable: requiresSendable,
					childrenAreBuiltForActorArgument: childrenAreBuiltForActorArgument,
					isReachable: isReachable,
					insertedType: repeatsAncestor ? nil : concreteType,
					wasBeneathRepeatedAncestor: isBeneathRepeatedAncestor,
					recordsConfiguration: !repeatsAncestor && !isBeneathRepeatedAncestor,
					walkOrder: walkOrder,
				))
				walkOrder += 1
				isBeneathRepeatedAncestor = isBeneathRepeatedAncestor || repeatsAncestor
				continue
			}
			stack.removeLast()
			guard !stack.isEmpty else { break }
			if let insertedType = top.insertedType {
				configuredAncestorTypes.remove(insertedType)
			}
			isBeneathRepeatedAncestor = top.wasBeneathRepeatedAncestor
			let declaration = declarationByVariant[Int(top.variant)]
			guard Self.isOverriddenByConfiguration(declaration, in: world) else { continue }
			let instantiable = world.scope(of: declaration).instantiable
			let concreteType = instantiable.concreteInstantiable.asSource
			let recordIndex: Int?
			if top.recordsConfiguration || top.wasBeneathRepeatedAncestor && top.insertedType != nil {
				let recorded = entries.filter { entry in
					switch entry {
					case let .place(child): !isLeftOut(declarationByVariant[Int(child)], beneath: concreteType)
					case let .closer(_, building: closedOn): !isLeftOut(closedOn, beneath: concreteType)
					}
				}
				guard var configurationRecord = Self.mockConfigurationRecord(of: declaration, children: mockConfigurationChildren(of: recorded, in: world, frontier: frontier), requiresSendable: top.requiresSendable, childrenAreBuiltForActorArgument: top.childrenAreBuiltForActorArgument, in: world, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters) else { return nil }
				if top.recordsConfiguration {
					// A public mock's node records the construction its type's construction function makes, as the walk's does.
					if world.mockRootNames.publicMock != nil {
						configurationRecord.publicConstruction = Self.publicMockConstructionRecord(of: declaration, children: mockConfigurationChildren(of: recorded, in: world, frontier: frontier), requiresSendable: top.requiresSendable, childrenAreBuiltForActorArgument: top.childrenAreBuiltForActorArgument, defaultFields: configurationRecord.defaultFields, in: world)
						configurationRecord.publicConstruction?.fulfillers = configurationRecord.fulfillers
					}
					configurationRecord.oneWayConstruction = Self.mockOneWayConstruction(of: declaration, children: mockConfigurationChildren(of: entries, in: world, frontier: frontier), parentConcreteType: top.parentConcreteType, isBeneathCycleEdge: !top.isReachable, walkOrder: top.walkOrder, in: world)
				} else {
					// As the walk reads it (`MockLowering.Walk.readsConfigurationBuiltAfresh(of:usesMockInitializer:)`): whether the
					// construction, which no override reaches beneath a repeated ancestor, reads a default from a configuration it
					// builds afresh.
					let readsConfiguration = !Self.mockFieldArgumentsReadAfresh(of: declaration, among: Self.mockConfigurationFieldArguments(of: declaration, in: world), in: world).isEmpty
					configurationRecord.beneathRepeatedAncestor = MockLowering.ConfigurationRecord.BeneathRepeatedAncestor(
						readsConfiguration: readsConfiguration,
						isPublicMock: false,
						nestedChildren: recorded.compactMap { entry in
							switch entry {
							case let .place(child):
								let childDeclaration = declarationByVariant[Int(child)]
								guard let record = mockBuiltRecord(of: child), !record.target.isPublicMockCall, Self.isOverriddenByConfiguration(childDeclaration, in: world), let property = world.property(of: childDeclaration) else { return nil }
								return MockLowering.ConfigurationRecord.NestedChild(
									concreteType: world.scope(of: childDeclaration).instantiable.concreteInstantiable,
									recordIndex: top.finishedChildren.first(where: { $0.property == property })?.recordIndex,
								)
							case let .closer(_, building: closedOn):
								return MockLowering.ConfigurationRecord.NestedChild(concreteType: world.scope(of: closedOn).instantiable.concreteInstantiable, recordIndex: nil)
							}
						},
					)
				}
				items.append(.record(configurationRecord))
				recordIndex = items.count - 1
			} else {
				recordIndex = nil
			}
			if let property = world.property(of: declaration) {
				stack[stack.count - 1].finishedChildren.append(MockLowering.FinishedConfiguredChild(property: property, recordIndex: recordIndex))
			}
		}
		return (items: items, pairsByFrontierVariant: pairsByFrontierVariant)
	}

	/// A child of a configured node of a mock root's world as its configuration reads it: a place, with its record where
	/// it builds a property (`mockBuiltRecord(of:)`) and whether it is overridden by its configuration
	/// (`isOverriddenByConfiguration(_:in:)`), or a call that closes a cycle on the place of `building`. A world's body
	/// entries are read so (`mockConfigurationChildren(of:in:frontier:)`), and so are the rows a row of the mock worlds'
	/// shared graph calls (`MockWorldsConfigurationRecords`), so that one maker makes the record of either.
	enum MockConfigurationChild {
		case place(DeclarationID, record: BuiltPlaceRecord?, isOverriddenByConfiguration: Bool)
		case closer(building: DeclarationID)
		/// A call of another module's public mock that nothing configures, for which a configuration holds no member: the
		/// called mock takes no overrides, and the call has no override closure (`isCallNothingConfigures(_:in:)`).
		case callNothingConfigures
	}

	/// `entries`, places of this world's bodies, as a configuration reads them. A variant of a clean world's frontier is a
	/// leaf of its top graph, which holds none of the children its row's subtree builds, so whether it is overridden by
	/// its configuration is its row's answer (`MockConfigurationFrontier.isOverriddenByConfigurationByRow`).
	func mockConfigurationChildren(of entries: [BodyEntry], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, frontier: MockConfigurationFrontier?) -> [MockConfigurationChild] {
		entries.map { entry in
			switch entry {
			case let .place(child):
				let declaration = declarationByVariant[Int(child)]
				guard !isCallNothingConfigures(child, in: world) else { return .callNothingConfigures }
				let isOverriddenByConfiguration = if let frontier, let row = frontier.rowByVariant[Int(child)] {
					frontier.isOverriddenByConfigurationByRow[Int(row)]
				} else {
					Self.isOverriddenByConfiguration(declaration, in: world)
				}
				return .place(declaration, record: mockBuiltRecord(of: child), isOverriddenByConfiguration: isOverriddenByConfiguration)
			case let .closer(_, building: closedOn):
				return .closer(building: closedOn)
			}
		}
	}

	/// The configuration record of `declaration`, a configured node of a mock root's world whose configuration holds a
	/// field for each of `children`, as the walk records it (`MockLowering.ConfigurationRecord.init(of:children:)`), with
	/// the declarations whose modules code that builds it needs imported, and no one-way construction, which reads where
	/// the node is placed (`mockOneWayConstruction(of:children:parentConcreteType:isBeneathCycleEdge:walkOrder:in:)`).
	static func mockConfigurationRecord(
		of declaration: DeclarationID,
		children: [MockConfigurationChild],
		requiresSendable: Bool,
		childrenAreBuiltForActorArgument: Bool,
		in world: some NodeRecordVariantFacts & NodeRecordParentFacts,
		handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]],
	) -> MockLowering.ConfigurationRecord? {
		guard let childFieldSources = mockChildFieldSources(of: children, requiresSendable: requiresSendable, childrenAreBuiltForActorArgument: childrenAreBuiltForActorArgument, in: world) else { return nil }
		return mockConfigurationRecord(of: declaration, childFieldSources: childFieldSources, in: world, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
	}

	/// The configuration record of `declaration` whose configuration holds `childFieldSources`, the members its children
	/// have (`mockConfigurationRecord(of:children:requiresSendable:childrenAreBuiltForActorArgument:in:handWrittenMockDefaultParameters:)`).
	static func mockConfigurationRecord(
		of declaration: DeclarationID,
		childFieldSources: [MockLowering.ConfigurationRecord.ChildFieldSource],
		in world: some NodeRecordVariantFacts & NodeRecordParentFacts,
		handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]],
	) -> MockLowering.ConfigurationRecord {
		let instantiable = world.scope(of: declaration).instantiable
		let usesMockInitializer = usesHandWrittenMock(declaration, in: world)
		let construction = world.mockConstruction(of: declaration)
		let handWrittenDefaults = handWrittenMockDefaultParameters[instantiable.concreteInstantiable, default: []]
		// The configuration's default-valued fields are those its construction reads (`mockConfigurationFieldArguments(of:in:)`).
		let fieldLabels = Set(mockConfigurationFieldArguments(of: declaration, in: world).map(\.argument.label))
		var record = MockLowering.ConfigurationRecord(
			concreteType: instantiable.concreteInstantiable,
			usesMockInitializer: usesMockInitializer,
			childFieldSources: childFieldSources,
			builderParameters: MockLowering.BuilderParameters(of: instantiable, usesMockInitializer: usesMockInitializer),
			defaultFields: construction.defaultParameters.filter { fieldLabels.contains($0.label) }.map { MockLowering.DefaultField(of: $0, handWrittenMockDefaultParameters: handWrittenDefaults) },
		)
		record.fulfillers = FulfillerImports.Fulfiller.fulfillers(
			building: instantiable,
			forPropertyOfType: (world.property(of: declaration)?.typeDescription ?? instantiable.concreteInstantiable).asInstantiatedType,
			callingHandWrittenMock: !handWrittenDefaults.isEmpty,
		)
		return record
	}

	/// What the one-way check reads of `declaration`, a configured node of a mock root's world whose children are
	/// `children`, every one of them (`MockLowering.OneWayConstruction.init(of:construction:children:parentConcreteType:isBeneathCycleEdge:walkOrder:)`).
	static func mockOneWayConstruction(
		of declaration: DeclarationID,
		children: [MockConfigurationChild],
		parentConcreteType: String?,
		isBeneathCycleEdge: Bool,
		walkOrder: Int,
		in world: some NodeRecordVariantFacts,
	) -> MockLowering.OneWayConstruction? {
		let instantiable = world.scope(of: declaration).instantiable
		guard let property = world.property(of: declaration) else { return nil }
		let usesMockInitializer = usesHandWrittenMock(declaration, in: world)
		let childProperties = children.compactMap { child -> Property? in
			switch child {
			case let .place(childDeclaration, record, _): record.flatMap { _ in world.property(of: childDeclaration) }
			case let .closer(building: closedOn): world.property(of: closedOn)
			case .callNothingConfigures: nil
			}
		}
		return MockLowering.OneWayConstruction(
			property: property,
			construction: world.mockConstruction(of: declaration),
			childProperties: childProperties,
			parentConcreteType: parentConcreteType,
			isBeneathCycleEdge: isBeneathCycleEdge,
			walkOrder: walkOrder,
		)
	}

	/// How the walk of `mockConfigurationRecords(in:handWrittenMockDefaultParameters:)` enters a place: what the records of
	/// the place's subtree are made from, beside the configured types above it, which a place entered again on the same
	/// entry has already recorded earlier in the walk's order.
	private struct MockConfigurationEntry: Hashable {
		let declaration: DeclarationID
		let requiresSendable: Bool
		let childrenAreBuiltForActorArgument: Bool
		let isReachable: Bool
		let isBeneathRepeatedAncestor: Bool
	}

	/// A configured node the walk of `mockConfigurationRecords(in:handWrittenMockDefaultParameters:)` is in.
	private struct MockConfigurationFrame {
		let variant: VariantID
		/// The concrete type of the node around it, `nil` beneath the root.
		let parentConcreteType: String?
		let requiresSendable: Bool
		/// Whether its children are built for an actor's argument (`childrenAreBuiltForActorArgument(of:isBuiltForActorArgument:in:)`).
		let childrenAreBuiltForActorArgument: Bool
		let isReachable: Bool
		let insertedType: String?
		let wasBeneathRepeatedAncestor: Bool
		let recordsConfiguration: Bool
		let walkOrder: Int
		var next = 0
		var finishedChildren = [MockLowering.FinishedConfiguredChild]()
	}
}
