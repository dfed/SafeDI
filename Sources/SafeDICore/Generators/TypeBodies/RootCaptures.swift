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

/// The wrappers that are not `Sendable` which the `@Sendable` functions of one root would capture
/// (`ScopeGenerator.NonSendableWrapperCapture`), read from the root's answers. Made only for a root whose answers find that
/// one may be captured (`RootReads.mayCaptureNonSendableWrapper`), so a root that captures none pays nothing for it.
///
/// The walk goes breadth first from the root, a body's reads before its calls, its calls in build order and what each hands
/// in the order the function takes it. So the first chain it meets for a read is the shortest, and the first in that order
/// among the shortest. It visits each body once, and each row of a body once captured and once not, however many declarations
/// reach the row, and notes each call that hands a visited row on. Along those notes the declarations that reach each row
/// are joined into sets, and equal sets are one set (`DeclarationSets`). So the walk grows with the functions the root
/// writes and what each takes, joining the sets with the notes and, where a note adds declarations to a set, with the depth
/// at which the two differ, and naming a report's chain and declarations with the types and declarations it names. What a body reads, and
/// which dependency a read is made for, the module holds already.
struct RootCaptures {
	/// What the walk stands at: a body, with or without the wrapper one of its rows is answered by.
	private struct State {
		let body: Int
		/// The state the call is made in, or `nil` for the root's own body.
		let caller: Int?
		/// The first wrapper that reaches the row.
		var wrapper: Wrapper?
		/// The states whose row, handed on, answers this one's, one for each call.
		var callers = [Int]()
		/// The declarations a call answers the row with itself, by their index.
		var declarations = [Int]()
	}

	/// A declared wrapper on its way to what reads it.
	private struct Wrapper {
		let row: Int32
		let property: Property
		/// The body that declares it, and which of the type's dependencies it is there.
		let declaringBody: Int
		let dependency: Int32
		/// The item built by the outermost `@Sendable` function between the declaration and the state, and the body that
		/// binds the item.
		var builder: (property: Property, body: Int)?
	}

	private struct VisitedRow: Hashable {
		let body: Int
		let row: Int32
		let isCaptured: Bool
	}

	/// A read, which is reported once whatever it captures.
	private struct Receive: Hashable {
		let type: ObjectIdentifier
		let dependency: Int32
	}

	private let reads: RootReads
	private let module: TypeBodies
	private var states = [State]()
	private var visitedBodies = Set<Int>()
	private var stateByRow = [VisitedRow: Int]()
	private var reportedReceives = Set<Receive>()
	/// The receive each capture reports, by the capture's index.
	private var receives = [Receive]()
	/// The states whose wrappers a receive's remedy names the declarations of: each it is captured in, and each outside every
	/// `@Sendable` function too where the receive names the wrapper, since its type must match theirs too.
	private var statesByReceive = [Receive: [Int]]()
	private var declarations = [ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration]()
	private var indexByDeclaration = [ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration: Int]()
	private var steps = 0
	private(set) var captures = [ScopeGenerator.NonSendableWrapperCapture]()

	init(of reads: RootReads, in module: TypeBodies) {
		self.reads = reads
		self.module = module
		visitedBodies.insert(reads.functions[0].body)
		states.append(State(body: reads.functions[0].body, caller: nil))
		var next = 0
		while next < states.count {
			visit(next)
			next += 1
		}
		nameOtherDeclarations()
		GenerationWork.record(steps, by: .findingCapturesOfRoot)
	}

	private mutating func visit(_ index: Int) {
		let state = states[index]
		let body = module.bodies[state.body]
		guard let passed = state.wrapper else {
			for call in body.calls {
				let called = module.bodies[Int(call.body)]
				for row in called.rowsInParameterOrder.map(Int.init) {
					steps += 1
					// A function that takes the wrapper's instance captures no wrapper, unless the call that reads the instance
					// is itself inside a `@Sendable` function.
					guard let declared = body.wrapper(answering: call.answers[row], of: module.values[Int(called.rows[row].value)], in: call.forms[row]),
					      call.isInSendableFunction || !isHeldInstance(row: row, ofBody: call.body, calledInPlace: call.isInPlace)
					else { continue }
					let builder = call.isInSendableFunction ? (property: body.items[Int(call.spot)].property, body: state.body) : nil
					let reached = reach(Wrapper(row: Int32(row), property: declared.property, declaringBody: state.body, dependency: declared.dependency, builder: builder), in: Int(call.body), from: index)
					states[reached].declarations.append(self.index(ofDeclaration: declared.dependency, in: state.body))
				}
				if !call.isInPlace, visitedBodies.insert(Int(call.body)).inserted {
					states.append(State(body: Int(call.body), caller: index))
				}
			}
			return
		}
		for read in body.reads(ofRow: Int(passed.row)) {
			steps += 1
			report(body.reads[Int(read)], of: passed, at: index)
		}
		for use in body.uses(ofRow: Int(passed.row)) {
			steps += 1
			let call = body.calls[Int(use.call)]
			guard passed.builder != nil || call.isInSendableFunction || !isHeldInstance(row: Int(use.row), ofBody: call.body, calledInPlace: call.isInPlace) else { continue }
			let builder = passed.builder ?? (call.isInSendableFunction ? (property: body.items[Int(call.spot)].property, body: state.body) : nil)
			let reached = reach(Wrapper(row: use.row, property: passed.property, declaringBody: passed.declaringBody, dependency: passed.dependency, builder: builder), in: Int(call.body), from: index)
			states[reached].callers.append(index)
		}
	}

	/// The state in which `wrapper` answers its row of `body`, which the first wrapper to reach the row makes.
	private mutating func reach(_ wrapper: Wrapper, in body: Int, from caller: Int) -> Int {
		let row = VisitedRow(body: body, row: wrapper.row, isCaptured: wrapper.builder != nil)
		if let state = stateByRow[row] {
			return state
		} else {
			stateByRow[row] = states.count
			states.append(State(body: body, caller: caller, wrapper: wrapper))
			return states.count - 1
		}
	}

	private func isHeldInstance(row: Int, ofBody body: Int32, calledInPlace: Bool) -> Bool {
		!calledInPlace && reads.rows[reads.index(ofRow: Int32(row), in: reads.function(ofBody: body))].isHeldInstance
	}

	private mutating func index(ofDeclaration dependency: Int32, in body: Int) -> Int {
		let declaration = declaration(of: dependency, in: body)
		if let index = indexByDeclaration[declaration] {
			return index
		} else {
			indexByDeclaration[declaration] = declarations.count
			declarations.append(declaration)
			return declarations.count - 1
		}
	}

	/// The declaration of the wrapper that is the dependency `dependency` of the type of `body`.
	private func declaration(of dependency: Int32, in body: Int) -> ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration {
		let instantiable = module.bodies[body].scope.instantiable
		return ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration(
			declaringType: instantiable.concreteInstantiable,
			declarationLocation: instantiable.dependencies[Int(dependency)].declarationLocation,
		)
	}

	/// Reports `read`, which `wrapper` answers at the state of the index `index`, the first time a `@Sendable` function
	/// captures the wrapper.
	private mutating func report(_ read: TypeBody.Read, of wrapper: Wrapper, at index: Int) {
		let bodyIndex = states[index].body
		let body = module.bodies[bodyIndex]
		let dependency = body.scope.instantiable.dependencies[Int(read.dependency)]
		let received = if Int(read.spot) < body.items.count, case let .alias(fulfilling, _, _, _) = body.items[Int(read.spot)].kind {
			fulfilling
		} else {
			dependency.property
		}
		let receive = Receive(type: ObjectIdentifier(body.scope.identity), dependency: read.dependency)
		guard let builder = wrapper.builder else {
			if !received.propertyType.isConstant {
				statesByReceive[receive, default: []].append(index)
			}
			return
		}
		statesByReceive[receive, default: []].append(index)
		guard reportedReceives.insert(receive).inserted else { return }
		var chain = [TypeDescription]()
		var caller: Int? = index
		while let state = caller {
			steps += 1
			chain.append(module.bodies[states[state].body].scope.instantiable.concreteInstantiable)
			caller = states[state].caller
		}
		let declaration = declaration(of: wrapper.dependency, in: wrapper.declaringBody)
		receives.append(receive)
		captures.append(ScopeGenerator.NonSendableWrapperCapture(
			receivedProperty: received,
			declarationLocation: dependency.declarationLocation,
			chain: chain.reversed(),
			sendableBuilder: builder.property,
			sendableBuilderDeclaringType: module.bodies[builder.body].scope.instantiable.concreteInstantiable,
			capturingSeamType: nil,
			capturingFillSeamType: nil,
			capturingFillIsPassedOn: false,
			wrapperProperty: wrapper.property,
			wrapperDeclaringType: declaration.declaringType,
			wrapperDeclarationLocation: declaration.declarationLocation,
		))
	}

	/// Names, for each capture, every other declaration whose wrapper reaches its receive.
	private mutating func nameOtherDeclarations() {
		guard !captures.isEmpty else { return }
		// Every state that hands a row on is in a lower component than what it hands the row to, but for one of its loop.
		let componentByState = ScopeGenerator.stronglyConnectedComponents(of: states.map { Set($0.callers) })
		var statesByComponent = [[Int]](repeating: [], count: states.count)
		for (state, component) in componentByState.enumerated() {
			statesByComponent[component].append(state)
		}
		var sets = DeclarationSets()
		var setByComponent = [Int?](repeating: nil, count: states.count)
		for (component, members) in statesByComponent.enumerated() {
			for member in members {
				steps += states[member].declarations.count + states[member].callers.count
				for declaration in states[member].declarations {
					setByComponent[component] = sets.union(of: setByComponent[component], and: sets.set(of: declaration))
				}
				for caller in states[member].callers {
					setByComponent[component] = sets.union(of: setByComponent[component], and: setByComponent[componentByState[caller]])
				}
			}
		}
		for capture in captures.indices {
			let first = captures[capture]
			var reaching: Int?
			for state in statesByReceive[receives[capture]] ?? [] {
				steps += 1
				reaching = sets.union(of: reaching, and: setByComponent[componentByState[state]])
			}
			captures[capture].otherWrapperDeclarations = sets.declarations(in: reaching).map { declarations[$0] }.filter {
				$0.declaringType != first.wrapperDeclaringType || $0.declarationLocation != first.wrapperDeclarationLocation
			}
		}
		steps += sets.steps
	}
}

/// Sets of declarations, by their indexes, in which equal sets are one set and parts that sets share are held once.
///
/// A set of several is a tree that halves the range of its indexes at the highest bit they differ in, so its shape follows
/// from its members alone, and it has fewer than two nodes for each. Two sets are joined by going down both trees only
/// where the two differ: joining a set with one it is made of, or the same two again, is one step.
private struct DeclarationSets {
	private struct Pair: Hashable {
		let first: Int
		let second: Int
	}

	/// A set's lowest declaration, and its halves where it holds several: the declarations without the bit `bit`, and those
	/// with it.
	private struct Node {
		let lowest: Int
		var bit = 0
		var halves: Pair?
	}

	private var nodes = [Node]()
	private var setByDeclaration = [Int: Int]()
	private var setByHalves = [Pair: Int]()
	private var unionByPair = [Pair: Int]()
	private(set) var steps = 0

	/// The set of the one declaration.
	mutating func set(of declaration: Int) -> Int {
		if let set = setByDeclaration[declaration] {
			return set
		} else {
			setByDeclaration[declaration] = nodes.count
			nodes.append(Node(lowest: declaration))
			return nodes.count - 1
		}
	}

	mutating func union(of set: Int?, and other: Int?) -> Int? {
		guard let set, let other else { return set ?? other }
		return union(set, other)
	}

	private mutating func union(_ set: Int, _ other: Int) -> Int {
		steps += 1
		guard set != other else { return set }
		let pair = Pair(first: min(set, other), second: max(set, other))
		if let union = unionByPair[pair] {
			return union
		} else {
			let (wide, narrow) = nodes[set].bit >= nodes[other].bit ? (set, other) : (other, set)
			let bit = nodes[wide].bit
			let differing = nodes[wide].lowest ^ nodes[narrow].lowest
			let union: Int = if let halves = nodes[wide].halves, differing < bit << 1 {
				if let narrowHalves = nodes[narrow].halves, nodes[narrow].bit == bit {
					self.set(ofHalves: Pair(first: union(halves.first, narrowHalves.first), second: union(halves.second, narrowHalves.second)))
				} else if nodes[narrow].lowest & bit == 0 {
					self.set(ofHalves: Pair(first: union(halves.first, narrow), second: halves.second))
				} else {
					self.set(ofHalves: Pair(first: halves.first, second: union(halves.second, narrow)))
				}
			} else {
				self.set(ofHalves: nodes[wide].lowest < nodes[narrow].lowest ? Pair(first: wide, second: narrow) : Pair(first: narrow, second: wide))
			}
			unionByPair[pair] = union
			return union
		}
	}

	/// The set of the declarations of both halves, each in a range of its own.
	private mutating func set(ofHalves halves: Pair) -> Int {
		if let set = setByHalves[halves] {
			return set
		} else {
			let differing = nodes[halves.first].lowest ^ nodes[halves.second].lowest
			setByHalves[halves] = nodes.count
			nodes.append(Node(lowest: nodes[halves.first].lowest, bit: 1 << (Int.bitWidth - 1 - differing.leadingZeroBitCount), halves: halves))
			return nodes.count - 1
		}
	}

	/// The declarations of `set`, in ascending order.
	mutating func declarations(in set: Int?) -> [Int] {
		var toVisit = set.map { [$0] } ?? []
		var declarations = [Int]()
		while let next = toVisit.popLast() {
			steps += 1
			if let halves = nodes[next].halves {
				toVisit.append(halves.second)
				toVisit.append(halves.first)
			} else {
				declarations.append(nodes[next].lowest)
			}
		}
		return declarations
	}
}

extension TypeBody {
	/// The property of the body's own that answers a call's row with a wrapper that is not `Sendable`, and which dependency of
	/// the type it is: the wrapper the row asks for, or a `LazilyInstantiated` of what it asks for.
	fileprivate func wrapper(answering answer: Answer, of value: ReadValue, in form: ReadForm) -> (property: Property, dependency: Int32)? {
		guard form.contains(.isDeclaredLazy) || value.property.propertyType.isNonSendableWrapper else { return nil }
		switch answer {
		case let .item(item), let .made(item):
			return (items[Int(item)].property, items[Int(item)].dependency)
		case let .forwarded(position):
			return (forwarded[Int(position)], forwardedDependencies[Int(position)])
		case .row, .nothing, .notBoundYet:
			return nil
		}
	}
}
