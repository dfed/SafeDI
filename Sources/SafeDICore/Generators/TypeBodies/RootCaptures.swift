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
/// The walk goes breadth first from the root, a body's reads before its calls and its calls in build order, so the first
/// chain it meets for a read is the shortest, and the first in build order among the shortest. It visits each body once, and
/// each row of a body once captured and once not, however many declarations reach the row: each call that hands a visited row
/// on is noted once, and the declarations that reach a row are gathered along those notes, where rows that the same
/// declarations reach share one set (`DeclarationSets`). So the work grows with what the root writes and what it reports.
struct RootCaptures {
	/// What the walk stands at: a body, with or without the wrapper one of its rows is answered by.
	private struct State {
		let body: Int
		/// The state the call is made in, or `nil` for the root's own body.
		let caller: Int?
		/// The first wrapper that reaches the row.
		var wrapper: Wrapper?
		/// The states whose row, handed on, answers this one's.
		var callers = Set<Int>()
		/// The declarations a call answers the row with itself, by their index.
		var declarations = Set<Int>()
	}

	/// A declared wrapper on its way to what reads it.
	private struct Wrapper {
		let row: Int32
		let property: Property
		/// Where it is declared.
		let declaration: ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration
		/// The outermost `@Sendable` function between the declaration and the state.
		var builder: Builder?
	}

	/// A `@Sendable` function that captures what it reads from outside it: the item a body builds in it, or the function
	/// that fills a library's place.
	private struct Builder {
		let property: Property
		let declaringType: TypeDescription
		/// The library whose place the function fills, or `nil` for a body's item.
		var fillSeamType: TypeDescription?
		/// Whether the fill is `@Sendable` only for where it is passed on, not for a `@Sendable` function of the library's
		/// tree that builds the place.
		var fillIsPassedOn = false
	}

	/// The `@Sendable` function `call` of `body`, the body of the index `bodyIndex`, is made in, or `nil` where it is made in
	/// none.
	private func builder(of call: TypeBody.Call, in body: TypeBody, ofIndex bodyIndex: Int) -> Builder? {
		guard call.isInSendableFunction else { return nil }
		if let place = body.members.indices.contains(Int(call.spot)) ? body.members[Int(call.spot)].place : nil {
			return Builder(property: place.property, declaringType: place.ownerType, fillSeamType: place.scopeSeamType, fillIsPassedOn: place.enumPlace?.isBuiltBySendableBuilder != true)
		} else {
			return Builder(property: body.items[Int(call.spot)].property, declaringType: module.bodies[bodyIndex].scope.instantiable.concreteInstantiable)
		}
	}

	private struct VisitedRow: Hashable {
		let body: Int
		let row: Int32
		let isCaptured: Bool
	}

	/// A read, which is reported once whatever it captures.
	private struct Receive: Hashable {
		let body: ObjectIdentifier
		let label: String
	}

	private let reads: RootReads
	private let module: TypeBodies
	private var states = [State]()
	private var visitedBodies = Set<Int>()
	private var stateByRow = [VisitedRow: Int]()
	private var captureByReceive = [Receive: Int]()
	/// The states whose wrappers a receive's remedy names the declarations of: each it is captured in, and each outside every
	/// `@Sendable` function too where the receive names the wrapper, since its type must match theirs too.
	private var statesByReceive = [Receive: [Int]]()
	private var declarations = [ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration]()
	private var indexByDeclaration = [ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration: Int]()
	/// Each visited body's dependencies by label, and the reads each of its rows answers.
	private var dependenciesByBody = [Int: [String: Dependency]]()
	private var readsByBody = [Int: [Int32: [Int]]]()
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
				for (row, answer) in call.answers.enumerated() {
					steps += 1
					// A function that takes the wrapper's instance captures no wrapper, unless the call that reads the instance
					// is itself inside a `@Sendable` function.
					guard let declared = body.wrapper(answering: answer, of: module.values[Int(called.rows[row].value)], in: call.forms[row]),
					      call.isInSendableFunction || !isHeldInstance(row: row, ofBody: call.body, calledInPlace: call.isInPlace)
					else { continue }
					let builder = builder(of: call, in: body, ofIndex: state.body)
					let declarations = declarations(of: declared, answering: answer, in: state.body)
					let reached = reach(Wrapper(row: Int32(row), property: declared, declaration: declarations[0], builder: builder), in: Int(call.body), from: index)
					for declaration in declarations {
						states[reached].declarations.insert(self.index(of: declaration))
					}
				}
				if !call.isInPlace, visitedBodies.insert(Int(call.body)).inserted {
					states.append(State(body: Int(call.body), caller: index))
				}
			}
			return
		}
		for read in readsAnswered(by: passed.row, of: state.body) {
			report(body.reads[read], of: passed, at: index)
		}
		for use in body.uses(ofRow: Int(passed.row)) {
			steps += 1
			let call = body.calls[Int(use.call)]
			guard passed.builder != nil || call.isInSendableFunction || !isHeldInstance(row: Int(use.row), ofBody: call.body, calledInPlace: call.isInPlace) else { continue }
			let builder = passed.builder ?? builder(of: call, in: body, ofIndex: state.body)
			let reached = reach(Wrapper(row: use.row, property: passed.property, declaration: passed.declaration, builder: builder), in: Int(call.body), from: index)
			states[reached].callers.insert(index)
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

	/// The reads of the body `body` that its row `row` answers.
	private mutating func readsAnswered(by row: Int32, of body: Int) -> [Int] {
		if readsByBody[body] == nil {
			var readsByRow = [Int32: [Int]]()
			for (read, made) in module.bodies[body].reads.enumerated() {
				steps += 1
				if case let .row(row) = made.answer {
					readsByRow[row, default: []].append(read)
				}
			}
			readsByBody[body] = readsByRow
		}
		return readsByBody[body]?[row] ?? []
	}

	/// The dependency of the type of `body` that is labeled `label`.
	private mutating func dependency(labeled label: String, of body: Int) -> Dependency? {
		if dependenciesByBody[body] == nil {
			var dependencies = [String: Dependency]()
			for dependency in module.bodies[body].scope.instantiable.dependencies {
				steps += 1
				dependencies[dependency.property.label] = dependencies[dependency.property.label] ?? dependency
			}
			dependenciesByBody[body] = dependencies
		}
		return dependenciesByBody[body]?[label]
	}

	/// Where `wrapper`, which `answer` gives in the body of the index `body`, is declared: the body's type's declaration, or,
	/// for what a library hands, each declaration of the field (`TypeBody.Member.declarationsOfFields`), the first first.
	private mutating func declarations(of wrapper: Property, answering answer: TypeBody.Answer, in body: Int) -> [ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration] {
		if case let .field(member, field) = answer {
			module.bodies[body].members[Int(member)].declarationsOfFields[Int(field)].map {
				ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration(declaringType: $0.declaringType, declarationLocation: $0.declarationLocation)
			}
		} else {
			[declaration(of: wrapper, in: body)]
		}
	}

	private mutating func index(of declaration: ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration) -> Int {
		if let index = indexByDeclaration[declaration] {
			return index
		} else {
			indexByDeclaration[declaration] = declarations.count
			declarations.append(declaration)
			return declarations.count - 1
		}
	}

	private mutating func declaration(of wrapper: Property, in body: Int) -> ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration {
		ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration(
			declaringType: module.bodies[body].scope.instantiable.concreteInstantiable,
			declarationLocation: dependency(labeled: wrapper.label, of: body)?.declarationLocation,
		)
	}

	/// Reports `read`, which `wrapper` answers at the state of the index `index`, the first time a `@Sendable` function
	/// captures the wrapper.
	private mutating func report(_ read: TypeBody.Read, of wrapper: Wrapper, at index: Int) {
		let bodyIndex = states[index].body
		let body = module.bodies[bodyIndex]
		let label: String
		let received: Property
		if Int(read.spot) < body.items.count, case let .alias(fulfilling, _, _, _) = body.items[Int(read.spot)].kind {
			label = body.items[Int(read.spot)].property.label
			received = fulfilling
		} else {
			label = module.values[Int(read.value)].property.label
			received = dependency(labeled: label, of: bodyIndex)?.property ?? module.spellings[Int(read.spelling)]
		}
		let receive = Receive(body: ObjectIdentifier(body.scope.identity), label: label)
		guard let builder = wrapper.builder else {
			if !received.propertyType.isConstant {
				statesByReceive[receive, default: []].append(index)
			}
			return
		}
		statesByReceive[receive, default: []].append(index)
		guard captureByReceive[receive] == nil else { return }
		var chain = [TypeDescription]()
		var caller: Int? = index
		while let state = caller {
			steps += 1
			// A level of a library is the library's call, which the chain names once.
			if case .level = module.bodies[states[state].body].kind {} else {
				chain.append(module.bodies[states[state].body].scope.instantiable.concreteInstantiable)
			}
			caller = states[state].caller
		}
		let declaration = wrapper.declaration
		captureByReceive[receive] = captures.count
		captures.append(ScopeGenerator.NonSendableWrapperCapture(
			receivedProperty: received,
			declarationLocation: dependency(labeled: label, of: bodyIndex)?.declarationLocation,
			chain: chain.reversed(),
			sendableBuilder: builder.property,
			sendableBuilderDeclaringType: builder.declaringType,
			capturingSeamType: nil,
			capturingFillSeamType: builder.fillSeamType,
			capturingFillIsPassedOn: builder.fillIsPassedOn,
			wrapperProperty: wrapper.property,
			wrapperDeclaringType: declaration.declaringType,
			wrapperDeclarationLocation: declaration.declarationLocation,
		))
	}

	/// Names, for each capture, every other declaration whose wrapper reaches its receive.
	private mutating func nameOtherDeclarations() {
		guard !captures.isEmpty else { return }
		// Every state that hands a row on is in a lower component than what it hands the row to, but for one of its loop.
		let componentByState = ScopeGenerator.stronglyConnectedComponents(of: states.map(\.callers))
		var statesByComponent = [[Int]](repeating: [], count: states.count)
		for (state, component) in componentByState.enumerated() {
			statesByComponent[component].append(state)
		}
		var sets = DeclarationSets(declarationCount: declarations.count)
		var setByComponent = [Int?](repeating: nil, count: states.count)
		for (component, members) in statesByComponent.enumerated() {
			var joined = Set<Int>()
			for member in members {
				steps += states[member].declarations.count + states[member].callers.count
				joined.formUnion(states[member].declarations)
				for caller in states[member].callers {
					if let set = setByComponent[componentByState[caller]] {
						joined.insert(set)
					}
				}
			}
			setByComponent[component] = sets.union(of: joined)
		}
		for (receive, capture) in captureByReceive {
			let first = captures[capture]
			let reaching = sets.declarations(inAnyOf: Set((statesByReceive[receive] ?? []).compactMap { setByComponent[componentByState[$0]] }))
			captures[capture].otherWrapperDeclarations = reaching.map { declarations[$0] }.filter {
				$0.declaringType != first.wrapperDeclaringType || $0.declarationLocation != first.wrapperDeclarationLocation
			}
		}
		steps += sets.steps
	}
}

/// Sets of declarations, each made of others, so that a set many rows share, or add a declaration to, is held once: a
/// declaration's own set is its index, and a union of the same sets is one set.
private struct DeclarationSets {
	private let declarationCount: Int
	private var members = [[Int]]()
	private var setByMembers = [[Int]: Int]()
	private(set) var steps = 0

	init(declarationCount: Int) {
		self.declarationCount = declarationCount
	}

	/// The union of `sets`, or `nil` where there is none.
	mutating func union(of sets: Set<Int>) -> Int? {
		guard sets.count > 1 else { return sets.first }
		let sorted = sets.sorted()
		if let set = setByMembers[sorted] {
			return set
		} else {
			let set = declarationCount + members.count
			setByMembers[sorted] = set
			members.append(sorted)
			return set
		}
	}

	/// The declarations in any of `sets`, in the order the walk first reached them.
	mutating func declarations(inAnyOf sets: Set<Int>) -> [Int] {
		var visited = sets
		var toVisit = Array(sets)
		var declarations = [Int]()
		while let set = toVisit.popLast() {
			steps += 1
			if set < declarationCount {
				declarations.append(set)
			} else {
				for member in members[set - declarationCount] where visited.insert(member).inserted {
					toVisit.append(member)
				}
			}
		}
		return declarations.sorted()
	}
}

extension TypeBody {
	/// The property of the body's own that answers a call's row with a wrapper that is not `Sendable`: the wrapper the row
	/// asks for, or a `LazilyInstantiated` of what it asks for.
	fileprivate func wrapper(answering answer: Answer, of value: ReadValue, in form: ReadForm) -> Property? {
		guard form.contains(.isDeclaredLazy) || value.property.propertyType.isNonSendableWrapper else { return nil }
		switch answer {
		case let .item(item), let .made(item):
			return items[Int(item)].property
		case let .forwarded(position):
			return forwarded[Int(position)]
		case let .field(member, field):
			return members[Int(member)].fields[Int(field)]
		case .row, .nothing:
			return nil
		}
	}
}
