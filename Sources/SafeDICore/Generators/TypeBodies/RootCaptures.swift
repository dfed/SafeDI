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
/// (`ScopeGenerator.NonSendableWrapperCapture`), read from the root's answers, but for those in a loop of types that
/// `isMadeByOneObject(_:handedTo:)` names. Made only for a root whose answers find that
/// one may be captured (`RootReads.mayCaptureNonSendableWrapper()`), so a root that captures none pays nothing for it.
///
/// The walk goes breadth first from the root, a body's reads before its calls, its calls in build order and what each hands
/// in the order the function takes it. So the first chain it meets for a read is the shortest, and the first in that order
/// among the shortest. It visits each body once, and each row of a body once for each way of its wrapper (captured or not, forwarded or
/// not), however many declarations reach the row, and notes each call that hands a visited row on. Along those notes the first declarations in source order
/// that reach each row are joined, a fixed number of them and whether there are more (`FirstDeclarations`). So the walk grows
/// with the functions the root writes and what each takes, joining the declarations with the notes in a bounded number of
/// steps each, and naming a report's chain and declarations with the types and declarations it names. What a body reads, and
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
		var property: Property
		/// Where it is declared; `nil` for what a mock binds, or a library root’s initializer is handed, and its type declares nowhere.
		var declaration: ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration?
		/// The outermost `@Sendable` function between the declaration and the state.
		var builder: Builder?
		/// Whether that function is one of a library's that builds a level of its places. The place beneath it that the wrapper
		/// is handed to names the function (`builder`), as the library's own types do not.
		var isInLibrarysFunction = false
		/// Whether what this module generates doesn’t make the wrapper: the app made it and forwards it, or a library hands it on
		/// beside one of its places, without what creates the value for every thread (`RootReads.carriesSharedLazyValue(_:in:)`).
		var isMadeElsewhere = false
		/// Whether `declaration` is the type that forwards the wrapper, not one that would instantiate what a mock takes for it.
		var isForwardedByDeclaringType = false
	}

	/// A `@Sendable` function that captures what it reads from outside it: the item a body builds in it, or the function
	/// that fills a library's place.
	private struct Builder {
		let property: Property
		let declaringType: TypeDescription
		/// The library whose initializer takes the value as a `@Sendable` closure, where that closure captures it.
		var seamType: TypeDescription?
		/// The library whose place the function fills, or `nil` for a body's item.
		var fillSeamType: TypeDescription?
	}

	/// `wrapper` as `call` of `body`, the body of the index `bodyIndex`, hands it on to `row` of the body it calls: captured
	/// by the `@Sendable` function the call is made in, unless one captured it before.
	private func handing(_ wrapper: Wrapper, answering answer: TypeBody.Answer, to row: Int32, by call: TypeBody.Call, in body: TypeBody, ofIndex bodyIndex: Int) -> Wrapper {
		var handed = Wrapper(row: row, property: wrapper.property, declaration: wrapper.declaration, builder: wrapper.builder, isInLibrarysFunction: wrapper.isInLibrarysFunction, isMadeElsewhere: wrapper.isMadeElsewhere, isForwardedByDeclaringType: wrapper.isForwardedByDeclaringType)
		guard handed.builder == nil, handed.isInLibrarysFunction || body.captures(answer, for: call) else { return handed }
		switch body.kind {
		case .type, .libraryCall, .placeBuilder:
			// What a level's function takes for what its places hold (`placeBuilder`) makes no call.
			handed.builder = Builder(property: body.items[Int(call.spot)].property, declaringType: module.bodies[bodyIndex].scope.instantiable.concreteInstantiable)
		case .level:
			if let place = body.members[Int(call.spot)].place {
				handed.builder = Builder(property: place.property, declaringType: place.ownerType, fillSeamType: place.scopeSeamType)
			} else {
				handed.isInLibrarysFunction = true
			}
		}
		return handed
	}

	private struct VisitedRow: Hashable {
		let body: Int
		let row: Int32
		let isCaptured: Bool
		let isInLibrarysFunction: Bool
		let isMadeElsewhere: Bool
	}

	/// A read, which is reported once whatever it captures.
	private struct Receive: Hashable {
		let type: ObjectIdentifier
		let dependency: Int32
	}

	private let reads: RootReads
	private let module: TypeBodies
	/// Whether the roots are mocks.
	private let isOfMocks: Bool
	private let hiddenValues: MockValuesHiddenInLoops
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
	/// By body: what its type instantiates and reads from above, by property.
	private var dependenciesTakenFromAboveByBody = [Int: [Property: Int32]]()
	/// By root's body: what its type declares and does not receive, by property.
	private var dependenciesDeclaredByRoot = [Int: [Property: Int]]()
	private var steps = 0
	private(set) var captures = [ScopeGenerator.NonSendableWrapperCapture]()

	/// - Parameter roots: The indexes of the roots' bodies that the walk starts from.
	///   - isOfMocks: Whether the roots are mocks.
	///   - hiddenValues: Where a mock's loops hide the values they keep from the readers outside them: a function that hides one
	///     hands `nil` on there, and captures nothing for it.
	private init(of reads: RootReads, from roots: [Int], in module: TypeBodies, isOfMocks: Bool, hiddenValues: MockValuesHiddenInLoops) {
		self.reads = reads
		self.module = module
		self.isOfMocks = isOfMocks
		self.hiddenValues = hiddenValues
		visitedBodies.formUnion(roots)
		states = roots.map { State(body: $0, caller: nil) }
		var next = 0
		while next < states.count {
			visit(next)
			next += 1
		}
		nameOtherDeclarations()
		GenerationWork.record(steps, by: .findingCapturesOfRoot)
	}

	init(of reads: RootReads, in module: TypeBodies) {
		self.init(of: reads, from: [reads.functions[0].body], in: module, isOfMocks: false, hiddenValues: MockValuesHiddenInLoops())
	}

	/// The captures of every mock that `module` writes, each mock's own. One walk from all the roots together finds first whether any
	/// root captures a wrapper, so only a module that is refused walks each root's functions once more, and one whose loops
	/// hide such a wrapper: where they do depends on the mock.
	static func captures(ofEveryRootOf module: TypeBodies) -> [ScopeGenerator.NonSendableWrapperCapture] {
		let reads = RootReads(everyRootOf: module)
		guard reads.mayCaptureNonSendableWrapper(), !RootCaptures(of: reads, from: module.roots, in: module, isOfMocks: true, hiddenValues: MockValuesHiddenInLoops()).captures.isEmpty else { return [] }
		let valuesKeptByLoops = MockValuesKeptByLoops(of: module)
		return module.roots.flatMap { root in
			let hiddenValues = module.numbersOfValuesKept.isEmpty ? MockValuesHiddenInLoops() : valuesKeptByLoops.hidden(inMockWriting: RootReads(root: root, in: module), of: module)
			return RootCaptures(of: reads, from: [root], in: module, isOfMocks: true, hiddenValues: hiddenValues).captures
		}
	}

	private mutating func visit(_ index: Int) {
		let state = states[index]
		let body = module.bodies[state.body]
		guard let passed = state.wrapper else {
			for call in body.calls {
				let called = module.bodies[Int(call.body)]
				for row in called.rowsInParameterOrder.map(Int.init) {
					steps += 1
					// What a mock's `@Sendable` function declares and nothing provides is `nil` there, whatever the mock takes.
					guard !module.values[Int(called.rows[row].value)].isUnprovidedInSendableFunction, reads.isHandedToParameter(call.answers[row], in: reads.function(ofBody: Int32(state.body))), let declared = body.wrapper(answering: call.answers[row], of: module.values[Int(called.rows[row].value)], in: call.forms[row]) else { continue }
					let declarations = declarations(of: declared, answering: call.answers[row], in: state.body)
					let isForwarded: Bool
					let isMadeElsewhere: Bool
					switch call.answers[row] {
					case .forwarded:
						isForwarded = true
						isMadeElsewhere = true
					case .field:
						isForwarded = false
						isMadeElsewhere = !reads.carriesSharedLazyValue(call.answers[row], in: reads.function(ofBody: Int32(state.body)))
					case .handed, .item, .level, .made, .notBoundYet, .nothing, .row:
						isForwarded = false
						isMadeElsewhere = false
					}
					let wrapper = Wrapper(
						row: Int32(row),
						property: declared.property,
						declaration: declarations.first,
						isMadeElsewhere: isMadeElsewhere,
						isForwardedByDeclaringType: isForwarded && isForwardedDependency(declared, of: state.body),
					)
					// The function that fills a place takes what the library hands it as parameters, so it captures none of that.
					let isParameter = if case .field = call.answers[row] {
						!call.within.contains { body.calls[Int($0)].handsSendableClosure }
					} else {
						false
					}
					let handed = isParameter ? wrapper : handing(wrapper, answering: call.answers[row], to: Int32(row), by: call, in: body, ofIndex: state.body)
					guard handed.builder != nil || handed.isInLibrarysFunction || !isMadeByOneObject(handed, handedTo: called) else { continue }
					let reached = reach(handed, in: Int(call.body), from: index)
					for declaration in declarations {
						states[reached].declarations.append(self.index(of: declaration))
					}
				}
				if !call.isInPlace, visitedBodies.insert(Int(call.body)).inserted {
					states.append(State(body: Int(call.body), caller: index))
				}
			}
			return
		}
		for read in body.reads(ofRow: Int(passed.row)) {
			steps += 1
			// A mock that only hands the wrapper to the builder of a place it publishes captures it for a builder that may never
			// read it. As in 2.4.6, that is the compiler's to judge: a warning in the Swift 5 language mode, an error in Swift 6.
			// A type that another module fills the place with and that receives the wrapper is reported in that module's mock.
			guard !isOfMocks || !body.reads[Int(read)].isHandedToPlace else { continue }
			if body.reads[Int(read)].dependency >= 0 {
				report(body.reads[Int(read)], of: passed, at: index)
			} else {
				followValueKeptByLoop(boundAt: body.reads[Int(read)].spot, to: passed, at: index)
			}
		}
		// What a mock takes for a type that instantiates it is, to the types beneath, that type's declaration.
		let declaredAgain = dependencyTakenFromAbove(passed.property, in: state.body)
		var declared = passed
		var ownDeclaration: ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration?
		if let declaredAgain {
			ownDeclaration = declaration(of: declaredAgain, in: state.body)
			declared.property = declaredAgain.property
			declared.declaration = ownDeclaration
			declared.isForwardedByDeclaringType = false
		}
		for use in body.uses(ofRow: Int(passed.row)) {
			steps += 1
			let call = body.calls[Int(use.call)]
			let handed = handing(declared, answering: .row(passed.row), to: use.row, by: call, in: body, ofIndex: state.body)
			guard handed.builder != nil || handed.isInLibrarysFunction || !isMadeByOneObject(handed, handedTo: module.bodies[Int(call.body)]) else { continue }
			let reached = reach(handed, in: Int(call.body), from: index)
			if let ownDeclaration {
				states[reached].declarations.append(self.index(of: ownDeclaration))
			} else {
				states[reached].callers.append(index)
			}
		}
		guard Int(passed.row) < body.handedUses.count else { return }
		for use in body.handedUses[Int(passed.row)] where reads.reaches(body: use.body) {
			steps += 1
			let caller = module.bodies[Int(use.body)]
			let call = caller.calls[Int(use.call)]
			let handed = handing(passed, answering: call.answers[Int(use.row)], to: use.row, by: call, in: caller, ofIndex: Int(use.body))
			guard handed.builder != nil || handed.isInLibrarysFunction || !isMadeByOneObject(handed, handedTo: module.bodies[Int(call.body)]) else { continue }
			let reached = reach(handed, in: Int(call.body), from: index)
			states[reached].callers.append(index)
		}
	}

	/// Follows the wrapper `passed` at the state of the index `index` through the item at `spot`, which binds it for the readers
	/// outside a loop that keeps it for its later rounds (`TypeBody.Item.Kind.keptByLoop`).
	///
	/// The work grows with what the body reads and its calls hand, once for each value the loop keeps and way it is captured.
	private mutating func followValueKeptByLoop(boundAt spot: Int32, to passed: Wrapper, at index: Int) {
		let state = states[index]
		let body = module.bodies[state.body]
		guard case let .keptByLoop(_, number) = body.items[Int(spot)].kind, hiddenValues.isHidden(number, inBody: state.body) != true else { return }
		steps += body.reads.count
		for read in body.reads where read.answer == .item(spot) {
			report(read, of: passed, at: index)
		}
		for call in body.calls {
			steps += call.answers.count
			for (row, answer) in call.answers.enumerated() where answer == .item(spot) {
				let handed = handing(passed, answering: answer, to: Int32(row), by: call, in: body, ofIndex: state.body)
				guard handed.builder != nil || handed.isInLibrarysFunction || !isMadeByOneObject(handed, handedTo: module.bodies[Int(call.body)]) else { continue }
				let reached = reach(handed, in: Int(call.body), from: index)
				states[reached].callers.append(index)
			}
		}
	}

	/// Whether a `@Sendable` function may capture the plain lazy wrapper `wrapper` that a call outside every such function hands
	/// `body`: the body’s type is in a loop, what reads the row reads the instance, and SafeDI makes the wrapper, so one object
	/// creates its value for every thread (`RootReads.itemsSharingCreation`). A wrapper that the app made and forwards, or that a
	/// library hands on, has no such object: two threads that read it first at once would create two values, or crash.
	private func isMadeByOneObject(_ wrapper: Wrapper, handedTo body: TypeBody) -> Bool {
		!wrapper.isMadeElsewhere && isReadAsInstance(wrapper, inLoopEnteredAt: body)
	}

	/// Whether `body`, whose type is in a loop, takes the instance of `wrapper` rather than the wrapper.
	private func isReadAsInstance(_ wrapper: Wrapper, inLoopEnteredAt body: TypeBody) -> Bool {
		!module.values[Int(body.rows[Int(wrapper.row)].value)].property.propertyType.isNonSendableWrapper && module.isInLoop(typeOf: body)
	}

	/// The dependency of the type of the body of the index `index` that instantiates `property`, where the module can't build
	/// it and a mock takes it for the type, which then reads it from above; found once for each body a wrapper reaches.
	private mutating func dependencyTakenFromAbove(_ property: Property, in index: Int) -> (property: Property, dependency: Int32)? {
		let body = module.bodies[index]
		// A library's call reads what the library takes, and the root reads what the mock binds.
		guard case .type = body.kind, !body.isRoot else { return nil }
		let instantiable = body.scope.instantiable
		if dependenciesTakenFromAboveByBody[index] == nil {
			steps += body.reads.count
			var taken = [Property: Int32]()
			for read in body.reads where read.dependency >= 0 && instantiable.dependencies[Int(read.dependency)].source.isInstantiated {
				taken[instantiable.dependencies[Int(read.dependency)].property.asUnwrappedProperty] = read.dependency
			}
			dependenciesTakenFromAboveByBody[index] = taken
		}
		return dependenciesTakenFromAboveByBody[index]?[property.asUnwrappedProperty].map { (instantiable.dependencies[Int($0)].property, $0) }
	}

	/// The state in which `wrapper` answers its row of `body`, which the first wrapper to reach the row makes.
	private mutating func reach(_ wrapper: Wrapper, in body: Int, from caller: Int) -> Int {
		let row = VisitedRow(body: body, row: wrapper.row, isCaptured: wrapper.builder != nil, isInLibrarysFunction: wrapper.isInLibrarysFunction, isMadeElsewhere: wrapper.isMadeElsewhere)
		if let state = stateByRow[row] {
			return state
		} else {
			stateByRow[row] = states.count
			states.append(State(body: body, caller: caller, wrapper: wrapper))
			return states.count - 1
		}
	}

	/// Where the wrapper `declared`, which `answer` gives in the body of the index `body`, is declared: the body's type's
	/// declaration, or, for what a library hands, each declaration of the field (`TypeBody.Member.declarationsOfFields`), the
	/// first first.
	private mutating func declarations(of declared: (property: Property, dependency: Int32), answering answer: TypeBody.Answer, in body: Int) -> [ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration] {
		if case let .field(member, field) = answer {
			module.bodies[body].members[Int(member)].declarationsOfFields[Int(field)].map {
				// What a library stores of its types doesn't say whether one forwards the field.
				ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration(declaringType: $0.declaringType, declarationLocation: $0.declarationLocation, isForwarded: false)
			}
		} else {
			declaration(of: declared, in: body).map { [$0] } ?? []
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

	/// The declaration of `declared`, a wrapper that the body of the index `body` binds; `nil` for what a mock binds, or
	/// the initializer of a library’s own root is handed, for the types beneath it, which the root’s type declares nowhere.
	private mutating func declaration(of declared: (property: Property, dependency: Int32), in body: Int) -> ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration? {
		let instantiable = module.bodies[body].scope.instantiable
		if module.bodies[body].isRoot {
			if dependenciesDeclaredByRoot[body] == nil {
				steps += instantiable.dependencies.count
				var declared = [Property: Int]()
				for (position, dependency) in instantiable.dependencies.enumerated() where !dependency.source.isReceived {
					declared[dependency.property] = position
				}
				dependenciesDeclaredByRoot[body] = declared
			}
			return dependenciesDeclaredByRoot[body]?[declared.property].map {
				ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration(declaringType: instantiable.concreteInstantiable, declarationLocation: instantiable.dependencies[$0].declarationLocation, isForwarded: instantiable.dependencies[$0].source == .forwarded)
			}
		} else {
			// An item of a library's call or level binds no dependency of the type (`TypeBody.Item.dependency`).
			let dependency = switch module.bodies[body].kind {
			case .type:
				instantiable.dependencies[Int(declared.dependency)]
			case .libraryCall, .level, .placeBuilder:
				nil as Dependency?
			}
			return ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration(
				declaringType: instantiable.concreteInstantiable,
				declarationLocation: dependency?.declarationLocation,
				isForwarded: dependency?.source == .forwarded,
			)
		}
	}

	/// Whether the type of the body of the index `body` declares `declared`, a parameter whose declaration
	/// (`declaration(of:in:)`) is found before, with `@Forwarded`. A mock and a library’s initializer also take what the type
	/// instantiates or receives.
	private func isForwardedDependency(_ declared: (property: Property, dependency: Int32), of body: Int) -> Bool {
		let position = module.bodies[body].isRoot ? dependenciesDeclaredByRoot[body]?[declared.property] : Int(declared.dependency)
		return position.map { module.bodies[body].scope.instantiable.dependencies[$0].source == .forwarded } ?? false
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
		let type = body.scope.instantiable.concreteInstantiable
		guard let builder = wrapper.builder ?? (read.isInSendableClosure ? Builder(property: received, declaringType: type, seamType: type) : nil) else {
			if !received.propertyType.isConstant {
				statesByReceive[receive, default: []].append(index)
			}
			return
		}
		statesByReceive[receive, default: []].append(index)
		guard reportedReceives.insert(receive).inserted else { return }
		var chain = [TypeDescription]()
		var entersLoop = false
		var caller: Int? = index
		while let state = caller {
			steps += 1
			if let passed = states[state].wrapper, passed.builder == nil, !passed.isInLibrarysFunction, isReadAsInstance(passed, inLoopEnteredAt: module.bodies[states[state].body]) {
				entersLoop = true
			}
			// A level of a library is the library's call, which the chain names once.
			if !module.bodies[states[state].body].formsLevel {
				chain.append(module.bodies[states[state].body].scope.instantiable.concreteInstantiable)
			}
			caller = states[state].caller
		}
		let declaration = wrapper.declaration
		receives.append(receive)
		captures.append(ScopeGenerator.NonSendableWrapperCapture(
			receivedProperty: received,
			declarationLocation: dependency.declarationLocation,
			chain: chain.reversed(),
			sendableBuilder: builder.property,
			sendableBuilderDeclaringType: builder.declaringType,
			capturingSeamType: builder.seamType,
			capturingFillSeamType: builder.fillSeamType,
			// What a mock binds is declared nowhere, so a receive that needs the wrapper spells it.
			wrapperProperty: declaration == nil && received.propertyType.isNonSendableWrapper && !received.typeDescription.isOptional ? received : wrapper.property,
			wrapperDeclaringType: declaration?.declaringType,
			wrapperDeclarationLocation: declaration?.declarationLocation,
			isWrapperForwarded: wrapper.isForwardedByDeclaringType,
			sharesInstantiatedWrapper: entersLoop,
		))
	}

	/// Names, for each capture, the first other declarations in source order whose wrapper reaches its receive, and whether
	/// there are more (`NonSendableWrapperCapture.namedOtherWrapperDeclarationCount`).
	private mutating func nameOtherDeclarations() {
		guard !captures.isEmpty else { return }
		// Each declaration's place in source order, so that a set keeps its first declarations by comparing two numbers.
		let declarationsInSourceOrder = declarations.indices.sorted {
			ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration.precedesInSourceOrder(declarations[$0], declarations[$1])
		}
		var rankByDeclaration = [Int](repeating: 0, count: declarations.count)
		for (rank, declaration) in declarationsInSourceOrder.enumerated() {
			rankByDeclaration[declaration] = rank
		}
		steps += declarations.count
		// Every state that hands a row on is in a lower component than what it hands the row to, but for one of its loop.
		let componentByState = ScopeGenerator.stronglyConnectedComponents(of: states.map { Set($0.callers) })
		var statesByComponent = [[Int]](repeating: [], count: states.count)
		for (state, component) in componentByState.enumerated() {
			statesByComponent[component].append(state)
		}
		var setByComponent = [FirstDeclarations](repeating: FirstDeclarations(), count: states.count)
		for (component, members) in statesByComponent.enumerated() {
			for member in members {
				for declaration in states[member].declarations {
					steps += setByComponent[component].join(FirstDeclarations(rank: rankByDeclaration[declaration]))
				}
				for caller in states[member].callers {
					steps += setByComponent[component].join(setByComponent[componentByState[caller]])
				}
			}
		}
		for capture in captures.indices {
			let first = captures[capture]
			var reaching = FirstDeclarations()
			for state in statesByReceive[receives[capture]] ?? [] {
				steps += reaching.join(setByComponent[componentByState[state]])
			}
			let others = reaching.ranks.map { declarations[declarationsInSourceOrder[$0]] }.filter {
				$0.declaringType != first.wrapperDeclaringType || $0.declarationLocation != first.wrapperDeclarationLocation
			}
			let named = ScopeGenerator.NonSendableWrapperCapture.namedOtherWrapperDeclarationCount
			captures[capture].otherWrapperDeclarations = Array(others.prefix(named))
			captures[capture].hasMoreOtherWrapperDeclarations = reaching.hasMore || others.count > named
		}
	}
}

/// The first declarations of a set in source order, by their places in that order, and whether the set holds more: one more
/// than a capture names (`NonSendableWrapperCapture.namedOtherWrapperDeclarationCount`), since the declaration of the
/// capture's own wrapper may be among them. Joining two sets keeps the first of both, so a join costs at most as many steps
/// as the two keep, however many declarations they hold.
private struct FirstDeclarations {
	private(set) var ranks = [Int]()
	private(set) var hasMore = false

	init() {}

	init(rank: Int) {
		ranks = [rank]
	}

	/// Joins `other` into the set, and returns the steps that took.
	mutating func join(_ other: FirstDeclarations) -> Int {
		var joined = [Int]()
		var index = 0
		var otherIndex = 0
		while index < ranks.count || otherIndex < other.ranks.count {
			let next: Int
			if otherIndex == other.ranks.count || (index < ranks.count && ranks[index] <= other.ranks[otherIndex]) {
				next = ranks[index]
				index += 1
			} else {
				next = other.ranks[otherIndex]
				otherIndex += 1
			}
			if joined.last != next {
				joined.append(next)
			}
		}
		let kept = ScopeGenerator.NonSendableWrapperCapture.namedOtherWrapperDeclarationCount + 1
		hasMore = hasMore || other.hasMore || joined.count > kept
		ranks = Array(joined.prefix(kept))
		return 1 + index + otherIndex
	}
}

extension TypeBody {
	/// The property of the body's own that answers a call's row with a wrapper that is not `Sendable`, and which dependency of
	/// the type it is: the wrapper the row asks for, or a `LazilyInstantiated` of what it asks for.
	fileprivate func wrapper(answering answer: Answer, of value: ReadValue, in form: ReadForm) -> (property: Property, dependency: Int32)? {
		guard form.contains(.isDeclaredLazy) || value.property.propertyType.isNonSendableWrapper else { return nil }
		switch answer {
		case let .item(item), let .made(item):
			// What a loop keeps is declared above the body, which `followValueKeptByLoop(boundAt:to:at:)` follows.
			return if case .keptByLoop = items[Int(item)].kind {
				nil
			} else {
				(items[Int(item)].property, items[Int(item)].dependency)
			}
		case let .forwarded(position):
			return (forwarded[Int(position)], forwardedDependencies[Int(position)])
		case let .field(member, field):
			// A field is no dependency of the body's type: its declarations are the field's (`declarationsOfFields`).
			return (members[Int(member)].fields[Int(field)], -1)
		case .row, .handed, .level, .nothing, .notBoundYet:
			return nil
		}
	}
}
