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
		/// The places each row's subtree enters, by row ID (`MockWorldsConfigurationRecords.enteredCountByRow`), `nil` where
		/// they are more than an `Int` counts.
		let enteredCountByRow: [Int?]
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
		// A subtree the walk entered before in the same state makes again only records equal to those it made then, but for
		// their walk order, which comes later: every reader takes the first record of a type or a construction
		// (`MockLowering.configurationCode`, `MockLowering.configurationsBuiltTwoWays`), so the walk enters each state
		// once, counts the places it entered there, and hands the parent the record it finished then. Without it, a world
		// of nested cycles, whose variants share their children, is entered once per path, a count that doubles with each
		// level of cycles.
		var walkedSubtrees = [MockConfigurationSubtreeKey: WalkedMockConfigurationSubtree]()
		var typesBeneathByVariant = [Set<String>?](repeating: nil, count: bodyEntries.count)
		// A type configured above a place is entered beneath it only where two variants build it, since a place's children
		// are never above it: the sets of types beneath keep only those types, so that a chain's sets stay empty rather
		// than hold every type beneath each place.
		var variantCountByType = [String: Int]()
		for variant in bodyEntries.indices {
			variantCountByType[world.scope(of: declarationByVariant[variant]).instantiable.concreteInstantiable.asSource, default: 0] += 1
		}
		let typesOfTwoVariants = Set(variantCountByType.compactMap { $0.value > 1 ? $0.key : nil })
		// The places entered, which `GenerationWork` counts.
		var enteredCount = 0
		// The places the walk enters only beneath a call of another module's public mock, which it does not descend into: a
		// fill's tree, which this module builds. A closer outside the calls that closes on one of them enters that place, so
		// its type's configuration, which the closer's configuration field names, is recorded wherever the loop's place lands.
		// Each such place is entered from the first closer the walk meets that closes on it.
		var placesOnlyInsideCalls = placesEnteredOnlyInsidePublicMockCalls(beneath: world.rootVariant)
		var stack = [MockConfigurationFrame(variant: world.rootVariant, parentConcreteType: nil, requiresSendable: false, childrenAreBuiltForActorArgument: Self.childrenAreBuiltForActorArgument(of: world.rootDeclaration, isBuiltForActorArgument: false, in: world), isReachable: true, insertedType: nil, wasBeneathRepeatedAncestor: false, recordsConfiguration: false, walkOrder: -1)]
		while let top = stack.last {
			let entries = bodyEntries[Int(top.variant)]
			if top.next < entries.count {
				stack[stack.count - 1].next += 1
				let child: VariantID
				switch entries[top.next] {
				case let .place(placed):
					child = placed
				case let .closer(closingOn: closedOn, building: _):
					// Entered once: the place's own subtree closes on it again.
					guard placesOnlyInsideCalls.remove(closedOn) != nil else { continue }
					child = closedOn
				}
				// A call of another module's public mock builds its tree in the called mock, which records its configurations.
				guard let record = mockBuiltRecord(of: child), !record.target.isPublicMockCall else { continue }
				let childDeclaration = declarationByVariant[Int(child)]
				// The type the node's declaration builds, as the walk enters it: a record's concrete type is the property's where
				// a declaration names the type that fulfills it.
				let concreteType = world.scope(of: childDeclaration).instantiable.concreteInstantiable.asSource
				let ownConcreteType = top.variant == world.rootVariant ? nil : world.scope(of: declarationByVariant[Int(top.variant)]).instantiable.concreteInstantiable.asSource
				let requiresSendable = top.requiresSendable || record.isSendable || top.childrenAreBuiltForActorArgument
				let childrenAreBuiltForActorArgument = Self.childrenAreBuiltForActorArgument(of: childDeclaration, isBuiltForActorArgument: top.childrenAreBuiltForActorArgument, in: world)
				let repeatsAncestor = configuredAncestorTypes.contains(concreteType)
				let isReachable = top.isReachable && !isLeftOut(childDeclaration, beneath: ownConcreteType)
				// What the subtree's records read of the walk above it: the frame's own inputs, and which of the types it
				// enters, its own included, are configured above it.
				let key = MockConfigurationSubtreeKey(
					variant: child,
					parentConcreteType: ownConcreteType,
					requiresSendable: requiresSendable,
					childrenAreBuiltForActorArgument: childrenAreBuiltForActorArgument,
					isReachable: isReachable,
					isBeneathRepeatedAncestor: isBeneathRepeatedAncestor,
					ancestorTypesEntered: configuredAncestorTypes.intersection(mockConfiguredTypes(beneath: child, frontier: frontier, keeping: typesOfTwoVariants, in: world, memo: &typesBeneathByVariant).union([concreteType])),
				)
				if let frontier, let row = frontier.rowByVariant[Int(child)] {
					guard let rowEnteredCount = frontier.enteredCountByRow[Int(row)], let advancedWalkOrder = Self.walkOrder(walkOrder, advancedBy: rowEnteredCount) else { return nil }
					let pair = MockWorldsConfigurationRecords.Pair(requiresSendable: requiresSendable, childrenAreBuiltForActorArgument: childrenAreBuiltForActorArgument)
					pairsByFrontierVariant[child, default: []].append(pair)
					// A row entered again in a state it was entered in before is recorded once, as the walk of the world built
					// whole enters the subtree it stands for once.
					if walkedSubtrees[key] == nil {
						items.append(.frontier(row: row, pair: pair, parentConcreteType: ownConcreteType, walkOrder: walkOrder))
						walkedSubtrees[key] = WalkedMockConfigurationSubtree(enteredCount: rowEnteredCount, finishedChild: nil)
					}
					walkOrder = advancedWalkOrder
					continue
				}
				if let walked = walkedSubtrees[key] {
					guard let advancedWalkOrder = Self.walkOrder(walkOrder, advancedBy: walked.enteredCount) else { return nil }
					walkOrder = advancedWalkOrder
					if let finishedChild = walked.finishedChild {
						stack[stack.count - 1].finishedChildren.append(finishedChild)
					}
					continue
				}
				if !repeatsAncestor {
					configuredAncestorTypes.insert(concreteType)
				}
				enteredCount += 1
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
					key: key,
				))
				guard let advancedWalkOrder = Self.walkOrder(walkOrder, advancedBy: 1) else { return nil }
				walkOrder = advancedWalkOrder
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
			guard Self.isOverriddenByConfiguration(declaration, in: world) else {
				if let key = top.key {
					walkedSubtrees[key] = WalkedMockConfigurationSubtree(enteredCount: walkOrder - top.walkOrder, finishedChild: nil)
				}
				continue
			}
			let instantiable = world.scope(of: declaration).instantiable
			let concreteType = instantiable.concreteInstantiable.asSource
			let recordIndex: Int?
			if !top.recordsConfiguration, world.mockRootNames.publicMock != nil {
				// Every node a public mock builds with a construction function declares it, beneath a repeated configured
				// ancestor too, as the walk records it: a construction with no configuration of its own, whose type's
				// configuration a node that records one describes (`PublicConstructionRecord.describesConfiguration`).
				guard var configurationRecord = Self.mockConfigurationRecord(of: declaration, children: [], requiresSendable: top.requiresSendable, childrenAreBuiltForActorArgument: top.childrenAreBuiltForActorArgument, in: world, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters) else { return nil }
				configurationRecord.publicConstruction = Self.publicMockConstructionRecord(of: declaration, children: [], requiresSendable: top.requiresSendable, childrenAreBuiltForActorArgument: top.childrenAreBuiltForActorArgument, defaultFields: configurationRecord.defaultFields, in: world)
				configurationRecord.publicConstruction?.describesConfiguration = false
				configurationRecord.publicConstruction?.fulfillers = configurationRecord.fulfillers
				items.append(.record(configurationRecord))
				recordIndex = nil
			} else if top.recordsConfiguration || top.wasBeneathRepeatedAncestor && top.insertedType != nil {
				let recorded = inlineOrdered(entries, of: declaration, in: world).filter { entry in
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
			let finishedChild = world.property(of: declaration).map { MockLowering.FinishedConfiguredChild(property: $0, recordIndex: recordIndex) }
			if let key = top.key {
				walkedSubtrees[key] = WalkedMockConfigurationSubtree(enteredCount: walkOrder - top.walkOrder, finishedChild: finishedChild)
			}
			if let finishedChild {
				stack[stack.count - 1].finishedChildren.append(finishedChild)
			}
		}
		GenerationWork.record(enteredCount, by: .walkingMockConfigurations)
		return (items: items, pairsByFrontierVariant: pairsByFrontierVariant)
	}

	/// The places of the root's tree reached only through a place `mockConfigurationItems(in:frontier:handWrittenMockDefaultParameters:)`
	/// does not descend into, one with no built record or a call of another module's public mock, as its walk skips them:
	/// each place is visited once.
	private func placesEnteredOnlyInsidePublicMockCalls(beneath rootVariant: VariantID) -> Set<VariantID> {
		var outside = Set<VariantID>()
		var inside = Set<VariantID>()
		var pending: [(variant: VariantID, isInsideCall: Bool)] = [(rootVariant, false)]
		while let (variant, isInsideCall) = pending.popLast() {
			for case let .place(child) in bodyEntries[Int(variant)] {
				let childIsInsideCall = isInsideCall || mockBuiltRecord(of: child)?.target.isPublicMockCall ?? true
				guard childIsInsideCall ? inside.insert(child).inserted : outside.insert(child).inserted else { continue }
				pending.append((child, childIsInsideCall))
			}
		}
		return inside.subtracting(outside)
	}

	/// The concrete types among `keptTypes` of the places the walk of `mockConfigurationItems(in:frontier:handWrittenMockDefaultParameters:)`
	/// enters beneath `variant`, itself left out, stopping at a variant `frontier` gives a row; each variant's kept in `memo`.
	/// A place's children are other places or closers, never a place above it, so the walk ends.
	private func mockConfiguredTypes(
		beneath variant: VariantID,
		frontier: MockConfigurationFrontier?,
		keeping keptTypes: Set<String>,
		in world: some NodeRecordVariantFacts,
		memo: inout [Set<String>?],
	) -> Set<String> {
		// Children first, on a stack of its own: the places beneath a variant may run deeper than a task's stack.
		var variantsToFinish = [variant]
		while let top = variantsToFinish.last {
			guard memo[Int(top)] == nil else {
				variantsToFinish.removeLast()
				continue
			}
			let children = bodyEntries[Int(top)].compactMap { entry -> VariantID? in
				guard case let .place(child) = entry, let record = mockBuiltRecord(of: child), !record.target.isPublicMockCall, frontier?.rowByVariant[Int(child)] == nil else { return nil }
				return child
			}
			let unfinished = children.filter { memo[Int($0)] == nil }
			guard unfinished.isEmpty else {
				variantsToFinish += unfinished.reversed()
				continue
			}
			var types = Set<String>()
			for child in children {
				let childType = world.scope(of: declarationByVariant[Int(child)]).instantiable.concreteInstantiable.asSource
				if keptTypes.contains(childType) {
					types.insert(childType)
				}
				types.formUnion(memo[Int(child)] ?? [])
			}
			memo[Int(top)] = types
			variantsToFinish.removeLast()
		}
		return memo[Int(variant)] ?? []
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

	/// `entries`, the body entries of `parent`, with its places in inline order, the order a mock's overrides and its
	/// configurations' fields hold their members in: the build order without a child that holds a place starting after
	/// its siblings (`TypeFactsEdge.inlinePosition`, as `ScopeGenerator.inlineOrdered(_:property:)` orders the walk's).
	/// A call that closes a cycle keeps its slot. The entries themselves where no child of `parent` holds a place.
	func inlineOrdered(_ entries: [BodyEntry], of parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordEdgeFacts) -> [BodyEntry] {
		let edges = world.edgeFacts(from: parent)
		guard edges.contains(where: \.isCarrier) else { return entries }
		var inlinePositionByChild = [DeclarationID: Int32]()
		for edge in edges where inlinePositionByChild[edge.child] == nil {
			inlinePositionByChild[edge.child] = edge.inlinePosition
		}
		var placeSlots = [Int]()
		var places = [(variant: VariantID, inlinePosition: Int32)]()
		for (slot, entry) in entries.enumerated() {
			if case let .place(variant) = entry {
				placeSlots.append(slot)
				places.append((variant, inlinePositionByChild[declarationByVariant[Int(variant)]] ?? Int32.max))
			}
		}
		let sortedPlaces = places.enumerated().sorted { ($0.element.inlinePosition, $0.offset) < ($1.element.inlinePosition, $1.offset) }
		var ordered = entries
		for (slot, place) in zip(placeSlots, sortedPlaces) {
			ordered[slot] = .place(place.element.variant)
		}
		return ordered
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
		let construction = ScopeGenerator.MockConstruction(instantiable: instantiable, useMockInitializer: usesMockInitializer, builderTypesDeclaredEscaping: [])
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
			construction: ScopeGenerator.MockConstruction(instantiable: instantiable, useMockInitializer: usesMockInitializer, builderTypesDeclaredEscaping: []),
			childProperties: childProperties,
			parentConcreteType: parentConcreteType,
			isBeneathCycleEdge: isBeneathCycleEdge,
			walkOrder: walkOrder,
		)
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
		/// What the frame was entered with (`MockConfigurationSubtreeKey`), `nil` for the root's.
		var key: MockConfigurationSubtreeKey?
		var next = 0
		var finishedChildren = [MockLowering.FinishedConfiguredChild]()
	}

	/// The state the walk enters a variant in, which decides every record its subtree makes but for the records' walk
	/// order: the frame's inputs, and the types configured above it that the subtree enters again
	/// (`mockConfiguredTypes(beneath:frontier:in:memo:)`).
	private struct MockConfigurationSubtreeKey: Hashable {
		let variant: VariantID
		let parentConcreteType: String?
		let requiresSendable: Bool
		let childrenAreBuiltForActorArgument: Bool
		let isReachable: Bool
		let isBeneathRepeatedAncestor: Bool
		let ancestorTypesEntered: Set<String>
	}

	/// `order` advanced by `count` places, `nil` where the sum is more than an `Int` holds. The walk's order counts every
	/// place the tree would enter, once per path, though the walk enters each subtree once per state: in a chain whose
	/// levels each enter the next at two types (nested cycles, or plain types that each build both types of the next
	/// level), the count doubles with each level, so about sixty levels count more places than an `Int` holds. The order
	/// only sorts the constructions the configurations record (`MockLowering.configurationsBuiltTwoWays`), and an order
	/// that wrapped or stopped at the largest `Int` would sort them wrongly, so the walk says it does not record such a
	/// world yet, and its mock is refused.
	static func walkOrder(_ order: Int, advancedBy count: Int) -> Int? {
		let (advanced, overflows) = order.addingReportingOverflow(count)
		return overflows ? nil : advanced
	}

	/// What entering a subtree again hands the walk: how many places it enters, which advance the walk order, and the
	/// child its root's frame finished, `nil` where it finishes none.
	private struct WalkedMockConfigurationSubtree {
		let enteredCount: Int
		let finishedChild: MockLowering.FinishedConfiguredChild?
	}
}
