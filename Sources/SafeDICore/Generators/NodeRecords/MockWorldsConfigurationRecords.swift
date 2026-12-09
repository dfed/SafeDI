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

/// The configuration records of the rows of the mock worlds' shared graph (`MockWorldsRows`): one entry per row and
/// canonical pair a walk reaches it with, each holding the row's own record and its callees' entries by ID, never a copy
/// of them, so a subtree several worlds or parents reach is made once.
///
/// The pair is what a configuration walk carries into a node (`NodeRecords.mockConfigurationRecords(in:handWrittenMockDefaultParameters:)`):
/// whether the node is built where its children's override closures must be `@Sendable`, and whether its children are
/// built for an actor's argument. It keys an entry only, never a row: a row is the same record whatever the pair. Its
/// canonical form clears each bit the row's subtree does not read (its own child fields, or any callee's subtree, change
/// with it), decided bottom-up over the rows' callees (the rows form a DAG, since the table shares nothing a cycle
/// reaches), so two reaches that differ only in an unread bit take one entry. Entries are made only for the pairs a
/// world's top walk, or an entry's callee, asks for.
///
/// What a record reads of the place it is reached from stays unresolved in an entry: its one-way construction's
/// `parentConcreteType` where the entry is reached from a world's top (a callee's parent is the entry's own row), its
/// `walkOrder` (an entry holds each callee's offset from its own), and `isBeneathCycleEdge`, false on every reach since the
/// table shares nothing a cycle reaches and a world that lays out a row beneath an edge the configurations leave out is
/// built whole (`MockWorldsSharing.reasonWorldIsBuiltWhole(ofWorld:)`). An expansion resolves them
/// (`records(expanding:expanded:skipsExpanded:)`).
///
/// Made empty with the module's rows in the mock worlds' pre-pass (`MockWorldsSharing.configurations`), read but not
/// filled by the roots' concurrent lowerings (`frontier(rowByVariant:)`), and filled serially once every root is lowered,
/// by the clean worlds' walks in mocked type order (`surface(of:handWrittenMockDefaultParameters:)`), then expanded once
/// for the module (`configurationRecordsInRootOrder(of:)`). It holds an entry per (row, canonical pair) reached, what each
/// row's subtree reads of the pair, once asked, and the rows it was made from, for as long as `generateMockCode` keeps the
/// pre-pass: one module's mock generation. The mock worlds' report fills a copy of its own
/// (`MockWorldsSharing.report(worldsBuiltWhole:lowerings:typesBuiltWholeByLowering:handWrittenMockDefaultParameters:moduleConfigurationEntryCount:configurationEntriesExpandedCount:worldsWalkedForImports:sharedDeclarationsVisitedForImports:)`).
struct MockWorldsConfigurationRecords: Sendable {
	/// What a configuration walk carries into a node: whether its children's override closures are `@Sendable`, and
	/// whether its children are built for an actor's argument.
	struct Pair: Hashable, Sendable {
		let requiresSendable: Bool
		let childrenAreBuiltForActorArgument: Bool
	}

	/// One row's records, reached with one canonical pair.
	struct Entry: Sendable {
		let row: Int32
		let pair: Pair
		/// The row's own record, `nil` where its node is not overridden by its configuration; its one-way construction
		/// holds no parent's type, walk order 0 and no cycle edge above it until an expansion places it.
		let record: MockLowering.ConfigurationRecord?
		/// The concrete type of the row's node, which places each callee.
		let concreteType: String
		/// The entries of the callees the row's node enters, in its body's order.
		let callees: [Callee]
	}

	/// A callee of an entry: its entry, and its walk order's offset from the entry's own.
	struct Callee: Sendable {
		let entry: Int32
		let walkOffset: Int
	}

	init(rows: MockWorldsRows) {
		self.rows = rows.rows
		rowsGraph = rows.shared.graph
		let world = Self.world(of: rows.shared.graph)
		var enteredCalleesByRow = [[Int32]]()
		var isOverriddenByConfigurationByRow = [Bool]()
		for row in rows.rows {
			// A rename, and a call of another module's public mock, enter no place the walk counts or records.
			enteredCalleesByRow.append(row.callees.filter { callee in
				Self.builtRecord(of: rows.rows[Int(callee)]).map { !$0.target.isPublicMockCall } ?? false
			})
			isOverriddenByConfigurationByRow.append(NodeRecords.isOverriddenByConfiguration(world.declaration(of: row.sharedVariant), in: world))
		}
		// The places each row's subtree enters, the row's own included, callees first, on a stack, since a subtree can be as
		// deep as the module has types; `nil` where they are more than an `Int` counts, and so for every row above.
		var enteredCountByRow = [Int?](repeating: nil, count: rows.rows.count)
		var isCounted = [Bool](repeating: false, count: rows.rows.count)
		for start in rows.rows.indices where !isCounted[start] {
			var stack = [(row: start, next: 0)]
			while let top = stack.last {
				let callees = enteredCalleesByRow[top.row]
				if top.next < callees.count {
					stack[stack.count - 1].next += 1
					if !isCounted[Int(callees[top.next])] {
						stack.append((Int(callees[top.next]), 0))
					}
					continue
				}
				stack.removeLast()
				enteredCountByRow[top.row] = callees.reduce(Optional(1)) { count, callee in
					count.flatMap { count in enteredCountByRow[Int(callee)].flatMap { NodeRecords.walkOrder(count, advancedBy: $0) } }
				}
				isCounted[top.row] = true
			}
		}
		self.enteredCalleesByRow = enteredCalleesByRow
		self.enteredCountByRow = enteredCountByRow
		self.isOverriddenByConfigurationByRow = isOverriddenByConfigurationByRow
		readsByRow = [Reads?](repeating: nil, count: rows.rows.count)
	}

	/// Every entry made, by dense ID in the order they were made, callees before the entries that call them.
	private(set) var entries = [Entry]()
	/// The places each row's subtree enters, the row's own included, by row ID: what a walk's order counts for it, `nil`
	/// where they are more than an `Int` counts (`NodeRecords.walkOrder(_:advancedBy:)`).
	let enteredCountByRow: [Int?]
	/// Whether each row's node is overridden by its configuration, by row ID.
	let isOverriddenByConfigurationByRow: [Bool]

	/// The frontier of a clean world whose top graph's variants take the rows `rowByVariant` gives.
	func frontier(rowByVariant: [Int32?]) -> NodeRecords.MockConfigurationFrontier {
		NodeRecords.MockConfigurationFrontier(rowByVariant: rowByVariant, enteredCountByRow: enteredCountByRow, isOverriddenByConfigurationByRow: isOverriddenByConfigurationByRow)
	}

	/// The entry of `row` reached with `pair`, made with its callees' where none is yet.
	mutating func entry(ofRow row: Int32, reachedWith pair: Pair, handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]]) -> Int32 {
		let world = Self.world(of: rowsGraph)
		settleReads(beneath: row, in: world)
		struct Frame {
			let key: Key
			let calleeKeys: [Key]
			var next = 0
			var callees = [Callee]()
			var enteredCount = 1

			/// Takes `entry` as the next callee, whose subtree enters `count` places. A walk asks for the entry only of a row
			/// it counted (`NodeRecords.mockConfigurationItems(in:frontier:handWrittenMockDefaultParameters:)` refuses a world
			/// at a row whose count is `nil`), and every row beneath a counted row is counted, its count a part of that row's,
			/// so `count` is never `nil` here and no sum passes the row's own count.
			mutating func append(_ entry: Int32, enteredCount count: Int?) {
				callees.append(Callee(entry: entry, walkOffset: enteredCount))
				enteredCount += count ?? 0
			}
		}
		func frame(of key: Key) -> Frame {
			Frame(key: key, calleeKeys: calleeKeys(of: key, in: world))
		}
		let key = Key(row: row, pair: canonicalPair(of: row, pair))
		if let made = entryByKey[key] {
			return made
		}
		// The frame being filled, and the frames that wait on it, on a stack: the loop ends with the entry's own frame
		// filled, every callee's entry made.
		var top = frame(of: key)
		var waiting = [Frame]()
		while top.next < top.calleeKeys.count || !waiting.isEmpty {
			if top.next < top.calleeKeys.count {
				let calleeKey = top.calleeKeys[top.next]
				top.next += 1
				if let callee = entryByKey[calleeKey] {
					top.append(callee, enteredCount: enteredCountByRow[Int(calleeKey.row)])
				} else {
					waiting.append(top)
					top = frame(of: calleeKey)
				}
				continue
			}
			let id = makeEntry(of: top.key, callees: top.callees, in: world, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
			let row = top.key.row
			top = waiting.removeLast()
			top.append(id, enteredCount: enteredCountByRow[Int(row)])
		}
		return makeEntry(of: top.key, callees: top.callees, in: world, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
	}

	/// The records of `items`, a world's walk with each frontier position a reference to an entry, in the order the walk
	/// of the world built whole finishes them: each reference expanded depth first, children before their node and walk
	/// order increasing as entered, each record placed beneath the type that places it at the walk order it is entered at,
	/// a record beneath a repeated ancestor naming its nested children's records by their positions here. Where
	/// `skipsExpanded`, an entry `expanded` holds contributes nothing, and every entry expanded joins it; otherwise each
	/// reference is expanded whole, as the tree builds a subtree once per path.
	func records(expanding items: [MockWorldConfigurationSurface.Item], expanded: inout [Bool], skipsExpanded: Bool) -> [MockLowering.ConfigurationRecord] {
		var records = [MockLowering.ConfigurationRecord]()
		var positionOfItem = [Int](repeating: 0, count: items.count)
		for (index, item) in items.enumerated() {
			switch item {
			case let .record(record):
				positionOfItem[index] = records.count
				records.append(record)
			case let .reference(reference):
				expand(reference, into: &records, expanded: &expanded, skipsExpanded: skipsExpanded)
			}
		}
		return records.map { $0.renumberingNestedChildren(byPositionOfItem: positionOfItem) }
	}

	/// The configuration records of every mock root of the module, by world in `worlds`' order, the order the readers take
	/// a type's first record in (mocked type order): each world's items expanded (`records(expanding:expanded:skipsExpanded:)`),
	/// with no entry expanded twice in the module.
	///
	/// Every reader of a module's records takes, per concrete type (and construction), the first record in root order, then
	/// in a root's list order or walk order. That is the same over these lists as over the lists of the worlds built whole:
	/// an entry is a subtree, which the tree walk finishes as one run, its first reach before any later one in both finish
	/// and walk order, since a subtree is never inside another reach of itself (the rows hold no cycle). So the first record
	/// of every type of an entry expanded before, by an earlier root or earlier in this root, is a record of that earlier
	/// expansion, and the later reach, which contributes nothing here, holds no type's first record.
	///
	/// Returns the lists, and how many entries they expanded, each at most once: every entry made, where every world whose
	/// walk asked for entries is among `worlds`.
	func configurationRecordsInRootOrder(of worlds: [[MockWorldConfigurationSurface.Item]]) -> (recordsByWorld: [[MockLowering.ConfigurationRecord]], expandedEntryCount: Int) {
		var expanded = [Bool](repeating: false, count: entries.count)
		let recordsByWorld = worlds.map { records(expanding: $0, expanded: &expanded, skipsExpanded: true) }
		return (recordsByWorld, expanded.count(where: \.self))
	}

	/// The surface of the clean world whose walk is `walk` (`NodeRecords.mockConfigurationWalk(in:frontier:handWrittenMockDefaultParameters:)`),
	/// each frontier position taking the entry of its row and pair, made with its callees' where none is yet.
	mutating func surface(of walk: MockConfigurationWalk, handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]]) -> MockWorldConfigurationSurface {
		var items = [MockWorldConfigurationSurface.Item]()
		for item in walk.items {
			switch item {
			case let .record(record):
				items.append(.record(record))
			case let .frontier(row, pair, parentConcreteType, walkOrder):
				let entry = entry(ofRow: row, reachedWith: pair, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
				items.append(.reference(.init(entry: entry, parentConcreteType: parentConcreteType, walkOrder: walkOrder)))
			}
		}
		return MockWorldConfigurationSurface(overridesFields: walk.overridesFields, items: items, pairsByFrontierVariant: walk.pairsByFrontierVariant)
	}

	/// Appends the records of `reference`'s entry and the entries beneath it, children first, on a stack, since a subtree can
	/// be as deep as the module has types.
	private func expand(_ reference: MockWorldConfigurationSurface.Reference, into records: inout [MockLowering.ConfigurationRecord], expanded: inout [Bool], skipsExpanded: Bool) {
		guard !(skipsExpanded && expanded[Int(reference.entry)]) else { return }
		expanded[Int(reference.entry)] = true
		var stack = [(entry: reference.entry, parentConcreteType: reference.parentConcreteType, walkOrder: reference.walkOrder, next: 0)]
		while let top = stack.last {
			let entry = entries[Int(top.entry)]
			if top.next < entry.callees.count {
				stack[stack.count - 1].next += 1
				let callee = entry.callees[top.next]
				guard !(skipsExpanded && expanded[Int(callee.entry)]) else { continue }
				expanded[Int(callee.entry)] = true
				stack.append((callee.entry, entry.concreteType, top.walkOrder + callee.walkOffset, 0))
				continue
			}
			stack.removeLast()
			if var record = entry.record {
				record.oneWayConstruction = record.oneWayConstruction.map { MockLowering.OneWayConstruction(placing: $0, beneath: top.parentConcreteType, walkOrder: top.walkOrder) }
				records.append(record)
			}
		}
	}

	/// What each bit of the pair a row's subtree reads: whether its own child fields, or a callee's canonical pair, change
	/// with it.
	private struct Reads {
		let requiresSendable: Bool
		let childrenAreBuiltForActorArgument: Bool
	}

	private struct Key: Hashable {
		let row: Int32
		let pair: Pair
	}

	/// The module's rows, and the shared graph they were made over, held apart from the shared graph's worlds and top
	/// graphs (`MockWorldsRows.shared`), which the configuration step does not read: the module holds these records until
	/// the roots are lowered, so holding the rows whole would keep every world's top graph through the tree roots' lowering.
	private let rows: [MockWorldsRows.Row]
	private let rowsGraph: TypeFactsGraph
	/// The callees of each row whose node the walk enters, by row ID.
	private let enteredCalleesByRow: [[Int32]]
	private var readsByRow: [Reads?]
	private var entryByKey = [Key: Int32]()

	/// `pair` with each bit `row`'s subtree does not read cleared.
	private func canonicalPair(of row: Int32, _ pair: Pair) -> Pair {
		let reads = readsByRow[Int(row)]
		return Pair(
			requiresSendable: pair.requiresSendable && reads?.requiresSendable == true,
			childrenAreBuiltForActorArgument: pair.childrenAreBuiltForActorArgument && reads?.childrenAreBuiltForActorArgument == true,
		)
	}

	/// The pair the walk carries into `callee`, a callee `parent`'s node enters, from `pair`, the pair it carries into
	/// `parent`'s node, as it derives a child frame's.
	private static func pair(ofCallee callee: Int32, carriedInto pair: Pair, in rows: [MockWorldsRows.Row], world: MockWorldsRowWorld) -> Pair {
		let calleeRow = rows[Int(callee)]
		return Pair(
			requiresSendable: pair.requiresSendable || builtRecord(of: calleeRow)?.isSendable == true || pair.childrenAreBuiltForActorArgument,
			childrenAreBuiltForActorArgument: NodeRecords.childrenAreBuiltForActorArgument(of: world.declaration(of: calleeRow.sharedVariant), isBuiltForActorArgument: pair.childrenAreBuiltForActorArgument, in: world),
		)
	}

	/// The keys of the entries of `key`'s row's entered callees, each reached with the pair its row's node hands it.
	private func calleeKeys(of key: Key, in world: MockWorldsRowWorld) -> [Key] {
		enteredCalleesByRow[Int(key.row)].map { callee in
			Key(row: callee, pair: canonicalPair(of: callee, Self.pair(ofCallee: callee, carriedInto: key.pair, in: rows, world: world)))
		}
	}

	/// The children of `row`'s node as its configuration reads them: every callee, or those whose edge from the node the
	/// module's configurations do not leave out (`MockWorldsRows.Row.calleesLeftOut`).
	private func children(ofRow row: Int32, leavingOutEdgesLeftOut: Bool, in world: MockWorldsRowWorld) -> [NodeRecords.MockConfigurationChild] {
		let callees = rows[Int(row)].callees
		let calleesLeftOut = rows[Int(row)].calleesLeftOut ?? []
		return callees.indices.compactMap { index in
			guard !(leavingOutEdgesLeftOut && calleesLeftOut[index]) else { return nil }
			let callee = callees[index]
			return .place(world.declaration(of: rows[Int(callee)].sharedVariant), record: Self.builtRecord(of: rows[Int(callee)]), isOverriddenByConfiguration: isOverriddenByConfigurationByRow[Int(callee)])
		}
	}

	/// The members of the configuration of `row`'s node, reached with `pair`, for the callees whose edge from the node the
	/// module's configurations do not leave out, as `NodeRecords.mockChildFieldSources(of:requiresSendable:childrenAreBuiltForActorArgument:in:childrenNamedApartInOverrides:)`
	/// makes them: a member for each child with a built record, and none for one without, a rename or a dependency
	/// nothing fulfills. No child is a call of another module's public mock, whose member that function can find missing,
	/// nor closes a cycle: the table shares no declaration that reaches either (`MockWorldsTable`), so a world keeps such a
	/// call in its own top graph.
	private func childFieldSources(ofRow row: Int32, with pair: Pair, in world: MockWorldsRowWorld) -> [MockLowering.ConfigurationRecord.ChildFieldSource] {
		let callees = rows[Int(row)].callees
		let calleesLeftOut = rows[Int(row)].calleesLeftOut ?? []
		return callees.indices.compactMap { index in
			let callee = callees[index]
			guard !calleesLeftOut[index], let record = Self.builtRecord(of: rows[Int(callee)]) else { return nil }
			return NodeRecords.mockBuiltChildFieldSource(of: world.declaration(of: rows[Int(callee)].sharedVariant), record: record, isOverriddenByConfiguration: isOverriddenByConfigurationByRow[Int(callee)], requiresSendable: pair.requiresSendable, childrenAreBuiltForActorArgument: pair.childrenAreBuiltForActorArgument, in: world)
		}
	}

	/// What `row`'s subtree makes of `pair`: its node's child fields, `nil` where it is not overridden by its
	/// configuration, and the canonical pair of each callee it enters.
	private func reading(ofRow row: Int32, with pair: Pair, in world: MockWorldsRowWorld) -> (fields: [MockLowering.ConfigurationRecord.ChildFieldSource]?, calleePairs: [Pair]) {
		let fields = isOverriddenByConfigurationByRow[Int(row)]
			? childFieldSources(ofRow: row, with: pair, in: world)
			: nil
		return (fields, calleeKeys(of: Key(row: row, pair: pair), in: world).map(\.pair))
	}

	/// Decides what each row of `row`'s subtree reads of the pair, callees first, on a stack.
	private mutating func settleReads(beneath row: Int32, in world: MockWorldsRowWorld) {
		var stack = readsByRow[Int(row)] == nil ? [(row: row, next: 0)] : []
		while let top = stack.last {
			let callees = enteredCalleesByRow[Int(top.row)]
			if top.next < callees.count {
				stack[stack.count - 1].next += 1
				if readsByRow[Int(callees[top.next])] == nil {
					stack.append((callees[top.next], 0))
				}
				continue
			}
			stack.removeLast()
			func reading(requiresSendable: Bool, childrenAreBuiltForActorArgument: Bool) -> (fields: [MockLowering.ConfigurationRecord.ChildFieldSource]?, calleePairs: [Pair]) {
				self.reading(ofRow: top.row, with: Pair(requiresSendable: requiresSendable, childrenAreBuiltForActorArgument: childrenAreBuiltForActorArgument), in: world)
			}
			func differ(_ first: (fields: [MockLowering.ConfigurationRecord.ChildFieldSource]?, calleePairs: [Pair]), _ second: (fields: [MockLowering.ConfigurationRecord.ChildFieldSource]?, calleePairs: [Pair])) -> Bool {
				first.fields != second.fields || first.calleePairs != second.calleePairs
			}
			let neither = reading(requiresSendable: false, childrenAreBuiltForActorArgument: false)
			let sendable = reading(requiresSendable: true, childrenAreBuiltForActorArgument: false)
			let actorArgument = reading(requiresSendable: false, childrenAreBuiltForActorArgument: true)
			let both = reading(requiresSendable: true, childrenAreBuiltForActorArgument: true)
			readsByRow[Int(top.row)] = Reads(
				requiresSendable: differ(neither, sendable) || differ(actorArgument, both),
				childrenAreBuiltForActorArgument: differ(neither, actorArgument) || differ(sendable, both),
			)
		}
	}

	/// Makes the entry of `key` whose callees' entries are `callees`.
	private mutating func makeEntry(of key: Key, callees: [Callee], in world: MockWorldsRowWorld, handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]]) -> Int32 {
		let declaration = world.declaration(of: rows[Int(key.row)].sharedVariant)
		var record: MockLowering.ConfigurationRecord?
		if isOverriddenByConfigurationByRow[Int(key.row)] {
			var made = NodeRecords.mockConfigurationRecord(of: declaration, childFieldSources: childFieldSources(ofRow: key.row, with: key.pair, in: world), in: world, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
			// Placed where an expansion reaches it.
			made.oneWayConstruction = NodeRecords.mockOneWayConstruction(of: declaration, children: children(ofRow: key.row, leavingOutEdgesLeftOut: false, in: world), parentConcreteType: nil, isBeneathCycleEdge: false, walkOrder: 0, in: world)
			record = made
		}
		let id = Int32(entries.count)
		entries.append(Entry(row: key.row, pair: key.pair, record: record, concreteType: world.scope(of: declaration).instantiable.concreteInstantiable.asSource, callees: callees))
		entryByKey[key] = id
		return id
	}

	/// The surface of a mock root that is one call of its own type's home, whose row is `row`
	/// (`MockHomes.ownHomeCall(of:fields:indent:)`), read from the module's rows with no world of the root's: its overrides'
	/// members are the child fields of the row's node reached from the root, and each callee the node enters is a frontier
	/// position beneath the root, as the walk of the root's clean world would reach it
	/// (`NodeRecords.mockConfigurationWalk(in:frontier:handWrittenMockDefaultParameters:)`). `nil` where a child field says
	/// no member yet.
	func ownHomeSurface(ofRow row: Int32) -> MockLowering.RootSurface? {
		let world = Self.world(of: rowsGraph)
		let rowRecord = rows[Int(row)]
		let rootPair = Pair(requiresSendable: false, childrenAreBuiltForActorArgument: NodeRecords.childrenAreBuiltForActorArgument(of: world.declaration(of: rowRecord.sharedVariant), isBuiltForActorArgument: false, in: world))
		guard let fieldSources = NodeRecords.mockChildFieldSources(of: children(ofRow: row, leavingOutEdgesLeftOut: true, in: world), requiresSendable: rootPair.requiresSendable, childrenAreBuiltForActorArgument: rootPair.childrenAreBuiltForActorArgument, in: world) else { return nil }
		var items = [NodeRecords.MockConfigurationItem]()
		var walkOrder = 0
		for callee in enteredCalleesByRow[Int(row)] {
			// A callee whose places are more than an `Int` counts gives no surface, as the walk of a world refuses at it.
			guard let calleeEnteredCount = enteredCountByRow[Int(callee)], let advancedWalkOrder = NodeRecords.walkOrder(walkOrder, advancedBy: calleeEnteredCount) else { return nil }
			items.append(.frontier(row: callee, pair: Self.pair(ofCallee: callee, carriedInto: rootPair, in: rows, world: world), parentConcreteType: nil, walkOrder: walkOrder))
			walkOrder = advancedWalkOrder
		}
		let builtCallees = rowRecord.callees.map { Self.builtRecord(of: rows[Int($0)]) }
		var surface = MockLowering.RootSurface(
			hasNodes: !rowRecord.callees.isEmpty,
			buildsPropertyNode: builtCallees.contains { $0 != nil },
			overridesFields: fieldSources.map(\.overridesField),
			configurations: [],
		)
		surface.cleanConfigurationWalk = MockConfigurationWalk(overridesFields: surface.overridesFields, items: items, pairsByFrontierVariant: [:])
		return surface
	}

	/// The shared graph, read with names that answer nothing: a configuration record reads no name of a mock root's but
	/// the edges the module's configurations leave out, which each row asked as it was made (`MockWorldsRows.Row.calleesLeftOut`).
	private static func world(of graph: TypeFactsGraph) -> MockWorldsRowWorld {
		MockWorldsRowWorld(graph: graph, names: LoggedMockRootNames(names: MockRootNames(), log: MockRootNamesLog()), publicMockCallParts: graph.publicMockCallParts)
	}

	/// The record of `row`'s place where it builds a property, the call of another module's public mock included.
	private static func builtRecord(of row: MockWorldsRows.Row) -> BuiltPlaceRecord? {
		guard case let .success(.built(record)) = row.content else { return nil }
		return record
	}
}

/// What a clean mock world's walk of its configured nodes makes (`NodeRecords.mockConfigurationSurface(in:rowByVariant:configurations:handWrittenMockDefaultParameters:)`):
/// the members of `mock()`'s overrides for the root's children, the top graph's own records in the order the walk
/// finishes them with a reference at each frontier position, and the pairs each frontier variant is reached with, in walk
/// order. It holds the world's own records and a reference per frontier position, for as long as its taker keeps it.
struct MockWorldConfigurationSurface: Sendable {
	/// A frontier position: the entry its row and pair take, the concrete type of the node that places it (`nil` beneath the
	/// root), and the walk order it is entered at.
	struct Reference: Sendable {
		let entry: Int32
		let parentConcreteType: String?
		let walkOrder: Int
	}

	enum Item: Sendable {
		case record(MockLowering.ConfigurationRecord)
		case reference(Reference)
	}

	let overridesFields: [MockLowering.OverridesField]
	let items: [Item]
	/// Each frontier variant of the world's top graph, with the pairs the walk reaches it with, in walk order.
	let pairsByFrontierVariant: [VariantID: [MockWorldsConfigurationRecords.Pair]]
}

/// What a clean mock world's walk of its configured nodes makes before it asks any row's entry
/// (`NodeRecords.mockConfigurationWalk(in:frontier:handWrittenMockDefaultParameters:)`): the members of `mock()`'s overrides
/// for the root's children, the walk's items, each frontier position its row with the pair its frame carries there, and
/// the pairs each frontier variant is reached with. A root's lowering makes it beside the other roots', reading the
/// module's configuration records without filling them; the module's one serial step takes each entry it names
/// (`MockWorldsConfigurationRecords.surface(of:handWrittenMockDefaultParameters:)`). It holds the world's own records and a
/// position per frontier variant, for as long as its root's lowering waits for that step.
struct MockConfigurationWalk: Sendable {
	let overridesFields: [MockLowering.OverridesField]
	let items: [NodeRecords.MockConfigurationItem]
	let pairsByFrontierVariant: [VariantID: [MockWorldsConfigurationRecords.Pair]]
}

extension NodeRecords {
	/// What a mock root whose clean world is `world` declares of its configured nodes (`MockWorldConfigurationSurface`),
	/// from its records, each frontier variant taking the entry of its row and the pair its frame carries there from
	/// `configurations` rather than descending: `nil` where a record does not say it yet.
	/// - Parameter rowByVariant: The row each variant of the top graph takes, `nil` for a variant of the world's own.
	func mockConfigurationSurface(
		in world: some NodeRecordSources & NodeRecordRootBody,
		rowByVariant: [Int32?],
		configurations: inout MockWorldsConfigurationRecords,
		handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]],
	) -> MockWorldConfigurationSurface? {
		guard let walk = mockConfigurationWalk(in: world, frontier: configurations.frontier(rowByVariant: rowByVariant), handWrittenMockDefaultParameters: handWrittenMockDefaultParameters) else { return nil }
		return configurations.surface(of: walk, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
	}

	/// The walk of a mock root whose clean world is `world` over its configured nodes (`MockConfigurationWalk`), each
	/// frontier variant `frontier` gives a row recorded with the pair its frame carries there rather than descending: `nil`
	/// where a record does not say it yet.
	func mockConfigurationWalk(
		in world: some NodeRecordSources & NodeRecordRootBody,
		frontier: MockConfigurationFrontier,
		handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]],
	) -> MockConfigurationWalk? {
		// As `mockRootSurface(in:handWrittenMockDefaultParameters:)` makes them, a frontier child's configuration its row's.
		guard let fieldSources = Self.mockChildFieldSources(of: mockConfigurationChildren(of: bodyEntries[Int(world.rootVariant)], in: world, frontier: frontier), requiresSendable: false, childrenAreBuiltForActorArgument: Self.childrenAreBuiltForActorArgument(of: world.rootDeclaration, isBuiltForActorArgument: false, in: world), in: world, childrenNamedApartInOverrides: Self.rootChildrenBoundUnderLabelBesideNameApart(in: world)),
		      let walked = mockConfigurationItems(in: world, frontier: frontier, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
		else { return nil }
		return MockConfigurationWalk(overridesFields: fieldSources.map(\.overridesField), items: walked.items, pairsByFrontierVariant: walked.pairsByFrontierVariant)
	}
}

extension MockLowering.OneWayConstruction {
	/// `construction`, read where an entry of the mock worlds' rows holds it, placed beneath the node of
	/// `parentConcreteType` at `walkOrder`, with no edge in `cycleEdges` above it (`MockWorldsConfigurationRecords`).
	init(placing construction: Self, beneath parentConcreteType: String?, walkOrder: Int) {
		property = construction.property
		self.parentConcreteType = parentConcreteType
		customMockName = construction.customMockName
		isExtensionBased = construction.isExtensionBased
		requirements = construction.requirements
		isBeneathCycleEdge = false
		self.walkOrder = walkOrder
	}
}

extension MockLowering.ConfigurationRecord {
	/// The record, a record beneath a repeated ancestor naming each nested child's record by its position among the records
	/// an expansion makes rather than by its item's (`positionOfItem`).
	fileprivate func renumberingNestedChildren(byPositionOfItem positionOfItem: [Int]) -> Self {
		var record = self
		record.beneathRepeatedAncestor = beneathRepeatedAncestor.map { beneath in .init(readsConfiguration: beneath.readsConfiguration, isPublicMock: beneath.isPublicMock, nestedChildren: beneath.nestedChildren.map { .init(concreteType: $0.concreteType, recordIndex: $0.recordIndex.map { positionOfItem[$0] }) }) }
		return record
	}
}
