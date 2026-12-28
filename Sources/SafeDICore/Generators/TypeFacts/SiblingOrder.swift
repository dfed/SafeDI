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

/// What the folds of a world's graph compare of its properties, by the property ID of the tables the world numbers its
/// properties in (`TypeFactsModuleTables`): each property's label, its unwrapped form, the instance a lazy wrapper creates,
/// whether it is an instantiator of any kind, the forms a receive of it only if available reads
/// (`Property.formsReadByOnlyIfAvailableReceive`) and the forms a declaration of it provides
/// (`CycleParameter.forms(providedBy:)`), each a run in one flat column. Made once per property of the tables, from the
/// properties' spellings, so no fold reads one, and published in runs every world of the tables shares
/// (`TypeFactsModuleTables.publishedPropertyFacts(hashed:)`).
struct TypeFactsPropertyFacts: Sendable {
	private(set) var labels = TypeFactsSharedValues<Int32>()
	private(set) var unwrapped = TypeFactsSharedValues<Int32>()
	private(set) var isOptional = TypeFactsSharedValues<Bool>()
	/// The instance a lazily instantiated property creates, which a receive by value reads, or -1.
	private(set) var instances = TypeFactsSharedValues<Int32>()
	private(set) var isBuilder = TypeFactsSharedValues<Bool>()
	/// Where each property's run of forms read starts in `formsRead`: the run ends where the next property's starts, or at
	/// the column's end.
	private(set) var formsReadStarts = TypeFactsSharedValues<Int32>()
	private(set) var formsRead = TypeFactsSharedValues<Int32>()
	/// Where each property's run of forms provided starts in `formsProvided`, as `formsReadStarts`.
	private(set) var formsProvidedStarts = TypeFactsSharedValues<Int32>()
	private(set) var formsProvided = TypeFactsSharedValues<Int32>()
	/// Whether the world that reads the facts compares forms: without, each property's runs of forms are empty, since
	/// nothing compares them.
	var comparesForms = true

	/// How many properties the facts describe.
	var count: Int {
		labels.count
	}

	/// The facts extended by those of the properties after the last they describe, made of each property's columns, with
	/// each property's forms read and provided as runs of `formsRead` and `formsProvided` of the counts given.
	mutating func append(
		labels: [Int32],
		unwrapped: [Int32],
		isOptional: [Bool],
		instances: [Int32],
		isBuilder: [Bool],
		formsRead: [Int32],
		formsReadCounts: [Int32],
		formsProvided: [Int32],
		formsProvidedCounts: [Int32],
	) {
		self.labels.append(contentsOf: labels[...])
		self.unwrapped.append(contentsOf: unwrapped[...])
		self.isOptional.append(contentsOf: isOptional[...])
		self.instances.append(contentsOf: instances[...])
		self.isBuilder.append(contentsOf: isBuilder[...])
		func appendRuns(_ forms: [Int32], counts: [Int32], to column: inout TypeFactsSharedValues<Int32>, starts: inout TypeFactsSharedValues<Int32>) {
			var runStarts = [Int32]()
			runStarts.reserveCapacity(counts.count)
			var start = Int32(column.count)
			for count in counts {
				runStarts.append(start)
				start += count
			}
			starts.append(contentsOf: runStarts[...])
			column.append(contentsOf: forms[...])
		}
		appendRuns(formsRead, counts: formsReadCounts, to: &self.formsRead, starts: &formsReadStarts)
		appendRuns(formsProvided, counts: formsProvidedCounts, to: &self.formsProvided, starts: &formsProvidedStarts)
	}

	func formsRead(by property: Int32) -> Slice<TypeFactsSharedValues<Int32>> {
		formsRead[run(of: property, starts: formsReadStarts, columnCount: formsRead.count)]
	}

	func formsProvided(by property: Int32) -> Slice<TypeFactsSharedValues<Int32>> {
		formsProvided[run(of: property, starts: formsProvidedStarts, columnCount: formsProvided.count)]
	}

	/// `ScopeGenerator.provides(_:aFormReadBy:)`: whether a declaration of `declared` provides a form a receive of
	/// `fulfilling` only if available reads.
	func provides(_ declared: Int32, aFormReadBy fulfilling: Int32) -> Bool {
		let provided = formsProvided(by: declared)
		return formsRead(by: fulfilling).contains(where: provided.contains)
	}

	/// The same facts with each column as one run of exactly its count (`TypeFactsSharedValues.compacted()`).
	func compacted() -> Self {
		var compacted = self
		compacted.labels = labels.compacted()
		compacted.unwrapped = unwrapped.compacted()
		compacted.isOptional = isOptional.compacted()
		compacted.instances = instances.compacted()
		compacted.isBuilder = isBuilder.compacted()
		compacted.formsReadStarts = formsReadStarts.compacted()
		compacted.formsRead = formsRead.compacted()
		compacted.formsProvidedStarts = formsProvidedStarts.compacted()
		compacted.formsProvided = formsProvided.compacted()
		return compacted
	}

	private func run(of property: Int32, starts: TypeFactsSharedValues<Int32>, columnCount: Int) -> Range<Int> {
		guard comparesForms else { return 0..<0 }
		let next = Int(property) + 1
		return Int(starts[Int(property)])..<(next < starts.count ? Int(starts[next]) : columnCount)
	}
}

/// What each node's subtree receives from above it, the union facts the order of a scope's children reads: as
/// `ScopeGenerator`'s `receivedProperties`, `requiredReceivedProperties`, `onlyIfAvailableUnwrappedReceivedProperties` and
/// `requiredAliasFulfillingProperties` hold them, a row of property IDs per node. One fold per row over the world's graph,
/// each a least fixed point per component (`ReadsFromAbove`), so a node on a cycle receives what its cycle receives.
/// What the calls of other modules' public mocks in each node's subtree receive only if available, apart from every other
/// receiver, and what they pass, each folded from above as `TypeFactsReceives.received` is: the world's answer to which
/// `T? = nil` overrides `mock()` takes only for calls, and which of those a call passes, as the generator folds them
/// (`ScopeGenerator.publicMockCallReceives(children:ownDependencies:publicMockCall:ownReceivedProperties:propertiesToDeclare:forwardedProperties:)`).
/// A property is received only by calls at a node where some call's receive of it reaches the node and no other
/// receive does: a receive no node beneath it provides reaches every node above it up to one that provides it, so a
/// property another receiver receives anywhere in the subtree is the other receiver's at every node it reaches.
struct PublicMockCallReceiveRows: Sendable {
	/// What each node's subtree receives only if available, read by a call of another module's public mock.
	let receivedOnlyIfAvailableByCalls: BitRows
	/// What each node's subtree receives only if available, read by any receiver but such a call.
	let receivedOnlyIfAvailableByOthers: BitRows
	/// What each node's subtree requires (`TypeFactsReceives.required`).
	let required: BitRows
	/// What each node's subtree passes to the public mocks it calls of what they receive only if available.
	let passedByCalls: BitRows
	/// What each node's subtree, the fills of its calls included, passes, of the same, from a call built inside a `@Sendable`
	/// function: a mock binds no override of such a value, which the function could not capture
	/// (`ScopeGenerator.passedByPublicMockCallLabelsReadInsideSendableFunctions(of:)`).
	let passedInsideSendableFunctions: BitRows
	/// What each node's subtree receives of what the functions of a loop hand on to such a call
	/// (`TypeFactsGraph.receivesOfCallsHandedOnInLoops`), or `nil` where no loop does: a mock does bind an override of it.
	let handedOnInLoops: BitRows?

	/// What only the calls in the subtree of `node` receive, by the world's property ID.
	func receivedOnlyByCalls(inRow node: Int) -> Set<Int32> {
		var properties = Set(receivedOnlyIfAvailableByCalls.columns(inRow: node))
		guard !properties.isEmpty else { return [] }
		properties.subtract(receivedOnlyIfAvailableByOthers.columns(inRow: node))
		properties.subtract(required.columns(inRow: node))
		return properties
	}

	/// Of what only the calls in the subtree of `node` receive (`receivedOnlyByCalls`), what some call passes, by the
	/// world's property ID.
	func passedByCalls(inRow node: Int, receivedOnlyByCalls: Set<Int32>) -> Set<Int32> {
		guard !receivedOnlyByCalls.isEmpty else { return [] }
		return receivedOnlyByCalls.intersection(passedByCalls.columns(inRow: node))
	}

	/// Of what `isPassedByCall` says some call passes that a mock takes a value of, what a call in the subtree of `node`
	/// built inside a `@Sendable` function passes, in a fill or not, by the world's property ID.
	func passedInsideSendableFunctions(inRow node: Int, where isPassedByCall: (Int32) -> Bool) -> [Int32] {
		passedInsideSendableFunctions.columns(inRow: node).filter { isPassedByCall($0) && handedOnInLoops?.contains($0, inRow: node) != true }
	}
}

struct TypeFactsReceives: Sendable {
	let received: BitRows
	let required: BitRows
	/// What each node's subtree requires from above it with the receives inside fills counted, as a seam's
	/// `requiredReceivedProperties` holds them: the fold of `required` along every edge, fill edges included. Sibling
	/// order reads `required`, whose fold leaves fills out.
	let requiredIncludingFills: BitRows
	/// The rows only a world with fills holds, `nil` in a world without: for each fill edge, by its position among the
	/// graph's edges, what the fill binds from the site's scope struct
	/// (`ScopeGenerator.structBindings(ofFillOf:passedByPublicMockCall:labelsSomeInnerRouteLacks:handedMemoByLabel:)`), each
	/// property with its optional forms, all of it and the part that hides the fill's reads from the caller; and for each
	/// node, what its subtree receives only if available from above it with the receives inside fills counted, along fill
	/// edges as `requiredIncludingFills` folds them, which `receivedIncludingFills(inRow:)` reads.
	let fillRows: (bound: BitRows, hiddenFromCaller: BitRows, onlyIfAvailableIncludingFills: BitRows)?
	let onlyIfAvailableUnwrapped: BitRows
	let requiredAliasFulfilling: BitRows
	/// What only the calls of other modules' public mocks in each node's subtree receive, and what they pass; `nil` in a
	/// world that calls no public mock.
	var publicMockCallRows: PublicMockCallReceiveRows?
	/// At a mock root's level, what the root receives only at places that a declaration of the label in another form or a
	/// pin leaves `nil`, unwrapped, in increasing ID order: the mock offers it, as 2.4.6 does, and nothing reads it.
	var offeredUnread = [Int32]()
	/// Those of `offeredUnread` for whose label the mock binds a builder that a loop stands beside
	/// (`offersUnreadBesideLoop(ofLabelOf:isOnLoop:mockReachesLoop:)`), and all of them where the mock’s tree calls another
	/// module’s public mock that takes a builder, or takes builders for its own places.
	var offeredUnreadBesideLoop = [Int32]()

	/// What the subtree of `node` receives from above it with the receives inside fills counted, as the generator's
	/// `receivedProperties` holds them, where a seam call's fills are among its children: `received`, in a world without
	/// fills. In increasing ID order, each once.
	func receivedIncludingFills(inRow node: Int) -> [Int32] {
		guard let fillRows else { return received.columns(inRow: node) }
		return Array(Set(requiredIncludingFills.columns(inRow: node) + fillRows.onlyIfAvailableIncludingFills.columns(inRow: node))).sorted()
	}

	/// The properties a fill binds from the site's scope struct along `edge`, in increasing ID order: none along an edge
	/// that is no fill's.
	func boundFromScopeStruct(atEdge edge: Int) -> [Int32] {
		fillRows?.bound.columns(inRow: edge) ?? []
	}

	/// Those of `boundFromScopeStruct(atEdge:)` that hide the fill's reads of them from the caller, which the fold
	/// including fills leaves out along the edge.
	func hiddenFromCaller(atEdge edge: Int) -> [Int32] {
		fillRows?.hiddenFromCaller.columns(inRow: edge) ?? []
	}

	var wordCount: Int {
		received.wordCount + required.wordCount + requiredIncludingFills.wordCount + (fillRows.map { $0.bound.wordCount + $0.hiddenFromCaller.wordCount + $0.onlyIfAvailableIncludingFills.wordCount } ?? 0) + onlyIfAvailableUnwrapped.wordCount + requiredAliasFulfilling.wordCount
	}
}

/// The order a scope builds its children in, and the loops of builders among them, as `ScopeGenerator`'s
/// `orderedPropertyToGenerateIndices` and `receivedBuilderLoops` work them out at each place, here once per node from its
/// children's union facts. Works on IDs only.
enum SiblingOrder {
	/// One child of a scope, in the order the scope lists its children.
	struct Child: Sendable {
		/// The world's ID of the property the child is built as.
		let property: Int32
		/// The instance the child's declaration offers by value (`declaredLazilyInstantiatedInstanceProperty`), or -1.
		let instance: Int32
		/// The row of the child's union facts: its node, or its place among the children where only their rows were read.
		var node: Int32
		let isAlias: Bool
		let isErasedAlias: Bool
		/// For an alias received only if available, the world's ID of its fulfilling property, or -1.
		let onlyIfAvailableAliasFulfilling: Int32
		/// When the child starts, for what it holds of the world's places.
		let start: Start
		var isCarrier: Bool {
			start != .withSiblings
		}

		/// The child that the edge to `target` of `graph` builds, from the world's columns.
		///
		/// - Parameter row: The row of its union facts; its node where `nil`.
		init(of target: Int, atRow row: Int32? = nil, in graph: OrderedGraph<TypeFactsDeclaration>, nodeProperties: [Int32], childProperties: [(instance: Int32, aliasFulfilling: Int32)], start: Start) {
			let key = graph.nodes[target].key
			property = nodeProperties[target]
			instance = childProperties[target].instance
			node = row ?? Int32(target)
			isAlias = key.leaf == .alias
			isErasedAlias = key.leaf == .alias && key.erasedToConcreteExistential
			onlyIfAvailableAliasFulfilling = childProperties[target].aliasFulfilling
			self.start = start
		}
	}

	/// When a child starts among its siblings.
	enum Start: Int, Comparable, CaseIterable {
		/// In the order declared, before every child that leads to a place.
		case withSiblings
		/// After those: a child whose tree meets a place only past the type that declares the child, built again further
		/// around a cycle, and only through a fill of another library's place, or, in a library, only through a fill that a call
		/// further up is making already.
		case afterSiblings
		/// Last: a child that holds a place or leads to one.
		case last

		static func < (left: Start, right: Start) -> Bool {
			left.rawValue < right.rawValue
		}
	}

	struct Result {
		/// The children's indices in the order they are built.
		var orderedIndices = [Int]()
		/// The children's indices in the order they are listed inline, where carriers start in no particular place: the
		/// order with no child taken as a carrier, made only where some child is one, from the same graph and loops.
		var inlineOrderedIndices: [Int]?
		/// For each child, the index of the first member of the loop of builders it is on, or -1.
		var loopByChild = [Int]()
		/// For each child on a loop, the indices of the members its tree receives inside the loop, itself among them where
		/// its tree receives its own property, which its builder function rebinds (`ScopeGenerator`'s
		/// `reboundPropertiesByChildIndex`); empty for every other child.
		var reboundByChild = [[Int]]()
		/// The children on a loop that a sibling outside their loop, or a rename, reads: the rest are read only inside their
		/// loop (`ScopeGenerator`'s `loopMembersReadOnlyInsideTheirLoop()`). Only a generated child reads: a child that lists
		/// a property a sibling lists before it is never built.
		var readOutsideTheirLoop = Set<Int>()
	}

	/// - Parameter waits: By a child's property, the siblings it waits on besides those its own tree reads, by theirs.
	static func order(of children: [Child], receives: TypeFactsReceives, facts: TypeFactsPropertyFacts, waits: [Int32: Set<Int32>] = [:]) -> Result {
		var result = Result()
		let graph = siblingGraph(of: children, receives: receives, facts: facts)
		let found = loops(of: children, graph: graph, facts: facts)
		let loops = found.loopByChild
		result.loopByChild = loops
		result.reboundByChild = found.reboundByChild
		if loops.contains(where: { $0 >= 0 }) {
			let firstListingIndices = Set(graph.siblings.map(\.index))
			for (index, dependencies) in graph.dependencies.enumerated() where firstListingIndices.contains(index) || children[index].property < 0 {
				for dependency in dependencies where children[index].isAlias || loops[dependency] != loops[index] {
					result.readOutsideTheirLoop.insert(dependency)
				}
			}
		}
		// One child, or none, has no sibling to order against, but can be a loop of its own.
		guard children.count > 1 else {
			result.orderedIndices = Array(children.indices)
			if children.contains(where: \.isCarrier) {
				result.inlineOrderedIndices = result.orderedIndices
			}
			return result
		}
		// A loop is ordered as one unit, named by its first member, whose members follow in declaration order, renames last.
		let unitByIndex = children.indices.map { loops[$0] >= 0 ? loops[$0] : $0 }
		var membersByUnit = [Int: [Int]]()
		for index in children.indices where loops[index] >= 0 && !children[index].isAlias {
			membersByUnit[unitByIndex[index], default: []].append(index)
		}
		for index in children.indices where loops[index] >= 0 && children[index].isAlias {
			membersByUnit[unitByIndex[index], default: []].append(index)
		}
		var dependencies = graph.dependencies
		if !waits.isEmpty {
			dependencies = Self.dependencies(dependencies, waitingOn: waits, of: children, indexByProperty: Dictionary(graph.siblings.lazy.map { ($0.property, $0.index) }, uniquingKeysWith: { first, _ in first }))
		}
		if !membersByUnit.isEmpty {
			var unitDependencies = children.indices.map { _ in Set<Int>() }
			for index in children.indices {
				for dependency in dependencies[index] where unitByIndex[dependency] != unitByIndex[index] {
					unitDependencies[unitByIndex[index]].insert(unitByIndex[dependency])
				}
			}
			dependencies = unitDependencies
		}
		let listedStartIndices = children.indices.map { unitByIndex[$0] }
		if children.contains(where: \.isCarrier) {
			let carriers = children.indices.filter { children[$0].isCarrier }
			let starts = children.indices.map { index in carriers.reduce(into: Start.withSiblings) { start, carrier in
				if children[carrier].start > start, reaches(unitByIndex[carrier], from: unitByIndex[index], dependencies) {
					start = children[carrier].start
				}
			} }
			let startIndices = Start.allCases.flatMap { start in children.indices.filter { starts[$0] == start }.map { unitByIndex[$0] } }
			result.orderedIndices = orderedIndices(startingFrom: startIndices, of: children, graph: graph, unitByIndex: unitByIndex, dependencies: dependencies, membersByUnit: membersByUnit)
			result.inlineOrderedIndices = orderedIndices(startingFrom: listedStartIndices, of: children, graph: graph, unitByIndex: unitByIndex, dependencies: dependencies, membersByUnit: membersByUnit)
		} else {
			result.orderedIndices = orderedIndices(startingFrom: listedStartIndices, of: children, graph: graph, unitByIndex: unitByIndex, dependencies: dependencies, membersByUnit: membersByUnit)
		}
		return result
	}

	/// The children's indices in build order: from each of `startIndices` in turn, each unit after the units it depends on.
	private static func orderedIndices(startingFrom startIndices: [Int], of children: [Child], graph: Graph, unitByIndex: [Int], dependencies: [Set<Int>], membersByUnit: [Int: [Int]]) -> [Int] {
		var orderedIndices = [Int]()
		orderedIndices.reserveCapacity(children.count)
		var isUnfulfilled = children.map { $0.property < 0 }
		for sibling in graph.siblings {
			isUnfulfilled[unitByIndex[sibling.index]] = true
		}
		for start in startIndices where isUnfulfilled[start] {
			isUnfulfilled[start] = false
			// Most children wait on no sibling and are on no loop, so they are listed without a path.
			guard !dependencies[start].isEmpty || membersByUnit[start] != nil else {
				orderedIndices.append(start)
				continue
			}
			var path = [(index: start, dependencies: dependencies[start].sorted(), next: 0)]
			while let (index, sortedDependencies, next) = path.last {
				if next < sortedDependencies.count {
					path[path.count - 1].next += 1
					let dependency = sortedDependencies[next]
					if isUnfulfilled[dependency] {
						isUnfulfilled[dependency] = false
						path.append((index: dependency, dependencies: dependencies[dependency].sorted(), next: 0))
					}
				} else {
					if let members = membersByUnit[index] {
						orderedIndices.append(contentsOf: members)
					} else {
						orderedIndices.append(index)
					}
					path.removeLast()
				}
			}
		}
		return orderedIndices
	}

	/// `ScopeGenerator.SiblingGraph` over IDs.
	struct Graph {
		var siblings = [(property: Int32, instance: Int32, index: Int)]()
		var dependencies = [Set<Int>]()
		var receivesLeftNil = [(receiver: Int, sibling: Int)]()
		var childrenRequiringThemselves = Set<Int>()
	}

	/// `ScopeGenerator.siblingGraph(of:requiredOnlyIfAvailableAliasProperties:)`, from the children's union facts.
	static func siblingGraph(of children: [Child], receives: TypeFactsReceives, facts: TypeFactsPropertyFacts) -> Graph {
		var graph = Graph()
		graph.siblings.reserveCapacity(children.count)
		var siblingIndexByProperty = [Int32: Int](minimumCapacity: children.count)
		for (index, child) in children.enumerated() where child.property >= 0 && siblingIndexByProperty[child.property] == nil {
			siblingIndexByProperty[child.property] = index
			graph.siblings.append((child.property, child.instance, index))
		}
		var lazySiblingsByInstance = [Int32: [Int]]()
		for sibling in graph.siblings where sibling.instance >= 0 && siblingIndexByProperty[sibling.instance] == nil {
			lazySiblingsByInstance[sibling.instance, default: []].append(sibling.index)
		}
		// Made on the first lookup, as is `siblingPositionsByReadProperty` below: a scope whose children read no alias or
		// receive only if available, as most small worlds' scopes are, makes neither.
		lazy var siblingsByLabel: [Int32: [(property: Int32, index: Int)]] = {
			var siblingsByLabel = [Int32: [(property: Int32, index: Int)]]()
			for sibling in graph.siblings {
				siblingsByLabel[facts.labels[Int(sibling.property)], default: []].append((sibling.property, sibling.index))
			}
			return siblingsByLabel
		}()
		graph.dependencies = children.enumerated().map { childIndex, child in
			var dependencies = Set<Int>()
			let node = Int(child.node)
			func waitOn(_ property: Int32) {
				if let sibling = siblingIndexByProperty[property] {
					dependencies.insert(sibling)
				} else if let lazySiblings = lazySiblingsByInstance[property] {
					dependencies.formUnion(lazySiblings)
				}
			}
			for property in receives.received.columns(inRow: node) where !receives.onlyIfAvailableUnwrapped.contains(facts.unwrapped[Int(property)], inRow: node) {
				waitOn(property)
			}
			for property in receives.required.columns(inRow: node) where facts.isOptional[Int(property)] {
				waitOn(facts.unwrapped[Int(property)])
			}
			for property in receives.requiredAliasFulfilling.columns(inRow: node) {
				for sibling in siblingsByLabel[facts.labels[Int(property)], default: []] where sibling.index != childIndex && facts.provides(sibling.property, aFormReadBy: property) {
					dependencies.insert(sibling.index)
				}
			}
			if dependencies.remove(childIndex) != nil {
				graph.childrenRequiringThemselves.insert(childIndex)
			}
			return dependencies
		}
		// An alias received only if available that a child's tree requires is built after the sibling it is bound from.
		func isRequiredByChild(_ property: Int32) -> Bool {
			children.contains { child in
				let node = Int(child.node)
				return receives.required.contains(property, inRow: node)
					|| receives.requiredAliasFulfilling.columns(inRow: node).contains { facts.labels[Int($0)] == facts.labels[Int(property)] && facts.provides(property, aFormReadBy: $0) }
			}
		}
		for (index, child) in children.enumerated() where child.isAlias && child.onlyIfAvailableAliasFulfilling >= 0 && isRequiredByChild(child.property) {
			let fulfilling = child.onlyIfAvailableAliasFulfilling
			for sibling in siblingsByLabel[facts.labels[Int(fulfilling)], default: []] where facts.provides(sibling.property, aFormReadBy: fulfilling) {
				graph.dependencies[index].insert(sibling.index)
			}
		}
		// The siblings each property a receive only if available reads names, by the sibling's unwrapped property and by the
		// instance it wraps, each list in the siblings' order: a child looks up the few its row reads rather than testing every
		// sibling, which made the order quadratic in a scope's children.
		lazy var siblingPositionsByReadProperty: [Int32: [Int]] = {
			var siblingPositionsByReadProperty = [Int32: [Int]]()
			for (position, sibling) in graph.siblings.enumerated() {
				siblingPositionsByReadProperty[facts.unwrapped[Int(sibling.property)], default: []].append(position)
				if sibling.instance >= 0, sibling.instance != facts.unwrapped[Int(sibling.property)] {
					siblingPositionsByReadProperty[sibling.instance, default: []].append(position)
				}
			}
			return siblingPositionsByReadProperty
		}()
		for considersAliases in [true, false] {
			for (index, child) in children.enumerated() where (child.onlyIfAvailableAliasFulfilling >= 0) == considersAliases {
				let node = Int(child.node)
				var positions = Set<Int>()
				for property in receives.onlyIfAvailableUnwrapped.columns(inRow: node) {
					positions.formUnion(siblingPositionsByReadProperty[property, default: []])
				}
				GenerationWork.record(1 + positions.count, by: .orderingSiblings)
				for sibling in positions.sorted().map({ graph.siblings[$0] }) {
					if reaches(index, from: sibling.index, graph.dependencies) {
						graph.receivesLeftNil.append((receiver: index, sibling: sibling.index))
					} else {
						graph.dependencies[index].insert(sibling.index)
					}
				}
			}
		}
		return graph
	}

	/// `ScopeGenerator.receivedBuilderLoops(of:requiredOnlyIfAvailableAliasProperties:)`: for each child, the first member
	/// of its loop of builders, or -1, and the members it rebinds.
	static func loops(of children: [Child], graph: Graph, facts: TypeFactsPropertyFacts) -> (loopByChild: [Int], reboundByChild: [[Int]]) {
		var loopByChild = [Int](repeating: -1, count: children.count)
		var reboundByChild = [[Int]](repeating: [], count: children.count)
		let isBuilder = children.map { child -> Bool in
			guard child.property >= 0, facts.isBuilder[Int(child.property)] else { return false }
			guard child.isAlias else { return true }
			guard !child.isErasedAlias else { return false }
			guard child.onlyIfAvailableAliasFulfilling >= 0 else { return true }
			let fulfilling = child.onlyIfAvailableAliasFulfilling
			return children.contains { sibling in
				!sibling.isAlias && sibling.property >= 0
					&& facts.labels[Int(sibling.property)] == facts.labels[Int(fulfilling)]
					&& facts.isBuilder[Int(sibling.property)]
					&& facts.provides(sibling.property, aFormReadBy: fulfilling)
			}
		}
		guard isBuilder.contains(true) else { return (loopByChild, reboundByChild) }
		let candidates = graph.receivesLeftNil.filter { isBuilder[$0.receiver] && isBuilder[$0.sibling] }
		guard !candidates.isEmpty || !graph.childrenRequiringThemselves.isEmpty || graph.dependencies.indices.contains(where: { isBuilder[$0] && graph.dependencies[$0].contains { isBuilder[$0] } }) else {
			return (loopByChild, reboundByChild)
		}
		func components(of arrows: [Set<Int>]) -> (componentByIndex: [Int], holdsOnlyBuilders: (Int) -> Bool) {
			let componentByIndex = ScopeGenerator.stronglyConnectedComponents(of: arrows)
			var holdsOnlyBuilders = [Int: Bool]()
			for index in children.indices {
				holdsOnlyBuilders[componentByIndex[index]] = holdsOnlyBuilders[componentByIndex[index], default: true] && isBuilder[index]
			}
			let held = holdsOnlyBuilders
			return (componentByIndex, { held[componentByIndex[$0]] == true })
		}
		var arrowsWithEveryCandidate = graph.dependencies
		for candidate in candidates where candidate.receiver != candidate.sibling {
			arrowsWithEveryCandidate[candidate.receiver].insert(candidate.sibling)
		}
		let candidateComponents = components(of: arrowsWithEveryCandidate)
		var givenArrows = graph.dependencies
		var givenSelfArrows = graph.childrenRequiringThemselves
		for candidate in candidates
			where candidate.receiver == candidate.sibling
			|| (candidateComponents.componentByIndex[candidate.receiver] == candidateComponents.componentByIndex[candidate.sibling]
				&& candidateComponents.holdsOnlyBuilders(candidate.receiver))
		{
			if candidate.receiver == candidate.sibling {
				givenSelfArrows.insert(candidate.receiver)
			} else {
				givenArrows[candidate.receiver].insert(candidate.sibling)
			}
		}
		let (componentByIndex, isOnLoop) = components(of: givenArrows)
		var componentHoldsArrow = Set<Int>()
		for index in children.indices where isOnLoop(index) {
			let rebindsSibling = givenArrows[index].contains { componentByIndex[$0] == componentByIndex[index] && children[$0].property >= 0 }
			if rebindsSibling || (givenSelfArrows.contains(index) && children[index].property >= 0) {
				componentHoldsArrow.insert(componentByIndex[index])
			}
		}
		var firstMemberByComponent = [Int: Int]()
		for index in children.indices where isOnLoop(index) && componentHoldsArrow.contains(componentByIndex[index]) {
			let firstMember = firstMemberByComponent[componentByIndex[index]] ?? index
			firstMemberByComponent[componentByIndex[index]] = firstMember
			loopByChild[index] = firstMember
			var rebound = givenArrows[index].filter { componentByIndex[$0] == componentByIndex[index] && children[$0].property >= 0 }
			if givenSelfArrows.contains(index), children[index].property >= 0 {
				rebound.insert(index)
			}
			reboundByChild[index] = rebound.sorted()
		}
		return (loopByChild, reboundByChild)
	}

	/// `dependencies` with the siblings each child waits on at any declaration of the type, but for those that already wait on
	/// it: two siblings that wait on each other, each at another declaration, keep the order that the first finds.
	///
	/// A wait closes a cycle only between two children of one strongly connected component of all waits together. Which
	/// siblings wait on a child doesn’t change while the child’s own waits are added, so each such child asks once: the work
	/// grows with the children and their waits, and with those of a component for each child in it.
	private static func dependencies(
		_ dependencies: [Set<Int>],
		waitingOn waits: [Int32: Set<Int32>],
		of children: [Child],
		indexByProperty: [Int32: Int],
	) -> [Set<Int>] {
		let waitedOn = children.indices.map { index in
			(waits[children[index].property] ?? []).compactMap { indexByProperty[$0] }.filter { $0 != index && !dependencies[index].contains($0) }.sorted()
		}
		var visits = children.reduce(children.count) { $0 + (waits[$1.property]?.count ?? 0) }
		defer {
			GenerationWork.record(visits, by: .orderingSiblings)
		}
		guard waitedOn.contains(where: { !$0.isEmpty }) else { return dependencies }
		let componentByIndex = ScopeGenerator.stronglyConnectedComponents(of: zip(dependencies, waitedOn).map { $0.union($1) })
		var dependents = [[Int]](repeating: [], count: children.count)
		for (index, siblings) in dependencies.enumerated() {
			visits += 1 + siblings.count
			for sibling in siblings where componentByIndex[sibling] == componentByIndex[index] {
				dependents[sibling].append(index)
			}
		}
		var joined = dependencies
		for index in children.indices {
			let siblingsOutside = waitedOn[index].filter { componentByIndex[$0] != componentByIndex[index] }
			joined[index].formUnion(siblingsOutside)
			guard siblingsOutside.count < waitedOn[index].count else { continue }
			var waiting = Set([index])
			var toVisit = [index]
			while let next = toVisit.popLast() {
				visits += 1 + dependents[next].count
				toVisit += dependents[next].filter { waiting.insert($0).inserted }
			}
			for sibling in waitedOn[index] where componentByIndex[sibling] == componentByIndex[index] && !waiting.contains(sibling) {
				joined[index].insert(sibling)
				dependents[sibling].append(index)
			}
		}
		return joined
	}

	/// Whether `target` is reached from `start` over `arrows`.
	private static func reaches(_ target: Int, from start: Int, _ arrows: [Set<Int>]) -> Bool {
		var visited = Set<Int>()
		var toVisit = [start]
		while let index = toVisit.popLast() {
			guard index != target else { return true }
			for next in arrows[index] where visited.insert(next).inserted {
				toVisit.append(next)
			}
		}
		return false
	}
}
