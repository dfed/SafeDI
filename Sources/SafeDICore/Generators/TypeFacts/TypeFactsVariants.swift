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

/// Whether a body is built in plain code or inside a `@Sendable` function: what a variant is built in, beside its
/// answers.
enum VariantFamily: UInt8, Sendable {
	case plain
	case sendable
}

/// Where the answer a call hands its callee for one read comes from: the only per-call answer, since a variant keeps only
/// the key its callers share.
struct AnswerSource: Equatable, Sendable {
	enum Kind: UInt8, Sendable {
		/// Nothing answers the read: no declaration above binds it.
		case none
		/// The caller binds the read at the call's edge, with the declaration `payload` names, answering `answer`.
		case bound
		/// The caller's own answer to the same read, at the position `payload` names in the caller's run of keys.
		case passedThrough
	}

	static let none = AnswerSource(kind: .none, payload: -1, answer: -1)
	/// Nothing answers the read: the caller binds its label in no form the read takes, which hides every declaration above.
	static func hidden(by declaration: Int32) -> AnswerSource {
		AnswerSource(kind: .none, payload: declaration, answer: -1)
	}

	static func bound(_ declaration: Int32, answer: Int32) -> AnswerSource {
		AnswerSource(kind: .bound, payload: declaration, answer: answer)
	}

	static func passedThrough(_ position: Int32) -> AnswerSource {
		AnswerSource(kind: .passedThrough, payload: position, answer: -1)
	}

	let kind: Kind
	let payload: Int32
	/// The answer a bound source gives, as the caller interns it; -1 for the others, whose answer is the caller's own,
	/// found through the calls into the caller.
	let answer: Int32
}

/// What a node binds for a read at one of its edges: the answer by value, as the caller interns it (form, whether it is
/// still being built, `nil`), and the declaration that gives it.
struct VariantBinding: Equatable, Sendable {
	let answer: Int32
	let declaration: Int32
	/// Whether the declaration is in no form the callee reads, so the call answers the read none. The key stays the
	/// answer's, so no variant is told apart or shared for it.
	var isInNoFormRead = false
}

/// The bodies of a world: one variant per (node, family, answers to the node's reads from above, as `key` projects
/// them), found by a worklist from the root, or from the seeds of a graph called from outside it. A call edge hands its callee the caller's answers, replaced by what the
/// caller binds at that edge, projected onto the callee's reads; a key met again is the variant made before, which is
/// where a recursive type closes. It ends because answers are compared by value, never by the declaration that gave
/// them, and each node has finitely many.
///
/// Every fact is a column of 32-bit IDs: a variant's node, family and run of keys (one per read of its node's reads from
/// above, in read order: what its callers' answers share, never one caller's answer), and for each of its node's edges in order the variant it calls and the run of
/// sources of what that call hands. A variant's ID is its position, in the order the worklist first makes it, so it
/// orders deterministically with no sort. It holds those columns for as long as its owner keeps it.
///
/// In a world with loops of builders, a variant also holds the set of members it makes again, its first call's edge's
/// (`MadeAgainEdges.set(ofEdge:)`), whose identity tells variants apart beside the keys, and its loop context: what the
/// loop's parent hands each member it builds at its edges (family, the identity of the set each makes again, keys and
/// offered classes), interned once per parent variant. A made-again call is part of what the body emits, the call of the function its parent's body declares for the
/// member (check 32), so two parents that hand a member of the loop different answers call different variants of it, and
/// the members they build are told apart by the context; two parents that hand every member the same answers share them.
/// A member has at most one variant per variant of its parents, so their count stays linear. Its
/// made-again calls follow its edges' calls (`madeAgainCalls(of:)`): a call of each member of its set, the call of that
/// member's one function, so handed what the loop's parent binds at its edge to the member and the caller's own answers
/// for the rest.
struct TypeFactsVariants: Sendable {
	/// The bucket of a variant's key: its node, family and keys hashed.
	static func hash(_ node: Int32, _ family: VariantFamily, _ keys: [Int32]) -> Int {
		var hasher = Hasher()
		hasher.combine(node)
		hasher.combine(family)
		for key in keys {
			hasher.combine(key)
		}
		return hasher.finalize()
	}

	/// - Parameters:
	///   - rootAnswer: What answers each read of the root's reads from above: a seam's parameter, or `nil` for none.
	///   - binding: What a node binds for a read of the edge's target at the edge (the edge's position among every node's
	///     edges, `OrderedGraph.edgeOffset(of:)` plus its index), or `nil` where it binds nothing for it there and the
	///     caller's own answer passes through. A binding whose answer is -1 answers the read none there: the node hides it
	///     from above and hands no answer.
	///   - family: The family a call at the edge builds its callee in, given the caller's. A world whose bodies are one per
	///     node whatever encloses them (production: `@Sendable` is a mark folded over call edges)
	///     returns the caller's, so the root's `.plain` reaches every node; only seam contracts and mocks whose parameter
	///     types differ by family key on it.
	///   - key: The value of an answer to a read that a variant is told apart by, at a call of `target` (the root's own
	///     reads: 0). The two parameter rules live here: a difference a parameter can carry projects to one key. It is applied once, to an answer a call binds or to -1 for
	///     none, never to a key a call passes through, so it need not be idempotent: a key collapsed at one call reaches
	///     every callee below unchanged.
	///   - madeAgain: The world's made-again calls, `nil` for a world with no loop of builders.
	init(
		graph: OrderedGraph<some Hashable & Sendable>,
		reads: TypeFactsWorldReads,
		rootAnswer: (_ read: Int32) -> VariantBinding?,
		binding: (_ edge: Int, _ read: Int32) -> VariantBinding?,
		family: (_ edge: Int, _ callerFamily: VariantFamily) -> VariantFamily,
		key: (_ read: Int32, _ answer: Int32, _ target: Int32) -> Int32,
		handsOn: (_ read: Int32, _ callersKey: Int32, _ caller: Int32, _ target: Int32) -> Bool = { _, _, _, _ in true },
		madeAgain: MadeAgainEdges? = nil,
		bucket: (_ node: Int32, _ family: VariantFamily, _ keys: [Int32]) -> Int = TypeFactsVariants.hash,
		keepsCycleApartBeneathMember: Bool = false,
	) {
		var rootKeys = [Int32]()
		var rootSources = [AnswerSource]()
		reads.forEachColumn(inRow: 0) { read, _ in
			let answer = rootAnswer(read)
			rootKeys.append(key(read, answer?.answer ?? -1, 0))
			rootSources.append(answer.map { .bound($0.declaration, answer: $0.answer) } ?? .none)
		}
		self.init(graph: graph, reads: reads, seeds: [Seed(node: 0, family: .plain, keys: rootKeys, offered: [])], rootSources: rootSources, binding: binding, family: family, key: key, handsOn: handsOn, madeAgain: madeAgain, bucket: bucket, offeredClass: nil, keepsCycleApartBeneathMember: keepsCycleApartBeneathMember)
	}

	/// A body the worklist starts from where no root of the graph is: a call made from outside the graph, of `node` in
	/// `family`, with one key per read of the node's reads from above, in read order, which the caller interned in the
	/// graph's answers, and one class per read of what the call offers it (`offered`).
	struct Seed: Hashable, Sendable {
		let node: Int32
		let family: VariantFamily
		let keys: [Int32]
		/// Per read, in read order, the class of the outcome the caller's graph found for it (`OfferedClass`), which tells
		/// apart two seeds of one key whose callers' worlds give the read other outcomes.
		let offered: [UInt8]
	}

	/// The class of a read's outcome as a variant's calls decide it: nothing (`nil`), a statement of a seed's caller's
	/// root body (read before a `@Sendable` function or not, which the callee's family decides), or a parameter. A read
	/// whose channel keys the variant takes none. A seed's read takes the class of the outcome its caller's graph found; a
	/// read a call passes through takes the caller's, as it takes its key; a read bound inside the graph, which has no
	/// root body, takes a parameter's, and one nothing answers takes nothing's (`offeredClass`), so that only two calls
	/// whose outcomes would join to another outcome than either's are told apart: two classes never join to one.
	enum OfferedClass: UInt8 {
		case unclassed = 0
		case nothing
		case rootStatement
		case parameter
	}

	private init(
		graph: OrderedGraph<some Hashable & Sendable>,
		reads: TypeFactsWorldReads,
		seeds: [Seed],
		rootSources: [AnswerSource],
		binding: (_ edge: Int, _ read: Int32) -> VariantBinding?,
		family: (_ edge: Int, _ callerFamily: VariantFamily) -> VariantFamily,
		key: (_ read: Int32, _ answer: Int32, _ target: Int32) -> Int32,
		handsOn: (_ read: Int32, _ callersKey: Int32, _ caller: Int32, _ target: Int32) -> Bool = { _, _, _, _ in true },
		madeAgain: MadeAgainEdges?,
		bucket: (_ node: Int32, _ family: VariantFamily, _ keys: [Int32]) -> Int,
		offeredClass: ((_ read: Int32, _ isBound: Bool) -> OfferedClass)?,
		keepsCycleApartBeneathMember: Bool,
	) {
		var worklist = Worklist(tracksOffered: offeredClass != nil, rootSources: rootSources, keepsCycleApartBeneathMember: keepsCycleApartBeneathMember)
		worklist.run(seeds: seeds, graph: graph, reads: reads, binding: binding, family: family, key: key, handsOn: handsOn, madeAgain: madeAgain, bucket: bucket, offeredClass: offeredClass)
		self.init(finishing: worklist, graph: graph)
	}

	/// The variants `worklist` found, with whether each is called once, which is joined over every call into it: only
	/// once every seed is added (`TypeFactsGraph.SeededRounds`).
	init(finishing worklist: Worklist, graph: OrderedGraph<some Hashable & Sendable>) {
		let columns = worklist.columns
		var callsOfVariant = [Int32](repeating: 0, count: columns.nodes.count)
		for callee in columns.callees {
			callsOfVariant[Int(callee)] += 1
		}
		var isSeedVariant = [Bool](repeating: false, count: columns.nodes.count)
		for variant in worklist.seedVariants {
			isSeedVariant[Int(variant)] = true
		}
		isCalledOnce = columns.nodes.indices.map { variant in
			!isSeedVariant[variant] && callsOfVariant[variant] == 1 && !graph.isOnCycle(Int(columns.nodes[variant]))
		}
		seedVariants = worklist.seedVariants
		// No round adds to the variants after this, and a world keeps them until its root is lowered, so each column holds
		// its count and no more.
		var trimmed = columns
		trimmed.trimStorage()
		self.columns = trimmed
		work = worklist.work
	}

	/// The variants `worklist` found so far, between two rounds of seeds: every per-key fact, and no fact joined over the
	/// calls into a variant, which a later round can add to (`isCalledOnce` is empty).
	init(roundOf worklist: Worklist) {
		isCalledOnce = []
		seedVariants = worklist.seedVariants
		columns = worklist.columns
		work = worklist.work
	}

	/// The worklist that finds a graph's variants, kept between rounds of seeds: a round interns its seeds after every
	/// variant found before it and walks on from where the last round stopped, so every variant and call found before keeps
	/// its ID, and a variant a later seed's key equals is the one found before. A variant's keys, callees and sources are
	/// its key's alone, so a later round adds variants and never changes one found before; only the facts joined over the
	/// calls into a variant (`isCalledOnce`) wait for the last round (`init(finishing:graph:)`).
	///
	/// It holds the variants' columns, the buckets that intern them and the loop contexts, for as long as its owner keeps
	/// adding rounds: the mock worlds' shared graph's build (`TypeFactsGraph.SeededRounds`), or one initializer's.
	struct Worklist: Sendable {
		/// - Parameter keepsCycleApartBeneathMember: Whether a member made again keeps the nodes of its cycle beneath it
		///   apart from other variants of them (`run(seeds:graph:reads:binding:family:key:madeAgain:bucket:offeredClass:)`):
		///   a mock root's world's, whose records close a cycle on the nearest place of a member as 2.4.5's mock does. A
		///   production root's world shares them, as its records lay the shared loop out.
		init(tracksOffered: Bool, rootSources: [AnswerSource], keepsCycleApartBeneathMember: Bool = false) {
			columns = Columns(tracksOffered: tracksOffered)
			columns.rootSources = rootSources
			self.keepsCycleApartBeneathMember = keepsCycleApartBeneathMember
		}

		private let keepsCycleApartBeneathMember: Bool

		/// Interns `seeds` as variants and walks every variant not walked yet, the ones they reach included, to the end.
		mutating func run(
			seeds: [Seed],
			graph: OrderedGraph<some Hashable & Sendable>,
			reads: TypeFactsWorldReads,
			binding: (_ edge: Int, _ read: Int32) -> VariantBinding?,
			family: (_ edge: Int, _ callerFamily: VariantFamily) -> VariantFamily,
			key: (_ read: Int32, _ answer: Int32, _ target: Int32) -> Int32,
			handsOn: (_ read: Int32, _ callersKey: Int32, _ caller: Int32, _ target: Int32) -> Bool,
			madeAgain: MadeAgainEdges?,
			bucket: (_ node: Int32, _ family: VariantFamily, _ keys: [Int32]) -> Int,
			offeredClass: ((_ read: Int32, _ isBound: Bool) -> OfferedClass)?,
		) {
			if isClosed {
				// The last offsets the round before appended close its runs; this round's variants' runs follow theirs.
				columns.callOffsets.removeLast()
				columns.sourceOffsets.removeLast()
			}
			for seed in seeds {
				scratchKeys = seed.keys
				scratchOffered = seed.offered
				seedVariants.append(variant(of: seed.node, family: seed.family, set: 0, loopContext: -1, madeAgain: madeAgain, bucket: bucket))
			}
			while next < columns.nodes.count {
				let caller = next
				next += 1
				let node = Int(columns.nodes[caller])
				let callerFamily = columns.families[caller]
				columns.callOffsets.append(Int32(columns.callees.count))
				// The caller's loop context: what it hands each member it builds at an edge that makes a set again (family, the
				// identity of the set the member makes again, keys and offered classes), by member node in node order, interned,
				// so that parents of other types that hand the members alike share it.
				var loopContext: Int32 = -1
				if let madeAgain {
					scratchMembers.removeAll(keepingCapacity: true)
					for (edgeIndex, target) in graph.edges(from: node).enumerated() where madeAgain.set(ofEdge: graph.edgeOffset(of: node) + edgeIndex) != 0 {
						let edge = graph.edgeOffset(of: node) + edgeIndex
						answerCall(of: target, from: caller, of: node, binding: { binding(edge, $0) }, reads: reads, key: key, handsOn: handsOn, offeredClass: offeredClass)
						var answers = [target, Int32(family(edge, callerFamily).rawValue), madeAgain.identity(ofSet: madeAgain.set(ofEdge: edge))]
						answers.append(contentsOf: scratchKeys)
						answers.append(contentsOf: scratchOffered.lazy.map { Int32($0) })
						scratchMembers.append(answers)
					}
					if !scratchMembers.isEmpty {
						// A member's answers are one run per read of it, so two runs of one member compare by their contents.
						scratchMembers.sort { $0.lexicographicallyPrecedes($1) }
						scratchContext.removeAll(keepingCapacity: true)
						for answers in scratchMembers {
							scratchContext.append(contentsOf: answers)
						}
						if let interned = loopContextByAnswers[scratchContext] {
							loopContext = interned
						} else {
							loopContext = Int32(loopContextByAnswers.count)
							loopContextByAnswers[scratchContext] = loopContext
						}
					}
				}
				// A member that makes a set again is told apart from another variant of its node beneath its own place, so the
				// nodes of its cycle beneath it, down to the member's node met again, are too: a call there that closes the cycle
				// closes on the nearest place of the member's node, which differs between the two (`NodeRecords`' walk closes on
				// the place on the path), so one body cannot serve both.
				var beneathMember: (marker: Int32, node: Int32)?
				if keepsCycleApartBeneathMember, madeAgain != nil {
					if columns.sets[caller] != 0 {
						beneathMember = (-2 - Int32(caller), Int32(node))
					} else if columns.loopContexts[caller] <= -2 {
						beneathMember = (columns.loopContexts[caller], columns.nodes[Int(-2 - columns.loopContexts[caller])])
					}
				}
				for (edgeIndex, target) in graph.edges(from: node).enumerated() {
					let edge = graph.edgeOffset(of: node) + edgeIndex
					let marker: Int32 = if let beneathMember, target != beneathMember.node, graph.componentByNode[Int(target)] == graph.componentByNode[Int(beneathMember.node)], graph.isOnCycle(Int(target)) {
						beneathMember.marker
					} else {
						-1
					}
					appendCall(of: target, from: caller, of: node, family: { family(edge, callerFamily) }, set: madeAgain?.set(ofEdge: edge) ?? 0, loopContext: loopContext, beneathMember: marker, binding: { binding(edge, $0) }, reads: reads, key: key, handsOn: handsOn, madeAgain: madeAgain, bucket: bucket, offeredClass: offeredClass)
				}
				if let madeAgain {
					columns.madeAgainOffsets.append(Int32(columns.callees.count))
					// A member made again is the parent's member: the call of its one function, built in the family the parent's
					// edge builds it in, making its set there again, and handed what the parent binds at that edge, its own
					// rebindings first. The caller stands for the parent for the rest: a caller in another family than the
					// parent's is a `@Sendable` member, which rebinds only `@Sendable` members (a plain one is
					// `nonSendableWrapperCaptures`' error), each of whose edges fixes its family whatever it is given.
					let set = columns.sets[caller]
					for (target, parentEdge) in zip(madeAgain.targets(ofSet: set), madeAgain.parentEdges(ofSet: set)) {
						appendCall(of: target, from: caller, of: node, family: { family(Int(parentEdge), callerFamily) }, set: madeAgain.set(ofEdge: Int(parentEdge)), loopContext: columns.loopContexts[caller], binding: { binding(Int(parentEdge), $0) }, reads: reads, key: key, handsOn: handsOn, madeAgain: madeAgain, bucket: bucket, offeredClass: offeredClass)
					}
				}
			}
			columns.callOffsets.append(Int32(columns.callees.count))
			columns.sourceOffsets.append(Int32(columns.sources.count))
			isClosed = true
		}

		/// The variant of `node` in `family` making `set` again in the loop context `loopContext`, with the scratch answers,
		/// made if no variant has its key.
		private mutating func variant(of node: Int32, family: VariantFamily, set: Int32, loopContext: Int32, madeAgain: MadeAgainEdges?, bucket: (_ node: Int32, _ family: VariantFamily, _ keys: [Int32]) -> Int) -> Int32 {
			let hash = bucket(node, family, scratchKeys)
			var candidate = bucketByHash[hash] ?? -1
			while candidate >= 0 {
				if columns.matches(Int(candidate), node: node, family: family, keys: scratchKeys, offered: scratchOffered), madeAgain.map({ $0.identity(ofSet: columns.sets[Int(candidate)]) == $0.identity(ofSet: set) && columns.loopContexts[Int(candidate)] == loopContext }) ?? true {
					return candidate
				}
				candidate = nextInBucket[Int(candidate)]
			}
			let made = columns.append(node: node, family: family, set: set, loopContext: loopContext, keys: scratchKeys, offered: scratchOffered)
			nextInBucket.append(bucketByHash[hash] ?? -1)
			bucketByHash[hash] = made
			return made
		}

		/// Fills the scratch answers of a call of `target` from `caller`, a variant of `node`, with the answers `binding` gives
		/// and the caller's own passed through for the rest.
		private mutating func answerCall(
			of target: Int32,
			from caller: Int,
			of node: Int,
			binding: (_ read: Int32) -> VariantBinding?,
			reads: TypeFactsWorldReads,
			key: (_ read: Int32, _ answer: Int32, _ target: Int32) -> Int32,
			handsOn: (_ read: Int32, _ callersKey: Int32, _ caller: Int32, _ target: Int32) -> Bool,
			offeredClass: ((_ read: Int32, _ isBound: Bool) -> OfferedClass)?,
		) {
			scratchKeys.removeAll(keepingCapacity: true)
			scratchOffered.removeAll(keepingCapacity: true)
			scratchSources.removeAll(keepingCapacity: true)
			reads.forEachColumn(inRow: Int(target)) { read, _ in
				work += 1
				if let bound = binding(read) {
					// A node that binds a read's label and answers it none hides it from above and hands no answer.
					scratchKeys.append(key(read, bound.answer, target))
					scratchSources.append(bound.answer < 0 || bound.isInNoFormRead ? .hidden(by: bound.declaration) : .bound(bound.declaration, answer: bound.answer))
					scratchOffered.append((offeredClass?(read, true) ?? .unclassed).rawValue)
				} else if let position = reads.rank(of: read, inRow: node) {
					let callersKey = columns.key(ofVariant: caller, at: position)
					guard handsOn(read, callersKey, Int32(node), target) else {
						// What the caller is handed is in no form the callee reads: the call answers the read none, as beneath a
						// declaration in no such form. The key stays the caller's, so no variant is told apart or shared for it.
						scratchKeys.append(callersKey)
						scratchSources.append(.hidden(by: Int32(node)))
						scratchOffered.append(columns.offered(ofVariant: caller, at: position))
						return
					}
					// The caller's key, as it is: an answer its callers share, which is all a body shared by them can hand
					// on. It is a key already, so `key` is never applied to it again. So is its offered class.
					scratchKeys.append(callersKey)
					scratchSources.append(.passedThrough(Int32(position)))
					scratchOffered.append(columns.offered(ofVariant: caller, at: position))
				} else {
					scratchKeys.append(key(read, -1, target))
					scratchSources.append(.none)
					scratchOffered.append((offeredClass?(read, false) ?? .unclassed).rawValue)
				}
			}
		}

		/// Appends the call of `target` from `caller`, a variant of `node`, answered as `answerCall` answers it.
		private mutating func appendCall(
			of target: Int32,
			from caller: Int,
			of node: Int,
			family calleeFamily: () -> VariantFamily,
			set: Int32,
			loopContext: Int32,
			beneathMember: Int32 = -1,
			binding: (_ read: Int32) -> VariantBinding?,
			reads: TypeFactsWorldReads,
			key: (_ read: Int32, _ answer: Int32, _ target: Int32) -> Int32,
			handsOn: (_ read: Int32, _ callersKey: Int32, _ caller: Int32, _ target: Int32) -> Bool,
			madeAgain: MadeAgainEdges?,
			bucket: (_ node: Int32, _ family: VariantFamily, _ keys: [Int32]) -> Int,
			offeredClass: ((_ read: Int32, _ isBound: Bool) -> OfferedClass)?,
		) {
			answerCall(of: target, from: caller, of: node, binding: binding, reads: reads, key: key, handsOn: handsOn, offeredClass: offeredClass)
			columns.sourceOffsets.append(Int32(columns.sources.count))
			columns.sources.append(contentsOf: scratchSources)
			let callee = variant(of: target, family: calleeFamily(), set: set, loopContext: set == 0 ? beneathMember : loopContext, madeAgain: madeAgain, bucket: bucket)
			columns.callees.append(callee)
		}

		fileprivate var columns: Columns
		private var bucketByHash = [Int: Int32]()
		private var nextInBucket = [Int32]()
		private var scratchKeys = [Int32]()
		private var scratchOffered = [UInt8]()
		private var scratchSources = [AnswerSource]()
		/// Each loop context's interned answers, while the variants are made; dropped with the worklist.
		private var loopContextByAnswers = [[Int32]: Int32]()
		private var scratchContext = [Int32]()
		private var scratchMembers = [[Int32]]()
		/// The next variant to walk: every variant before it is walked.
		private var next = 0
		/// Whether the last run appended the offsets that close its runs, which the next run removes.
		private var isClosed = false
		/// The reads of edges' targets the worklist answered, summed over every round.
		private(set) var work = 0
		/// The variant each seed is, in the order of every round's seeds.
		private(set) var seedVariants = [Int32]()
	}

	var count: Int {
		columns.nodes.count
	}

	func node(of variant: Int) -> Int32 {
		columns.nodes[variant]
	}

	func family(of variant: Int) -> VariantFamily {
		columns.families[variant]
	}

	/// The set of members the variant makes again (`MadeAgainEdges.targets(ofSet:)`), 0 for none.
	func madeAgainSet(of variant: Int) -> Int32 {
		columns.sets[variant]
	}

	/// The keys every call into the variant shares, one per read of its node's reads from above, in read order. Not any
	/// one caller's answer, which only `sources(ofCall:)` gives.
	func keys(of variant: Int) -> ArraySlice<Int32> {
		columns.keys[Int(columns.keyOffsets[variant])..<Int(columns.keyOffsets[variant + 1])]
	}

	/// The variant each of the variant's node's edges calls, in edge order.
	func callees(of variant: Int) -> ArraySlice<Int32> {
		columns.callees[Int(columns.callOffsets[variant])..<madeAgainCallOffset(of: variant)]
	}

	/// The variant each member the variant's node makes again calls, in the order its body rebinds them
	/// (`MadeAgainEdges.targets(of:)`): empty in a world with no loop of builders.
	func madeAgainCallees(of variant: Int) -> ArraySlice<Int32> {
		columns.callees[madeAgainCallOffset(of: variant)..<Int(columns.callOffsets[variant + 1])]
	}

	/// The position of the variant's first made-again call among every variant's calls, after its edges' calls: a made-again
	/// call's position, for `sources(ofCall:)`, is this plus its index.
	func madeAgainCallOffset(of variant: Int) -> Int {
		columns.madeAgainOffsets.isEmpty ? Int(columns.callOffsets[variant + 1]) : Int(columns.madeAgainOffsets[variant])
	}

	/// Where each answer a call hands its callee comes from, in the callee's read order: `call` is the call's position
	/// among every variant's calls, `callOffset(of:)` plus the edge's index, or `madeAgainCallOffset(of:)` plus the made-again
	/// call's.
	func sources(ofCall call: Int) -> ArraySlice<AnswerSource> {
		columns.sources[Int(columns.sourceOffsets[call])..<Int(columns.sourceOffsets[call + 1])]
	}

	func callOffset(of variant: Int) -> Int {
		Int(columns.callOffsets[variant])
	}

	/// What answers each read of the root variant: a seam root's parameters, or none.
	var rootSources: [AnswerSource] {
		columns.rootSources
	}

	/// The variant each seed is, in the order of the seeds: the root's alone, 0, in a graph built from its root.
	let seedVariants: [Int32]

	/// Whether each variant is called by exactly one call and its node is on no cycle: a fact the layout may use later to
	/// build it in line. It is not whether a body is a function, which today's layout decides by its own rule
	/// (`BuiltPlaceRecord.hasFunction`).
	let isCalledOnce: [Bool]

	/// The reads of edges' targets the worklist answered, summed over the variants it walked, for a test to count how its
	/// work grows.
	let work: Int

	/// The 32-bit elements the variants hold, for a test to count per variant and per call.
	var columnElementCount: Int {
		columns.nodes.count * 4 + columns.keys.count + columns.keyOffsets.count + columns.callees.count + columns.callOffsets.count + columns.madeAgainOffsets.count + columns.sources.count * 3 + columns.sourceOffsets.count
	}

	fileprivate struct Columns {
		/// Whether variants are told apart by the classes seeds offer (`OfferedClass`): only in a graph built from seeds,
		/// so that a graph built from its root holds no column of them.
		let tracksOffered: Bool
		var nodes = [Int32]()
		var families = [VariantFamily]()
		/// Per variant, the set of members it makes again, 0 for none.
		var sets = [Int32]()
		/// Per variant that makes a set again, its loop context: what the loop's parent, whose body declares its function,
		/// hands the members it builds (check 32); -1 for one that makes none.
		var loopContexts = [Int32]()
		var keyOffsets: [Int32] = [0]
		var keys = [Int32]()
		/// One class per key where `tracksOffered`, otherwise empty.
		var offered = [UInt8]()
		var callOffsets = [Int32]()
		/// Per variant, where its made-again calls begin among `callees`, after its edges' calls; empty in a world with no
		/// loop of builders.
		var madeAgainOffsets = [Int32]()
		var callees = [Int32]()
		var sourceOffsets = [Int32]()
		var sources = [AnswerSource]()
		var rootSources = [AnswerSource]()

		/// Gives each column its own count as its capacity (`Array.trimmedToCount()`).
		mutating func trimStorage() {
			nodes = nodes.trimmedToCount()
			families = families.trimmedToCount()
			sets = sets.trimmedToCount()
			loopContexts = loopContexts.trimmedToCount()
			keyOffsets = keyOffsets.trimmedToCount()
			keys = keys.trimmedToCount()
			offered = offered.trimmedToCount()
			callOffsets = callOffsets.trimmedToCount()
			madeAgainOffsets = madeAgainOffsets.trimmedToCount()
			callees = callees.trimmedToCount()
			sourceOffsets = sourceOffsets.trimmedToCount()
			sources = sources.trimmedToCount()
			rootSources = rootSources.trimmedToCount()
		}

		func key(ofVariant variant: Int, at position: Int) -> Int32 {
			keys[Int(keyOffsets[variant]) + position]
		}

		func offered(ofVariant variant: Int, at position: Int) -> UInt8 {
			tracksOffered ? offered[Int(keyOffsets[variant]) + position] : OfferedClass.unclassed.rawValue
		}

		func matches(_ variant: Int, node: Int32, family: VariantFamily, keys candidateKeys: [Int32], offered candidateOffered: [UInt8]) -> Bool {
			guard nodes[variant] == node, families[variant] == family else {
				return false
			}
			// One node's variants all hold one key per read of the node's reads from above, so the runs are of one length.
			let start = Int(keyOffsets[variant])
			for offset in 0..<candidateKeys.count where keys[start + offset] != candidateKeys[offset] {
				return false
			}
			for offset in candidateOffered.indices where tracksOffered && offered[start + offset] != candidateOffered[offset] {
				return false
			}
			return true
		}

		mutating func append(node: Int32, family: VariantFamily, set: Int32, loopContext: Int32, keys newKeys: [Int32], offered newOffered: [UInt8]) -> Int32 {
			nodes.append(node)
			families.append(family)
			sets.append(set)
			loopContexts.append(loopContext)
			keys.append(contentsOf: newKeys)
			if tracksOffered {
				offered.append(contentsOf: newOffered)
			}
			keyOffsets.append(Int32(keys.count))
			return Int32(nodes.count - 1)
		}
	}

	private let columns: Columns
}
