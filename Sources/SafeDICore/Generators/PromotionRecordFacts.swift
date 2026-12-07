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

/// What promotion's records path reads of each record of one frozen mock scope map, folded once for the map, before any
/// mock root is promoted (`DependencyTreeGenerator.promotionRecordFacts(of:in:erasedToConcreteTypeMap:emittingModule:receivedPropertiesCache:)`),
/// so that a mock root's promotion reads its own record's facts and those of the records it promotes, and walks nothing.
///
/// Each record's received properties are folded here by the walk the scopes' validation runs
/// (`collectReceivedProperties(from:cache:)` over `ScopeRecordNode`s: once per record outside every cycle and once per
/// pass over a cycle's records, then the walk for what the passes leave), into a cache of its own, one record after
/// another in `ScopeID` order. The cache starts from the complete results validation found for the map's scopes, each as
/// its scope's record's, since a complete result is the same however it is reached: the walk reads the records only
/// where validation reached no scope, as it does not for a scope no mock root's tree holds, so that the fold never walks
/// again a tree validation walked.
///
/// Held beside the frozen map in `MockScopes`, for as long as the mock scopes live, and made once per frozen map, in the
/// serial phase, before any mock root is promoted: every mock root's promotion reads it.
struct PromotionRecordFacts: Sendable {
	/// What the tree of each record receives from above it, by record.
	fileprivate(set) var receivedPropertiesByRecord = [ObjectIdentifier: DependencyTreeGenerator.ReceivedProperties]()
	/// Each property the tree of each record receives or renames from above, in the order a walk of the tree first meets
	/// it (its own dependencies in declaration order, then each instantiated child's tree depth first), each once, by
	/// record. Listed debt: each record's list holds every distinct property its tree receives, so a chain of n records
	/// that each receive a property of their own holds n² entries.
	fileprivate(set) var receivesInTreeOrderByRecord = [ObjectIdentifier: [Property]]()
	/// The fills the calls of other modules' public mocks in the tree of each record pass, in the order the same walk meets
	/// the calls, each once, by record.
	fileprivate(set) var fillsInTreeOrderByRecord = [ObjectIdentifier: [ScopeRecord]]()
	/// The walk of its cycle each record of a cycle whose lists the fold left unmade starts from, by record: its lists are
	/// made when a mock root's promotion asks for them (`treeOrder(of:)`).
	fileprivate(set) var cycleTreeWalkByRecord = [ObjectIdentifier: (walk: CycleTreeWalk, member: Int)]()
	/// Whether the module the mocks compile in can construct everything the tree of a record a call builds when passed
	/// `nil` constructs, by record and by whether the record's root is built with its hand-written mock. Only those
	/// records are asked; empty where no module's access is checked.
	fileprivate(set) var constructsAccessiblyByRecord = [ObjectIdentifier: [Bool: Bool]]()
	/// What the tree of each record, the record included, holds of what the checks of a mock root's tree ask
	/// (`MockRootTreeChecks`): `ScopeRecord.holdsCall` and `holdsSendableWrapper`, each joined over every record the tree
	/// builds, and a call that needs the tree, joined over the fills too (`TreeHoldings.callThatNeedsTree`), by record.
	fileprivate(set) var treeHoldingsByRecord = [ObjectIdentifier: TreeHoldings]()

	/// What a record's tree holds: whether a record of it calls another tree (`ScopeRecord.holdsCall`), and whether one
	/// has a `Sendable` wrapper (`ScopeRecord.holdsSendableWrapper`); and of its calls, which `MockRootTreeChecks` reads
	/// for whether the root's world answers for its fills, whether one holds a fill or a place, whether one holds a place
	/// or a fill beside the calls of other modules' public mocks, and whether one needs the tree otherwise.
	struct TreeHoldings: Sendable {
		var call = false
		var sendableWrapper = false
		/// A seam's call, or a scope with a hole argument: a fill the check of fills judges, or a place.
		var fillOrPlace = false
		/// A hole's site (`holdsHole(_:)`), in the tree or inside a fill a record of it passes, at any depth: a place of the
		/// public mock or seam whose tree holds it, which `MockRootTreeChecks` counts as a place of a public mock's own.
		var holeSite = false
		/// A seam's call, or a hole argument of a scope that is no call of another module's public mock. A builder a call
		/// passes up is a parameter of the mock root's `mock()`, which the check of fills does not judge, so the root asks its
		/// world for its fills as for a call that fills every builder.
		private(set) var placeOrFillBesidePublicMockCalls = false

		/// Whether a call of another module's public mock in the tree passes a builder up: a place of a public mock, whose
		/// builder its facts shape beside its own sites' (`SeamSiteWalk.callsPassingUpPlaces`).
		var passesBuilderUp: Bool {
			!calledTypeByPassedUpHoleType.isEmpty
		}

		/// The called type whose call passes up each hole type the tree's calls pass up places of, the first one read.
		private var calledTypeByPassedUpHoleType = [SeamSignature.HoleType: TypeDescription]()
		/// Whether the tree's calls of two types pass up places of one hole type. The places of one hole type merge into one
		/// builder of the mock, whose places must forward the same values
		/// (`DependencyTreeGenerator.placesForwardingOtherValuesErrors`): places one called type passes up are its own
		/// builder's, which its module checked so, while places two pass up are checked by the mock root
		/// (`MockRootTreeChecks.passedUpPlacesToCompare`).
		private(set) var passesUpHoleTypeOfTwoCalledTypes = false
		/// A call of another module's public mock whose tier omits a parameter, in the tree or inside a fill a record of it
		/// passes, at any depth (`foldTreeOrders(of:table:into:)`): the module's check of tier omissions walks the tree for it
		/// (`PublicMockTierOmissionsFromPlaces`). A `T? = nil` parameter the tier takes is
		/// `callPassingOnlyIfAvailable`.
		var callThatNeedsTree = false
		/// A call of another module's public mock whose module's mock condition is another, reached as `callThatNeedsTree`
		/// is, whose error the mock root's records list (`MockRootTreeChecks.callsUnderOtherMockCondition`).
		var callUnderOtherMockCondition = false
		/// A call of another module's public mock that passes a `T? = nil` parameter of its tier, which its leaf receives
		/// only if available, in the tree or inside a fill a record of it passes, at any depth: an internal mock binds its
		/// override, but leaves it out where a call reads it inside a `@Sendable` function, which only the tree tells
		/// (`ScopeGenerator.passedByPublicMockCallLabelsReadInsideSendableFunctions(of:)`).
		var callPassingOnlyIfAvailable = false
		/// A call of another module’s public mock one of whose fills reads a value of the caller’s own, which the mock root’s
		/// records refuse (`LevelFunctionRecordsObservation.readsCallersOwnValue(of:fillReceivedProperties:places:)`).
		var callReadsCallersOwnValue = false

		init(sendableWrapper: Bool = false) {
			self.sendableWrapper = sendableWrapper
		}

		/// What `record` holds itself.
		init(of record: ScopeRecord) {
			call = record.holdsCall
			sendableWrapper = record.holdsSendableWrapper
			fillOrPlace = record.seamCall != nil || !record.holeArguments.isEmpty
			placeOrFillBesidePublicMockCalls = record.seamCall != nil || (record.publicMockCall == nil && !record.holeArguments.isEmpty)
			for argument in record.holeArguments {
				switch argument {
				case .fill:
					break
				case let .passUp(hole):
					addPassedUp(hole.holeType, calledType: record.instantiable.concreteInstantiable)
				}
			}
			holeSite = Self.holdsHole(record.propertiesToGenerate)
			if let publicMockCall = record.publicMockCall {
				// Every parameter the reached tier omits stands for a received value (`omittedParameters` keeps only received ones,
				// and a parameter on no tier is received), which the call's leaf receives only if available and the call passes
				// `nil` for (`PublicMockTierOmissionsFromPlaces`).
				callThatNeedsTree = !publicMockCall.omittedParameters.isEmpty
				callPassingOnlyIfAvailable = publicMockCall.passedParameters.contains { $0.dependency.source == .received(onlyIfAvailable: true) }
				callUnderOtherMockCondition = !publicMockCall.mockConditionsAgree
				let places = record.holeArguments.compactMap { argument -> SeamSignature.Hole? in
					switch argument {
					case let .fill(hole, _, _): hole
					case .passUp: nil
					}
				}
				callReadsCallersOwnValue = !places.isEmpty && LevelFunctionRecordsObservation.readsCallersOwnValue(of: publicMockCall, fillReceivedProperties: record.fillReceivedProperties, places: places)
			}
		}

		mutating func formUnion(_ other: TreeHoldings) {
			call = call || other.call
			sendableWrapper = sendableWrapper || other.sendableWrapper
			fillOrPlace = fillOrPlace || other.fillOrPlace
			holeSite = holeSite || other.holeSite
			placeOrFillBesidePublicMockCalls = placeOrFillBesidePublicMockCalls || other.placeOrFillBesidePublicMockCalls
			passesUpHoleTypeOfTwoCalledTypes = passesUpHoleTypeOfTwoCalledTypes || other.passesUpHoleTypeOfTwoCalledTypes
			for (holeType, calledType) in other.calledTypeByPassedUpHoleType {
				addPassedUp(holeType, calledType: calledType)
			}
			callThatNeedsTree = callThatNeedsTree || other.callThatNeedsTree
			callUnderOtherMockCondition = callUnderOtherMockCondition || other.callUnderOtherMockCondition
			callPassingOnlyIfAvailable = callPassingOnlyIfAvailable || other.callPassingOnlyIfAvailable
			callReadsCallersOwnValue = callReadsCallersOwnValue || other.callReadsCallersOwnValue
		}

		/// Records that a call of `calledType` passes up a place of `holeType`.
		private mutating func addPassedUp(_ holeType: SeamSignature.HoleType, calledType: TypeDescription) {
			if let firstCalledType = calledTypeByPassedUpHoleType[holeType] {
				passesUpHoleTypeOfTwoCalledTypes = passesUpHoleTypeOfTwoCalledTypes || firstCalledType != calledType
			} else {
				calledTypeByPassedUpHoleType[holeType] = calledType
			}
		}

		/// Whether `propertiesToGenerate` holds a hole's site.
		static func holdsHole(_ propertiesToGenerate: [ScopeRecord.PropertyToGenerate]) -> Bool {
			propertiesToGenerate.contains { propertyToGenerate in
				switch propertyToGenerate {
				case .hole: true
				case .instantiated, .aliased: false
				}
			}
		}
	}

	/// The subtree of each record, as a mock root's cycle validation and its reach of unpassable cycle labels read it.
	fileprivate(set) var cycleSubtrees = MockRootCycleSubtrees()

	func receivedProperties(of record: ScopeRecord) -> DependencyTreeGenerator.ReceivedProperties? {
		receivedPropertiesByRecord[ObjectIdentifier(record)]
	}

	/// The properties the tree of `record` receives and the fills its calls pass, each in the order a walk of the tree first
	/// meets it (`receivesInTreeOrderByRecord`, `fillsInTreeOrderByRecord`), walking its cycle for a record of a cycle the
	/// fold left unmade.
	func treeOrder(of record: ScopeRecord) -> TreeOrder {
		if let pending = cycleTreeWalkByRecord[ObjectIdentifier(record)] {
			pending.walk.treeOrder(from: pending.member)
		} else {
			TreeOrder(receives: receivesInTreeOrderByRecord[ObjectIdentifier(record), default: []], fills: fillsInTreeOrderByRecord[ObjectIdentifier(record), default: []])
		}
	}

	/// What a walk of one record's tree first meets, in order, each once: the properties it receives and the fills its calls
	/// pass, with the entries the walk read to list them, none where the lists were already made.
	struct TreeOrder: Sendable {
		var receives = [Property]()
		var fills = [ScopeRecord]()
		var walked = 0
	}

	/// One record's lists as they are made: each property and fill once, in the order first added.
	fileprivate struct Lists {
		var receives = [Property]()
		var fills = [ScopeRecord]()
		var listedReceives = Set<Property>()
		var listedFills = Set<ObjectIdentifier>()

		mutating func add(receives receivesToAdd: [Property], fills fillsToAdd: [ScopeRecord]) {
			for receive in receivesToAdd where listedReceives.insert(receive).inserted {
				receives.append(receive)
			}
			for fill in fillsToAdd where listedFills.insert(ObjectIdentifier(fill)).inserted {
				fills.append(fill)
			}
		}
	}

	/// The records of one cycle of a map's records, each with what its record lists itself and its instantiated children
	/// in order, a child outside the cycle with its tree's lists: a walk from any record of the cycle visits it, then each
	/// child's tree in order, and skips a record it already visited, as `foldTreeOrders(of:table:into:)` describes.
	struct CycleTreeWalk: Sendable {
		enum Step: Sendable {
			/// A record of the cycle, by its position among the cycle's records.
			case member(Int)
			/// A record outside the cycle, by its index among the map's records, with its tree's lists.
			case outside(index: Int, receives: [Property], fills: [ScopeRecord])
		}

		var ownReceives = [[Property]]()
		var ownFills = [[ScopeRecord]]()
		var steps = [[Step]]()

		func treeOrder(from start: Int) -> TreeOrder {
			var lists = Lists()
			var visitedMembers = Set<Int>()
			var visitedOutside = Set<Int>()
			var walked = 0
			var stepsToWalk = [Step.member(start)]
			while let step = stepsToWalk.popLast() {
				switch step {
				case let .member(member):
					guard visitedMembers.insert(member).inserted else { continue }
					walked += ownReceives[member].count + ownFills[member].count + steps[member].count
					lists.add(receives: ownReceives[member], fills: ownFills[member])
					// The step walked next is the last one on the stack, so the first child goes last.
					stepsToWalk.append(contentsOf: steps[member].reversed())
				case let .outside(index, receives, fills):
					guard visitedOutside.insert(index).inserted else { continue }
					walked += receives.count + fills.count
					lists.add(receives: receives, fills: fills)
				}
			}
			return TreeOrder(receives: lists.receives, fills: lists.fills, walked: walked)
		}
	}

	func treeHoldings(of record: ScopeRecord) -> TreeHoldings {
		treeHoldingsByRecord[ObjectIdentifier(record), default: TreeHoldings()]
	}

	func constructsAccessibly(_ record: ScopeRecord, rootIsConstructedWithMockMethod: Bool) -> Bool? {
		constructsAccessiblyByRecord[ObjectIdentifier(record)]?[rootIsConstructedWithMockMethod]
	}
}

extension DependencyTreeGenerator {
	/// The facts promotion's records path reads of the records of `frozenScopeMap`, frozen from `typeDescriptionToScopeMap`.
	/// - Parameters:
	///   - emittingModule: The module the mocks compile in, whose access decides which dependency a call builds when passed
	///     `nil` a mock promotes, or `nil` when no access is checked.
	///   - receivedPropertiesCache: The cache the map's validation filled, whose complete results the records' fold starts
	///     from, each as its scope's record's, and whose choice of whether a walk enters a seam call's fills it keeps.
	///   - mockRootRecords: The record of each mock root the map's facts can serve, whose cycle validation reads the walks
	///     decided here (`recordsMockRootCycleWalksReach(from:table:facts:erasedToConcreteTypeMap:)`).
	func promotionRecordFacts(
		of frozenScopeMap: FrozenScopeMap,
		in typeDescriptionToScopeMap: [TypeDescription: Scope],
		erasedToConcreteTypeMap: [TypeDescription: TypeDescription],
		emittingModule: EmittingModule?,
		receivedPropertiesCache: ReceivedPropertiesCache,
		mockRootRecords: [ScopeRecord],
	) -> PromotionRecordFacts {
		var facts = PromotionRecordFacts()
		var cache = ReceivedPropertiesCache()
		cache.walksSeamCallFills = receivedPropertiesCache.walksSeamCallFills
		cache.observer = nil
		// A record's complete result is its scope's, which the map's validation has already walked for every scope its
		// trees reach: the fold starts from those, and walks only the records validation left.
		for scope in frozenScopeMap.scopesInIDOrder {
			if let record = frozenScopeMap.record(of: scope), let complete = receivedPropertiesCache.complete[ObjectIdentifier(scope)] {
				cache.complete[ObjectIdentifier(record)] = complete
			}
		}
		var records = [ScopeRecord]()
		for scope in frozenScopeMap.scopesInIDOrder {
			guard let record = frozenScopeMap.record(of: scope) else { continue }
			records.append(record)
			facts.receivedPropertiesByRecord[ObjectIdentifier(record)] = Self.collectReceivedProperties(from: ScopeRecordNode(record: record, table: frozenScopeMap.table), cache: &cache)
		}
		Self.foldTreeOrders(of: records, table: frozenScopeMap.table, into: &facts)
		facts.cycleSubtrees = MockRootCycleSubtrees(folding: records, table: frozenScopeMap.table, candidateLabels: candidateCycleLabels(of: records))
		let table = frozenScopeMap.table
		func children(of record: ScopeRecord) -> [(property: Property, record: ScopeRecord)] {
			var children = [(property: Property, record: ScopeRecord)]()
			for case let .instantiated(property, childID, _, _) in record.propertiesToGenerate {
				children.append((property, table[childID]))
			}
			return children
		}
		// What the walk of each subtree on no cycle that some mock root's walk can reach finds from its own record, each
		// after the subtrees beneath it, whose walks it reads. A reached record's children are reached, so the walk of a
		// reached subtree reads only reached subtrees. A subtree no mock root reaches is never walked: a cycle's subtree can
		// take a walk per path through it, which grows exponentially with layers of builders that link back up.
		let reach = Self.recordsMockRootCycleWalksReach(from: mockRootRecords, table: table, facts: facts, erasedToConcreteTypeMap: erasedToConcreteTypeMap)
		facts.cycleSubtrees.setReachedRecords(reach.reachedRecords)
		// Before any walk, the reached records beneath which a walk can find an error: the walk skips every other child, and
		// a mock root none of whose children is one walks nothing.
		facts.cycleSubtrees.setRecordsReachingErrorSites(Self.recordsReachingCycleErrorSites(
			in: records.filter { reach.reachedRecords.contains(ObjectIdentifier($0)) },
			table: table,
			rootChildLabels: reach.rootChildLabels,
		))
		var recordsWalked = 0
		// The precomputation reaches only reached records by construction, so it counts no ask outside the reach.
		var recordsAskedOutsideReach: Int?
		for record in facts.cycleSubtrees.recordsOnNoCycleInFoldOrder where facts.cycleSubtrees.isReached(record) {
			let error = firstCycleError(
				beneath: record.instantiable,
				children: children(of: record),
				declarations: { Self.declarations(of: $0, by: record.instantiable, generating: record.propertiesToGenerate.map(\.property)) },
				childrenOfRecord: children(of:),
				cycleSubtrees: facts.cycleSubtrees,
				recordsWalked: &recordsWalked,
				recordsAskedOutsideReach: &recordsAskedOutsideReach,
			)
			facts.cycleSubtrees.setFirstErrorInside(error, of: record)
		}
		GenerationWork.record(recordsWalked, by: .walkingMockRootCycleSubtrees)

		// The records the calls of other modules' public mocks build when passed `nil`, as promotion finds the record of each
		// (`promoteMockRoot(_:rootRecord:rows:)`), each asked once for each way its root is built.
		if let emittingModule {
			var builtWhenNilByPublicMockCalls = Set<Property>()
			for receivedProperties in facts.receivedPropertiesByRecord.values {
				builtWhenNilByPublicMockCalls.formUnion(receivedProperties.builtWhenNilByPublicMockCalls)
			}
			for property in builtWhenNilByPublicMockCalls.sorted() {
				guard let promotedScope = Self.scopeToPromote(for: property, in: typeDescriptionToScopeMap, erasedToConcreteTypeMap: erasedToConcreteTypeMap)?.scope,
				      let record = frozenScopeMap.record(of: promotedScope)
				else { continue }
				let rootIsConstructedWithMockMethod = promotedScope.instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType)
				guard facts.constructsAccessibly(record, rootIsConstructedWithMockMethod: rootIsConstructedWithMockMethod) == nil else { continue }
				let constructions = Self.constructions(
					inTreeRootedAt: promotedScope,
					rootIsConstructedWithMockMethod: rootIsConstructedWithMockMethod,
					rootReferenceLocation: nil,
					isMock: true,
					emittingModule: emittingModule,
					extendedTypes: extendedTypeDeclarations,
					walksFillsOfPublicMockCalls: compilesGeneratedMocks,
				)
				facts.constructsAccessiblyByRecord[ObjectIdentifier(record), default: [:]][rootIsConstructedWithMockMethod] = Self.inaccessibleConstructions(constructions, from: emittingModule, extendedTypes: extendedTypeDeclarations).isEmpty
			}
		}
		return facts
	}

	/// Folds, into `facts`, the order in which a walk of each record's tree first meets each property it receives and each
	/// fill its calls pass: the walk `inOrderTheMockTreeFirstReceives` makes from a record, which visits the record, then
	/// each instantiated child's tree in order, and skips a record it already visited. A record outside every cycle of
	/// `records` lists its own, then each child's list less what it already holds: every record a child's walk skips was
	/// visited by an earlier child's walk, with every record it reaches, so it adds nothing. A record of a cycle walks its
	/// cycle's records from itself, taking the list of each record outside the cycle it meets whole, by the same argument.
	/// The cycles are the strongly connected components of the records and their instantiated children, which Tarjan's
	/// algorithm finds, on an explicit stack, each before every component that reaches it. A record of a cycle walks it
	/// only when asked (`PromotionRecordFacts.CycleTreeWalk`): when a record outside the cycle builds it, once, and
	/// otherwise when a mock root's promotion reads its lists, so that a ring of k records that one mock root builds is
	/// walked once rather than once from each record, k² visits. Listed debt: a cycle of k records that k records outside
	/// it each enter at another record is still walked from each.
	/// The one index among `indices` that `predicate` holds for, listed once or more, or `nil` where it holds for none or for
	/// two different ones.
	private static func soleIndex(among indices: [Int], where predicate: (Int) -> Bool) -> Int? {
		var sole: Int?
		for index in indices where predicate(index) {
			guard sole == nil || sole == index else { return nil }
			sole = index
		}
		return sole
	}

	private static func foldTreeOrders(of records: [ScopeRecord], table: ScopeTable, into facts: inout PromotionRecordFacts) {
		var indexByRecord = [ObjectIdentifier: Int]()
		for (index, record) in records.enumerated() {
			indexByRecord[ObjectIdentifier(record)] = index
		}
		var work = 0
		var childIndices = [[Int]]()
		var ownReceives = [[Property]]()
		var ownFills = [[ScopeRecord]]()
		var ownHoldings = [PromotionRecordFacts.TreeHoldings]()
		for record in records {
			ownHoldings.append(PromotionRecordFacts.TreeHoldings(of: record))
			var children = [Int]()
			for case let .instantiated(_, childID, _, _) in record.propertiesToGenerate {
				if let childIndex = indexByRecord[ObjectIdentifier(table[childID])] {
					children.append(childIndex)
				}
			}
			childIndices.append(children)
			var receives = [Property]()
			for dependency in record.instantiable.dependencies {
				switch dependency.source {
				case .received:
					receives.append(dependency.property)
				case let .aliased(fulfillingProperty, _, _):
					receives.append(fulfillingProperty)
				case .instantiated, .forwarded:
					break
				}
			}
			work += record.instantiable.dependencies.count + children.count
			ownReceives.append(receives)
			var fills = [ScopeRecord]()
			if record.publicMockCall != nil {
				for case let .fill(_, fillID, _) in record.holeArguments {
					fills.append(table[fillID])
				}
			}
			ownFills.append(fills)
		}

		var receivesByIndex = [[Property]](repeating: [], count: records.count)
		var fillsByIndex = [[ScopeRecord]](repeating: [], count: records.count)
		var holdingsByIndex = [PromotionRecordFacts.TreeHoldings](repeating: PromotionRecordFacts.TreeHoldings(), count: records.count)
		/// The walk each record of a cycle whose lists are not made yet starts from, by index.
		var pendingWalkByIndex = [(walk: PromotionRecordFacts.CycleTreeWalk, member: Int)?](repeating: nil, count: records.count)
		/// Makes the lists of the record at `index`, a finished record, where they wait on a walk of its cycle.
		func makeLists(of index: Int) {
			guard let pending = pendingWalkByIndex[index] else { return }
			let order = pending.walk.treeOrder(from: pending.member)
			work += order.walked
			receivesByIndex[index] = order.receives
			fillsByIndex[index] = order.fills
			pendingWalkByIndex[index] = nil
		}
		func finish(_ component: [Int]) {
			// What a tree holds is what its component's records hold, joined with what the trees of their children outside
			// the component hold, which are finished first.
			let componentIndices = Set(component)
			var componentHoldings = PromotionRecordFacts.TreeHoldings()
			for index in component {
				work += 1 + childIndices[index].count
				componentHoldings.formUnion(ownHoldings[index])
				for childIndex in childIndices[index] where !componentIndices.contains(childIndex) {
					componentHoldings.formUnion(holdingsByIndex[childIndex])
				}
			}
			for index in component {
				holdingsByIndex[index] = componentHoldings
			}
			if component.count == 1 {
				let index = component[0]
				// A record that instantiates itself has visited itself.
				let children = childIndices[index].filter { $0 != index }
				for childIndex in children {
					makeLists(of: childIndex)
				}
				// Where the record's own list of a kind is empty and one child alone has any, the record's list is that child's,
				// shared, not copied: so the mock roots of a module, each of which builds a call or a subtree the others build too,
				// do not each copy what that call or subtree holds, which made the fold grow with the roots times what they share.
				let soleReceivesChild = ownReceives[index].isEmpty ? Self.soleIndex(among: children, where: { !receivesByIndex[$0].isEmpty }) : nil
				let soleFillsChild = ownFills[index].isEmpty ? Self.soleIndex(among: children, where: { !fillsByIndex[$0].isEmpty }) : nil
				var lists = PromotionRecordFacts.Lists()
				lists.add(receives: soleReceivesChild == nil ? ownReceives[index] : [], fills: soleFillsChild == nil ? ownFills[index] : [])
				for childIndex in children {
					let receives = soleReceivesChild == nil ? receivesByIndex[childIndex] : []
					let fills = soleFillsChild == nil ? fillsByIndex[childIndex] : []
					work += 1 + receives.count + fills.count
					lists.add(receives: receives, fills: fills)
				}
				receivesByIndex[index] = soleReceivesChild.map { receivesByIndex[$0] } ?? lists.receives
				fillsByIndex[index] = soleFillsChild.map { fillsByIndex[$0] } ?? lists.fills
			} else {
				var walk = PromotionRecordFacts.CycleTreeWalk()
				var memberByIndex = [Int: Int]()
				for (member, index) in component.enumerated() {
					memberByIndex[index] = member
				}
				for index in component {
					walk.ownReceives.append(ownReceives[index])
					walk.ownFills.append(ownFills[index])
					var steps = [PromotionRecordFacts.CycleTreeWalk.Step]()
					for childIndex in childIndices[index] {
						if let member = memberByIndex[childIndex] {
							steps.append(.member(member))
						} else {
							makeLists(of: childIndex)
							steps.append(.outside(index: childIndex, receives: receivesByIndex[childIndex], fills: fillsByIndex[childIndex]))
						}
					}
					walk.steps.append(steps)
				}
				for (member, index) in component.enumerated() {
					pendingWalkByIndex[index] = (walk, member)
				}
			}
		}

		// Tarjan's algorithm on an explicit stack: each component is finished once every component it reaches is.
		struct Visit {
			let index: Int
			var nextChildPosition = 0
		}
		var orderByIndex = [Int?](repeating: nil, count: records.count)
		var lowestReachedByIndex = [Int](repeating: 0, count: records.count)
		var isOnStack = [Bool](repeating: false, count: records.count)
		var componentStack = [Int]()
		var nextOrder = 0
		for rootIndex in records.indices where orderByIndex[rootIndex] == nil {
			var visits = [Visit(index: rootIndex)]
			orderByIndex[rootIndex] = nextOrder
			lowestReachedByIndex[rootIndex] = nextOrder
			nextOrder += 1
			componentStack.append(rootIndex)
			isOnStack[rootIndex] = true
			while let visit = visits.last {
				let index = visit.index
				if visit.nextChildPosition < childIndices[index].count {
					let childIndex = childIndices[index][visit.nextChildPosition]
					visits[visits.count - 1].nextChildPosition += 1
					if let childOrder = orderByIndex[childIndex] {
						if isOnStack[childIndex] {
							lowestReachedByIndex[index] = min(lowestReachedByIndex[index], childOrder)
						}
					} else {
						orderByIndex[childIndex] = nextOrder
						lowestReachedByIndex[childIndex] = nextOrder
						nextOrder += 1
						componentStack.append(childIndex)
						isOnStack[childIndex] = true
						visits.append(Visit(index: childIndex))
					}
				} else {
					visits.removeLast()
					if let parent = visits.last {
						lowestReachedByIndex[parent.index] = min(lowestReachedByIndex[parent.index], lowestReachedByIndex[index])
					}
					if lowestReachedByIndex[index] == orderByIndex[index] {
						var component = [Int]()
						while component.last != index, let member = componentStack.popLast() {
							isOnStack[member] = false
							component.append(member)
						}
						finish(component)
					}
				}
			}
		}

		// Whether a call that needs the tree, one that passes a value received only if available, and one under another mock
		// condition, is each in each record's tree or inside a fill a record of it passes, at any depth: the module's checks
		// of calls walk the fills' trees too (`MockRootTreeChecks.callsThatNeedTree`). Each found backwards, from each record
		// whose own call holds it, over the records' instantiated children and the fills of their hole arguments, each record
		// and each edge once.
		var parentIndices = [[Int]](repeating: [], count: records.count)
		for (index, record) in records.enumerated() {
			for childIndex in childIndices[index] {
				parentIndices[childIndex].append(index)
			}
			for case let .fill(_, fillID, _) in record.holeArguments {
				if let fillIndex = indexByRecord[ObjectIdentifier(table[fillID])] {
					parentIndices[fillIndex].append(index)
				}
			}
		}
		// So is whether a call that passes a value its leaf receives only if available is, and whether a call under another
		// mock condition is.
		func reaching(_ ownReaches: [Bool]) -> [Bool] {
			var reaches = ownReaches
			var indicesToWalk = records.indices.filter { reaches[$0] }
			work += records.count
			while let index = indicesToWalk.popLast() {
				work += parentIndices[index].count
				for parentIndex in parentIndices[index] where !reaches[parentIndex] {
					reaches[parentIndex] = true
					indicesToWalk.append(parentIndex)
				}
			}
			return reaches
		}
		let reachesCallThatNeedsTree = reaching(ownHoldings.map(\.callThatNeedsTree))
		let reachesCallPassingOnlyIfAvailable = reaching(ownHoldings.map(\.callPassingOnlyIfAvailable))
		let reachesCallUnderOtherMockCondition = reaching(ownHoldings.map(\.callUnderOtherMockCondition))
		// A hole's site inside a fill is a place of the public mock whose tree holds the call, as one in its tree is.
		let reachesHoleSite = reaching(ownHoldings.map(\.holeSite))
		for index in records.indices {
			holdingsByIndex[index].callThatNeedsTree = reachesCallThatNeedsTree[index]
			holdingsByIndex[index].callPassingOnlyIfAvailable = reachesCallPassingOnlyIfAvailable[index]
			holdingsByIndex[index].callUnderOtherMockCondition = reachesCallUnderOtherMockCondition[index]
			holdingsByIndex[index].holeSite = holdingsByIndex[index].holeSite || reachesHoleSite[index]
		}

		for (index, record) in records.enumerated() {
			if let pending = pendingWalkByIndex[index] {
				facts.cycleTreeWalkByRecord[ObjectIdentifier(record)] = pending
			} else {
				facts.receivesInTreeOrderByRecord[ObjectIdentifier(record)] = receivesByIndex[index]
				facts.fillsInTreeOrderByRecord[ObjectIdentifier(record)] = fillsByIndex[index]
			}
			facts.treeHoldingsByRecord[ObjectIdentifier(record)] = holdingsByIndex[index]
		}
		GenerationWork.record(work, by: .foldingPromotionRecordFacts)
	}

	/// The records a mock root's cycle validation can ask `MockRootCycleSubtrees.replay(_:beneath:)` about, of the mock roots
	/// whose records are `mockRootRecords`, found in one pass over the records before any walk is decided. The validation
	/// walks from the mock root's children (`MockRootPromotionPlan.rootChildren(rows:)`): its own instantiated children, and
	/// each dependency it promotes, a record that `MockRootPromotionPlan` finds by the type of a property the tree of the
	/// root or of a record it promotes receives, passes to another module's public mock, or that such a call builds when
	/// passed `nil`, or by the instance of a `LazilyInstantiated` of one (`recordToPromote(for:)`: the record keyed by the
	/// property's instantiated type, else by the concrete type erased to it). So the pass reads those properties of the root
	/// and of each record found so, and takes every record either key finds, which may be more than the plan promotes, and
	/// every record those reach through their instantiated children, structurally, as no repeated entry or skipped subtree
	/// of the walk stops it: the walk reads no record outside the set, so a test that counts what each walk asks about
	/// outside it finds nothing (`MockRootCycleValidationComparison.recordsAskedOutsideReach`). Beside the set, the labels a
	/// mock root may build each record it finds so as, its own children's and each promoted property's, which the search
	/// for receives a walk can close on reads (`recordsReachingCycleErrorSites`).
	/// Cost: each record once, and each property the received sets of the roots and the records found by promotion hold,
	/// counted in `GenerationWork.Step.findingRecordsMockRootCycleWalksReach`. Memory: the set, held by the map's facts, and the labels, until the records reaching error sites are found.
	static func recordsMockRootCycleWalksReach(
		from mockRootRecords: [ScopeRecord],
		table: ScopeTable,
		facts: PromotionRecordFacts,
		erasedToConcreteTypeMap: [TypeDescription: TypeDescription],
	) -> MockRootCycleReach {
		var work = 0
		var reachedRecords = Set<ObjectIdentifier>()
		var rootChildLabels = [ObjectIdentifier: Set<String>]()
		var recordsToVisit = [ScopeRecord]()
		func reach(_ record: ScopeRecord) {
			if reachedRecords.insert(ObjectIdentifier(record)).inserted {
				recordsToVisit.append(record)
			}
		}
		var recordsWhosePromotionsAreRead = Set<ObjectIdentifier>()
		var recordsToReadPromotionsOf = [ScopeRecord]()
		func readPromotions(of record: ScopeRecord) {
			if recordsWhosePromotionsAreRead.insert(ObjectIdentifier(record)).inserted {
				recordsToReadPromotionsOf.append(record)
			}
		}
		func promote(_ property: Property) {
			work += 1
			for form in [property, property.asUnwrappedProperty] {
				var types = [form.typeDescription.asInstantiatedType]
				if let concreteType = concreteTypeErased(to: form, in: erasedToConcreteTypeMap) {
					types.append(concreteType)
				}
				for type in types {
					if let id = table.id(forKey: type) {
						rootChildLabels[ObjectIdentifier(table[id]), default: []].insert(property.label)
						reach(table[id])
						readPromotions(of: table[id])
					}
				}
			}
		}
		for record in mockRootRecords {
			readPromotions(of: record)
			for case let .instantiated(property, childID, _, _) in record.propertiesToGenerate {
				rootChildLabels[ObjectIdentifier(table[childID]), default: []].insert(property.label)
				reach(table[childID])
			}
		}
		while let record = recordsToReadPromotionsOf.popLast() {
			// Every record of the map has its received properties (`promotionRecordFacts`).
			let receivedProperties = facts.receivedProperties(of: record)
			for property in receivedProperties?.received ?? [] {
				promote(property)
			}
			for property in receivedProperties?.passedByPublicMockCalls ?? [] {
				promote(property)
			}
			for property in receivedProperties?.builtWhenNilByPublicMockCalls ?? [] {
				promote(property)
			}
		}
		while let record = recordsToVisit.popLast() {
			work += 1
			for case let .instantiated(_, childID, _, _) in record.propertiesToGenerate {
				reach(table[childID])
			}
		}
		GenerationWork.record(work, by: .findingRecordsMockRootCycleWalksReach)
		return MockRootCycleReach(reachedRecords: reachedRecords, rootChildLabels: rootChildLabels)
	}

	/// The labels some of `records`, the records of a mock scope map, or some declaration of the module receives in two
	/// forms or more, as the reach of unpassable cycle labels counts forms (`MockRootCycleSubtrees.CycleLabelReach.receivedForms(of:)`):
	/// the only labels a tree of the map can receive in two forms, so the only ones the reach keeps. A mock root receives a
	/// subset of its type's declaration's dependencies (`mockRootInstantiable(for:scope:)`), so its own forms are among
	/// these. Read once per map, in one pass over the records and the declarations; only membership is read, so no order
	/// reaches output. Memory: each label's forms until the map's labels are found.
	func candidateCycleLabels(of records: [ScopeRecord]) -> Set<String> {
		var formsByLabel = [String: Set<Property>]()
		for instantiable in records.map(\.instantiable) + typeDescriptionToFulfillingInstantiableMap.values {
			for form in MockRootCycleSubtrees.CycleLabelReach.receivedForms(of: instantiable) {
				formsByLabel[form.label, default: []].insert(form)
			}
		}
		var candidateLabels = Set<String>()
		for (label, forms) in formsByLabel where forms.count > 1 {
			candidateLabels.insert(label)
		}
		return candidateLabels
	}
}
