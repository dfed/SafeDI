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

/// A loop of a public mock's functions, as it is written and entered: everything the answer for its re-entries
/// (`LoopReentryAnswer`) is made of, and so its key in the module's table (`LoopReentryAnswers`).
///
/// A loop is a part of a world's functions in which every function reaches every other, where the functions of one kind
/// count as one. A kind is what a re-entry is of: the label and type of the property a function builds
/// (`LoopReentryPlan.Kind`). Functions and kinds are numbered by the walk that reads the loop from the functions it is
/// entered at, so two roots that enter a loop alike have one key, whatever else their worlds hold. No label is in it: the
/// answer reads only what is here.
struct LoopReentryShape: Hashable, Sendable {
	/// A call of one of the loop's functions by another, or by itself.
	struct Call: Hashable, Sendable {
		/// The function called.
		let callee: Int
		/// The kind whose re-entry the call tries before it enters the function afresh: the callee's, or `nil` where the
		/// property the call builds can't take that kind's wrapper.
		var kind: Int?
	}

	/// One of the loop's functions.
	struct Function: Hashable, Sendable {
		/// The kind the function binds a re-entry of, or `nil` where it is entered as two kinds or as one no re-entry is made for.
		var ownKind: Int?
		/// The calls its body makes of the loop's functions, in its body's order.
		var calls: [Call]
		/// Whether its body reads the builder value it takes whatever it holds: a hole's place reads it, or a call of another
		/// loop's function is handed a value made of it.
		var readsItsValue: Bool
		/// Whether a call hands the function a builder value.
		let takesValue: Bool
		/// Whether a body outside the loop calls the function.
		let isEntered: Bool
		/// Whether the function is `@Sendable`: it holds no re-entry of `kindsNotSendable`, whoever calls it.
		let isSendable: Bool
	}

	var functions: [Function]
	var kindCount: Int
	/// The kinds of the loop whose re-entry is no `Sendable` wrapper, in order.
	var kindsNotSendable: [Int]

	/// The kinds whose re-entry some call may use: those entered again beneath themselves on a way that enters no function
	/// whose own re-entry is held there, since a call of that one is its re-entry. A function dominates another where every
	/// route from outside the loop to the other enters it first, so a re-entry of a kind is held wherever what the kind
	/// dominates is; a kind is entered again only on a way that stays among what its nearest dominator dominates.
	///
	/// `entersAgainWithoutKind` is whether a function that takes a builder value and binds no re-entry, as a lazy wrapper’s, is
	/// entered again the same way: no call can read which value it held, so a loop of such is not written with re-entries.
	func kindsEnteredAgain() -> (kinds: LoopReentryKinds, entersAgainWithoutKind: Bool) {
		let neverHeldSomewhere = LoopReentryKinds(functions.contains(where: \.isSendable) ? kindsNotSendable : [])
		let outside = functions.count + kindCount
		// The functions of one kind count as one, since a call of the kind may enter any of them.
		let vertices = functions.enumerated().map { index, function in function.ownKind.map { functions.count + $0 } ?? index }
		var edges = [(from: Int, to: Int)]()
		for (index, function) in functions.enumerated() {
			if function.isEntered {
				edges.append((from: outside, to: vertices[index]))
			}
			edges += function.calls.map { (from: vertices[index], to: vertices[$0.callee]) }
		}
		var dominators = NearestDominators(vertexCount: outside + 1)
		dominators.read(from: outside, along: edges)
		// By vertex, its nearest dominator whose re-entry is held wherever it was entered, or what is outside the loop.
		var nearestHeld = [Int](repeating: outside, count: outside + 1)
		var childrenByVertex = [[Int]](repeating: [], count: outside + 1)
		for vertex in dominators.vertices.dropFirst() {
			let nearest = dominators.nearest(of: vertex) ?? outside
			nearestHeld[vertex] = nearest == outside || (nearest >= functions.count && !neverHeldSomewhere.contains(nearest - functions.count)) ? nearest : nearestHeld[nearest]
			childrenByVertex[nearestHeld[vertex]].append(vertex)
		}
		// Numbered so that what a vertex dominates this way follows it, up to the last of them.
		var number = [Int](repeating: 0, count: outside + 1)
		var last = number
		var count = 0
		var open = [(vertex: outside, next: 0)]
		while let (vertex, next) = open.last {
			if next == 0 {
				number[vertex] = count
				count += 1
			}
			if next < childrenByVertex[vertex].count {
				open[open.count - 1].next += 1
				open.append((vertex: childrenByVertex[vertex][next], next: 0))
			} else {
				last[vertex] = count
				open.removeLast()
			}
		}
		// A call from beneath one child of a vertex to another, or to itself.
		var entered = [[Int]](repeating: [], count: outside + 1)
		for (from, to) in edges where nearestHeld[to] != from && from != outside {
			let siblings = childrenByVertex[nearestHeld[to]]
			// The last child numbered no later than the caller is the one the caller is beneath.
			var lower = 0, upper = siblings.count
			while upper - lower > 1 {
				GenerationWork.record(1, by: .readingLoopReentries)
				let middle = (lower + upper) / 2
				if number[siblings[middle]] <= number[from] {
					lower = middle
				} else {
					upper = middle
				}
			}
			entered[siblings[lower]].append(to)
		}
		GenerationWork.record(edges.count + dominators.steps, by: .readingLoopReentries)
		let graph = OrderedGraph(roots: Array(dominators.vertices)) { entered[$0] }
		var sizes = [Int](repeating: 0, count: graph.componentCount)
		for node in graph.nodes.indices {
			sizes[graph.component(of: node)] += 1
		}
		let enteredAgain = graph.nodes.enumerated().filter { sizes[graph.component(of: $0.offset)] > 1 || entered[$0.element].contains($0.element) }.map(\.element)
		return (
			kinds: LoopReentryKinds(enteredAgain.filter { $0 >= functions.count && $0 < outside }.map { $0 - functions.count }),
			entersAgainWithoutKind: enteredAgain.contains { $0 < functions.count && functions[$0].takesValue },
		)
	}

	/// The loop with the re-entries of `kinds` alone, numbered in their order.
	func keeping(_ kinds: LoopReentryKinds) -> LoopReentryShape {
		guard kinds.count < kindCount else { return self }
		var numberByKind = [Int?](repeating: nil, count: kindCount)
		for (number, kind) in kinds.elements.enumerated() {
			numberByKind[kind] = number
		}
		var shape = self
		shape.kindCount = kinds.count
		shape.kindsNotSendable = kindsNotSendable.compactMap { numberByKind[$0] }
		for index in functions.indices {
			shape.functions[index].ownKind = functions[index].ownKind.flatMap { numberByKind[$0] }
			for position in functions[index].calls.indices {
				shape.functions[index].calls[position].kind = functions[index].calls[position].kind.flatMap { numberByKind[$0] }
			}
		}
		return shape
	}
}

/// Some of the kinds of a loop, as bits.
struct LoopReentryKinds: Hashable, Sendable {
	init(_ kinds: [Int] = []) {
		for kind in kinds {
			insert(kind)
		}
	}

	/// The first `count` kinds: every kind of a loop of `count`.
	init(count: Int) {
		words = [UInt64](repeating: .max, count: count / 64)
		if count % 64 > 0 {
			words.append((1 << UInt64(count % 64)) - 1)
		}
	}

	var isEmpty: Bool {
		words.allSatisfy { $0 == 0 }
	}

	var count: Int {
		words.reduce(0) { $0 + $1.nonzeroBitCount }
	}

	/// The kinds, in order.
	var elements: [Int] {
		words.enumerated().flatMap { index, word in
			var kinds = [Int]()
			var rest = word
			while rest != 0 {
				kinds.append(index * 64 + rest.trailingZeroBitCount)
				rest &= rest - 1
			}
			return kinds
		}
	}

	func contains(_ kind: Int) -> Bool {
		words.indices.contains(kind / 64) && words[kind / 64] & (1 << UInt64(kind % 64)) != 0
	}

	mutating func insert(_ kind: Int) {
		while words.count <= kind / 64 {
			words.append(0)
		}
		words[kind / 64] |= 1 << UInt64(kind % 64)
	}

	mutating func formUnion(_ other: Self) {
		while words.count < other.words.count {
			words.append(0)
		}
		for index in other.words.indices {
			words[index] |= other.words[index]
		}
		trim()
	}

	mutating func subtract(_ other: Self) {
		for index in words.indices.prefix(other.words.count) {
			words[index] &= ~other.words[index]
		}
		trim()
	}

	mutating func formIntersection(_ other: Self) {
		words.removeLast(max(words.count - other.words.count, 0))
		for index in words.indices {
			words[index] &= other.words[index]
		}
		trim()
	}

	func union(_ other: Self) -> Self {
		var result = self
		result.formUnion(other)
		return result
	}

	func subtracting(_ other: Self) -> Self {
		var result = self
		result.subtract(other)
		return result
	}

	func intersection(_ other: Self) -> Self {
		var result = self
		result.formIntersection(other)
		return result
	}

	func isDisjoint(with other: Self) -> Bool {
		zip(words, other.words).allSatisfy { $0 & $1 == 0 }
	}

	func isSubset(of other: Self) -> Bool {
		words.indices.allSatisfy { words[$0] & ~(other.words.indices.contains($0) ? other.words[$0] : 0) == 0 }
	}

	/// The last word holds a kind, so that equal sets are equal words.
	private mutating func trim() {
		while words.last == 0 {
			words.removeLast()
		}
	}

	private var words = [UInt64]()
}

/// What each function of a loop takes and holds so that a call beneath it closes on the function already entered, as
/// 2.4.6's nested functions did: which of the loop's re-entries, and whether the loop writes a second function for it that
/// takes no builder value.
struct LoopReentryAnswer: Sendable {
	/// One of the two functions written for a function of the loop: the one that takes its builder value, or the second,
	/// which takes none and is called where the re-entries held leave the value unread.
	struct Form: Hashable, Sendable {
		let function: Int
		let takesNoValue: Bool
	}

	/// What a call of the loop's function is, in the body of one form.
	enum Target: Hashable, Sendable {
		/// The re-entry the body holds on every route.
		case heldReentry
		/// A call of the form that takes no value.
		case withoutValue
		/// A call of the form that takes no value where each of these kinds is held, and else of the one that takes it.
		case withoutValueWhereHeld([Int])
		/// A call of the form that takes the value.
		case withValue
	}

	/// The kinds a re-entry is unneeded beside: each use of it is made only where its function holds none of them.
	struct Unneeded: Hashable, Sendable {
		var beside = LoopReentryKinds()
		/// The one of them made last on the way to the uses, which the condition of the others extends, or `nil` for none.
		var last: Int?
	}

	/// What one form takes and holds.
	struct FormAnswer: Sendable {
		/// The kinds whose re-entries every route into the form holds, its own among them.
		var held = LoopReentryKinds()
		/// The kinds whose re-entries some route into the form holds, those among them.
		var mayHold = LoopReentryKinds()
		/// The re-entries it takes.
		var taken = LoopReentryKinds()
		/// For each it takes, the kinds it is unneeded beside.
		var unneeded = [Int: Unneeded]()
		/// Whether any call reaches it.
		var isReached = false
	}

	/// The kinds whose re-entries the form of each function that takes no value takes, which leave its value unread, or `nil`
	/// for a function with one form.
	var witnesses: [LoopReentryKinds?]
	/// By function, the form that takes the value, then the one that takes none.
	var forms: [FormAnswer]
	/// Whether some body holds re-entries that leave a value unread by another way than the second function's: its mock is
	/// laid out without re-entries.
	var leavesTwoWaysToNeedNoValue = false

	subscript(form: Form) -> FormAnswer {
		forms[Self.index(of: form)]
	}

	static func index(of form: Form) -> Int {
		2 * form.function + (form.takesNoValue ? 1 : 0)
	}

	/// What `call` is in the body of `form`.
	func target(of call: LoopReentryShape.Call, in form: Form) -> Target {
		target(of: call, held: self[form].held, mayHold: self[form].mayHold)
	}

	/// What `call` is in a body that holds `held` on every route and `mayHold` on some.
	fileprivate func target(of call: LoopReentryShape.Call, held: LoopReentryKinds, mayHold: LoopReentryKinds) -> Target {
		if let kind = call.kind, held.contains(kind) {
			.heldReentry
		} else if let witnesses = witnesses[call.callee] {
			if case let needed = call.kind.map({ witnesses.subtracting(LoopReentryKinds([$0])) }) ?? witnesses, needed.isSubset(of: mayHold) {
				needed.isSubset(of: held) ? .withoutValue : .withoutValueWhereHeld(needed.subtracting(held).elements)
			} else {
				.withValue
			}
		} else {
			.withValue
		}
	}

	/// The forms `call` may enter from the body of `form`.
	fileprivate static func forms(enteredBy target: Target, callee: Int) -> [Form] {
		switch target {
		case .heldReentry: []
		case .withoutValue: [Form(function: callee, takesNoValue: true)]
		case .withoutValueWhereHeld: [Form(function: callee, takesNoValue: true), Form(function: callee, takesNoValue: false)]
		case .withValue: [Form(function: callee, takesNoValue: false)]
		}
	}
}

/// The answers for the loops of a module's public mocks, one per shape (`LoopReentryShape`), made root by root before any
/// root is lowered and read only from then on. The module's mock driver holds them until its last root is lowered: one
/// answer for each way some root enters a loop, of as many sets of kinds as the loop has functions.
struct LoopReentryAnswers: Sendable {
	init() {}

	/// The answer for `shape`, or `nil` where no root's world was read as entering a loop so.
	func answer(for shape: LoopReentryShape) -> LoopReentryAnswer? {
		answerByShape[shape]
	}

	/// Adds the answer for each of `shapes` that has none yet.
	mutating func add(_ shapes: [LoopReentryShape]) {
		for shape in shapes where answerByShape[shape] == nil {
			answerByShape[shape] = LoopReentryFold.answer(for: shape)
		}
	}

	private var answerByShape = [LoopReentryShape: LoopReentryAnswer]()
}

/// The folds that make one loop's answer. Each kind a function gains or lacks goes once along each of its calls, so the
/// answer costs a fixed number of times the loop's calls times its kinds, whatever the number of routes into it or of
/// kinds a function holds together; the kinds a re-entry is unneeded beside are read from dominator trees, one per kind.
struct LoopReentryFold {
	static func answer(for shape: LoopReentryShape) -> LoopReentryAnswer {
		var fold = LoopReentryFold(shape: shape)
		fold.foldWhatEveryRouteHolds()
		fold.foldWhatImpliesWhat()
		fold.foldWhatSomeRouteHolds()
		fold.foldWhatReadsItsValue()
		// Where a body has two ways to need no value, its second function takes one of them. Each choice found to leave a
		// route on the other way is turned once.
		var leftOpen = fold.foldForms(turning: [])
		if !leftOpen.isEmpty {
			leftOpen = fold.foldForms(turning: leftOpen)
		}
		if leftOpen.isEmpty {
			fold.foldWhatFormsTake()
		} else {
			fold.answer.leavesTwoWaysToNeedNoValue = true
		}
		GenerationWork.record(fold.steps + fold.dominators.steps, by: .foldingLoopReentries)
		return fold.answer
	}

	private init(shape: LoopReentryShape) {
		self.shape = shape
		allKinds = LoopReentryKinds(count: shape.kindCount)
		let kindsNotSendable = LoopReentryKinds(shape.kindsNotSendable)
		kindsNeverHeld = shape.functions.map { $0.isSendable ? kindsNotSendable : LoopReentryKinds() }
		ownKinds = shape.functions.map { LoopReentryKinds($0.ownKind.map { [$0] } ?? []) }
		heldByEveryRoute = shape.functions.map { _ in LoopReentryKinds() }
		heldBySomeRoute = heldByEveryRoute
		heldOnlyBeside = (0..<shape.kindCount).map { _ in LoopReentryKinds() }
		impliedByKind = heldOnlyBeside
		kindsNeverHeldSomewhere = shape.functions.contains(where: \.isSendable) ? kindsNotSendable : LoopReentryKinds()
		readsItsValue = shape.functions.map(\.readsItsValue)
		leadsToRead = readsItsValue
		callersByFunction = shape.functions.map { _ in [] }
		for (caller, function) in shape.functions.enumerated() {
			for (position, call) in function.calls.enumerated() {
				callersByFunction[call.callee].append((caller: caller, position: position))
			}
		}
		dominators = NearestDominators(vertexCount: 2 * shape.functions.count + 1 + shape.kindCount)
		answer = LoopReentryAnswer(witnesses: shape.functions.map { _ in nil }, forms: shape.functions.flatMap { _ in [LoopReentryAnswer.FormAnswer(), LoopReentryAnswer.FormAnswer()] })
	}

	private let shape: LoopReentryShape
	private let allKinds: LoopReentryKinds
	private let kindsNeverHeld: [LoopReentryKinds]
	private let ownKinds: [LoopReentryKinds]
	/// The kinds some function of the loop never holds.
	private let kindsNeverHeldSomewhere: LoopReentryKinds
	private var callersByFunction: [[(caller: Int, position: Int)]]
	/// By function, the kinds every route into it holds, and those some route holds, over both its forms.
	private var heldByEveryRoute: [LoopReentryKinds]
	private var heldBySomeRoute: [LoopReentryKinds]
	/// By kind, the kinds held wherever it is held.
	private var impliedByKind: [LoopReentryKinds]
	/// By kind, the kinds held only where it is held.
	private var heldOnlyBeside: [LoopReentryKinds]
	/// By function, whether it reads its value whatever it holds, and whether it or a function beneath it may read one.
	private var readsItsValue: [Bool]
	private var leadsToRead: [Bool]
	/// By function, the kinds that leave its value unread, whether or not it gets a second function.
	private var witnessesByFunction = [LoopReentryKinds]()
	/// The forms that may call each form, by its index.
	private var callersByForm = [[Int]]()
	private var answer: LoopReentryAnswer
	private var dominators: NearestDominators
	private var steps = 0

	/// A call by the function whose body makes it and its place among that body's calls.
	private struct CallPlace: Hashable {
		let caller: Int
		let position: Int
	}

	// MARK: What functions hold

	/// A function lacks on some route each kind its callers lack there, but a caller's own, which the caller binds.
	private mutating func foldWhatEveryRouteHolds() {
		let lacking = spread(
			from: shape.functions.indices.map { shape.functions[$0].isEntered ? allKinds : kindsNeverHeld[$0] },
			along: shape.functions.indices.map { caller in shape.functions[caller].calls.map { Edge(to: $0.callee, stopping: ownKinds[caller]) } },
		)
		heldByEveryRoute = lacking.map { allKinds.subtracting($0) }
	}

	/// A kind is first held where a call enters a function of it afresh: what every such call holds is held wherever the
	/// kind is, unless some function of the loop never holds it.
	private mutating func foldWhatImpliesWhat() {
		var implied = [LoopReentryKinds?](repeating: nil, count: shape.kindCount)
		func note(_ held: LoopReentryKinds, whereEntering kind: Int) {
			let heldWithKind = held.union(LoopReentryKinds([kind]))
			implied[kind] = implied[kind]?.intersection(heldWithKind) ?? heldWithKind
		}
		for (index, function) in shape.functions.enumerated() {
			if function.isEntered, let kind = function.ownKind {
				note(LoopReentryKinds(), whereEntering: kind)
			}
			for call in function.calls {
				steps += 1
				if let kind = call.kind {
					note(heldByEveryRoute[index].union(ownKinds[index]).subtracting(kindsNeverHeld[call.callee]), whereEntering: kind)
				}
			}
		}
		let heldByAll = allKinds.subtracting(kindsNeverHeldSomewhere)
		for kind in 0..<shape.kindCount {
			impliedByKind[kind] = (implied[kind] ?? LoopReentryKinds()).intersection(heldByAll.union(LoopReentryKinds([kind])))
			for other in impliedByKind[kind].elements where other != kind {
				steps += 1
				heldOnlyBeside[other].insert(kind)
			}
		}
	}

	/// The kinds not held where a call that tries `kind` first enters its function afresh: the kind, and each held only
	/// beside it.
	private func kindsNotHeld(whereEnteringAfter kind: Int?) -> LoopReentryKinds {
		guard let kind else { return LoopReentryKinds() }
		return heldOnlyBeside[kind].union(LoopReentryKinds([kind]))
	}

	private mutating func foldWhatSomeRouteHolds() {
		heldBySomeRoute = spread(
			from: shape.functions.map { _ in LoopReentryKinds() },
			alsoPassingOn: ownKinds,
			along: shape.functions.map { function in function.calls.map { Edge(to: $0.callee, stopping: kindsNeverHeld[$0.callee].union(kindsNotHeld(whereEnteringAfter: $0.kind))) } },
		)
	}

	// MARK: What reads a value

	/// A function reads its value whatever it holds where its body does, or a call of one that does can't be a re-entry.
	private mutating func foldWhatReadsItsValue() {
		var open = shape.functions.indices.filter { readsItsValue[$0] }
		while let callee = open.popLast() {
			for (caller, position) in callersByFunction[callee] {
				steps += 1
				let mayReenter = shape.functions[caller].calls[position].kind.map { heldBySomeRoute[caller].contains($0) || ownKinds[caller].contains($0) } ?? false
				guard !readsItsValue[caller], !mayReenter else { continue }
				readsItsValue[caller] = true
				open.append(caller)
			}
		}
		leadsToRead = readsItsValue
		open = shape.functions.indices.filter { leadsToRead[$0] }
		while let callee = open.popLast() {
			for (caller, _) in callersByFunction[callee] {
				steps += 1
				guard !leadsToRead[caller] else { continue }
				leadsToRead[caller] = true
				open.append(caller)
			}
		}
	}

	// MARK: The second functions

	/// Makes the second functions and what each form holds, where the calls of `turned` need no value by the re-entry they
	/// try rather than by what their function's second function takes. Returns the calls that leave a value made that nothing
	/// reads.
	private mutating func foldForms(turning turned: Set<CallPlace>) -> Set<CallPlace> {
		witnessesByFunction = foldWitnesses(turning: turned)
		makeSecondFunctions(of: witnessesByFunction)
		foldWhatFormsHold()
		return callsWithAnotherWayToNeedNoValue()
	}

	/// The kinds that leave a function's value unread: for each call that may read a value, the kind it tries, where its
	/// function reads its value whatever it holds, and else those that leave the callee's unread.
	private mutating func foldWitnesses(turning turned: Set<CallPlace>) -> [LoopReentryKinds] {
		// A call whose function's way takes a kind held only beside the one the call tries needs the kind it tries: known from
		// the first answer, and used in the second.
		var turning = turned
		var witnesses = [LoopReentryKinds]()
		for _ in 0..<2 {
			var start = shape.functions.map { _ in LoopReentryKinds() }
			var edges = shape.functions.map { _ in [Edge]() }
			var following = [(place: CallPlace, kind: Int, callee: Int)]()
			for (caller, function) in shape.functions.enumerated() where !readsItsValue[caller] {
				for (position, call) in function.calls.enumerated() where leadsToRead[call.callee] && (call.kind == nil || call.kind != function.ownKind) {
					steps += 1
					let place = CallPlace(caller: caller, position: position)
					if let kind = call.kind, readsItsValue[call.callee] || heldByEveryRoute[caller].contains(kind) || turning.contains(place) {
						start[caller].insert(kind)
					} else {
						edges[call.callee].append(Edge(to: caller, stopping: ownKinds[caller].union(LoopReentryKinds(call.kind.map { [$0] } ?? []))))
					}
					if let kind = call.kind, !readsItsValue[call.callee], !heldByEveryRoute[caller].contains(kind) {
						following.append((place: place, kind: kind, callee: call.callee))
					}
				}
			}
			witnesses = spread(from: start, never: readsItsValue.map { $0 ? allKinds : LoopReentryKinds() }, along: edges)
			var next = turned
			for (place, kind, callee) in following {
				steps += 1
				let others = witnesses[callee].subtracting(ownKinds[place.caller]).subtracting(LoopReentryKinds([kind])).subtracting(heldByEveryRoute[place.caller])
				if !others.isDisjoint(with: heldOnlyBeside[kind]) {
					next.insert(place)
				}
			}
			guard next != turning else { break }
			turning = next
		}
		return witnesses
	}

	/// A function that takes a value gets a second function where some route may hold its witnesses, which are those
	/// of every call of its body that may read a value: where they are held, none of those calls needs one.
	private mutating func makeSecondFunctions(of witnesses: [LoopReentryKinds]) {
		for (index, function) in shape.functions.enumerated() {
			let isPossible = !readsItsValue[index] && function.takesValue && witnesses[index].isDisjoint(with: kindsNeverHeld[index]) && witnesses[index].isSubset(of: heldBySomeRoute[index].union(heldByEveryRoute[index]))
			answer.witnesses[index] = isPossible ? witnesses[index] : nil
			let held = heldByEveryRoute[index].union(ownKinds[index])
			let heldWithWitnesses = held.union(witnesses[index])
			answer.forms[2 * index] = LoopReentryAnswer.FormAnswer(held: held, mayHold: heldBySomeRoute[index].union(held))
			answer.forms[2 * index + 1] = LoopReentryAnswer.FormAnswer(held: heldWithWitnesses, mayHold: heldBySomeRoute[index].union(heldWithWitnesses))
		}
	}

	// MARK: What forms hold

	/// What each form's callers hold on every route and on some, and which forms the calls reach: from the functions entered
	/// from outside the loop, each form is told each kind it may lack and each it may hold once.
	private mutating func foldWhatFormsHold() {
		var told = ToldForms(count: answer.forms.count)
		var entered = shape.functions.map { function in [[Bool]](repeating: [false, false], count: 2 * function.calls.count) }
		for (index, function) in shape.functions.enumerated() where function.isEntered {
			// A body outside the loop holds none of its re-entries, so it calls the form that takes no value only where that one
			// needs none.
			let form = LoopReentryAnswer.Form(function: index, takesNoValue: answer.witnesses[index]?.isEmpty ?? false)
			reach(form, &told)
			tellLacking(allKinds, to: form, &told)
		}
		while let index = told.work.popLast() {
			told.isInWork[index] = false
			let form = LoopReentryAnswer.Form(function: index / 2, takesNoValue: index % 2 == 1)
			let newlyLacking = told.newlyLacking[index], newlyHeld = told.newlyHeld[index]
			told.newlyLacking[index] = LoopReentryKinds()
			told.newlyHeld[index] = LoopReentryKinds()
			let own = ownKinds[form.function]
			let witnesses = form.takesNoValue ? answer.witnesses[form.function] ?? LoopReentryKinds() : LoopReentryKinds()
			answer.forms[index].held = allKinds.subtracting(told.lacking[index]).union(own).union(witnesses)
			answer.forms[index].mayHold = told.mayHold[index].union(answer.forms[index].held)
			let calls = shape.functions[form.function].calls
			for (position, call) in calls.enumerated() {
				steps += max(newlyLacking.count + newlyHeld.count, 1)
				let place = 2 * position + (form.takesNoValue ? 1 : 0)
				let target = answer.target(of: call, in: form)
				var newForms = [false, false]
				for callee in LoopReentryAnswer.forms(enteredBy: target, callee: call.callee) where !entered[form.function][place][callee.takesNoValue ? 1 : 0] {
					entered[form.function][place][callee.takesNoValue ? 1 : 0] = true
					newForms[callee.takesNoValue ? 1 : 0] = true
				}
				for takesNoValue in [false, true] where entered[form.function][place][takesNoValue ? 1 : 0] {
					let callee = LoopReentryAnswer.Form(function: call.callee, takesNoValue: takesNoValue)
					let isNew = newForms[takesNoValue ? 1 : 0]
					reach(callee, &told)
					tellLacking((isNew ? told.lacking[index] : newlyLacking).subtracting(own), to: callee, &told)
					let held = isNew ? told.mayHold[index].union(own) : newlyHeld
					tellHeld(held.subtracting(kindsNeverHeld[call.callee]).subtracting(kindsNotHeld(whereEnteringAfter: call.kind)), to: callee, &told)
				}
			}
		}
		for index in answer.forms.indices {
			answer.forms[index].isReached = false
		}
		callersByForm = answer.forms.map { _ in [] }
		var open = [Int]()
		for (index, function) in shape.functions.enumerated() where function.isEntered {
			open.append(LoopReentryAnswer.index(of: LoopReentryAnswer.Form(function: index, takesNoValue: answer.witnesses[index]?.isEmpty ?? false)))
		}
		for index in open {
			answer.forms[index].isReached = true
		}
		while let index = open.popLast() {
			for call in shape.functions[index / 2].calls {
				steps += 1
				for callee in LoopReentryAnswer.forms(enteredBy: answer.target(of: call, in: LoopReentryAnswer.Form(function: index / 2, takesNoValue: index % 2 == 1)), callee: call.callee) {
					let calleeIndex = LoopReentryAnswer.index(of: callee)
					callersByForm[calleeIndex].append(index)
					guard !answer.forms[calleeIndex].isReached else { continue }
					answer.forms[calleeIndex].isReached = true
					open.append(calleeIndex)
				}
			}
		}
	}

	/// What the forms have been told so far (`foldWhatFormsHold()`), by form.
	private struct ToldForms {
		init(count: Int) {
			lacking = [LoopReentryKinds](repeating: LoopReentryKinds(), count: count)
			mayHold = lacking
			waiting = lacking
			newlyLacking = lacking
			newlyHeld = lacking
			isReached = [Bool](repeating: false, count: count)
			isInWork = isReached
		}

		var lacking: [LoopReentryKinds]
		var mayHold: [LoopReentryKinds]
		/// The witnesses a form that takes its value may hold, told it only once another witness may be missing: where one is
		/// all a route may lack, that route calls the form only where it is missing.
		var waiting: [LoopReentryKinds]
		var newlyLacking: [LoopReentryKinds]
		var newlyHeld: [LoopReentryKinds]
		var isReached: [Bool]
		var isInWork: [Bool]
		var work = [Int]()

		mutating func addToWork(_ index: Int) {
			guard !isInWork[index] else { return }
			isInWork[index] = true
			work.append(index)
		}
	}

	private func reach(_ form: LoopReentryAnswer.Form, _ told: inout ToldForms) {
		let index = LoopReentryAnswer.index(of: form)
		guard !told.isReached[index] else { return }
		told.isReached[index] = true
		told.addToWork(index)
		tellLacking(kindsNeverHeld[form.function], to: form, &told)
		if form.takesNoValue, let witnesses = answer.witnesses[form.function] {
			tellHeld(witnesses, to: form, &told)
		}
	}

	private func tellLacking(_ kinds: LoopReentryKinds, to form: LoopReentryAnswer.Form, _ told: inout ToldForms) {
		let index = LoopReentryAnswer.index(of: form)
		let witnesses = answer.witnesses[form.function]
		let new = kinds.subtracting(form.takesNoValue ? witnesses ?? LoopReentryKinds() : LoopReentryKinds()).subtracting(told.lacking[index])
		guard !new.isEmpty else { return }
		told.lacking[index].formUnion(new)
		told.newlyLacking[index].formUnion(new)
		told.addToWork(index)
		if !form.takesNoValue, let witnesses, !told.waiting[index].isEmpty, witnesses.intersection(told.lacking[index]).count > 1 {
			told.mayHold[index].formUnion(told.waiting[index])
			told.newlyHeld[index].formUnion(told.waiting[index])
			told.waiting[index] = LoopReentryKinds()
		}
	}

	private func tellHeld(_ kinds: LoopReentryKinds, to form: LoopReentryAnswer.Form, _ told: inout ToldForms) {
		let index = LoopReentryAnswer.index(of: form)
		var new = kinds.subtracting(told.mayHold[index])
		if !form.takesNoValue, let missing = answer.witnesses[form.function]?.intersection(told.lacking[index]), missing.count < 2 {
			told.waiting[index].formUnion(new.intersection(missing))
			new.subtract(missing)
		}
		guard !new.isEmpty else { return }
		told.mayHold[index].formUnion(new)
		told.newlyHeld[index].formUnion(new)
		told.addToWork(index)
	}

	// MARK: Two ways to need no value

	/// The calls by which a body may hold another set of re-entries that leaves its value unread than its second function's
	/// witnesses, so that the value would be made and not read.
	private mutating func callsWithAnotherWayToNeedNoValue() -> Set<CallPlace> {
		var found = Set<CallPlace>()
		for (index, function) in shape.functions.enumerated() {
			let form = LoopReentryAnswer.Form(function: index, takesNoValue: false)
			guard let witnesses = answer.witnesses[index], answer[form].isReached else { continue }
			let alwaysHeld = answer[form].held.subtracting(ownKinds[index])
			let mayHold = answer[form].mayHold.subtracting(ownKinds[index])
			// The witnesses every way takes: those a call tries whose function reads its value whatever it holds.
			var inEveryWay = LoopReentryKinds()
			for call in function.calls {
				if let kind = call.kind, readsItsValue[call.callee], witnesses.contains(kind) {
					inEveryWay.insert(kind)
				}
			}
			var readsWaysBack = true
			for (position, call) in function.calls.enumerated() where leadsToRead[call.callee] && !readsItsValue[call.callee] && call.kind != function.ownKind {
				steps += 1
				guard let kind = call.kind, !alwaysHeld.contains(kind) else { continue }
				let otherWay = (witnesses.contains(kind) ? witnessesByFunction[call.callee].subtracting(LoopReentryKinds([kind])).subtracting(ownKinds[index]) : LoopReentryKinds([kind])).union(inEveryWay)
				guard otherWay.isSubset(of: mayHold) else { continue }
				var held = otherWay.union(alwaysHeld)
				for other in otherWay.subtracting(alwaysHeld).elements {
					if readsWaysBack {
						readWaysBack(from: form)
						readsWaysBack = false
					}
					held.formUnion(kindsHeld(wherever: other, isHeldBy: form))
				}
				if !witnesses.isSubset(of: held) {
					found.insert(CallPlace(caller: index, position: position))
				}
			}
		}
		return found
	}

	/// The vertices of the graphs whose dominators are read: a form, by its index, what is beneath every use, and a kind.
	private var vertexBeneathUses: Int {
		answer.forms.count
	}

	private func vertex(ofKind kind: Int) -> Int {
		vertexBeneathUses + 1 + kind
	}

	private func kind(ofVertex vertex: Int) -> Int? {
		let kind = vertex - vertexBeneathUses - 1
		return kind < 0 || kindsNeverHeldSomewhere.contains(kind) ? nil : kind
	}

	/// The vertex of a form on the ways back to another: its kind's, since each form that binds a kind binds it alike, or
	/// its own.
	private func vertexOnWays(_ index: Int) -> Int {
		shape.functions[index / 2].ownKind.map(vertex(ofKind:)) ?? index
	}

	/// Walking from `form` back through its callers, what is met on every way to each vertex.
	private mutating func readWaysBack(from form: LoopReentryAnswer.Form) {
		var edges = [(from: Int, to: Int)]()
		for index in answer.forms.indices where answer.forms[index].isReached {
			for caller in callersByForm[index] {
				edges.append((from: vertexOnWays(index), to: vertexOnWays(caller)))
			}
		}
		dominators.read(from: vertexOnWays(LoopReentryAnswer.index(of: form)), along: edges)
	}

	/// What `form` holds on every route on which it holds `kind`, where `dominators` are its ways back.
	private mutating func kindsHeld(wherever kind: Int, isHeldBy form: LoopReentryAnswer.Form) -> LoopReentryKinds {
		var held = impliedByKind[kind]
		let last = vertexOnWays(LoopReentryAnswer.index(of: form))
		var above = dominators.nearest(of: vertex(ofKind: kind))
		while let at = above, at != last {
			steps += 1
			if let kind = self.kind(ofVertex: at) {
				held.insert(kind)
			}
			above = dominators.nearest(of: at)
		}
		return held
	}

	// MARK: What forms take

	/// The re-entries each form takes, and beside which each is unneeded. A re-entry used only where another is missing is
	/// unneeded beside that one, so a call made where that one is held neither passes it nor, for it, takes it: what forms
	/// take is folded again with those uses gone.
	private mutating func foldWhatFormsTake() {
		foldTakenReentries()
		for index in answer.forms.indices {
			for kind in answer.forms[index].taken.elements {
				answer.forms[index].unneeded[kind] = LoopReentryAnswer.Unneeded(beside: allKinds)
			}
		}
		let taken = answer.forms.map(\.taken)
		for isFirst in [true, false] {
			foldWhatReentriesAreUnneededBeside(taken: taken, readingUnneeded: !isFirst)
		}
		foldTakenReentries()
	}

	private mutating func foldTakenReentries() {
		var start = answer.forms.map { _ in LoopReentryKinds() }
		var never = start
		var passedOn = start
		var edges = answer.forms.map { _ in [Edge]() }
		for index in answer.forms.indices where answer.forms[index].isReached {
			let form = LoopReentryAnswer.Form(function: index / 2, takesNoValue: index % 2 == 1)
			never[index] = allKinds.subtracting(answer.forms[index].mayHold).union(kindsNeverHeld[form.function]).union(ownKinds[form.function])
			if form.takesNoValue {
				passedOn[index] = answer.witnesses[form.function] ?? LoopReentryKinds()
			}
			for call in shape.functions[form.function].calls {
				steps += 1
				if let kind = call.kind {
					start[index].insert(kind)
				}
				for callee in LoopReentryAnswer.forms(enteredBy: answer.target(of: call, in: form), callee: call.callee) {
					var notPassed = LoopReentryKinds(call.kind.map { [$0] } ?? []).union(ownKinds[call.callee])
					for (kind, unneeded) in answer[callee].unneeded where !unneeded.beside.isDisjoint(with: answer.forms[index].held) {
						notPassed.insert(kind)
					}
					edges[LoopReentryAnswer.index(of: callee)].append(Edge(to: index, stopping: notPassed))
				}
			}
			start[index].subtract(never[index])
		}
		let taken = spread(from: start, alsoPassingOn: passedOn, never: never, along: edges)
		for index in answer.forms.indices where answer.forms[index].isReached {
			answer.forms[index].taken = taken[index]
		}
	}

	/// Beside which kinds each re-entry is unneeded: those met on every path from its uses up to the form that takes it, a
	/// call that first tries a kind being a path through that kind.
	private mutating func foldWhatReentriesAreUnneededBeside(taken: [LoopReentryKinds], readingUnneeded: Bool) {
		var edgesByKind = [[(from: Int, to: Int)]](repeating: [], count: shape.kindCount)
		func use(_ kind: Int, from: Int, in form: Int, whereMissing guarding: Int?) {
			steps += 1
			if let guarding {
				edgesByKind[kind].append((from: from, to: vertex(ofKind: guarding)))
				edgesByKind[kind].append((from: vertex(ofKind: guarding), to: form))
			} else {
				edgesByKind[kind].append((from: from, to: form))
			}
		}
		for index in answer.forms.indices where answer.forms[index].isReached {
			let form = LoopReentryAnswer.Form(function: index / 2, takesNoValue: index % 2 == 1)
			let held = answer.forms[index].held
			for kind in taken[index].intersection(held).elements {
				use(kind, from: vertexBeneathUses, in: index, whereMissing: nil)
			}
			for call in shape.functions[form.function].calls {
				let guarding = call.kind.flatMap { taken[index].contains($0) ? $0 : nil }
				if let guarding {
					use(guarding, from: vertexBeneathUses, in: index, whereMissing: nil)
				}
				let target = answer.target(of: call, in: form)
				if case let .withoutValueWhereHeld(kinds) = target {
					for kind in kinds where taken[index].contains(kind) {
						use(kind, from: vertexBeneathUses, in: index, whereMissing: guarding)
					}
				}
				for callee in LoopReentryAnswer.forms(enteredBy: target, callee: call.callee) {
					let calleeIndex = LoopReentryAnswer.index(of: callee)
					for kind in taken[index].elements where kind != call.kind && kind != shape.functions[call.callee].ownKind {
						if callee.takesNoValue, answer.witnesses[call.callee]?.contains(kind) ?? false {
							use(kind, from: vertexBeneathUses, in: index, whereMissing: guarding)
						} else if taken[calleeIndex].contains(kind), !readingUnneeded || answer.forms[calleeIndex].unneeded[kind]?.beside.isDisjoint(with: held) ?? true {
							use(kind, from: calleeIndex, in: index, whereMissing: guarding)
						}
					}
				}
			}
		}
		var formsByKind = [[Int]](repeating: [], count: shape.kindCount)
		for index in answer.forms.indices where answer.forms[index].isReached {
			for kind in taken[index].elements {
				formsByKind[kind].append(index)
			}
		}
		for (kind, forms) in formsByKind.enumerated() where !forms.isEmpty {
			dominators.read(from: vertexBeneathUses, along: edgesByKind[kind])
			// By the place of each vertex reached, the kinds met on every path to it, its own among them.
			var metByPlace = [LoopReentryAnswer.Unneeded]()
			for (place, vertex) in dominators.vertices.enumerated() {
				var met = place == 0 ? LoopReentryAnswer.Unneeded() : metByPlace[dominators.placeOfNearest[place]]
				if let other = self.kind(ofVertex: vertex) {
					met.beside.insert(other)
					met.last = met.last ?? other
				}
				metByPlace.append(met)
			}
			for index in forms {
				// What nothing uses is unneeded beside every kind.
				answer.forms[index].unneeded[kind] = dominators.place(of: index).map { metByPlace[dominators.placeOfNearest[$0]] } ?? LoopReentryAnswer.Unneeded(beside: allKinds)
			}
		}
	}

	// MARK: Spreading kinds

	private struct Edge {
		init(to end: Int, stopping kinds: LoopReentryKinds) {
			self.end = end
			stopped = kinds
		}

		let end: Int
		let stopped: LoopReentryKinds
	}

	/// What each node has once each kind it has, and each it passes on besides, went along each of its edges that does not
	/// stop it, to each node that does not never have it. A step is one kind along one edge.
	private mutating func spread(from start: [LoopReentryKinds], alsoPassingOn passedOn: [LoopReentryKinds]? = nil, never: [LoopReentryKinds]? = nil, along edges: [[Edge]]) -> [LoopReentryKinds] {
		var kindsByNode = start
		var pending = start.indices.map { passedOn?[$0].union(start[$0]) ?? start[$0] }
		var work = pending.indices.filter { !pending[$0].isEmpty }
		while let node = work.popLast() {
			let moving = pending[node]
			pending[node] = LoopReentryKinds()
			for edge in edges[node] {
				steps += moving.count
				var new = moving.subtracting(edge.stopped).subtracting(kindsByNode[edge.end])
				if let never {
					new.subtract(never[edge.end])
				}
				guard !new.isEmpty else { continue }
				kindsByNode[edge.end].formUnion(new)
				if let passedOn {
					new.subtract(passedOn[edge.end])
				}
				guard !new.isEmpty else { continue }
				if pending[edge.end].isEmpty {
					work.append(edge.end)
				}
				pending[edge.end].formUnion(new)
			}
		}
		return kindsByNode
	}
}
